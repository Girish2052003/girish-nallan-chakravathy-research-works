"""Build the argument transport graph for initialized contexts."""
from collections import defaultdict,deque
from capture import need
from machine import Program
from provenance import API,CTX
from bindings import dominates

def recipes(roots,arcs,targets):
    """Supply a shortest static graph path per consumer."""
    paths={name:(name,[]) for name in sorted(roots)}
    q=deque(paths)
    outgoing=defaultdict(list)
    for k,(src,_,dst,_,_) in enumerate(arcs):
        outgoing[src].append((k,dst))
    while q:
        u=q.popleft()
        for k,v in outgoing[u]:
            if v not in paths:
                origin,steps=paths[u]
                paths[v]=origin,steps+[k]
                q.append(v)
    need(targets<=set(paths),('missing route',targets-set(paths)))
    return {t:paths[t] for t in sorted(targets)}

def forwarding(mode,functions,tables):
    numbers={name:k for k,name in enumerate(sorted(f.name for f in functions),1)}
    targets={name for w,name,_,_,source in tables['Directory']
             if w==mode and name not in API and source in ('degree','metadata')}
    need(targets and targets<=CTX,targets)
    active=[]
    roots={}
    total=0
    for f in functions:
        p=Program(f)
        name=f.name
        pcs=set()
        if name in API:
            need(p.ctx.base=='stack' and p.ctx.delta<0,name)
            roots[name]=p.ctx.delta+65536
        for j in sorted(p.ins):
            op=p.ins[j]
            if op.callee not in CTX:
                continue
            total+=1
            q=p.positions[j].get('rdi')
            need(q and q==p.ctx and q.base in ('arg0','stack'),op.i)
            pc=op.i.pc
            if name=='ch_init' or op.callee=='ch_init':
                status='setup'
                idx='-'
            else:
                status='argument'
                idx=len(active)
                stack=q.base=='stack'
                pos=q.delta+(65536 if stack else 0)
                need(pos>=0 and op.i.op in ('call','tail'),op.i)
                active.append((name,pc,op.callee,stack,pos))
                pcs.add(pc)
            tables['Routes'].append((mode,idx,status,name,numbers[name],
                f'{pc:x}',op.i.op,op.callee,numbers[op.callee],q.base,q.delta))
        if name in API:
            need(pcs,name)
            dominates(p,pcs)
    need(set(roots)==API and active,roots)
    examples=recipes(roots,active,targets)
    plans=[]
    consumers=[]
    for name,(origin,path) in examples.items():
        tables['Reach'].append((mode,name,origin,','.join(str(k) for k in path)))
        plans.append(f'⟨{numbers[origin]},{path}⟩')
        consumers.append(f'⟨{numbers[name]},fetch_{name}_{mode},dir_{name}_{mode}⟩')
    print('context transfers',total,'after setup',len(active),'consumers',len(targets),
          'longest example',max(len(path) for _,path in examples.values()))
    init='\n'.join(f'  | {numbers[k]} => some {v}' for k,v in sorted(roots.items()))
    arcs=',\n  '.join(f'⟨{numbers[src]},{pc},{numbers[dst]},{str(stack).lower()},{pos}⟩'
                       for src,pc,dst,stack,pos in active)
    hits=',\n  '.join(consumers)
    steps=',\n  '.join(plans)
    source=f"""
def roots_{mode} : Roots
{init}
  | _ => none
def edges_after_{mode} : List Send := [
  {arcs}]
def consumers_{mode} : List Consumer := [
  {hits}]
def examples_{mode} : List Plan := [
  {steps}]
theorem propagated_{mode} : Routed roots_{mode} edges_after_{mode} :=
  propagate (by decide +kernel)
theorem reachable_{mode} : Accessible roots_{mode} edges_after_{mode} consumers_{mode} :=
  accessible propagated_{mode} examples_{mode} (by decide +kernel)
theorem context_{mode} : ConsumersChecked images_{mode} consumers_{mode} :=
  check_consumers public_{mode} (by decide +kernel)
theorem rho_reads_{mode} :
    RotationReads rotation_bytes_{mode} fetch_permute_{mode} dir_permute_{mode} :=
  rotations rotation_{mode} (by decide +kernel)
#print axioms propagated_{mode}
#print axioms reachable_{mode}
#print axioms context_{mode}
#print axioms rho_reads_{mode}
"""
    for name in sorted(roots):
        key=f'{name}_{mode}'
        source+=f"""
theorem via_{key} :
    ViaCalls edges_after_{mode} {numbers[name]} post_{key}_regions images_{mode} consumers_{mode} :=
  forwarded propagated_{mode} rfl post_{key}_stable
    ⟨List.mem_cons_self ..,by decide +kernel⟩ context_{mode}
#print axioms via_{key}
"""
    return source
