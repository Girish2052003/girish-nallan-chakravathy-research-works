"""Independent forward pass tracking exact affine pointer copies and stack offsets."""
from collections import Counter,deque
from dataclasses import dataclass
import re
from capture import need
from depend import ARG, PRIV, REG, SIG, tag
from frame import WIDTH

# C arguments represented as addresses. Other parameters are scalars.
PTR={
    'append':'1101','pop':'1101','translate':'1110','apply_pad':'11110',
    'ch_keygen':'0101011','ch_encaps':'010101011','ch_decaps':'0101010',
    'ratio_term':'11101','collect':'1111011','ch_param':'1110',
    'ch_clear':'10','ch_set':'10','ch_select':'110','ch_at':'10',
    'ch_read':'110','ch_write':'101','ch_scale':'10','ch_div':'10',
    'ch_init':'10','ch_get_sizes':'01','ch_shake':'1010',
}
CTX=set('''append pop translate apply_pad encrypt ratio_term differential twice multiple
    collect ch_act ch_valid ch_param ch_add ch_sub ch_half ch_mul power ch_sqr ch_mont
    ch_norm ch_inv ch_leg ch_init ch_bound'''.split())
API={'ch_keygen','ch_encaps','ch_decaps'}
GPR=set('rax rbx rcx rdx rsi rdi rbp rsp'.split())|{f'r{i}' for i in range(8,16)}
ADDRESS=re.compile(r'(?:(BYTE|WORD|DWORD|QWORD|XMMWORD) PTR )?\[(.+)\]')

@dataclass(frozen=True)
class Ptr:
    base: str
    delta: object # signed byte offset or None for dynamic displacement

    def plus(self,n):
        return Ptr(self.base,self.delta+n if self.delta is not None and n is not None else None)

def ptrs(name):
    result=PTR.get(name,'1'*len(SIG[name]))
    need(len(result)==len(SIG[name]),name)
    return result

def address(x,st):
    m=ADDRESS.fullmatch(x)
    need(m,x)
    result=None
    delta=0
    for term in re.findall(r'[+-]?[^+-]+',m[2]):
        if re.fullmatch(r'[+-]?0x[0-9a-f]+',term):
            delta=delta+int(term,0) if delta is not None else None
        elif term=='rip':
            return Ptr('constant',0)
        elif term.lstrip('+') in st:
            if result is not None:
                return None
            result=st[term.lstrip('+')]
        else:
            delta=None
    return result and result.plus(delta)

def slot_key(f,a):
    return 1<<(PRIV+f.slots.index((a.offset,a.width)))

def transfer(f,steps,j,st):
    s=steps[j]
    post={k:v for k,v in st.items() if not (s.kills & (REG[k] if k in GPR else k))}
    i=s.i
    a=f.access[j]
    args=i.args.split(',')
    def move(d,p):
        if p is None:
            return
        if d in GPR:
            post[d]=p
        elif i.spill and a.width==8 and '[' in d:
            post[slot_key(f,a)]=p
    if i.op=='mov':
        d,v=args
        if v in GPR:
            move(d,st.get(v))
        elif '[' in v and i.spill:
            move(d,st.get(slot_key(f,a)))
        elif '[' in v and a and a.kind=='direct' and a.offset>=8 and a.width==8:
            n=a.offset//8+5
            if a.offset%8==0 and ptrs(f.name)[n]=='1':
                move(d,Ptr(f'arg{n}',0))
    elif i.op=='lea':
        move(args[0],address(args[1],st))
    elif i.op in ('add','sub') and args[0] in st:
        d,v=args
        delta=None
        if v not in REG and '[' not in v:
            delta=int(v,0)
            if delta>=1<<63:
                delta-=1<<64
            if i.op=='sub':
                delta=-delta
        move(d,st[d].plus(delta))
    elif i.op=='rep':
        n=immediate(f,steps,j,'rcx','ecx')
        if n:
            for reg in ('rdi','rsi') if i.args.startswith('movs') else ('rdi',):
                if reg in st:
                    move(reg,st[reg].plus(n*8))
    elif s.call in ('memcpy','memset'):
        move('rax',st.get('rdi'))
    return post

