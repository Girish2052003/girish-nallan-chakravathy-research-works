"""Reachable writes from each setup source, for backwards preservation."""
from collections import defaultdict
from capture import need
from machine import Program
from provenance import memory,address,width,effects,Ptr
from limits import limb

def following(f,starts):
    seen=set()
    todo=list(starts)
    while todo:
        k=todo.pop()
        if k not in seen:
            seen.add(k)
            todo.extend(f.succ[k])
    return seen

def writes(p,walk,bands):
    f=p.f
    sizes=effects(f.mode)
    expected=defaultdict(set)
    for row in bands:
        if row['symbol']==f.name and row['mode']==str(f.mode):
            lo=int(row['first-start'])
            hi=int(row['last-start'])+int(row['width'])
            expected[int(row['pc'],16)].add((row['base'],lo,hi-lo))
    for j in sorted(walk):
        i=f.rows[j]
        step=p.steps[j]
        at=p.positions[j]
        if step.call:
            need(step.call in ('ch_add','memset'),i)
            if step.call=='ch_add':
                q=at.get('rsi')
                need(q==Ptr('arg0',576+4*limb(f.mode)),(i,q))
                yield i.pc,step.call,q.base,q.delta,sizes[step.call][1]
            else:
                need(i.pc in expected and all(base=='stack' for base,_,_ in expected[i.pc]),i)
                for effect in sorted(expected[i.pc]):
                    yield i.pc,step.call,*effect
        elif step.store:
            q=address(memory(i),at)
            if q is None or q.delta is None or i.op=='rep':
                need(i.pc in expected,(i,q))
                for effect in sorted(expected[i.pc]):
                    yield i.pc,'band',*effect
            else:
                need(q.base in ('arg0','stack'),(i,q))
                yield i.pc,'fixed',q.base,q.delta,width(memory(i))

def layout(key,pos,n,writes):
    spans=', '.join(f'⟨{lo},{lo+size}⟩' for lo,size in sorted(writes))
    return f"""
def {key}_regions : Layout :=
  ⟨⟨{pos},{pos+n}⟩,[⟨⟨{pos},{pos+n}⟩,0⟩],[{spans}],[]⟩
theorem {key}_stable : ProtectedLayout {key}_regions :=
  certifyLayout (by decide +kernel)
#print axioms {key}_stable
"""

def finalize(f,tables,bands):
    mode=f.mode
    need(f.name=='ch_init',f.name)
    p=Program(f)
    source=''
    selected={int(site.split('@')[1].split(':')[0],16):obj
              for w,site,role,_,obj in tables['Sources']
              if w==mode and site.startswith(f.name+'@') and role=='initialization'}
    need(set(selected.values())=={'ctx.p','ctx.words'},selected)
    records=[row for row in tables['Bounds'] if row[:2]==(mode,f.name)]
    for name,pos,n in (('p',576,limb(mode)),('words',528,4)):
        pcs={pc for pc,obj in selected.items() if obj=='ctx.'+name}
        indices=[(j,int(row[2],16)) for j,row in enumerate(records)
                 if int(row[2],16) in pcs]
        need({pc for _,pc in indices}==pcs and pcs,(name,indices))
        start={j for j in p.ins if f.rows[j].pc in pcs}
        if name=='words':
            # The same late field supplies the initializer's own addition.
            start|={j for j in p.ins if p.steps[j].call=='ch_add'}
        walk=following(f,start)
        regions=set()
        for pc,kind,base,offset,width in writes(p,walk,bands):
            need(base=='stack' or base=='arg0' and offset>=0 and width>0,(base,offset,width))
            tables['Later'].append((mode,name,f'{pc:x}',kind,base,offset,width))
            if base=='arg0':
                regions.add((offset,width))
        need(regions,name)
        for j,pc in indices:
            tables['SetupReads'].append((mode,name,f'{pc:x}',j,pos,n))
        print('setup',name,'sites',len(pcs),'following instructions',len(walk),
              'later context spans',len(regions))
        key=f'settled_{name}_{mode}'
        entries=', '.join(f'⟨{j},{pc}⟩' for j,pc in indices)
        source+=layout(key,pos,n,regions)+f"""
def {key}_items : List Selection := [{entries}]
theorem {key} : Settled {key}_regions fetch_ch_init_{mode} {key}_items
    images_{mode} (fun a => a.cfg.{name}) :=
  settled {key}_stable (List.mem_cons_self ..) (by decide +kernel) _ _
#print axioms {key}
"""
    return source
