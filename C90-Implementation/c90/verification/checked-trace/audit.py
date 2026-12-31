"""Independent check of the checked.c translation unit under the core model."""
from pathlib import Path
import subprocess
import sys
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/'trace'))
import capture
from capture import need,sha,tool
from frame import Function
from depend import SIG,REG
from certify import HEADER,FOOTER,signature,analyze,generate,ORDINAL

# Wrapper-only entry signatures. The generated callee table retains the
# original core numbering. In this process capture compiles only checked.c.
SIG.update(ch_checked_keygen='pppp',ch_checked_encaps='pppppp',ch_checked_decaps='pppppp')
capture.C90=capture.C90/'checked'
capture.UNITS=['checked']

# Capacity, call, public sizes and finish offsets in the pinned .text.
SHAPES={
    'ch_checked_keygen':(195,0x37,0x5f,0x80,['rbp'],{0x4e:8,0x5a:0}),
    'ch_checked_encaps':(530,0x102,0x155,0x180,['r15','r12','r14'],{0x10b:0,0x150:16}),
    'ch_checked_decaps':(32,0x1e2,0x241,0x260,['r15'],{0x1eb:16,0x220:8}),
}

def abi(mode):
    source='''
#include "checked.h"
#include <stddef.h>
typedef char sizes[
    (sizeof(ch_keypair)==195 && sizeof(ch_packet)==530 && sizeof(ch_shared)==32 &&
     offsetof(ch_keypair,sk)==129 && offsetof(ch_packet,key)==498 &&
     sizeof(int)==4 && sizeof(size_t)==8 && sizeof(void *)==8 &&
     offsetof(ch_sizes,pk_bytes)==0 && offsetof(ch_sizes,sk_bytes)==8 &&
     offsetof(ch_sizes,ct_bytes)==16 && CH_OK==0) ? 1 : -1];
'''
    extra=['-DCH_SMALL'] if mode==16 else []
    subprocess.run(['gcc',*capture.FLAGS,*extra,'-x','c','-fsyntax-only','-'],
                   text=True,input=source,check=True,cwd=capture.C90,env=capture.ENV)

