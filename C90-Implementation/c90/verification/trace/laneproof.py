"""Lift the optimized SHAKE permutation's lane addresses into Lean expressions."""
from collections import deque
from dataclasses import dataclass
import re
from capture import need
from depend import REG
from provenance import GPR

HALVES=(0x4a3,0x4aa,0x521,0x52b,0x5a5,0x5af,0x639,0x63c,0x69f,0x6a4,0x727,0x72a)
FAMILY={REG[g]:g for g in GPR}
G32={g for g in REG if REG[g] in FAMILY and g not in GPR}

@dataclass(frozen=True)
class Offset:
    expr: str

def source(reg,st):
    if reg in GPR:
        return st.get(reg)
    if reg in G32 and isinstance(st.get(FAMILY[REG[reg]]),str):
        return f'(word 32 {st[FAMILY[REG[reg]]]})'
    if re.fullmatch('0x[0-9a-f]+',reg):
        return str(int(reg,16))
    return None

def add(x,y):
    if isinstance(x,str) and isinstance(y,str):
        return f'({x}+{y})'
    if isinstance(x,Offset) and isinstance(y,str):
        return Offset(add(x.expr,y))
    if isinstance(y,Offset) and isinstance(x,str):
        return Offset(add(y.expr,x))
    return None

def location(arg,st):
    m=re.fullmatch(r'(?:QWORD PTR )?\[([a-z0-9*+]+)\]',arg)
    if not m:
        return None
    acc='0'
    for piece in m[1].split('+'):
        term,sep,scale=piece.partition('*')
        v=source(term,st)
        if sep:
            if not isinstance(v,str) or scale not in ('1','2','4','8'):
                return None
            v=f'({v}*{scale})'
        acc=add(acc,v)
    return acc

def evaluate(s,st):
    post={g:x for g,x in st.items() if not (REG[g]&s.kills)}
    i=s.i
    a=i.args.split(',')
    if len(a)!=2 or a[0] not in GPR|G32:
        return post
    width=64 if a[0] in GPR else 32
    x=source(a[0],st)
    y=source(a[1],st)
    result=None
    if i.op=='mov':
        result=y
    elif i.op=='lea':
        result=location(a[1],st)
    elif i.op=='add':
        result=add(x,y)
    elif isinstance(x,str) and isinstance(y,str):
        if i.op=='imul':
            result=f'({x}*{y})'
        elif i.op=='sub':
            result=f'({x}+2^{width}-{y})'
        elif i.op in ('shr','shl') and y.isdecimal() and int(y)<width:
            op='/' if i.op=='shr' else '*'
            result=f'({x}{op}2^{y})'
    dest=FAMILY[REG[a[0]]]
    if isinstance(result,str):
        post[dest]=f'(word {width} {result})'
    elif width==64 and isinstance(result,Offset):
        # The base pointer itself is factored out. Frame addresses are
        # assumed not to wrap and Lean checks all final displacements.
        post[dest]=result
    return post

def extract(f,steps,st):
    need(f.name=='permute',f.name)
    ix={i.pc:j for j,i in enumerate(f.rows)}
    start,entry,latch,back=(ix[v] for v in (0x3ac,0x3e6,0x6a8,0x711))
    def check(pc,op,arg):
        i=f.rows[ix[pc]]
        need((i.op,i.args)==(op,arg),i)
    check(0x3ac,'xor','r15d,r15d')
    check(0x6a8,'add','r15,0x1')
    check(0x6b4,'cmp','r15,0x5')
    check(0x6b8,'je','738')
    check(0x711,'jmp','3e6')
    need(f.pred[entry]=={entry-1,back},'unexpected loop entry')
    need(f.pred[latch]=={ix[0x6a4],ix[0x72e]},'unexpected loop latch')
    for j in [*range(start+1,entry),*range(latch+1,back+1)]:
        need(f.pred[j]=={j-1} and not steps[j].kills & REG['r15'],f.rows[j])
    # Numeric terms or displacements relative to the recovered R12.
    state={entry:{'r15':'x','r12':Offset('0')}}
    work=deque([entry])
    while work:
        j=work.popleft()
        need(not steps[j].kills & REG['r15'],steps[j].i)
        post=evaluate(steps[j],state[j])
        for k in f.succ[j]:
            if k==latch:
                continue
            need(entry<k<latch or ix[0x720]<=k<=ix[0x72e],steps[j].i)
            if k in state:
                merged={g:v for g,v in state[k].items() if post.get(g)==v}
                if merged==state[k]:
                    continue
                state[k]=merged
            else:
                state[k]=dict(post)
            work.append(k)
    need(all(f.pred[j]<=set(state) for j in state if j!=entry),'extra predecessor')
    need({steps[j].i.pc for j in state if steps[j].store and not steps[j].i.spill}
         ==set(HALVES),'unexpected lane stores')
    bounds={}
    for k,pc in enumerate(HALVES):
        j=ix[pc]
        i=steps[j].i
        dest=i.args.split(',')[0]
        need(i.op=='mov' and dest.startswith('QWORD PTR '),i)
        delta=location(dest,state[j])
        base=st[j]['r12']
        need(isinstance(delta,Offset) and base.base=='stack' and
             f.hi<=base.delta and base.delta+400<=0,(pc,delta,base))
        bounds[j]=(base.delta,min(k//2,4),8*(k%2),delta.expr)
    return bounds

def certificate(f,lanes):
    if not lanes:
        return ''
    bindings=[]
    names=[]
    for j,(_,y,h,exp) in lanes.items():
        name=f'lane_{f.mode}_{f.rows[j].pc:x}'
        names.append(name)
        bindings.append(f'private def {name} : LaneStore := ⟨{f.rows[j].pc},{y},{h},fun x => {exp}⟩')
    return '\n'.join(bindings)+f"""
def permutation_{f.mode} : List LaneStore := [{",".join(names)}]
theorem lanes_{f.mode} : LaneBounds permutation_{f.mode} :=
  lane_certificate (by decide +kernel)
#print axioms lanes_{f.mode}
"""
