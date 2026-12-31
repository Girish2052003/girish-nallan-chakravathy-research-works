"""Verify fixed-size internal argument forwarding in both trace builds."""
from collections import Counter
import csv
from pathlib import Path
import sys
HERE=Path(__file__).resolve().parent
READS=HERE.parent
TRACE=READS.parent/'trace'
RANGES=READS.parent/'ranges'
sys.path[:0]=[str(HERE),str(READS),str(RANGES),str(TRACE)]
from capture import objects,need,sha
from frame import Function
from run import abi
from machine import Program
from provenance import ptrs,outgoing,effects
from depend import SIG
from pairproof import extract
from signatures import SIGNATURES,widths
from action import observe
from variable import Variable
from limits import context,member,limb

BIAS=65536
NS='Chord.C90.Trace.Arguments'

def names(mode):
    mapping={k:i for i,k in enumerate(sorted(SIG),1)}
    need(set(mapping)==set(SIGNATURES),'argument list changed')
    for name in mapping:
        need(''.join('1' if c!='-' else '0' for c in SIGNATURES[name])==ptrs(name),name)
        need(all(c in widths(mode) or c in '-btsairwx' for c in SIGNATURES[name]),name)
    return mapping

def signature(mode,order,table):
    sizes=widths(mode)
    rows=[]
    for name,num in order.items():
        spec=SIGNATURES[name]
        bounds=[sizes.get(c,0) for c in spec]
        table.append((mode,name,num,spec,','.join(str(x) for x in bounds)))
        rows.append(f'  | {num} => {bounds}')
    return f'def forms_{mode} : Forms\n'+'\n'.join(rows)+'\n  | _ => []\n'

def incoming(name,base):
    need(base.startswith('arg'),(name,base))
    n=int(base[3:])
    return n,SIGNATURES[name][n]

def to_context(mode,what,off):
    if what=='C':
        need(off==0,(mode,what,off))
        return 0,context(mode),'context'
    need(what=='N',what)
    n=limb(mode)
    o,w,name=member(mode,off,n)
    need(off==o and w==n,(mode,what,off,name))
    return off,off+n,name

def compartment(p,frame,kind,base,first,last,pos):
    """Object, stack region or named argument member for this entire hull."""
    f=p.f
    sizes=widths(f.mode)
    size=sizes[kind]
    owner='none'
    if base=='stack':
        start,end=frame
        label='local storage'
        if f.name=='ch_act' and first!=last:
            n=limb(f.mode)
            windows=[(-2184,2*n,'plus'),(-1912,2*n,'minus'),(-2728,2*n,'numerator'),
                     (-2456,2*n,'denominator'),(-1640,4*n,'point array')]
            start,len_,label=next(x for x in windows if x[0]<=first<x[0]+x[1])
            end=start+len_
            need(kind=='N' and last-first==(2*n if len_==4*n else n),(f.name,pos))
        if p.ctx and p.ctx.base=='stack':
            c=p.ctx.delta
            if first>=c:
                lo,hi,label=to_context(f.mode,kind,first-c)
                start,end=c+lo,c+hi
            else:
                end=min(end,c)
        need(frame[0]<=start and end<=frame[1],(f.name,pos,start,end,frame))
        bias=BIAS
    else:
        n,source=incoming(f.name,base)
        owner=f'(some {n})'
        bias=0
        need(source in sizes,(f.name,pos,kind,base,source))
        start,end=0,sizes[source]
        label=source
        if source=='C':
            start,end,label=to_context(f.mode,kind,first)
        elif source=='P' and kind=='N':
            need(first in (0,limb(f.mode)),(f.name,pos,first))
            start,end=first,first+size
            label='component'
        else:
            need(kind==source,(f.name,pos,source,kind))
    need(start<=first<=last and last+size<=end,(f.name,pos,kind,start,first,last,size,end))
    return owner,bias,start,end,label

def package(p,j,order,paired,moving,tables,variable):
    f=p.f
    mode=f.mode
    i=f.rows[j]
    callee=p.steps[j].call
    saved=[-f.depth[k]-8 for k in f.depth if f.rows[k].op=='push' and k not in f.stack_args]
    low=-f.depth[j]+8*max(0,len(SIG[callee])-6)
    if f.slots:
        low=max(low,f.hi)
    high=min(saved,default=0)
    if i.op=='tail':
        low=high=0
    need(-BIAS<=low<=high<=0,(f.name,i,low,high))
    frame=(low,high)
    items=[]
    for k,kind in enumerate(SIGNATURES[callee]):
        if kind=='-':
            continue
        token=(mode,f.name,f'{i.pc:x}',i.op,callee,k,kind)
        q=outgoing(f,j,p.positions,k)
        if kind.islower():
            variable.record(p,j,k,kind,q,frame)
            tables['Variable'].append((*token,q.base if q else '-',
                                     q.delta if q and q.delta is not None else '-'))
            continue
        path='affine'
        if (j,k) in moving:
            base='stack'
            first,last=sorted(moving[j,k])
            path='loop'
            if j in paired and k==1:
                off,stride,delta,n=paired[j]
                need(widths(mode)[kind]==n and not delta and first==off and last==off+stride,i)
                path='paired'
        else:
            need(q and q.delta is not None,(token,q))
            base=q.base
            first=last=q.delta
        owner,bias,start,end,label=compartment(p,frame,kind,base,first,last,token)
        method='output' if k in effects(mode)[callee] else 'input'
        tables['Passed'].append((*token,method,path,base,label,start,end,first,last,widths(mode)[kind]))
        items.append(f'⟨{k},{owner},⟨{start+bias},{end+bias}⟩,{first+bias},{last+bias}⟩')
    tables['Calls'].append((mode,f.name,f'{i.pc:x}',i.op,callee,low,high,len(items)))
    return (f'⟨{order[f.name]},{i.pc},{order[callee]},⟨{BIAS+low},{BIAS+high}⟩,'
            '['+', '.join(items)+']⟩')

