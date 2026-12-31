"""Pin the pre-read helper sequence and active buffer at both KEM callers."""
from collections import defaultdict
from capture import need
from certify import guard
from machine import Program
from contracts import profiles
from limits import limb

COPY=(0x151e,0x1534,0x1552,0x1570)
DRAW=(0x10d6,0x10ef,0x1109,0x111a)
KEM={'ch_decaps':dict(zip(COPY,('memcpy','pop','pop','pop'))),
     'ch_encaps':dict(zip(DRAW,('memset','ch_write','ch_set','append')))}

class Observation:
    def __init__(self,p):
        self.p=p
        self.calls=KEM.get(p.f.name,{})
        self.observed=defaultdict(set)
        self.regions=set()
        self.seen=set()
        for ins in p.ins.values():
            if ins.i.pc in self.calls:
                need(ins.callee==self.calls[ins.i.pc] and ins.i.op=='call',ins.i)
                self.hook(ins)
    def hook(self,ins):
        old=ins.transfer
        def call(s,env):
            self.observed[ins.i.pc].add(tuple(s.get(r) for r in ('rdi','rsi','rdx','rcx')))
            return old(s,env)
        ins.transfer=call
    def verify(self,lens,table):
        p=self.p
        f=p.f
        name=f.name
        if not self.calls:
            return
        need(set(self.observed)==set(self.calls),self.observed)
        common=(p.ctx.base,p.ctx.delta)
        ctext=lens['arg1'] if name=='ch_encaps' else lens['arg3']
        pr,=[a for a in profiles if a.ct==ctext]
        self.seen.add(pr.tag)
        w=limb(f.mode)
        def local(off):
            return 'stack',off-f.frame
        base=local(192 if name=='ch_decaps' else 0x170)
        digit=None
        for pc,callee in self.calls.items():
            (a,b,c,d),=self.observed[pc]
            if callee=='memcpy':
                need((a,b,c)==(base,('arg3',0),pr.ct),(pc,a,b,c))
                arg=base
                n=pr.ct
            elif callee=='pop':
                need((a,b,c)==(common,base,pr.ct) and d and d[0]=='stack',(pc,a,b,c,d))
                self.regions.add((d[1],w))
                arg=base
                n=pr.ct
            elif callee=='memset':
                need((a,b,c)==(base,0,pr.msg),(pc,a,b,c))
                arg=base
                n=pr.msg
            elif callee=='ch_write':
                at=local(0x170+pr.msg-pr.pk)
                need((a,b,c)==(at,pr.pk,('stack',p.ctx.delta+576+2*w)),(pc,a,b,c))
                arg=at
                n=pr.pk
            elif callee=='ch_set':
                need(a and a[0]=='stack' and b==0,(pc,a,b))
                self.regions.add((a[1],w))
                digit=arg=a
                n=w
            else:
                need(callee=='append' and digit and (a,b,c,d)==(common,base,pr.msg,digit),
                     (pc,a,b,c,d))
                arg=base
                n=pr.msg
            side=d[1] if callee in ('pop','append') else '-'
            table.append((f.mode,name,pr.tag,f'{pc:x}',callee,arg[1],n,side))
        self.observed.clear()

def guarded(f,p,obs,targets):
    """No entry to a monitored load avoids the helper sequence."""
    chain=[j for j in sorted(p.ins) if f.rows[j].pc in obs.calls]
    need([f.rows[j].pc for j in chain]==list(obs.calls),f.name)
    first,last=chain[0],chain[-1]
    sites={j for j in p.ins if f.rows[j].pc in targets}
    need(sites,targets)
    need(all(f.pred[j]=={j-1} and tuple(f.succ[j-1])==(j,)
             for j in range(first+1,last+1)),f.name)
    live=set()
    todo=list(sites)
    while todo:
        k=todo.pop()
        if k not in live:
            live.add(k)
            if k!=last:
                todo.extend(f.pred[k])
    need(last in live and 0 not in live and first not in live and
         all(f.pred[j] for j in live-{last}),f.name)
    regions=set(obs.regions)
    for j in sorted(live|set(range(first,last))):
        step=p.steps[j]
        if step.call:
            need(j in chain,step.i)
            regions.add((-65536,65536-f.depth[j]))
        if step.store:
            need(step.i.spill,step.i)
            slot=f.access[j]
            regions.add((slot.offset,slot.width))
        need(step.i.op not in ('push','pop','ret'),step.i)
    return regions

def agreement(f,p,obs,tables):
    if not obs.calls:
        return ''
    mode=f.mode
    need(obs.seen=={128,192,256},obs.seen)
    tag=f'{f.name}_{mode}'
    targets={int(site.split('@')[1].split(':')[0],16) for w,site,role,status,_ in tables['Sources']
             if w==mode and site.startswith(f.name+'@') and
             role in ('bound-byte','ciphertext') and status!='skipped'}
    records=[row for row in tables['Bounds'] if row[:2]==(mode,f.name)]
    selected=[(j,row) for j,row in enumerate(records) if int(row[2],16) in targets]
    need({int(row[2],16) for j,row in selected}==targets,targets)
    regions=guarded(f,p,obs,targets)
    key='buffer_'+tag
    print('source sequence',f.name,'loads',len(targets),'other spans',len(regions))
    if f.name=='ch_encaps':
        start=0x170-f.frame
        (j,row),=selected
        pc=int(row[2],16)
        site,=[k for k in p.ins if f.rows[k].pc==pc]
        need(pc==0x111f and p.steps[site-1].call=='append',tag)
        tables['BufferUses'].append((mode,f.name,row[2],j,start,1))
        return guard(key,start,258,regions)+f"""
theorem radix_{mode} : ∀ a ∈ images_{mode}, radixReady (2^64) (2^{mode}) {(1030+mode-1)//mode} a := by
  intro a mem
  simp only [images_{mode},List.mem_cons,List.not_mem_nil,or_false] at mem
  rcases mem with rfl|rfl|rfl <;>
    unfold radixReady Radix.Width Radix.Dimensions <;> decide +kernel
theorem draw_{mode} : DrawAgreement images_{mode} {65536+start} fetch_{tag} ⟨{j},{pc}⟩ :=
  draw_agreement radix_{mode} (by decide +kernel)
#print axioms radix_{mode}
#print axioms draw_{mode}
"""
    need(f.name=='ch_decaps',f.name)
    start=192-f.frame
    entries=[]
    for j,row in selected:
        pc=int(row[2],16)
        n=int(row[8])-int(row[7])
        need(row[4]=='ciphertext copy' and int(row[7])==start and n in (250,374,498),row)
        tables['BufferUses'].append((mode,f.name,row[2],j,start,n))
        entries.append(f'⟨{j},{pc},{n}⟩')
    items=', '.join(entries)
    return guard(key,start,498,regions)+f"""
def packet_{mode} : List PacketLoad := [{items}]
theorem quotients_{mode} : PacketAgreement (2^64) (2^{mode}) {(1030+mode-1)//mode} images_{mode}
    {key}_regions fetch_{tag} packet_{mode} :=
  packet_agreement radix_{mode} {key}_stable
    ⟨List.mem_cons_self .., by decide +kernel⟩ (by decide +kernel)
#print axioms quotients_{mode}
"""
