"""Check the two-element initialization loop and its paired helper writes."""
from collections import Counter
import re
from capture import need
from depend import REG
from frame import WIDTH

def extract(f,steps,st):
    stride=132 if f.mode==32 else 130
    sites=(0x11fa,0x1375,0x13dc,0x1415,0x142f,0x1433,0x143a,0x143f,0x1446,0x14a6) if f.mode==32 else (
           0x12b3,0x13fc,0x1465,0x149e,0x14b8,0x14bc,0x14c3,0x14c8,0x14cf,0x1530)
    ix={i.pc:j for j,i in enumerate(f.rows)}
    start,entry,u,add,v,inc,sub,cmp,done,back=(ix[v] for v in sites)
    def check(j,op,args):
        i=f.rows[j]
        need((i.op,i.args)==(op,args),i)
    check(start,'xor','ebx,ebx')
    check(inc,'add',f'rbx,{stride:#x}')
    check(cmp,'cmp',f'rbx,{2*stride:#x}')
    check(back,'jmp',f'{f.rows[entry].pc:x}')
    need(cmp+1==done and f.rows[done].op=='je' and
         f.succ[done][0]>back and f.succ[done][1]==done+1,'loop break')
    need(f.pred[entry]=={entry-1,back},'unexpected entry')
    for j in range(start+1,back+1):
        need(j==entry or f.pred[j]=={j-1},f.rows[j])
        need(j==inc or not steps[j].kills & REG['rbx'],f.rows[j])
    outputs={}
    stores={}
    def base(j,reg):
        p=st[j][reg]
        need(p.base=='stack' and p.delta is not None and
             f.hi<=p.delta and p.delta+2*stride<=0,p)
        return p.delta
    for lea,call,name in ((u,add,'ch_add'),(v,sub,'ch_sub')):
        check(lea,'lea','rsi,[rax+rbx*1]')
        check(call,'call',name)
        need(lea<inc and all(not steps[k].kills & REG['rsi'] for k in range(lea+1,call)),name)
        outputs[call]=(base(lea,'rax'),stride,0,stride)
    for j in range(entry,add):
        i=steps[j].i
        if not steps[j].store or i.spill:
            continue
        dest=i.args.split(',')[0]
        m=re.fullmatch(r'(WORD|DWORD|QWORD|XMMWORD) PTR \[(r12|r13)\+rbx\*1(?:\+(0x[0-9a-f]+))?\]',dest)
        need(i.op in ('mov','movups') and m,i)
        stores[j]=(base(j,m[2]),stride,int(m[3] or '0',16),WIDTH[m[1]])
    need(len(stores)==24 and len({b for b,_,_,_ in [*stores.values(),*outputs.values()]})==4,'pair stores')
    for b in {v[0] for v in stores.values()}:
        hits=Counter(i for o,n,r,w in stores.values() if o==b for i in range(r,r+w))
        need(hits==Counter(range(stride)),'pair coverage')
    return stores,outputs

def certificate(f,stores,outputs):
    if not stores:
        return ''
    rows=',\n  '.join(f'⟨{f.rows[j].pc},{65536+b},{n},{r},{w}⟩'
                       for j,(b,n,r,w) in [*stores.items(),*outputs.items()])
    return f"""
def paired_{f.mode} : List PairStore := [
  {rows}]
theorem pairs_{f.mode} : PairBounds paired_{f.mode} :=
  pair_certificate (by decide +kernel)
#print axioms pairs_{f.mode}
"""
