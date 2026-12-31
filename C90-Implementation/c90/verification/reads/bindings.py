"""Bind reviewed source PCs to their actual read descriptors."""
from capture import need
from certify import guard
from machine import Program
from provenance import API, inspect
from limits import context

def dominates(p,pcs):
    f=p.f
    j,=[k for k,i in p.ins.items() if i.callee=='ch_init']
    need(p.positions[j].get('rdi')==p.ctx,f.name)
    k=j+1
    if f.name=='ch_keygen':
        need(f.rows[k].op=='mov' and f.rows[k].args=='r10,QWORD PTR [rsp+0x8]',f.name)
        k+=1
    need(f.rows[k].op=='test' and f.rows[k].args=='eax,eax' and f.rows[k+1].op=='je',f.name)
    need(all(f.pred[n]=={n-1} for n in range(j+1,k+2)) and f.succ[k+1][1]==k+2,f.name)
    def reachable(start,omit=False):
        seen=set()
        todo=[start]
        while todo:
            u=todo.pop()
            if u not in seen:
                seen.add(u)
                todo.extend(v for v in f.succ[u] if not (omit and u==k+1 and v==k+2))
        return {f.rows[u].pc for u in seen}
    success=reachable(k+2)
    need(pcs<=success and not pcs&reachable(0,True) and f.rows[j].pc not in success,
         ('initializer route',f.name))

def combined(f,pcs,bands):
    p=Program(f)
    dominates(p,pcs)
    _,c,frame=inspect(f,p.steps,{},[],[])
    expected=c.delta,context(f.mode)
    need(expected in frame,expected)
    ordinary=(frame-{expected})|set(f.slots)
    for _,kind,off,w in f.boundaries:
        if kind=='call':
            ordinary.add((-65536,65536+off))
        if kind=='push':
            ordinary.add((off,w))
    prior=len(ordinary)
    added={(int(r['window-lo']),int(r['window-hi'])-int(r['window-lo']))
           for r in bands if r['symbol']==f.name and r['mode']==str(f.mode) and r['base']=='stack'}
    need(added,f.name)
    ordinary.update(added)
    print('context',f.name,'loads',len(pcs),'fixed spans',prior,'additional windows',len(added))
    tag=f'{f.name}_{f.mode}'
    return guard('post_'+tag,*expected,ordinary)+f"""
theorem header_{tag} : ReadsHeader post_{tag}_regions fetch_{tag} images_{f.mode} dir_{tag} :=
  header_reads post_{tag}_stable public_{f.mode} ⟨List.mem_cons_self .., by decide +kernel⟩ (by decide +kernel)
#print axioms header_{tag}
"""

def directories(mode,functions,tables,bands):
    result=''
    for f in functions:
        tag=f'{f.name}_{f.mode}'
        statuses={int(site.split('@')[1].split(':')[0],16):status
                  for w,site,_,status,_ in tables['Sources'] if w==mode and
                  site.startswith(f.name+'@') and status in ('metadata','degree','rotation')}
        if not statuses:
            continue
        records=[row for row in tables['Bounds'] if row[:2]==(mode,f.name)]
        entries=[]
        seen=set()
        for index,row in enumerate(records):
            pc=int(row[2],16)
            if pc not in statuses:
                continue
            seen.add(pc)
            source=statuses[pc]
            entries.append(f'⟨{index},{pc},.{source}⟩')
            tables['Directory'].append((mode,f.name,row[2],index,source))
        need(seen==set(statuses),tag)
        items=', '.join(entries)
        result+=f"""
def dir_{tag} : List Directory := [{items}]
theorem stable_{tag} : StableReads fetch_{tag} dir_{tag} :=
  stable_reads (by decide +kernel)
#print axioms stable_{tag}
"""
        if f.name in API:
            need(set(statuses.values())=={'metadata'},f.name)
            result+=combined(f,seen,bands)
    return result
