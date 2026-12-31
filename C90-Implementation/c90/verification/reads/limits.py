"""Admitted objects and windows, in signed entry-relative byte offsets."""
from dataclasses import dataclass
from capture import need
from contracts import profiles
from depend import SIG
from provenance import CTX

@dataclass(frozen=True,order=True)
class Region:
    base:str
    name:str
    lo:int
    hi:int
    start:int
    end:int

def limb(mode):
    return 132 if mode==32 else 130

def context(mode):
    return 1376 if mode==32 else 1360

def member(mode,off,n):
    size=limb(mode)
    fields=[(0,4,'n'),(4,524,'primes'),(528,4,'words'),(532,4,'profile'),
            (536,4,'salt'),(544,8,'pk'),(552,8,'sk'),(560,8,'ct'),(568,8,'msg')]
    fields.extend((576+size*i,size,name) for i,name in enumerate(('p','order','half','one','two','rr')))
    fields.append((576+6*size,mode//8,'factor'))
    for start,length,name in fields:
        if start<=off and off+n<=start+length:
            return start,length,'ctx.'+name
    raise ValueError(('context member',mode,off,n))

def fixed_arg(f,base):
    num=limb(f.mode)
    if f.name=='permute':
        need(base=='arg0',base)
        return 'lanes',400
    if f.name=='collect' and base=='arg3':
        return 'first index',4
    if f.name=='ch_decaps' and base=='arg5':
        return 'common sk prefix',min(p.sk for p in profiles)
    if (f.name,base) in (('encrypt','arg5'),('multiple','arg2')):
        return 'pair',2*num
    inputs={
        'ratio_term':[2],'ch_act':[2],'ch_select':[0,1],'ch_zero':[0],
        'ch_add':[1,2,3],'ch_sub':[1,2,3],'ch_half':[2],'ch_inv':[2],'ch_leg':[1],
        'ch_lt':[0,1],'ch_cmp':[0,1],'ch_bits':[0],'ch_at':[0],
        'ch_read':[0],'ch_write':[2],'ch_scale':[0],'ch_div':[0],
        'ch_iadd':[1,2],'ch_isub':[1,2],'ch_mul':[2,3],'power':[3],'ch_bound':[1],
        'append':[3],
    }
    need(base.startswith('arg') and int(base[3:]) in inputs[f.name],(f.name,base))
    return 'number',num

def local(f,r,lengths):
    i=f.rows[r.j]
    name=f.name
    size=limb(f.mode)
    def slot(role,off,n=size):
        return off,n,role
    def pos(role,off,n=size):
        return slot(role,off-f.frame,n)
    if name=='append':
        return slot('half bytes',-712,lengths['pk']) if i.pc==0xd0 else slot('out',-568,lengths['acc'])
    if name=='encrypt':
        if r.kind=='ch_shake':
            return pos('hash frame',96,25+lengths['pk']+lengths['msg'])
        if i.src==200:
            return pos('message',690,lengths['msg'])
        return pos('random tape',512,lengths['tape'])
    if name=='ch_keygen':
        if r.kind=='ch_write':
            return pos('public coefficient',568 if f.mode==32 else 566)
        return pos('encoding',306,lengths['arg1']) if i.pc==0xdc5 else pos('secret bytes',240,lengths['arg3'])
    if name=='ch_encaps':
        if r.kind=='ch_read' or i.pc==0x1240:
            return pos('chosen',0x390,lengths['msg'])
        if i.pc==0x11ea:
            return pos('bound',0x170,lengths['msg'])
        return pos('sample',0x280,lengths['msg'])
    if name=='ch_decaps':
        if r.kind=='ch_write':
            return pos('public coefficient',1464 if f.mode==32 else 1462)
        return pos('re-encryption',833,lengths['arg3']) if i.src==390 else pos('ciphertext copy',192,lengths['arg3'])
    if name=='ch_param':
        if r.kind=='ch_write':
            return pos('parameter input',160)
        if r.kind=='ch_shake':
            return pos('parameter frame',0x130,18+lengths['field'])
        return pos('raw',16,lengths['field'])
    if name=='multiple':
        return slot('left',-872,2*size)
    if name=='ch_act':
        return slot('point',-590,2*size) if i.src==233 else slot('remainders',-1112,lengths['n'])
    if name=='ch_valid':
        return slot('seen',-1832 if f.mode==32 else -1544,lengths['n'])
    if name in ('ch_add','ch_sub','ch_half'):
        return slot('temporary',-168)
    if name in ('ch_init','ch_mul'):
        return slot('reduction',-200) if i.src==42 else slot('work',-344)
    if name=='ch_inv':
        return slot('exponent',-168)
    if name=='ch_leg':
        return slot('exponent',-312) if i.pc in (0x1640,0x1ac0) else slot('temporary',-168)
    if name=='ch_bound':
        return slot('target',-440) if i.src==134 or i.pc in (0x274e,0x2f8f) else slot('square',-296,2*size)
    if name=='permute':
        return slot('columns',-536,80)
    if name=='ch_shake':
        return slot('state',-456,400)
    raise ValueError((name,i))

def region(p,r,base,off,n,lengths,constant=None):
    f=p.f
    op=f.name
    i=f.rows[r.j]
    depth=f.depth[r.j]
    def section(lo,hi,label,inner=None):
        a,b=inner or (lo,hi)
        need(lo<=a<=off and 0<n and off+n<=b<=hi,(op,i,base,off,n,lo,hi,a,b,label))
        return Region(base,label,lo,hi,a,b)
    if constant is not None:
        return section(0,constant,'constant')
    if base=='rodata':
        need(op=='permute',(op,i))
        return section(0,484,'rotations' if i.src==74 else 'round constants',
                       (384,484) if i.src==74 else (0,384))
    if r.kind=='return':
        need(base=='stack' and depth==0,i)
        return section(0,8,'return')
    if base=='stack':
        if off>=0:
            k=8*(len(SIG[op])-5)
            return section(8,k,'stack arguments')
        if r.kind=='restore':
            return section(-depth,0,'pop',(-depth,8-depth))
        low=-depth if any(j.op=='call' for j in f.rows) else -depth-128
        if r.kind=='spill':
            cell=f.access[r.j]
            need((cell.offset,n) in f.slots and n==cell.width,i)
            return section(low,0,'spill',(cell.offset,cell.offset+n))
        high=min([-f.depth[j]-8 for j in f.depth if f.rows[j].op=='push' and j not in f.stack_args]+[0])
        if f.slots:
            low=max(low,f.hi)
        if p.ctx and p.ctx.base=='stack':
            c=p.ctx.delta
            if c<=off:
                a,w,label=member(f.mode,off-c,n)
                return section(c,c+context(f.mode),label,(c+a,c+a+w))
            high=min(high,c)
        if lengths is None:
            return section(low,high,'local storage')
        a,w,label=local(f,r,lengths)
        return section(low,high,label,(a,a+w))
    if base=='arg0' and op in CTX:
        a,w,label=member(f.mode,off,n)
        if label=='ctx.primes' and op=='ch_act':
            w=4*lengths['n']
        return section(0,context(f.mode),label,(a,a+w))
    if lengths and base in lengths:
        return section(0,lengths[base],'caller buffer')
    label,w=fixed_arg(f,base)
    return section(0,w,label)