def check(f):
    n,sizepc,corepc,looppc,stack,fields=SHAPES[f.name]
    ix={i.pc:j for j,i in enumerate(f.rows)}
    size,core,start=ix[sizepc],ix[corepc],ix[looppc]
    name=f.name.replace('_checked','')
    need(name in ORDINAL and not f.slots,f.name)
    calls=[(j,i.args) for j,i in enumerate(f.rows) if i.op=='call']
    need(len(calls)==3 and calls[0][1]=='ch_clear' and
         calls[1:]==[(size,'ch_get_sizes'),(core,name)],calls)
    def expect(j,op,args):
        i=f.rows[j]
        need((i.op,i.args)==(op,args),i)
    expect(size-2,'mov','rsi,rsp')
    expect(size-1,'mov','edi,r13d')
    expect(size+1,'test','eax,eax')
    need(f.rows[size+2].op=='jne',f.name)
    pushed=[j for j in range(size+1,core) if f.rows[j].op=='push']
    need([f.rows[j].args for j in pushed]==stack,f.name)
    for k in range(pushed[0]+1,core+1):
        need(f.pred[k]=={k-1} and f.rows[k].op in ('mov','lea','push','call'),f.rows[k])
    f.stack_args.update(pushed)
    # No public status contract for the call to the underlying KEM.
    inputs={}
    def public(j,what):
        i=f.rows[j]
        inputs[f'{f.name}@{i.pc:x}:{what}']=('profile',i.src,i.op+' '+i.args,i.note or '-')
    public(size,'result-ch_get_sizes')
    for pc,offset in fields.items():
        j=ix[pc]
        a=f.access[j]
        need(size<j<core and a.kind=='direct' and
             a.offset==-f.depth[size]+offset and a.width==8,(pc,a))
        public(j,'memory')
    steps,arcs=analyze(f,inputs)
    # RBX is a saved copy of the destination. The call result remains in
    # EAX through the stack cleanup. Both setup alternatives are explicit.
    saved=[j for j in range(size) if f.rows[j].args=='rbx,rsi']
    need(len(saved)==1 and f.rows[saved[0]].op=='mov',f.name)
    need(not any(steps[k].kills & REG['rsi'] for k in range(saved[0])),f.name)
    clear=calls[0][0]
    expect(clear-3,'mov',f'esi,{n:#x}')
    expect(clear-2,'mov','rdi,rbx')
    expect(clear-1,'sub','rsp,0x28')
    j=start-1
    while j!=saved[0]:
        need(not (steps[j].kills & REG['rbx']) and len(f.pred[j])==1,f.rows[j])
        (prev,)=f.pred[j]
        need(saved[0]<=prev<j,f.rows[j])
        j=prev
    cleanup=[('add','rsp,0x20')] if name=='ch_encaps' else [('pop','rdx')]
    cleanup.append(('lea',f'rsi,[rbx+{n:#x}]'))
    if name!='ch_encaps':
        cleanup.append(('pop','rcx'))
    cleanup.extend([('test','eax,eax'),('sete','al'),('xor','ecx,ecx')])
    need([(i.op,i.args) for i in f.rows[core+1:start] if i.op!='nop']==cleanup,f.name)
    suffix=[
        ('movzx','edx,BYTE PTR [rbx]'),('test','al,al'),('cmove','edx,ecx'),
        ('add','rbx,0x1'),('mov','BYTE PTR [rbx-0x1],dl'),('cmp','rbx,rsi'),
        ('jne',f'{looppc:x}')]
    for j,(op,arg) in enumerate(suffix,start):
        expect(j,op,arg)
    end=start+7
    if name=='ch_keygen':
        expect(end,'add','rsp,0x28')
        end+=1
    expect(end,'movzx','eax,al')
    for j in range(core+1,end+1):
        need(f.pred[j]==({start-1,start+6} if j==start else {j-1}),f.rows[j])
    j=end
    seen=set()
    while f.rows[j].op!='ret':
        need(j not in seen and len(f.succ[j])==1,f.rows[j])
        seen.add(j)
        (j,)=f.succ[j]
        need(not (steps[j].kills & REG['rax']),f.rows[j])
    print(f'{f.name} capacity={n} sites={len(steps)} arcs={len(arcs)} '
          f'branches={sum("branch" in s.watch for s in steps.values())} '
          f'addresses={sum("address" in s.watch for s in steps.values())} '
          f'outgoing-stack={len(pushed)}')
    print('premises',' '.join(sorted(inputs)))
    for i in f.rows[core:end+1]:
        print('  '+i.label)
    return generate(f,steps,arcs)

def emit(directory,name,source):
    out=directory/name
    with out.open('x') as stream:
        stream.write(source)
    print('generated',name,sha(out.read_bytes()))

def main(directory):
    for exe in ('gcc','objdump','nm'):
        print(tool(exe,'--version').splitlines()[0])
    print(tool('gcc','-dumpmachine').strip())
    emit(directory,'BuildABI.lean',signature())
    hashes=[]
    for mode in (32,16):
        print('flags',*capture.FLAGS,*(['-DCH_SMALL'] if mode==16 else []))
        abi(mode)
        (unit,digest,code,funcs),=capture.objects(mode)
        need(set(funcs)==set(SHAPES),funcs.keys())
        hashes.append(digest)
        print(unit+'.o',digest,'text',code)
        source=HEADER
        for name,rows in funcs.items():
            source+=check(Function(mode,unit,name,rows))
        emit(directory,f'Wrapper{mode}.lean',source+FOOTER)
    need(hashes[0]==hashes[1],'objects differ')
    print('Identical objects. Zero residual dependencies under the listed public size premises.')

if __name__=='__main__':
    main(Path(sys.argv[1]))
