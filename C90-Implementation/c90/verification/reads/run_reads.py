"""Regenerate the pinned-object load inventory and Lean inputs."""
from collections import defaultdict, Counter
import csv
from pathlib import Path
import sys
HERE=Path(__file__).resolve().parent
TRACE=HERE.parent/'trace'
RANGES=HERE.parent/'ranges'
sys.path[:0]=[str(HERE),str(RANGES),str(TRACE)]
from capture import objects, need, sha
from frame import Function
from run import abi
from machine import Program
from inventory import classify,buffers
from engine import variable,localguard,Inspect,scenarios
from gates import scalar,linked,tails
from limits import region
from public_sources import Constants,snapshots,rotations
from bindings import directories
from forward import forwarding
from finalize import finalize
from callproof import Observation,agreement
from readers import input_reads

NAMESPACE='Chord.C90.Trace.Reads'

def cells(p,r,events,lens,groups,constants):
    for base,offset,n in events:
        cap=None
        if r.kind=='rip':
            section,start,cap,alignment=constants.rip[r.pc]
            need(section==base and start==offset,(r,base,offset))
        aligned=r.span==16 and p.f.rows[r.j].op not in ('movdqu','movups')
        residue=8 if base=='stack' else 0
        if aligned:
            need((base=='stack' or cap and alignment>=16) and (residue+offset)%16==0,(r,offset))
        part=region(p,r,base,offset,n,lens,cap)
        groups[r.pc,part,n,aligned,residue].add(offset)

def public(p,r,parts,kind,method):
    """Match the address scope of this particular trace premise."""
    f=p.f
    names={a.name for a in parts}
    if kind=='rotation':
        need(names=={'rotations'} and r.span==4,r)
        return 'rotation'
    if kind=='prime' or kind=='validation' and names=={'ctx.primes'}:
        need(names=={'ctx.primes'} and r.span==4,r)
        return 'degree'
    if kind=='profile' or kind=='validation' and names=={'ctx.n'}:
        need(len(parts)==1 and p.ctx and r.loc,r)
        part,=parts
        need(part.name in ('ctx.n','ctx.words','ctx.profile','ctx.salt','ctx.pk','ctx.sk','ctx.ct','ctx.msg')
             and part.end-part.start==r.span and part.start==r.loc.delta
             and p.ctx.base==part.base and p.ctx.delta<=part.start and
             part.end<=p.ctx.delta+576,(r,part))
        return 'metadata'
    if method=='skipped':
        return 'skipped'
    need(parts,(f.name,r))
    if kind=='initialization':
        need(f.name=='ch_init' and names in ({'ctx.p'},{'ctx.words'}),r)
        return 'settled'
    if kind=='ciphertext':
        need(f.name=='ch_decaps' and names=={'ciphertext copy'},r)
        return 'quotient'
    if kind=='bound-byte':
        need(f.name=='ch_encaps' and names=={'local storage'},r)
        return 'draw'
    if kind=='public-scalar':
        need(f.name in ('power','ch_bits','ch_div') and names=={'number'},r)
        return 'scalar'
    need(kind=='validation' and f.name in ('ch_bound','ch_valid','collect'),r)
    return 'comparison' if f.name=='ch_bound' else 'seen/index'