def positions(f,steps):
    entry={r:Ptr(f'arg{k}',0) for k,(r,t) in enumerate(zip(ARG,ptrs(f.name))) if t=='1'}
    state={0:entry}
    q=deque([0])
    while q:
        j=q.popleft()
        st=state[j]
        st['rsp']=Ptr('stack',-f.depth[j])
        post=transfer(f,steps,j,st)
        post.pop('rsp',None)
        for k in f.succ[j]:
            if k not in state:
                state[k]=dict(post)
            else:
                changed=False
                for r,p in list(state[k].items()):
                    if r=='rsp':
                        continue
                    v=post.get(r)
                    if not v or p.base!=v.base:
                        state[k].pop(r)
                        changed=True
                    elif p.delta!=v.delta and p.delta is not None:
                        state[k][r]=Ptr(p.base,None)
                        changed=True
                if not changed:
                    continue
            q.append(k)
    return state

def context(f,steps,st):
    if f.name in CTX:
        return Ptr('arg0',0)
    if f.name in API:
        (j,)=[j for j,s in steps.items() if s.call=='ch_init']
        c=st[j]['rdi']
        need(c.base=='stack' and c.delta is not None and c.delta>=f.hi,c)
        return c
    return None

def memory(i):
    if i.op=='rep':
        return 'QWORD PTR [rdi]'
    return next((a for a in i.args.split(',') if '[' in a),None)

FIELD={0:4,0x210:4,0x214:4,0x218:4,0x220:8,0x228:8,0x230:8,0x238:8}

def region(p):
    return p.base if p else 'unknown'

def width(arg):
    return WIDTH[ADDRESS.fullmatch(arg)[1]]

def check_chain(f,steps,st,c):
    """Trace exact argument identities across the public validation phase."""
    def call(pc,name):
        (j,)=[j for j,s in steps.items() if s.i.pc==pc and s.call==name]
        return st[j]
    def local(p):
        need(p.base=='stack' and p.delta is not None and f.hi<=p.delta<c.delta,p)
        return p
    if f.name=='ch_decaps':
        cp=call(0x151e,'memcpy')
        need(cp['rsi']==Ptr('arg3',0),'ciphertext source')
        tmp=local(cp['rdi'])
        for pc in (0x1534,0x1552,0x1570):
            pop=call(pc,'pop')
            need(pop['rsi']==tmp,pc)
        mont=call(0x177f,'ch_mont')
        need(mont['rdx']==local(pop['rcx']) and
             local(mont['rsi'])==call(0x178c,'ch_valid')['rsi'],'ciphertext validation')
    if f.name=='ch_encaps':
        read=call(0x1060,'ch_read')
        need(read['rsi']==Ptr('arg5',0),'recipient key source')
        key=local(read['rdi'])
        half=c.plus(0x240+2*(132 if f.mode==32 else 130))
        cmp=call(0x1083,'ch_cmp')
        mont=call(0x10a6,'ch_mont')
        need(call(0x1068,'ch_zero')['rdi']==key==cmp['rdi']==mont['rdx'] and
             cmp['rsi']==half and local(mont['rsi'])==call(0x10b1,'ch_valid')['rsi'],
             'recipient validation')
        append=call(0x111a,'append')
        need(local(append['rsi'])==call(0x10d6,'memset')['rdi'] and
             call(0x10ef,'ch_write')['rdx']==half and
             local(append['rcx'])==call(0x1109,'ch_set')['rdi'],'bound operands')

