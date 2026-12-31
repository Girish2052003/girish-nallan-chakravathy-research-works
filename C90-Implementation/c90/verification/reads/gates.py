"""Short guarded loads and recursive degree-table addressing."""
from capture import need
from provenance import Ptr
from limits import limb

def scalar(p,r):
    f=p.f
    short=f.mode==16
    if f.name=='power':
        index='ebx'
        base='r12'
        arg='arg3'
    else:
        need(f.name=='ch_at',f.name)
        index='esi'
        base='rdi'
        arg='arg0'
    width=f.mode//8
    block=['cmp '+index+','+('0x40f' if short else '0x41f'),
           'ja','mov eax,'+index]
    if short and base=='rdi':
        block.append('and ecx,0xf')
    block+=['shr eax,'+('0x4' if short else '0x5'),
            ('movzx '+('eax' if base=='rdi' else 'edx')+',WORD' if short else 'mov eax,DWORD')+
            f' PTR [{base}+rax*{width}]']
    first=r.j-len(block)+1
    for j,want in enumerate(block,first):
        i=f.rows[j]
        actual=i.op if i.op=='ja' else i.op+' '+i.args
        need(actual==want and (j==first or f.pred[j]=={j-1}),(i,want))
        if i.op=='ja':
            need(f.succ[j][0]!=j+1 and f.succ[j][1]==j+1,i)
    need(p.positions[r.j].get(base)==Ptr(arg,0),r)
    return {(arg,off,width) for off in range(0,limb(f.mode),width)}

def linked(p,r):
    f=p.f
    prior={0x74a:['740 mov eax,DWORD PTR [rbp+0x0]','743 mov rdi,r12','746 add rbp,0x4'],
           0x80a:['800 mov eax,DWORD PTR [r15]','803 mov rdi,r12','806 add r15,0x4']}
    need(f.name=='collect' and [i.label for i in f.rows[r.j-3:r.j]]==prior[r.pc],r)
    need(all(f.pred[k]=={k-1} for k in range(r.j-2,r.j+1)) and
         f.rows[r.j].args=='esi,DWORD PTR [rbx+rax*4+0x4]' and
         f.rows[r.j].op=='mov' and p.positions[r.j].get('rbx')==Ptr('arg0',0),r)
    return {('arg0',4+4*i,4) for i in range(131)}

def tails(p):
    f=p.f
    if f.name=='ch_decaps':
        return {0x1645:'prefix mod 16 >= 8',0x1b49:'ct mod 8 >= 7',0x1b4f:'ct mod 8 >= 7',
                **{pc:f'prefix mod 8 >= {n}' for n,pc in enumerate((0x16fa,0x170d,0x1720,0x1733),4)}}
    if f.name=='ch_act':
        pcs=(0x1f12,0x1f2b,0x1f44,0x1f5d) if f.mode==32 else (0x1fbf,0x1fd8,0x1ff1,0x200a)
        return {pc:f'count mod 8 >= {n}' for n,pc in enumerate(pcs,4)}
    return {}