def recurse(p,slices):
    f=p.f
    need(p.edges=={(pc,k,delta,words) for k in range(2,132)
             for pc,delta,words in ((0x7bf,4*(k//2),k-k//2),(0x85b,0,k//2))},f.name)
    observed={tuple(int(x,16 if i==0 else 10) for i,x in enumerate(row[1:]))
              for row in slices if row[0]==str(f.mode)}
    need(p.edges==observed,'recursive slices changed')
    terms=',\n  '.join(f'⟨{pc},{n},{d},{k}⟩' for pc,n,d,k in sorted(p.edges))
    return f"""
def edges_{f.mode} : List Slice := [
  {terms}]
theorem selected_{f.mode} : IndexSafe edges_{f.mode} :=
  all_indices (by decide +kernel)
#print axioms selected_{f.mode}
"""

def rows_lean(f,groups,table):
    entries=[]
    parts=defaultdict(set)
    for (pc,part,n,aligned,residue),starts in sorted(groups.items()):
        s=min(starts)
        e=max(starts)
        if aligned:
            need(all(a%16==s%16 for a in starts),pc)
        if part.name in ('ctx.primes','rotations') or f.name=='collect' and part.base=='arg3':
            need(n==4 and all((a-part.start)%4==0 for a in starts),pc)
        table.append((f.mode,f.name,f'{pc:x}',part.base,part.name,part.lo,part.hi,
            part.start,part.end,s,e,n,len(starts),16 if aligned else 1))
        parts[pc].add(part)
        b=65536 if part.base=='stack' else 0
        need(part.lo+b>=0,part)
        entries.append(f'⟨{pc},⟨{part.lo+b},{part.hi+b}⟩,⟨{part.start+b},{part.end+b}⟩,'
                       f'{s+b},{e+b},{n},{str(aligned).lower()},{residue}⟩')
    terms=',\n  '.join(entries)
    suffix=f'{f.name}_{f.mode}'
    return parts,f"""
def fetch_{suffix} : List Fetch := [
  {terms}]
theorem safe_{suffix} : Bounded fetch_{suffix} :=
  verify (by decide +kernel)
#print axioms safe_{suffix}
"""

def audit(f,constants,tables,premises,slices,delayed):
    p=Program(f)
    sequence=Observation(p)
    reads=classify(p)
    extra=buffers(p)
    need(not reads.keys()&extra.keys(),f.name)
    ops={**reads,**extra}
    groups=defaultdict(set)
    methods={}
    follow={}
    for pc,r in ops.items():
        i=f.rows[r.j]
        if r.kind=='rip':
            name,start,_,_=constants.rip[pc]
            cells(p,r,{(name,start,r.span)},None,groups,constants)
            methods[pc]='relocation'
        elif not variable(r):
            cells(p,r,{(r.loc.base,r.loc.delta,r.span)},None,groups,constants)
            methods[pc]='fixed'
        elif localguard(f,i):
            if f.name=='collect':
                cells(p,r,linked(p,r),None,groups,constants)
                methods[pc]='recursive'
            else:
                cells(p,r,scalar(p,r),None,groups,constants)
                methods[pc]='unsigned guard'
        else:
            follow[pc]=r

    scanner=Inspect(p,follow,constants.lea)
    seen=set()
    work=0
    if follow:
        for case,env,lens,active in scenarios(p,set(follow)):
            work+=1
            visits=scanner.execute(case,env,lens,active)
            sequence.verify(lens,tables['Sequences'])
            for pc,events in visits.items():
                cells(p,follow[pc],events,lens,groups,constants)
                seen.add(pc)
                methods[pc]='paths'
    if f.name=='ch_init':
        need(scanner.cuts=={('arg0',704)} and
             all((pc in p.before)!=(pc in p.after) for pc in follow),f.name)
    if f.name=='collect':
        need(scanner.linked=={0x74a,0x80a},scanner.linked)
    absent=tails(p)
    need(set(follow)-seen==set(absent),(f.name,'missing',set(follow)-seen,'unexpected',set(absent)&seen))
    for pc,reason in sorted(absent.items()):
        need(pc not in extra,pc)
        methods[pc]='skipped'
        tables['Skipped'].append((f.mode,f.name,f'{pc:x}',reason))
    need(set(methods)==set(ops),f.name)
    parts,source=rows_lean(f,groups,tables['Bounds'])
    if f.name=='collect':
        source+=recurse(p,slices)
    if not ops:
        source=''
    for pc,r in sorted(ops.items()):
        i=f.rows[r.j]
        loc=f'{f.name}@{pc:x}:memory'
        input_kind='-'
        method=methods[pc]
        need(bool(parts[pc])==(method!='skipped'),r)
        if pc in reads and loc in premises:
            rec=premises.pop(loc)
            input_kind=rec['class']
            need(i.op+' '+i.args==rec['operation'] and int(rec['C line'])==i.src,(r,rec))
            status=public(p,r,parts[pc],input_kind,method)
            tables['Sources'].append((f.mode,loc,input_kind,status,
                ','.join(sorted({a.name for a in parts[pc]})) or '-'))
        target='Readers' if pc in extra else 'Loads'
        theorem='skipped_tails' if method=='skipped' else f'safe_{f.name}_{f.mode}'
        tables[target].append((f.mode,f.name,f'{pc:x}',i.src,r.kind,'variable' if variable(r) else 'fixed',
            method,input_kind,theorem,(i.op+' '+i.args).rstrip()))
    delayed.append(agreement(f,p,sequence,tables))
    source+=input_reads(f,tables)
    print('symbol',f.name,'sites',len(reads),'buffers',len(extra),'bands',len(groups),
          'cases',work,'steps',scanner.total)
    return source

def write(path,content):
    with path.open('x') as out:
        out.write(content)
    print(path.name,sha(path.read_bytes()))

def main(out):
    headings={
        'Routes':'mode route stage caller caller-id pc op callee callee-id base offset',
        'Reach':'mode consumer entry steps',
        'Later':'mode field pc effect base offset width',
        'SetupReads':'mode field pc row-index start bytes',
        'Sequences':'mode symbol tag pc callee position bytes digit',
        'BufferUses':'mode symbol pc row-index offset bytes',
        'DataUses':'mode symbol pc row-index base object object-lo object-hi width',
        'Directory':'mode symbol pc row-index source',
        'Bounds':'mode symbol pc base object region-lo region-hi object-lo object-hi first last width starts alignment',
        'Loads':'mode symbol pc line kind extent evidence input theorem instruction',
        'Readers':'mode symbol pc line kind extent evidence input theorem instruction',
        'Sources':'mode site input status object',
        'Skipped':'mode symbol pc necessary-remainder',
        'Constants':'mode unit symbol pc op section offset bytes alignment sha256'}
    tables={k:[] for k in headings}
    prior=(TRACE/'Report.txt').read_text().splitlines()
    reviewed=list(csv.DictReader((TRACE/'Inputs.tsv').read_text().splitlines(),delimiter='\t'))
    slices=list(csv.reader((RANGES/'Slices.tsv').read_text().splitlines(),delimiter='\t'))[1:]
    bands=list(csv.DictReader((RANGES/'Bands.tsv').read_text().splitlines(),delimiter='\t'))
    for mode in (32,16):
        abi(mode)
        print('CH_W',mode)
        functions=[]
        delayed=[]
        inputs={r['site']:r for r in reviewed if r['mode']==str(mode) and r['site'].endswith(':memory')}
        source=(f'import Paths\nimport Rotations\nimport BufferSites\nimport Scalars\nimport Validation\nnamespace {NAMESPACE}\nopen Chord.C90.Trace.Ranges\n'
                'set_option maxHeartbeats 15000000\nset_option maxRecDepth 8192\n')
        for unit,digest,code,funcs in objects(mode):
            match=f'{unit}.o {digest} text {code}'
            need(match in prior,match)
            print(match)
            constants=Constants(mode,unit,digest,funcs,tables['Constants'])
            for name,insns in funcs.items():
                f=Function(mode,unit,name,insns)
                functions.append(f)
                source+=audit(f,constants,tables,inputs,slices,delayed)
            if unit=='field':
                source+=snapshots(mode,digest,RANGES)
            if unit=='shake':
                source+=rotations(mode,constants.rotations)
        need(not inputs,inputs)
        source+=''.join(delayed)
        source+=directories(mode,functions,tables,bands)
        source+=forwarding(mode,functions,tables)
        init,=[f for f in functions if f.name=='ch_init']
        source+=finalize(init,tables,bands)
        selected=lambda k:[r for r in tables[k] if r[0]==mode]
        print('total loads',len(selected('Loads')),'variable',
              sum(r[5]=='variable' for r in selected('Loads')),'buffer sources',len(selected('Readers')))
        for label,k,n in [('evidence','Loads',6),('sources','Sources',3)]:
            totals=Counter(a[n] for a in selected(k))
            print(label,' '.join(f'{a}={v}' for a,v in sorted(totals.items())))
        write(out/f'Checked{mode}.lean',source+f'end {NAMESPACE}\n')
    for key,rows in tables.items():
        width=len(headings[key].split())
        need(all(len(r)==width for r in rows),key)
        content=['\t'.join(headings[key].split())]
        content.extend('\t'.join(map(str,row)) for row in rows)
        write(out/f'{key}.tsv','\n'.join(content)+'\n')

if __name__=='__main__':
    main(Path(sys.argv[1]))