def inspect(f,steps,inputs,obligations,proofs):
    import laneproof,pairproof
    st=positions(f,steps)
    c=context(f,steps,st)
    check_chain(f,steps,st,c)
    lanes=laneproof.extract(f,steps,st) if f.name=='permute' else {}
    stored,calls=pairproof.extract(f,steps,st) if f.name=='ch_act' else ({},{})
    proofs.append(laneproof.certificate(f,lanes))
    proofs.append(pairproof.certificate(f,stored,calls))
    counts=Counter()
    frame=set()
    for j in sorted(steps):
        s=steps[j]
        i=s.i
        loc=st[j]
        arg=memory(i)
        p=address(arg,loc) if arg else None
        if s.call in CTX:
            need(c and loc.get('rdi')==c,('context argument',i))
            counts['context-calls']+=1
        if s.call in ('ch_bits','ch_at'):
            target=Ptr('arg3',0) if f.name=='multiple' else c.plus(0x240)
            need(f.name in ('multiple','ch_param') and loc.get('rdi')==target,i)
            counts['scalar-calls']+=1
        review=inputs.get(tag(f,i,'memory'))
        if review:
            kind=review[0]
            if kind=='profile':
                need(c and p and p.base==c.base and p.delta is not None and
                     FIELD.get(p.delta-c.delta)==width(arg),('profile field',i,p,c))
                counts['profile-fields']+=1
            if kind=='bound-byte':
                need(p and st[j-1].get('rsi')==p and steps[j-1].call=='append',i)
                counts['bound-identity']+=1
            if kind in ('prime','rotation','public-scalar','ciphertext'):
                base={'prime':'arg0','rotation':'constant','ciphertext':'stack',
                      'public-scalar':'arg3' if f.name=='power' else 'arg0'}[kind]
                need(region(p)==base,(i,p,base))
                counts['dynamic-source-bases']+=1
        if not s.store:
            continue
        n=immediate(f,steps,j,'rcx','ecx') if i.op=='rep' else 0
        if j in lanes:
            counts['lane-store']+=1
            frame.add((lanes[j][0],400))
        elif j in stored:
            counts['pair-store']+=1
            base,stride,_,_=stored[j]
            frame.add((base,2*stride))
        elif n and p and p.base=='stack' and p.delta is not None:
            need((not f.slots or p.delta>=f.hi) and p.delta+n*8<=0,(i,p,n))
            counts['repeat-fixed']+=1
            frame.add((p.delta,n*8))
        elif p is None or p.delta is None or i.op=='rep':
            need(not i.spill,i)
            label='repeat' if i.op=='rep' else 'dynamic' if p else 'unresolved'
            counts[label]+=1
            obligations.append('\t'.join(map(str,(f.mode,f.name,f'{i.pc:x}',label,region(p),
                              i.src,i.op+' '+i.args,i.note or '-'))))
        elif p.base=='stack':
            w=width(arg)
            need(p.delta+w<=0,(i,'write above frame'))
            if i.spill:
                need(p.delta==f.access[j].offset,i)
                counts['fixed-spill']+=1
            else:
                need(not f.slots or p.delta>=f.hi,(i,p,'overlap with spill zone'))
                counts['fixed-stack']+=1
            if not i.spill:
                frame.add((p.delta,w))
        else:
            need(p.base.startswith('arg'),i)
            counts['fixed-argument']+=1
    outputs(f,steps,st,c,counts,frame,obligations,calls)
    return counts,c,frame

def effects(mode):
    """Output pointers and lengths. Zero marks a run-time length obligation."""
    n=132 if mode==32 else 130
    ctx=1376 if mode==32 else 1360
    return {
        'append':{1:0},'pop':{1:0,3:n},'translate':{1:n},'apply_pad':{1:2*n},
        'encrypt':{1:0,2:32},'ratio_term':{1:n},'differential':{1:2*n},
        'twice':{1:2*n},'multiple':{1:2*n},'collect':{5:131,6:n},'ch_act':{1:n},
        'ch_valid':{},'ch_param':{1:n},'ch_clear':{0:0},'ch_set':{0:n},
        'ch_select':{0:n},'ch_lt':{},'ch_cmp':{},'ch_zero':{},'ch_bits':{},'ch_at':{},
        'ch_read':{0:n},'ch_write':{0:0},'ch_scale':{0:n},'ch_div':{0:n},
        'ch_iadd':{0:n},'ch_isub':{0:n},'ch_add':{1:n},'ch_sub':{1:n},
        'ch_half':{1:n},'ch_mul':{1:n},'power':{1:n},'ch_sqr':{1:n},
        'ch_mont':{1:n},'ch_norm':{1:n},'ch_inv':{1:n},'ch_leg':{},
        'ch_init':{0:ctx},'ch_get_sizes':{1:32},'ch_bound':{},'permute':{0:400},
        'ch_shake':{0:0},'memcpy':{0:0},'memset':{0:0},'rng':{0:0,1:0}
    }

