"""Conservative, exact-or-unknown data for pinned instructions.

Values are None (any bits), an unsigned bit string, or (base, signed offset)
for a 64-bit bit string congruent to base + offset modulo 2^64. Only
equal-base pointer difference/equality is simplified. There are no guesses
from source loop bounds and no cutoff that counts as a successful exit.
"""
from functools import lru_cache
import re
from capture import need
from depend import ARG, FLAGS, REG, VEC, Step
from provenance import GPR, ptrs, width, slot_key, positions, context

BITS=1<<64
WIDE={REG[r]:r for r in GPR}
REGS={}
for r,m in REG.items():
    if r in VEC:
        continue
    name=next(k for mask,k in WIDE.items() if mask&m)
    w=64 if name==r else 32 if m.bit_count()==3 else 16 if m.bit_count()==2 else 8
    REGS[r]=name,w,8 if r in ('ah','bh','ch','dh') else 0

def trunc(v,bits):
    if type(v) is int:
        return v & ((1<<bits)-1)
    if bits==64:
        return v
    return None

def shiftptr(x,d):
    off=(x[1]+d)&(BITS-1)
    return (x[0],off-BITS if off>=BITS//2 else off)

def plus(x,y,sub=False):
    if x is None or y is None:
        return None
    if type(x) is int and type(y) is int:
        return (x-y if sub else x+y) & (BITS-1)
    if type(y) is int:
        return shiftptr(x,-y if sub else y)
    if type(x) is int:
        return None if sub else shiftptr(y,x)
    if sub and x[0]==y[0]:
        return (x[1]-y[1]) & (BITS-1)
    return None

@lru_cache(maxsize=None)
def address_terms(expr):
    terms=[]
    for t in re.findall(r'[+-]?[^+-]+',expr[expr.index('[')+1:-1]):
        if re.fullmatch(r'[+-]?0x[0-9a-f]+',t):
            terms.append((None,int(t,0)))
        else:
            reg,_,scale=t.lstrip('+').partition('*')
            need(reg in GPR or reg=='rip',expr)
            terms.append((reg,int(scale or '1')))
    return terms

def addr(expr,state):
    v=0
    for reg,c in address_terms(expr):
        a=state.get(reg) if reg else c
        if reg and c!=1:
            a=a*c if type(a) is int else None
        v=plus(v,a)
    return v

def condition(cc,fl):
    if fl is None:
        return None
    z,c,s=fl
    if cc in ('e','ne') and z is not None:
        return z if cc=='e' else not z
    if cc in ('s','ns') and s is not None:
        return s if cc=='s' else not s
    if c is not None and z is not None:
        return {'ae':not c,'b':c,'be':c or z,'a':not c and not z}.get(cc)
    return None

def operate(op,x,y,w,residues):
    x=trunc(x,w)
    y=trunc(y,w)
    if x is None or y is None:
        return None
    if op in ('add','sub','cmp'):
        return trunc(plus(x,y,op!='add'),w)
    if type(x) is not int or type(y) is not int:
        if op=='and' and type(x) is tuple and y==BITS-8 and x[0] in residues:
            return shiftptr(x,-((residues[x[0]]+x[1])%8))
        return None
    if op in ('and','test'):
        return x&y
    if op=='or':
        return x|y
    if op=='xor':
        return x^y
    if op=='shr':
        return x>>(y&(63 if w==64 else 31))
    if op=='shl':
        return trunc(x<<(y&(63 if w==64 else 31)),w)
    if op=='imul':
        return trunc(x*y,w)
    return None

def flags(op,x,y,v,w):
    if type(v) is not int or op not in ('add','sub','cmp','test','xor','and','or'):
        return None
    carry=None
    if op in ('test','xor','and','or'):
        carry=False
    elif type(x) is int and type(y) is int:
        a,b=trunc(x,w),trunc(y,w)
        carry=a+b>=1<<w if op=='add' else a<b
    return v==0,carry,v>=1<<(w-1)

class Instruction:
    def __init__(self,f,step,j):
        i=step.i
        self.i=i
        self.args=i.args.split(',')
        self.callee=step.call
        self.slot=slot_key(f,f.access[j]) if i.spill else None
        self.store=step.store
        self.kill={r for mask,r in WIDE.items() if step.kills&mask}
        self.kill.update(1<<(68+k) for k in range(len(f.slots)) if step.kills&(1<<(68+k)))
        if step.kills&FLAGS:
            self.kill.add('flags')
        self.depth=f.depth[j]
        self.succ=f.succ[j]
        self.head=len(f.pred[j])>1 or any(k>=j for k in f.pred[j])

    def read(self,s,a,env):
        if a in REGS:
            r,w,sh=REGS[a]
            x=s.get(r)
            if sh:
                x=x>>sh if type(x) is int else None
            return trunc(x,w)
        if a in VEC:
            return None
        if '[' in a:
            if self.slot:
                return trunc(s.get(self.slot),8*width(a))
            return env.memory.get((addr(a,s),width(a)))
        return int(a,0)

    def transfer(self,s,env):
        op=self.i.op
        args=self.args
        d=args[0]
        if len(self.succ)==2:
            take=condition(op[1:],s.get('flags'))
            return s, self.succ if take is None else [self.succ[0 if take else 1]]
        if not self.kill:
            return s,self.succ
        post=s.copy()
        for k in self.kill:
            post.pop(k,None)
        def put(k,x):
            if x is not None:
                need(k in self.kill,(self.i,k))
                post[k]=x
        if op=='div' and d in REGS and REGS[d][1]==32:
            lo,hi,b=(self.read(s,k,env) for k in ('eax','edx',d))
            if all(type(z) is int for z in (lo,hi,b)) and b!=0:
                q,r=divmod((hi<<32)+lo,b)
                need(q<1<<32,self.i)
                put('rax',q)
                put('rdx',r)
        elif op=='rep':
            count=s.get('rcx')
            if type(count) is int:
                for r in (('rdi','rsi') if self.i.args.startswith('movs') else ('rdi',)):
                    put(r,plus(s.get(r),8*count))
            put('rcx',0)
        elif self.callee in ('memcpy','memset') and op=='call':
            put('rax',s.get('rdi'))
        elif self.callee=='ch_bits' and env.bits is not None:
            # The separate profile replay checks ch_bits on the unmodified
            # context modulus. This caller must supply that exact field.
            need(s.get('rdi')==('arg0',576) and env.bits < 1<<32,self.i)
            put('rax',env.bits)
        elif d in REGS or self.slot and '[' in d or op in ('cmp','test'):
            r,w,sh=REGS[d] if d in REGS else (self.slot,width(d)*8,0)
            x=y=v=None
            if op in ('mov','movabs','movzx'):
                v=trunc(self.read(s,args[1],env),w)
            elif op=='lea':
                v=trunc(addr(args[1],s),w)
            elif op in ('xor','sub') and d==args[1]:
                v=x=y=0
            elif op in ('add','sub','cmp','test','xor','and','or','shr','shl','imul'):
                x=self.read(s,args[-2],env)
                y=self.read(s,args[-1],env)
                v=operate(op,x,y,w,env.residues)
            elif op.startswith('cmov'):
                take=condition(op[4:],s.get('flags'))
                if take is not None:
                    v=trunc(self.read(s,args[1] if take else d,env),w)
            if 'flags' in self.kill:
                put('flags',flags(op,x,y,v,w))
            if op not in ('test','cmp') and r in self.kill and (w>=32 or self.slot==r):
                put(r,v)
        return post,self.succ

class Inputs:
    def __init__(self,program,args=None,fields=None,bits=None,residues=None):
        f=program.f
        self.reg={}
        self.memory={}
        self.bits=bits
        self.stage=''
        self.residues={'stack':0,**(residues or {})}
        for k,t in enumerate(ptrs(f.name)):
            value=(f'arg{k}',0) if t=='1' else (args or {}).get(k)
            if value is not None:
                if k<len(ARG):
                    self.reg[ARG[k]]=value
                else:
                    self.memory[(('stack',8*(k-5)),8)]=value
        if fields:
            c=program.ctx
            need(c is not None and c.delta is not None,f.name)
            for off,(n,v) in fields.items():
                self.memory[((c.base,c.delta+off),n)]=v

class Program:
    def __init__(self,f):
        self.f=f
        steps={j:Step(f,j) for j in f.depth}
        self.steps=steps
        self.positions=positions(f,steps)
        self.ctx=context(f,steps,self.positions)
        self.ins={j:Instruction(f,step,j) for j,step in steps.items()}
        self.live={}
        self.edges=set()
        self.validCounts=set()
        self.leaves=set()
        self.calls={j for j,i in self.ins.items() if i.callee=='collect'}
        self.transfer_sites={self.ins[j].i.pc for j in self.calls}
        self.variable={i.i.pc:i.callee for i in self.ins.values()
                       if i.callee in ('append','pop','ch_write','ch_shake')}
        self.transfer_sites.update(self.variable)
        self.audit={}
        if self.calls:
            need(f.name in ('collect','ch_valid'),'unexpected validation transfer')
        if f.name=='ch_init':
            self.check_cut()
    def check_cut(self):
        f=self.f
        cut=0x1d28 if f.mode==32 else 0x246a
        j,=[k for k,i in self.ins.items() if i.i.pc==cut]
        need(f.rows[j].op=='mov' and f.rows[j].args=='DWORD PTR [rbx+0x210],r14d',f.rows[j])
        def flow(entry,stop):
            seen=set()
            todo=[entry]
            while todo:
                a=todo.pop()
                if a in seen or a==stop:
                    continue
                seen.add(a)
                todo.extend(f.succ[a])
            return {f.rows[k].pc for k in seen}
        self.before=flow(0,j)
        self.after=flow(j,None)

    def relevant(self,watch):
        pcs=frozenset(watch)
        if pcs not in self.live:
            f=self.f
            pending=[j for j in self.ins if f.rows[j].pc in pcs]
            need(len(pending)==len(pcs),pcs)
            seen=set(pending)
            while pending:
                for i in f.pred[pending.pop()]-seen:
                    seen.add(i)
                    pending.append(i)
            self.live[pcs]=seen
        return self.live[pcs]


    def record_indices(self,ins,s,env,watch):
        """Audit the initialized prefix before collect and both recursive slices."""
        pc=ins.i.pc
        if self.f.name=='ch_valid':
            base=-584
            seen=-1832 if self.f.mode==32 else -1544
            if pc==(0x2519 if self.f.mode==32 else 0x25bc):
                need(ins.i.op=='xor' and ins.args==['r8d','r8d'],ins.i)
                s['prefix']=0
            elif ins.callee=='memset':
                need(s.get('rdi')==('stack',seen) and s.get('rdx')==env.n,ins.i)
            elif pc in watch:
                n=s.get('prefix')
                need(type(n) is int and n<env.n and ins.i.op=='mov' and
                     ins.args[-1]=='eax' and type(s.get('rax')) is int
                     and trunc(s['rax'],32)<env.n and width(ins.args[0])==4
                     and addr(ins.args[0],s)==('stack',base+4*n),(ins.i,n))
                s['prefix']=n+1
            elif ins.callee=='collect':
                n=s.pop('prefix',None)
                need(type(n) is int and 1<=n<=env.n and s.get('r8')==n and
                     s.get('rcx')==('stack',base) and s.get('r9')==('stack',seen),
                     (ins.i,n,s))
                self.validCounts.add((env.n,n))
            elif 'prefix' in s:
                need(not ins.store and not ins.callee,ins.i)
        elif ins.callee=='collect':
            n=env.n
            m=n//2
            location=s.get('rcx')
            words=s.get('r8')
            need(n>1 and location and location[0]=='arg3' and s.get('r9')==('arg5',0)
                 and (pc,location[1],words) in ((0x7bf,4*m,n-m),(0x85b,0,m)),
                 (ins.i,n,location,words,s.get('r9')))
            self.edges.add((pc,n,location[1],words))
        elif pc in watch:
            need(env.n==1 and addr(ins.args[0],s)==('arg5',env.index),ins.i)
            self.leaves.add(env.index)

    def explore(self,env,watch,limit=500000):
        """Both edges for unknown flags. Exact coverage at recorded join states."""
        hits={pc:set() for pc in watch}
        env.transfers=set()
        env.sizes={pc:set() for pc in self.audit}
        cut=0x1d28 if self.f.mode==32 else 0x246a
        entry=next(j for j,i in self.ins.items() if i.i.pc==cut) if env.stage=='late' else 0
        if env.stage=='prefix':
            need(set(watch)<=self.before and not set(watch)&self.after,'prefix crossing')
        elif env.stage=='late':
            need(set(watch)<=self.after and not set(watch)&self.before,'suffix bypass')
        work=[(entry,env.reg)]
        seen=set()
        count=0
        live=self.relevant(set(watch)|self.transfer_sites|({cut} if env.stage=='prefix' else set()))
        while work:
            j,s=work.pop()
            while j in live:
                ins=self.ins[j]
                s['rsp']=('stack',-ins.depth)
                # Forget the sampler mask and tape counter at the indicated
                # joins. This overapproximates any number of callback rounds.
                if self.f.name=='ch_encaps':
                    if ins.i.pc==0x1175:
                        s.pop('r9',None)
                        s.pop('flags',None)
                    if ins.i.pc==0x11a0:
                        s.pop('rbx',None)
                # Drop scalar values at outer action loop heads. The affine
                # pass is just a filter. It cannot introduce any new facts.
                if self.f.name=='ch_act' and env.stage!='rem' and ins.i.pc in ((0x9b7,0xabd,0xf70,0x10e0,0x1663)
                        if self.f.mode==32 else (0x9b9,0xabc,0xf80,0x1110,0x1703)):
                    facts=self.positions[j]
                    s={k:v for k,v in s.items() if k in facts and (facts[k].base,facts[k].delta)==v}
                if env.stage=='rem':
                    if ins.i.pc==(0x9b7 if self.f.mode==32 else 0x9b9):
                        facts=self.positions[j]
                        s={k:v for k,v in s.items() if k=='rcx' or
                            k in facts and (facts[k].base,facts[k].delta)==v}
                    if ins.i.pc==(0x1663 if self.f.mode==32 else 0x1703):
                        s.pop('r13',None)
                if self.f.name=='ch_valid' and ins.i.pc in (0x2540,0x25e0):
                    s.pop('rcx',None)
                    s.pop('flags',None)
                if env.stage=='late':
                    # Forget only the doubling-round counters. Address
                    # counters for limb, vector and alignment loops stay exact.
                    drop=({0x1e20:'r12',0x2150:'r13',0x24a4:'r13'} if self.f.mode==32
                          else {0x2550:'r15',0x2856:'r10',0x2c04:'r14'})
                    if ins.i.pc in drop:
                        s.pop(drop[ins.i.pc],None)
                if ins.head and self.f.name!='append':
                    state=(j,frozenset(s.items()))
                    if state in seen:
                        break
                    seen.add(state)
                count+=1
                need(count<=limit,('state budget exceeded',self.f.name,ins.i.label))
                pc=ins.i.pc
                if env.stage=='prefix' and pc==cut:
                    need(s.get('rbp')==('stack',-344) and s.get('rbx')==('arg0',0)
                         and type(s.get('r14')) is int and s['r14']<=(1030+self.f.mode-1)//self.f.mode,
                         (ins.i,s))
                    env.reached.add(s['r14'])
                    break
                if env.stage=='prefix' and ins.i.op=='bsr':
                    need(ins.i.args=='eax,eax' and len(ins.succ)==1,ins.i)
                    need(pc==(0x1d10 if self.f.mode==32 else 0x2452),ins.i)
                    # In the short version, a zero-extending word read and
                    # a nonzero test precede BSR with no other entrances.
                    if self.f.mode==16:
                        need(all(self.f.pred[r]=={r-1} for r in range(j-3,j+1))
                             and [r.label for r in self.f.rows[j-4:j]]==[
                             '243e movzx eax,WORD PTR [rbx+rax*2+0x240]',
                             '2446 mov r13d,r14d','2449 test ax,ax','244c je 2dc0'],self.f.rows[j-4:j])
                    for b in range(self.f.mode):
                        post=s.copy()
                        post.pop('flags',None)
                        post['rax']=b
                        work.append((ins.succ[0],post))
                    break
                if pc in self.audit:
                    helper,reg,base,position,_=self.audit[pc]
                    dest=s.get(('rdi','rsi')[reg])
                    if helper=='encrypt':
                        c=self.ctx
                        need(c is not None and s.get('rdi')==(c.base,c.delta),ins.i)
                        n=env.memory[((c.base,c.delta+0x230),8)]
                    else:
                        n=s.get('rsi' if helper in ('ch_clear','ch_write','ch_shake') else 'rdx')
                    need(dest==(base,position) and type(n) is int and n>0,(ins.i,dest,n))
                    env.sizes[pc].add(n)
                if pc in self.variable:
                    extra=0
                    if ins.callee in ('append','pop'):
                        need(self.ctx and s.get('rdi')==(self.ctx.base,self.ctx.delta),ins.i)
                        dest=s.get('rsi')
                        length=s.get('rdx')
                    else:
                        dest=s.get('rdi')
                        length=s.get('rsi')
                        if ins.callee=='ch_shake':
                            extra=s.get('rcx')
                    need(type(length) is int and type(extra) is int and type(dest) is tuple,
                         (ins.i,dest,length,extra))
                    env.transfers.add((pc,ins.i.src,ins.callee,*dest,length,extra))
                if self.calls:
                    self.record_indices(ins,s,env,watch)
                if pc in watch:
                    if ins.store:
                        if ins.i.op=='rep':
                            n=s.get('rcx')
                            dest=s.get('rdi')
                            n=n*8 if type(n) is int else None
                        else:
                            dest=addr(ins.args[0],s)
                            n=width(ins.args[0])
                    else:
                        need(ins.callee in ('memcpy','memset','ch_write','ch_mul','ch_sqr'),ins.i)
                        dest=s.get('rdi')
                        n=s.get('rsi' if ins.callee=='ch_write' else 'rdx')
                        if ins.callee in ('ch_mul','ch_sqr'):
                            dest=s.get('rsi')
                            n=132 if self.f.mode==32 else 130
                    need(type(dest) is tuple and type(n) is int,(self.f.name,ins.i.label,dest,n,s))
                    hits[pc].add((*dest,n))
                if env.stage=='late':
                    # The context word count written at the entry cut is
                    # preserved through the second load under helper contracts.
                    if ins.store and ins.slot is None and pc!=cut:
                        if ins.i.op=='rep':
                            q=s.get('rdi')
                            sz=s.get('rcx')*8
                        else:
                            q=addr(ins.args[0],s)
                            sz=width(ins.args[0])
                        need(q and (q[0]=='stack' or q[0]=='arg0' and
                                   (q[1]+sz<=528 or q[1]>=532)),(ins.i,q,sz))
                    elif ins.callee:
                        if ins.callee=='ch_add':
                            need(s.get('rsi')==('arg0',576+4*(132 if self.f.mode==32 else 130)),ins.i)
                        else:
                            need(ins.callee=='memset' and pc in watch and s['rdi'][0]=='stack',ins.i)
                s,succ=ins.transfer(s,env)
                if not succ:
                    break
                if len(succ)==2:
                    work.append((succ[1],s.copy()))
                j=succ[0]
        return count,hits
