"""Input families and named object layouts in the two pinned builds."""
from dataclasses import dataclass
from math import prod
from capture import need
from machine import Inputs

@dataclass(frozen=True)
class Profile:
    tag:int
    pk:int
    sk:int
    ct:int
    msg:int
    n:int
    bits:int

    @property
    def salt(self):
        return 4*self.tag+1-self.n

    def fields(self):
        return {0:(4,self.n),0x214:(4,self.tag),0x218:(4,self.salt),
                0x220:(8,self.pk),0x228:(8,self.sk),0x230:(8,self.ct),0x238:(8,self.msg)}

def profile(tag,pk,sk,ct,msg,top,last):
    factors=[i for i in range(3,top+1,2) if all(i%d for d in range(3,i,2))]+[last]
    return Profile(tag,pk,sk,ct,msg,len(factors),(4*prod(factors)-1).bit_length())

profiles=(profile(128,65,38,250,130,379,701),profile(192,97,52,374,194,569,607),
          profile(256,129,66,498,258,739,911))

ARITH=('ch_add','ch_sub','ch_half','ch_mul')
NUMBERS=('ch_set','ch_scale','ch_div','ch_iadd','ch_isub','ch_norm','ch_inv','ch_leg',
         'ch_bound','permute')
KEM=('ch_keygen','ch_encaps','ch_decaps','encrypt')
ALIGN=('ch_read','multiple')

def section(f,row):
    if f.name=='ch_init':
        if row['C line']=='363':
            return 'alignment'
        if row['C line'] in ('380','382','26','135','148') or (
                row['C line']=='178' and row['base']=='arg0'):
            return 'prefix'
        return 'late'
    if f.name=='ch_act' and row['C line']=='245':
        return 'rem'
    if f.name=='ch_clear':
        return 'clear'
    return ''


