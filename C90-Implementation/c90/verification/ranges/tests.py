"""Checks for the small symbolic interpreter. Failures are mandatory where marked."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build import Function, Program, bands, need
from capture import Insn
from profilecheck import Space, run
from machine import Inputs, plus, trunc, addr, operate, condition, BITS

def program(*instructions):
    seq=[Insn(j,*s.partition(' ')[::2],0,'',b'') for j,s in enumerate(instructions)]
    return Program(Function(32,'field','ch_set',seq))

def rejects(action):
    try:
        action()
    except ValueError:
        return
    raise AssertionError('accepted invalid certificate input')

def main():
    a=('arg0',0)
    need(plus(a,1)==('arg0',1),'increment')
    need(plus(a,BITS-1)==('arg0',-1),'wrap')
    need(plus(a,('arg0',1),True)==BITS-1,'same-base subtraction')
    need(plus(a,('arg1',0),True) is None,'different bases')
    need(plus(a,a) is None and trunc(a,32) is None,'unrepresented pointers')
    need(addr('[rax+rdi*2+0x1]',{'rax':a,'rdi':3})==('arg0',7),'scaled offset')
    need(addr('[rax+rbx*1]',{'rax':a}) is None,'unknown index')
    need(operate('shr',1,32,32,{})==1,'masked shifts')
    need(operate('and',a,BITS-8,64,{}) is None,'missing alignment')
    for residue in range(8):
        need(operate('and',a,BITS-8,64,{'arg0':residue})==('arg0',-residue),'rounding')
    need(condition('b',(False,None,True)) is None,'unknown carry')
    loop=program('xor eax,eax','mov BYTE PTR [rdi+rax*1],dl','add eax,0x1',
                 'cmp eax,0x4','jne 1','ret')
    _,hits=loop.explore(Inputs(loop),{1})
    need(hits[1]=={('arg0',k,1) for k in range(4)},'loop')
    rejects(lambda:loop.explore(Inputs(loop),{1},limit=3))
    split=program('test esi,esi','je 3','add rdi,0x2','mov BYTE PTR [rdi],dl','ret')
    _,hits=split.explore(Inputs(split),{3})
    need(hits[3]=={('arg0',k,1) for k in (0,2)},'both branches')
    pb=program('xor eax,eax','mov al,dl','mov BYTE PTR [rdi+rax*1],bl','ret')
    rejects(lambda:pb.explore(Inputs(pb),{2}))
    over=program('mov DWORD PTR [rdi+0x81],esi','ret')
    rejects(lambda:bands(over,{0:{'C line':'26','pc':'0'}}))
    rep=program('rep stos QWORD PTR es:[rdi],rax','ret')
    rejects(lambda:rep.explore(Inputs(rep),{0}))
    space=Space({'arg0':[(0,8)]})
    rejects(lambda:space.get((a,1)))
    space.store(a,4,0x76543210)
    need(space.get((('arg0',1),2))==0x5432,'little endian')
    rejects(lambda:space.store(('arg0',7),2,0))
    rejects(lambda:space.get((a,5)))
    # Abstract execution handles both outcomes, concrete snapshots
    # must instead have a unique resolved branch at each step.
    rejects(lambda:run(split,Inputs(split)))
    p=program('movd xmm1,eax','punpcklwd xmm1,xmm1','pshufd xmm1,xmm1,0x0',
              'movups XMMWORD PTR [rdi],xmm1','ret')
    env=Inputs(p)
    env.reg['rax']=0xabcd1234
    env.memory=Space({'arg0':[(0,16)]})
    run(p,env)
    need(env.memory.get((a,16))==int('1234'*8,16),'short mask shuffle')
    print('Interpreter and rejection fixtures passed.')

if __name__=='__main__':
    main()