def outgoing(f,j,st,reg):
    if reg<6:
        return st[j].get(ARG[reg])
    need(reg==6 and f.rows[j].args=='collect',f.rows[j])
    k=max(k for k in f.stack_args if k<j)
    push=f.rows[k]
    if push.args in GPR:
        return st[k].get(push.args)
    a=f.access[k]
    if a.kind=='spill':
        return st[k].get(slot_key(f,a))
    need(f.name=='collect' and a.kind=='direct' and a.offset==a.width==8,push)
    return Ptr('arg6',0)

def outputs(f,steps,st,c,counts,frame,obligations,calls):
    contracts=effects(f.mode)
    for j in sorted(steps):
        s=steps[j]
        if not s.call:
            continue
        i=s.i
        for reg,w in contracts[s.call].items():
            p=outgoing(f,j,st,reg)
            if j in calls:
                base,stride,_,size=calls[j]
                need(reg==1 and w==size==stride,i)
                frame.add((base,2*stride))
                label='call-pair'
            elif p is None or p.delta is None:
                label='call-dynamic-base'
            elif p.base=='stack':
                label='call-fixed-stack'
                if not w and s.call=='ch_clear':
                    w=immediate(f,steps,j,'rsi','esi')
                    if w:
                        label='call-clear-immediate'
                if not w:
                    w=LIMITS.get(f.name,{}).get((s.call,i.src),0)
                    label='call-profile-bound' if w else 'call-dynamic-length'
                need(not f.slots or p.delta>=f.hi,(f.name,i,p,'overlap with spill'))
                need(p.delta+max(w,1)<=0,(f.name,i,p,w,'above frame'))
                frame.add((p.delta,max(w,1)))

            else:
                need(p.base.startswith('arg'),i)
                label='call-incoming'
            counts[label]+=1
            if label.startswith('call-dynamic'):
                operation=f'{i.op} {i.args} output {reg}'
                obligations.append('\t'.join(map(str,(f.mode,f.name,f'{i.pc:x}',label,region(p),
                                  i.src,operation,'size '+str(w) if w else 'variable size'))))

# Upper bounds for stack destinations, by function, direct callee and pinned
# source location. These are consumption contracts for the helper. The
# caller must supply a valid profile and the correct run-time byte lengths.
LIMITS={
    'append':{('ch_write',53):129,('memset',54):498},
    'encrypt':{('memset',104):258,('append',106):258,('memcpy',198):129,
               ('memcpy',200):258,('ch_shake',201):178},
    'ch_keygen':{('rng',256):66,('ch_write',267):129},
    'ch_encaps':{('memset',285):258,('append',288):258,('memset',291):258,
                 ('rng',294):258,('pop',304):258},
    'ch_decaps':{('memcpy',349):498,('pop',350):498,('pop',351):498,
                 ('pop',352):498,('ch_write',385):129,('encrypt',387):498},
    'ch_valid':{('memset',351):131},
    'ch_param':{('ch_write',27):129,('ch_shake',31):129},
}

def immediate(f,steps,j,wide,low):
    """Last straight-line immediate counter or length definition."""
    while j>0 and f.pred[j]=={j-1}:
        j-=1
        if steps[j].kills & REG[wide]:
            i=steps[j].i
            if i.op=='mov' and re.fullmatch(low+r',0x[0-9a-f]+',i.args):
                return int(i.args[4:],16)
            break
    return 0