def load_rows(mode,order,bounds,tables):
    selected=set()
    for r in bounds:
        if int(r['mode'])!=mode or not r['base'].startswith('arg'):
            continue
        name=r['symbol']
        k,kind=incoming(name,r['base'])
        source='fixed' if kind in widths(mode) else 'variable'
        first,last,n=[int(r[key]) for key in ('first','last','width')]
        tables['Operands'].append((mode,name,r['pc'],k,kind,source,first,last,n))
        if source=='fixed':
            need(0<=first<=last and last+n<=widths(mode)[kind],r)
            selected.add((order[name],int(r['pc'],16),k,first,last,n))
    return ['⟨'+','.join(map(str,row))+'⟩' for row in sorted(selected)]

def recover(mode,bounds,tables):
    abi(mode)
    order=names(mode)
    source=signature(mode,order,tables['Signature'])
    original=(TRACE/'Report.txt').read_text().splitlines()
    calls=[]
    seen=set()
    variable=Variable(mode,order,tables,READS,RANGES,bounds)
    for unit,digest,code,funcs in objects(mode):
        match=f'{unit}.o {digest} text {code}'
        need(match in original,match)
        print(match)
        for name,rows in funcs.items():
            f=Function(mode,unit,name,rows)
            p=Program(f)
            need(name in order and name not in seen,name)
            seen.add(name)
            paired=extract(f,p.steps,p.positions)[1] if name=='ch_act' else {}
            moving=observe(p) if name=='ch_act' else {}
            for j in sorted(p.steps):
                callee=p.steps[j].call
                if callee in order:
                    calls.append(package(p,j,order,paired,moving,tables,variable))
                elif callee:
                    need(callee in ('memset','memcpy','rng'),callee)
    need(seen==set(order),'symbol set')
    reads=load_rows(mode,order,bounds,tables)
    body=',\n  '.join(calls)
    uses=',\n  '.join(reads)
    source+=f"""
def sites_{mode} : List Site := [
  {body}]
def uses_{mode} : List Use := [
  {uses}]
theorem calls_{mode} : Safe forms_{mode} sites_{mode} :=
  establish (by decide +kernel)
theorem arguments_{mode} : ValidReads forms_{mode} sites_{mode} uses_{mode} :=
  admitted calls_{mode} (by decide +kernel)
#print axioms calls_{mode}
#print axioms arguments_{mode}
"""
    selected=lambda name:[r for r in tables[name] if r[0]==mode]
    print('internal transfers',len(calls),'fixed pointer arguments',len(selected('Passed')),
          'outside fixed contracts',len(selected('Variable')))
    print('fixed read spans after deduplication',len(reads))
    for k,table,n in (('origins','Passed',9),('arguments','Passed',6),
                      ('variable','Variable',6),('loads','Operands',5)):
        counts=Counter(r[n] for r in selected(table))
        print(k,' '.join(f'{a}={b}' for a,b in sorted(counts.items())))
    return source+variable.check_reads(bounds)

def write(path,s):
    with path.open('x') as out:
        out.write(s)
    print(path.name,sha(path.read_bytes()))

def main(out):
    headings={
        'Cases':'mode caller pc target arg method base lo hi part-lo part-hi offset length',
        'Sized':'mode symbol pc arg role status required first last width',
        'Signature':'mode symbol ordinal roles reserved',
        'Calls':'mode caller pc transfer callee stack-low stack-high fixed',
        'Passed':'mode caller pc transfer callee parameter role usage method base part low high first last width',
        'Variable':'mode caller pc transfer callee parameter role base start',
        'Operands':'mode symbol pc parameter role coverage first last width'}
    tables={key:[] for key in headings}
    bounds=list(csv.DictReader((READS/'Bounds.tsv').read_text().splitlines(),delimiter='\t'))
    for mode in (32,16):
        print('CH_W',mode)
        src=f'import Variable\nnamespace {NS}\nset_option maxHeartbeats 15000000\nset_option maxRecDepth 8192\n'
        src+=recover(mode,bounds,tables)
        write(out/f'Sites{mode}.lean',src+f'end {NS}\n')
    for key,rows in tables.items():
        cols=headings[key].split()
        need(all(len(r)==len(cols) for r in rows),key)
        lines=['\t'.join(cols)]+['\t'.join(map(str,r)) for r in rows]
        write(out/f'{key}.tsv','\n'.join(lines)+'\n')

if __name__=='__main__':
    main(Path(sys.argv[1]))
