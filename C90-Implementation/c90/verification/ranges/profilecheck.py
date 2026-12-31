"""Independent concrete byte memory for the initializer and ch_bits.

The instruction frontend and scalar transfer rules are shared with the
abstract pass. Ordinary reads must now be initialized and every condition
must resolve. No conditional path is selected by a source expectation.
"""
from pathlib import Path
from tempfile import TemporaryDirectory
from capture import FLAGS, tool, sha, need
from contracts import profiles
from machine import Inputs, Program, addr, width, trunc, REGS, VEC

def native(mode,digest):
    """Check all output bytes of the exact field.o via the C ABI."""
    flags=FLAGS+(['-DCH_SMALL'] if mode==16 else [])
    with TemporaryDirectory() as tmp:
        obj=Path(tmp)/'field.o'
        driver=Path(tmp)/'snapshot'
        source=Path(__file__).resolve().with_name('snapshot.c')
        tool('gcc',*flags,'-c','field.c','-o',str(obj))
        need(sha(obj.read_bytes())==digest,'cross-check object')
        tool('gcc',*flags,'-I.',str(source),str(obj),'-o',str(driver))
        records={}
        for line in tool(str(driver)).splitlines():
            tag,bits,hex_bytes=line.split()
            need(int(tag) not in records,tag)
            records[int(tag)]=int(bits),bytes.fromhex(hex_bytes)
        return records


class Space:
    def __init__(self,objects):
        self.objects=objects
        self.bytes={}

    def check(self,where,n):
        base,off=where
        need(0<n and any(low<=off and off+n<=high for low,high in self.objects[base]),(base,off,n))

    def store(self,p,n,v):
        self.check(p,n)
        need(type(v) is int and 0<=v<1<<(8*n),(p,n,v))
        base,off=p
        for j,b in enumerate(v.to_bytes(n,'little')):
            self.bytes[base,off+j]=b

    def get(self,key):
        p,n=key
        self.check(p,n)
        base,off=p
        need(all((base,off+j) in self.bytes for j in range(n)),('uninitialized',base,off,n))
        return int.from_bytes(bytes(self.bytes[base,off+j] for j in range(n)),'little')

def vector(ins,s,vs,m):
    """The SSE2 instructions encountered along these paths."""
    i=ins.i
    op=i.op
    d,a,*rest=ins.args
    if op in ('movdqu','movdqa','movups','movaps','movq','movd'):
        n={'movq':8,'movd':4}.get(op,16)
        def where(expr):
            q=addr(expr,s)
            need(width(expr)==n,(expr,n))
            if op in ('movdqa','movaps'):
                need(q[0]=='stack' and (q[1]+8)%16==0,(i,q))
            return q
        if d in VEC:
            if a in REGS:
                reg,bits,_=REGS[a]
                need(bits==8*n,i)
                v=trunc(s[reg],bits)
            else:
                v=m.get((where(a),n))
            vs[d]=v
        else:
            v=trunc(vs[a],8*n)
            if d in REGS:
                reg,bits,_=REGS[d]
                need(bits==8*n and n>=4 and reg in ins.kill,i)
                s=s.copy()
                s[reg]=v
            else:
                m.store(where(d),n,v)
    elif op in ('pxor','pand'):
        vs[d]=vs[d]^vs[a] if op=='pxor' else vs[d]&vs[a]
    elif op=='punpcklwd':
        vs[d]=sum(trunc(vs[r]>>(16*k),16)<<(32*k+j*16)
                    for k in range(4) for j,r in enumerate((d,a)))
    elif op in ('pshufd','pshuflw'):
        imm,=rest
        w=32 if op=='pshufd' else 16
        high=0 if w==32 else (vs[a]>>64)<<64
        vs[d]=high+sum(trunc(vs[a]>>(w*(int(imm,0)>>(2*k)&3)),w)<<(w*k)
                       for k in range(4))
    else:
        raise ValueError(i)
    return s

