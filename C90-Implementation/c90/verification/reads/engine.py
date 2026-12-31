from collections import defaultdict
from capture import need
from machine import Inputs,addr
from contracts import profiles,cases
from limits import limb

def variable(r):
    return not r.loc or r.loc.delta is None or not r.span

def localguard(f,i):
    return f.name in ('power','ch_at') and i.src==102 or f.name=='collect' and i.src in (326,331) and i.pc in (0x74a,0x80a)

def scenarios(p,requested):
    f=p.f
    op=f.name
    if op in ('ch_lt','ch_cmp','ch_bits','power'):
        yield 'any',Inputs(p),{},requested
    elif op=='ch_read':
        for n in range(130):
            yield f'len={n}',Inputs(p,args={2:n}),{'arg1':n},requested
    elif op=='ch_act':
        initial={i.pc for i in f.rows if i.src==270 and i.pc in requested}
        for n in range(1,132):
            env=Inputs(p,fields={0:(4,n)})
            yield f'copy={n}',env,{'arg3':n},initial
        for pr in profiles:
            env=Inputs(p,fields={0:(4,pr.n)})
            env.stage='rem'
            yield f'n={pr.n}',env,{'arg3':pr.n,'n':pr.n},requested
    elif op=='ch_init':
        for case,env,lens in cases(p):
            if env.stage=='prefix':
                yield case,env,lens,requested & p.before
            elif env.stage=='late':
                # At the checked prefix cut RDX is 128 bytes into c.p.
                env.reg['rdx']=('arg0',704)
                yield case,env,lens,requested & p.after
    else:
        for case,env,lens in cases(p):
            if op=='append':
                lens['arg1']=lens['acc']
                lens['pk']=env.memory[(('arg0',544),8)]
            if op=='ch_shake':
                lens['arg2']=env.reg['rcx']
            if op=='collect':
                lens['arg3']=env.n*4
                lens['arg5']=131
            if op in ('encrypt','ch_encaps'):
                pr,=[a for a in profiles if a.ct==lens['arg1']]
                lens['msg']=pr.msg
                if op=='encrypt':
                    lens['pk']=lens['arg3']=pr.pk
                    lens['tape']=(4*pr.n+pr.salt+7)//8
            if op=='ch_param':
                lens['field']=(env.bits+7)//8
            if op=='ch_valid':
                lens['n']=env.n
            yield case,env,lens,requested

class Inspect:
    def __init__(self,p,loads,lea=None):
        self.p=p
        self.lea=lea or {}
        self.loads=loads
        self.linked=set()
        self.cuts=set()
        self.total=0
        self.fixed_sites=p.transfer_sites.copy()
        for j,ins in p.ins.items():
            cut=0x1d28 if p.f.mode==32 else 0x246a
            fix=p.f.name=='ch_init' and any(p.ins[r].i.pc==cut for r in ins.succ)
            link=p.f.name=='collect' and ins.i.pc in (0x74a,0x80a)
            relocated='[rip' in ins.i.args and ins.i.op=='lea'
            if ins.i.pc in loads or link or relocated or fix:
                self.attach(ins,fix)

    def attach(self,ins,fix):
        old=ins.transfer
        pc=ins.i.pc
        load=self.loads.get(pc)
        def sample(s,env):
            # Observe the pre-state. A zero-length operation reads no bytes.
            if pc in env.reads:
                q=addr(load.expr,s)
                n=load.span
                if load.kind=='repeat':
                    n=s['rcx']*8
                if load.kind in ('memcpy','ch_read'):
                    n=s['rdx']
                if load.kind=='ch_shake':
                    n=s['rcx']
                if load.kind=='ch_write':
                    n=limb(self.p.f.mode)
                need(type(q) is tuple and type(n) is int and n>=0,(ins.i,q,n))
                if n:
                    env.events[pc].add((*q,n))
            if self.p.f.name=='collect' and pc in (0x74a,0x80a):
                need(s.get('rbx')==('arg0',0),ins.i)
                self.linked.add(pc)
            if ins.i.op=='lea' and '[rip' in ins.i.args:
                s=s.copy()
                s['rip']=('rodata',self.lea[pc])
            post,succ=old(s,env)
            if fix and env.stage=='prefix' and any(self.p.ins[r].i.pc in (0x1d28,0x246a) for r in succ):
                self.cuts.add(post.get('rdx'))
            return post,succ
        ins.transfer=sample

    def execute(self,case,env,lens,active):
        p=self.p
        env.reads=active
        env.events=defaultdict(set)
        p.transfer_sites=self.fixed_sites|active
        watch={0x6c8} if p.f.name=='collect' else (
               {i.i.pc for i in p.ins.values() if i.i.src==367 and i.store} if p.f.name=='ch_valid' else {})
        if env.stage=='late':
            watch={i.i.pc for i in p.ins.values() if i.callee=='memset'}
        count,_=p.explore(env,watch,2500000 if p.f.name=='append' else 500000)
        self.total+=count
        return env.events