def cases(program):
    f=program.f
    op=f.name
    if op in NUMBERS:
        yield 'any',Inputs(program),{}
    elif op=='ch_init':
        for i in range(8):
            env=Inputs(program,residues={'arg0':i})
            env.stage='alignment'
            yield f'alignment={i}',env,{}
        for p in profiles:
            env=Inputs(program,args={1:p.tag})
            env.stage='prefix'
            env.reached=set()
            yield f'profile={p.tag}',env,{}
            need(env.reached==set(range(1+(1030+f.mode-1)//f.mode)),env.reached)
        for n in range(1+(1030+f.mode-1)//f.mode):
            env=Inputs(program,fields={0x210:(4,n)})
            # The prefix cases check all three facts at the cut. Drop
            # everything else except the stack depth and the new field.
            env.reg={'rbx':('arg0',0),'rbp':('stack',-344),'r14':n}
            env.stage='late'
            yield f'words={n}',env,{}
    elif op in ALIGN:
        for i in range(8):
            reg='arg1' if op=='multiple' else 'arg0'
            yield f'alignment={i}',Inputs(program,residues={reg:i}),{}
    elif op in ARITH:
        for words in range(1+(1030+f.mode-1)//f.mode):
            yield f'words={words}',Inputs(program,fields={0x210:(4,words)}),{}
    elif op=='ch_act':
        for n in range(1,132):
            yield f'n={n}',Inputs(program,fields={0:(4,n)}),{}
        for p in profiles:
            env=Inputs(program,fields={0:(4,p.n)})
            env.stage='rem'
            yield f'n={p.n}',env,{}
    elif op=='collect':
        for i in range(131):
            env=Inputs(program,args={4:1})
            env.memory[(('arg3',0),4)]=i
            env.n=1
            env.index=i
            yield f'indices[0]={i}',env,{}
        for n in range(2,132):
            env=Inputs(program,args={4:n})
            env.n=n
            yield f'count={n}',env,{}
    elif op=='ch_valid':
        for p in profiles:
            env=Inputs(program,fields={0:(4,p.n)})
            env.n=p.n
            yield f'n={p.n}',env,{}
    elif op=='ch_write':
        for n in sorted({p.pk for p in profiles}|{(p.bits+7)//8 for p in profiles}):
            yield f'len={n}',Inputs(program,args={1:n}),{'arg0':n}
    else:
        for p in profiles:
            if op in KEM:
                lens={'ch_keygen':{1:p.pk,3:p.sk},'ch_encaps':{1:p.ct,3:32,5:p.pk},
                      'ch_decaps':{1:32,3:p.ct,5:p.sk},'encrypt':{1:p.ct,2:32}}[op]
                args={r+1:n for r,n in lens.items()} if op!='encrypt' else {}
                yield f'profile={p.tag}',Inputs(program,args=args,fields=p.fields()),{
                    'arg'+str(k):v for k,v in lens.items()}
            elif op=='ch_param':
                yield f'bits={p.bits}',Inputs(program,bits=p.bits),{}
            elif op=='append':
                for n in (p.msg,p.ct):
                    yield f'pk={p.pk},len={n}',Inputs(program,args={2:n},
                                       fields={0x220:(8,p.pk)}),{'acc':n}
            elif op=='pop':
                for n in (p.msg,p.ct):
                    yield f'len={n}',Inputs(program,args={2:n}),{'arg1':n}
            elif op=='ch_shake':
                param=(p.bits+7)//8
                for out,n in ((param,param+18),((4*p.n+p.salt+7)//8,25+p.pk+p.msg),
                              (32,25+p.pk+p.msg)):
                    yield f'input={n},output={out}',Inputs(program,args={1:out,3:n}),{'arg0':out}
            else:
                raise ValueError(op)

@dataclass(frozen=True,order=True)
class Object:
    base:str
    name:str
    start:int
    size:int

def target(f,row,lens):
    """Object identities and offsets from review of assembly and source.
    Stack coordinates are signed offsets from entry RSP."""
    op=f.name
    src=int(row['C line'])
    pc=int(row['pc'],16)
    limb=132 if f.mode==32 else 130
    def stack(name,start,size=limb):
        return Object('stack',name,start,size)
    def arg(k,name,size=limb):
        return Object('arg'+str(k),name,0,size)
    def output(k,name):
        return arg(k,name,lens['arg'+str(k)])
    if op in ('ch_read','ch_scale','ch_div','ch_set','ch_iadd','ch_isub'):
        return arg(0,'number')
    if op=='ch_write':
        return output(0,'bytes')
    if op=='multiple':
        return arg(1,'point',2*limb)
    if op=='ch_init':
        if src in (380,382):
            return Object('arg0','primes',4,524)
        if src==26 and row['base']=='stack':
            return stack('z',-344)
        if src in (26,135):
            return Object('arg0','order',576+limb,limb)
        if src==148:
            return Object('arg0','half',576+2*limb,limb)
        if src==178 and row['base']=='arg0':
            return Object('arg0','p',576,limb)
        if src==178:
            return stack('reduce.t',-200)
        if src in (164,42,196):
            return stack('z',-344)
        return arg(0,'context',1376 if f.mode==32 else 1360)
    if op=='ch_act':
        if src in (245,270):
            return stack('w.rem',-1112,131)
        if src in (155,172):
            return stack('num',-2728,2*limb)
        if src in (157,173):
            return stack('den',-2456,2*limb)
        if src in (174,175,233):
            return stack('image',-1640,4*limb)
        raise ValueError(row)
    if op=='collect':
        return arg(5,'seen',131)
    if op=='ch_valid':
        return stack('indices',-584,524)
    if op in ('ch_add','ch_sub'):
        return stack('t',-168) if src==(178 if op=='ch_add' else 164) else arg(1,'r')
    if op=='ch_half':
        return stack('t',-168) if src in (164,42) else arg(1,'r')
    if op=='ch_mul':
        return stack('reduce.t',-200) if src==178 else stack('t',-344)
    if op=='ch_norm':
        return stack('u',-152)
    if op=='ch_inv':
        return stack('k',-168)
    if op=='ch_leg':
        return stack('z',-168) if pc in (0x16d2,0x1b56) else stack('k',-312)
    if op=='ch_bound':
        return stack('target',-440) if src==135 else stack('square',-296,2*limb)
    if op=='ch_param':
        return stack('frame',0x130-f.frame,147)
    if op=='permute':
        return stack('b',-456,400) if pc==0xdef else stack('c',-536,80)
    if op=='ch_shake':
        return output(0,'bytes') if src==126 else stack('a',-456,400)
    if op=='append':
        return stack('out(active)',-568,lens['acc'])
    if op=='pop':
        return output(1,'bytes')
    if op=='encrypt':
        if src in (226,227):
            return output(1,'ciphertext')
        if src==119:
            return stack('w.e',948-f.frame,131)
        if src==105:
            return stack('w.msg',690-f.frame,258)
        if src==200:
            return stack('hash.frame',96-f.frame,412)
    if op=='ch_keygen':
        if src==119:
            return stack('w.e',435-f.frame,131)
        return output(1,'pk') if pc in (0xdd5,0xe65) else output(3,'sk')
    if op=='ch_encaps':
        if src==21:
            return stack('chosen',0x390-f.frame,258)
        if src==286:
            return stack('bound',0x170-f.frame,258)
        return output(1,'ct') if pc==0x1328 else output(3,'key')
    if op=='ch_decaps':
        return stack('w.e',1331-f.frame,131) if src==119 else output(1,'key')
    raise ValueError(row)

def permitted(program,object_):
    """Window above spills, below saved registers, return and API context."""
    f=program.f
    if object_.base!='stack':
        if f.name=='ch_init':
            return 0,1376 if f.mode==32 else 1360
        return 0,object_.size
    pushes=[-f.depth[j]-8 for j in f.depth if f.rows[j].op=='push' and j not in f.stack_args]
    calls=[-f.depth[j] for j in f.depth if f.rows[j].op=='call']
    low=max(calls,default=-f.frame-128)
    for j in f.stack_args:
        low=max(low,-f.depth[j])
    if f.slots:
        low=max(low,f.hi)
    high=min(pushes,default=0)
    if program.ctx and program.ctx.base=='stack':
        high=min(high,program.ctx.delta)
    need(low<high,f.name)
    return low,high

# For each variable-size helper, the modeled scalar input is a pair.
# The first component is the PK width for append, input length for SHAKE,
# and zero for the other two. The second component is the output length.
SERVICES=('append','pop','ch_write','ch_shake')

def accepted(program,env):
    if program.f.name not in SERVICES:
        return None
    if program.f.name=='append':
        return 'append',env.memory[(('arg0',0x220),8)],env.reg['rdx']
    if program.f.name=='pop':
        return 'pop',0,env.reg['rdx']
    if program.f.name=='ch_write':
        return 'ch_write',0,env.reg['rsi']
    return 'ch_shake',env.reg['rcx'],env.reg['rsi']

def caller(program,env,lens,transfer):
    pc,line,service,base,offset,n,k=transfer
    f=program.f
    op=f.name
    def stack(name,displacement,size):
        return Object('stack',name,displacement-f.frame,size)
    if service=='append':
        c=program.ctx
        k=env.memory[((c.base,c.delta+0x220),8)]
    if op=='append':
        obj=(stack('b',16,129) if line==53 else stack('out(active)',160,lens['acc']))
    elif op=='encrypt':
        if service=='ch_shake':
            obj=stack('w.raw',512,178) if base=='stack' else Object('arg2','key',0,32)
        elif line in (105,106):
            obj=stack('w.msg',690,258)
        else:
            obj=Object('arg1','ciphertext',0,lens['arg1'])
    elif op=='ch_keygen':
        obj=stack('w.encoded',306,129)
    elif op=='ch_encaps':
        obj=stack('chosen',0x390,258) if service=='pop' else stack('bound',0x170,258)
    elif op=='ch_decaps':
        obj=stack('tmp',192,498) if service=='pop' else stack('w.pk',704,129)
    elif op=='ch_param':
        obj=stack('raw',16,129) if service=='ch_shake' else stack('frame',0x130,147)
    else:
        raise ValueError(op)
    need(obj.base==base and obj.start<=offset and 0<n and offset+n<=obj.start+obj.size,
         (op,transfer,obj))
    return obj,(service,k,n)