def run(program,env,addition=None,origin=0):
    s=env.reg
    j=0
    vectors={}
    m=env.memory
    called=0
    for steps in range(1,4500001):
        ins=program.ins[j]
        i=ins.i
        s['rsp']=('stack',origin-ins.depth)
        args=ins.args
        if ins.callee:
            need((8+origin-ins.depth)%16==0,i)
            vectors.clear()
            if ins.callee=='ch_add':
                size=132 if program.f.mode==32 else 130
                need(addition and not called and s['rdi']==('arg0',0)
                     and s['rsi']==('arg0',576+4*size)
                     and s['rdx']==s['rcx']==('stack',-344)
                     and s['rsp']==('stack',-392),(i,s))
                child=Inputs(addition)
                child.reg={r:s[r] for r in ('rdi','rsi','rdx','rcx')}
                child.memory=m
                called,_=run(addition,child,origin=-400)
            else:
                need(ins.callee=='memset' and s['rsi']&255==0,i)
                m.store(s['rdi'],s['rdx'],0)
        elif i.op=='rep':
            need(i.args=='stos QWORD PTR es:[rdi],rax' and s['rax']==0,i)
            m.store(s['rdi'],s['rcx']*8,0)
        elif ins.store and i.op=='mov':
            n=width(args[0])
            m.store(addr(args[0],s),n,trunc(ins.read(s,args[1],env),8*n))
        elif ins.slot:
            # Scalar spill slots from the abstract analysis must agree
            # with the fully addressed concrete byte memory.
            expr,=[a for a in args if '[' in a]
            need(m.get((addr(expr,s),width(expr)))==ins.read(s,expr,env),i)
        if i.op=='bsr':
            need(args[0]==args[1] and REGS[args[0]][1]==32,i)
            x=ins.read(s,args[1],env)
            need(type(x) is int and 0<x<1<<program.f.mode,(x,i))
            s=s.copy()
            s.pop('flags',None)
            s[REGS[args[0]][0]]=x.bit_length()-1
            succ=ins.succ
        elif any(a in VEC for a in args):
            s=vector(ins,s,vectors,m)
            succ=ins.succ
        else:
            need(not ins.store or i.op in ('mov','rep'),i)
            s,succ=ins.transfer(s,env)
        if i.op=='ret':
            need((addition is None)==(called==0),i)
            return steps+called,s
        need(len(succ)==1,('condition unresolved',i))
        j=succ[0]
    raise ValueError('concrete step budget')

def execute(init,bits,addition,profile,raw):
    mode=init.f.mode
    size=132 if mode==32 else 130
    context=1376 if mode==32 else 1360
    env=Inputs(init,args={1:profile.tag},residues={'arg0':0})
    m=env.memory=Space({'stack':[(-584,-416),(-392,-48)],'arg0':[(0,context)]})
    steps,output=run(init,env,addition)
    need(output.get('rax')==1,output)
    def field(off,n):
        return m.get((('arg0',off),n))
    for off,(n,v) in profile.fields().items():
        need(field(off,n)==v,(off,n,v))
    words=field(528,4)
    factors=[field(4+i*4,4) for i in range(profile.n)]
    p,order,half,one,two,rr=[field(576+i*size,size) for i in range(6)]
    factor=field(576+6*size,mode//8)
    R=1<<(words*mode)
    need((one,two,rr)==(R%p,2*R%p,R**2%p) and (factor*p+1)%(1<<mode)==0,profile.tag)
    public=Inputs(bits)
    public.memory=Space({'arg0':[(0,size)]})
    public.memory.store(('arg0',0),size,p)
    count,state=run(bits,public)
    result=state.get('rax')
    need(result==profile.bits==p.bit_length() and words==(result+mode-1)//mode,
         (profile.tag,result,words))
    need(order==p+1==2*half,(profile.tag,'relation'))
    payload=field(0,context).to_bytes(context,'little')
    need(raw==(result,payload),'native snapshot differs')
    print('initializer',profile.tag,'instructions',steps,'ch_bits',count,
          'bits',result,'words',words,'native match',sha(payload))
    return (mode,profile.tag,words,result,profile.salt,profile.pk,profile.sk,profile.ct,
            profile.msg,p,order,half,one,two,rr,factor,factors)

def render(initializer,bit_function,add_function,digest,table):
    init,bits=Program(initializer),Program(bit_function)
    mode=init.f.mode
    addition=Program(add_function)
    records=native(mode,digest)
    sections=[]
    for p in profiles:
        *v,factors=execute(init,bits,addition,p,records.pop(p.tag))
        table.append('\t'.join(map(str,[*v,','.join(map(str,factors))])))
        sections.append('⟨'+','.join(map(str,v))+',['+','.join(map(str,factors))+']⟩')
    need(not records,records)
    terms=',\n  '.join(sections)
    return f"""
def records_{mode} : List Setup := [
  {terms}]
theorem initialization_{mode} : Fittings records_{mode} :=
  fit_setup (by decide +kernel)
theorem complete_{mode} :
    (records_{mode}.map (fun r => (r.tag, r.mode))) =
      [(128,{mode}), (192,{mode}), (256,{mode})] := by decide +kernel
#print axioms initialization_{mode}
#print axioms complete_{mode}
"""
