"""Resolve dynamic CH_ACT pointers in the paired action loops."""
from collections import defaultdict
from capture import need
from contracts import profiles
from depend import ARG
from machine import Inputs
from provenance import outgoing
from signatures import SIGNATURES

def observe(p):
    sites=defaultdict(set)
    found=defaultdict(set)
    for j,step in sorted(p.steps.items()):
        if step.call not in SIGNATURES:
            continue
        for k,arg in enumerate(SIGNATURES[step.call]):
            if arg.isupper():
                q=outgoing(p.f,j,p.positions,k)
                if q is None or q.delta is None:
                    sites[j].add(k)
    def hook(j):
        ins=p.ins[j]
        prev=ins.transfer
        def wrapper(s,env):
            for k in sites[j]:
                point=s.get(ARG[k])
                need(point and point[0]=='stack',(ins.i,k,point))
                found[j,k].add(point[1])
            return prev(s,env)
        ins.transfer=wrapper
    for j in sites:
        hook(j)
    p.transfer_sites.update(p.ins[j].i.pc for j in sites)
    steps=0
    for cfg in profiles:
        env=Inputs(p,fields={0:(4,cfg.n)})
        env.stage='rem'
        steps+=p.explore(env,set())[0]
    need(set(found)=={(j,k) for j in sites for k in sites[j]},'unreached argument')
    print('action',len(sites),'calls',len(found),'pointers',steps,'steps')
    return found
