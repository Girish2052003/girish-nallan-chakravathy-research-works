"""Specialize the variable argument widths from the checked load, store and slice tables."""
from collections import defaultdict,Counter
import csv
from capture import need
from contracts import profiles
from provenance import API,immediate,outgoing,Ptr
from signatures import SIGNATURES

BIAS=65536

def table(directory,name):
    return list(csv.DictReader((directory/(name+'.tsv')).read_text().splitlines(),delimiter='\t'))

def by_call(records,mode):
    result=defaultdict(list)
    for r in records:
        if int(r['mode'])==mode:
            result[r['symbol'],int(r['pc'],16)].append(r)
    return result

class Variable:
    def __init__(self,mode,order,tables,reads,ranges,bounds):
        self.mode=mode
        self.order=order
        self.tables=tables
        self.offers=[]
        self.lengths=defaultdict(set)
        self.sites=set()
        self.bounds=by_call(bounds,mode)
        self.bands=by_call(table(ranges,'Bands'),mode)
        self.readers={(r['symbol'],int(r['pc'],16)):r['kind']
                      for r in table(reads,'Readers') if int(r['mode'])==mode}
        self.slices=defaultdict(list)
        for row in table(ranges,'Slices'):
            if int(row['mode'])==mode:
                self.slices[int(row['pc'],16)].append(
                    tuple(int(row[x]) for x in ('parent-count','index-pointer-byte-offset','child-count')))

    def options(self,p,j,k,kind,q):
        f=p.f
        pc=f.rows[j].pc
        target=p.steps[j].call
        key=f.name,pc
        if kind=='r':
            need(self.readers[key]==target,(key,target))
            for r in self.bounds[key]:
                need(r['first']==r['last'],r)
                yield ('read',r['base'],int(r['object-lo']),int(r['object-hi']),
                       int(r['first']),int(r['width']))
        elif kind=='b':
            need(target=='encrypt' and k==3 and p.positions[j].get('rdi')==p.ctx,key)
            if f.name=='ch_decaps':
                write,=[i for i in p.steps if p.steps[i].call=='ch_write']
                need(q==p.positions[write].get('rdi')==Ptr('stack',704-f.frame),q)
                for cfg in profiles:
                    yield ('public key',q.base,q.delta,q.delta+129,q.delta,cfg.pk)
            else:
                need(f.name=='ch_encaps' and q==Ptr('arg5',0),q)
                for cfg in profiles:
                    yield ('public key',q.base,0,cfg.pk,0,cfg.pk)
        elif kind=='i':
            need(target=='collect' and k==3,key)
            if f.name=='ch_valid':
                need(q==Ptr('stack',-584),q)
                for n in range(1,132):
                    yield ('index root',q.base,q.delta,q.delta+524,q.delta,4*n)
            else:
                need(f.name=='collect' and len(self.slices[pc])==130,key)
                for parent,shift,child in self.slices[pc]:
                    yield ('slice','arg3',0,4*parent,shift,4*child)
        elif target=='ch_clear' and q and q.base=='stack':
            n=immediate(f,p.steps,j,'rsi','esi')
            need(n>0 and q.delta is not None,key)
            yield ('wipe',q.base,q.delta,q.delta+n,q.delta,n)
        else:
            need(kind in 'wat',key)
            choices=self.bands[key]
            tag=f'{target}.arg{k}'
            select=[r for r in choices if r['object']==tag]
            if not select:
                need(target=='ch_write' and k==0 and q is None,key)
                select=[r for r in choices if r['list']=='trace']
            for r in select:
                need(r['first-start']==r['last-start'],r)
                yield ('write',r['base'],int(r['object-lo']),int(r['object-hi']),
                       int(r['first-start']),int(r['width']))

    def record(self,p,j,k,kind,q,frame):
        name=p.f.name
        pc=p.f.rows[j].pc
        target=p.steps[j].call
        key=(name,pc,k)
        need(key not in self.sites,key)
        self.sites.add(key)
        choices=list(self.options(p,j,k,kind,q))
        need(choices and len(choices)==len(set(choices)),key)
        for method,base,start,end,offset,n in choices:
            if q:
                need(q.base==base and q.delta in (None,offset),(key,q,base,offset))
            if base=='stack':
                bias=BIAS
                owner='none'
                low,high=frame
                if p.ctx and p.ctx.base=='stack':
                    high=min(high,p.ctx.delta)
            else:
                bias=0
                need(base.startswith('arg') and start==0,(key,base,start))
                idx=int(base[3:])
                owner=f'(some {idx})'
                low,high=0,end
                role=SIGNATURES[name][idx]
                widths={'b':{x.pk for x in profiles},'s':{x.sk for x in profiles},
                        't':{x.ct for x in profiles},'i':set(range(4,525,4)),'K':{32}}
                need(role in widths and end in widths[role],(key,role,end))
            need(low<=start<=offset and n>0 and offset+n<=end<=high,(key,low,start,offset,n,end,high))
            self.lengths[target,k].add(n)
            self.tables['Cases'].append((self.mode,name,f'{pc:x}',target,k,method,base,
                low,high,start,end,offset,n))
            self.offers.append(f'⟨{self.order[name]},{pc},{self.order[target]},{k},{owner},'
                 f'⟨{low+bias},{high+bias}⟩,⟨{start+bias},{end+bias}⟩,{offset+bias},{n}⟩')

    def check_reads(self,bounds):
        uses=set()
        counts=Counter()
        for row in bounds:
            if int(row['mode'])!=self.mode or not row['base'].startswith('arg'):
                continue
            name=row['symbol']
            k=int(row['base'][3:])
            role=SIGNATURES[name][k]
            if not role.islower():
                continue
            pc=int(row['pc'],16)
            width=int(row['region-hi'])
            first,last,n=[int(row[x]) for x in ('first','last','width')]
            need(int(row['region-lo'])==0 and 0<=first<=last and last+n<=width,(name,row))
            if name in API:
                status='API'
                sets={'b':{x.pk for x in profiles},'s':{x.sk for x in profiles},
                      't':{x.ct for x in profiles}}
                need(width in sets[role],row)
            elif width in self.lengths[name,k]:
                status='offered'
            else:
                need(name=='ch_read' and k==1 and 0<width<=129,row)
                status='extra'
            counts[status]+=1
            self.tables['Sized'].append((self.mode,name,row['pc'],k,role,status,width,first,last,n))
            uses.add((self.order[name],pc,k,first,last,n,width))
        need(len(self.sites)==sum(r[0]==self.mode for r in self.tables['Variable']),self.mode)
        print('variable sites',len(self.sites),'offers',len(self.offers),'use spans',len(uses))
        print('size sources',' '.join(f'{k}={v}' for k,v in sorted(counts.items())))
        rows=['⟨⟨'+','.join(map(str,row[:-1]))+f'⟩,{row[-1]}⟩' for row in sorted(uses)]
        seen=',\n  '.join(rows)
        obs=',\n  '.join(self.offers)
        tag=self.mode
        return f"""
def offers_{tag} : List Offer := [
  {obs}]
def sized_{tag} : List SizedUse := [
  {seen}]
theorem supported_{tag} : Supported offers_{tag} :=
  supports (by decide +kernel)
theorem capacities_{tag} : VariableReads offers_{tag} sized_{tag} :=
  variable_reads supported_{tag} (by decide +kernel)
#print axioms supported_{tag}
#print axioms capacities_{tag}
"""
