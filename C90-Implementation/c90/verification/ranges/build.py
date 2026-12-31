"""Rebuild both pinned sets and emit footprint certificates. No prior results edited."""
import csv
from collections import defaultdict, Counter
from pathlib import Path
import sys
HERE=Path(__file__).resolve().parent
TRACE=HERE.parent/'trace'
sys.path[:0]=[str(HERE),str(TRACE)]
from capture import need, objects, sha
from frame import Function
from certify import layout,span
from provenance import effects, LIMITS, immediate, outgoing
from run import abi
from machine import Program
from profilecheck import render
from contracts import Object, cases, section, target, permitted, profiles, caller, accepted, SERVICES

NS='Chord.C90.Trace.Ranges'

def verify_clear(f,sites):
    need(list(sites)==[0x17],sites)
    need([i.label for i in f.rows]==[
        '0 test rsi,rsi','3 je 1f','5 add rsi,rdi','8 nop',
        '10 mov rax,rdi','13 add rdi,0x1','17 mov BYTE PTR [rax],0x0',
        '1a cmp rsi,rdi','1d jne 10','1f ret'],f.name)

def verify_write(f):
    # This matcher includes the min instruction, both loop tests and tail.
    expected={
        32: """430 mov r10,rdi
433 mov r8,rsi
436 test rsi,rsi
439 je 490
43b lea rsi,[rsi-0x1]
43f mov r9d,0x83
445 cmp rsi,r9
448 cmovbe r9,rsi
44c add rsi,rdi
44f xor eax,eax
451 mov rdi,rax
454 mov ecx,eax
456 add rax,0x1
45a shr rdi,0x2
45e and ecx,0x3
461 sub rsi,0x1
465 mov edi,DWORD PTR [rdx+rdi*4]
468 shl ecx,0x3
46b shr edi,cl
46d mov BYTE PTR [rsi+0x1],dil
471 cmp r9,rax
474 jae 451
476 cmp rax,r8
479 jae 490
47b mov rdx,r8
47e xor esi,esi
480 mov rdi,r10
483 sub rdx,rax
486 tail memset
48b nop
490 ret
491 nop
49c nop""",
        16: """570 mov r10,rdi
573 mov r8,rsi
576 test rsi,rsi
579 je 5d0
57b lea rsi,[rsi-0x1]
57f mov r9d,0x81
585 cmp rsi,r9
588 cmovbe r9,rsi
58c add rsi,rdi
58f xor eax,eax
591 mov rcx,rax
594 sub rsi,0x1
598 shr rcx,1
59b movzx edi,WORD PTR [rdx+rcx*2]
59f mov ecx,eax
5a1 add rax,0x1
5a5 and ecx,0x1
5a8 shl ecx,0x3
5ab sar edi,cl
5ad mov BYTE PTR [rsi+0x1],dil
5b1 cmp r9,rax
5b4 jae 591
5b6 cmp rax,r8
5b9 jae 5d0
5bb mov rdx,r8
5be xor esi,esi
5c0 mov rdi,r10
5c3 sub rdx,rax
5c6 tail memset
5cb nop
5d0 ret
5d1 nop
5dc nop""",

    }
    need([i.label for i in f.rows]==expected[f.mode].splitlines(),f.name)
    print('ch_write matched reverse byte loop with capacity',132 if f.mode==32 else 130)

def lengths(program,sites):
    # Reconstruct stack LIMITS and incoming variable-length sites
    # independently from the recorded helper events.
    f=program.f
    for j,ins in program.ins.items():
        name=ins.callee
        if not name:
            continue
        row=ins.i
        for reg,width in effects(f.mode)[name].items():
            if width:
                continue
            ptr=outgoing(f,j,program.positions,reg)
            if ptr is None or ptr.delta is None:
                need(row.pc in sites,(row,ptr))
                continue
            if name=='rng' and reg==0:
                need(ptr.base in ('arg6','arg8'),row)
                continue
            if ptr.base=='stack':
                if name=='ch_clear' and immediate(f,program.steps,j,'rsi','esi'):
                    continue
                limit=LIMITS[f.name][name,row.src]
            else:
                need(ptr.base.startswith('arg') and ptr.delta==0,row)
                limit=0
            need(reg in (0,1) and row.pc not in program.audit,row)
            program.audit[row.pc]=(name,reg,ptr.base,ptr.delta,limit)
    program.transfer_sites.update(program.audit)

def bands(program,sites,extra_calls=None):
    f=program.f
    visited=set()
    grouped=defaultdict(set)
    program.tested=set()
    program.used=set()
    lengths(program,sites)
    aux=defaultdict(set)
    work=0
    inputs=0
    for case,env,lens in cases(program):
        inputs+=1
        watch={pc:r for pc,r in sites.items() if section(f,r)==env.stage}
        need(watch,(case,env.stage))
        sig=accepted(program,env)
        if sig:
            program.tested.add(sig)
        count,hits=program.explore(env,watch,limit=2500000 if f.name=='append' else 500000)
        work+=count
        if f.name=='append':
            lens={**lens,'arg1':lens['acc']}
        for pc,info in program.audit.items():
            service,reg,base,off,cap=info
            visited_widths=env.sizes[pc]
            if f.name=='ch_write':
                need(service=='memset' and not visited_widths,(f.name,pc))
                aux[pc,info,lens[base]].add(0)
                continue
            need(visited_widths,(f.name,pc,case,info))
            n=cap or lens[base]
            obj=Object(base,f'{service}.arg{reg}',off,n)
            lo,hi=permitted(program,obj)
            need(lo<=off and off+n<=hi,(obj,n))
            for w in visited_widths:
                need(0<w<=n,(f.name,pc,w,n))
                aux[pc,info,n].add(w)
                grouped[pc,obj,lo,hi,w].add(off)
        need({x[0] for x in env.transfers}==set(program.variable),(f.name,case,env.transfers))
        for tr in env.transfers:
            pc,line,service,base,offset,n,k=tr
            obj,args=caller(program,env,lens,tr)
            program.used.add((f.name,pc,args))
            lo,hi=permitted(program,obj)
            need(lo<=obj.start and obj.start+obj.size<=hi,(obj,lo,hi))
            if pc in sites:
                need(obj==target(f,sites[pc],lens) and (base,offset,n) in hits[pc],(obj,tr))
            else:
                grouped[pc,obj,lo,hi,n].add(offset)
        for pc,events in hits.items():
            obj=target(f,sites[pc],lens)
            lo,hi=permitted(program,obj)
            need(lo<=obj.start and obj.start+obj.size<=hi,(obj,lo,hi))
            for base,off,width in events:
                need(base==obj.base and width>0,(case,pc,base,width,obj))
                need(obj.start<=off and off+width<=obj.start+obj.size,(case,pc,off,width,obj))
                grouped[pc,obj,lo,hi,width].add(off)
                visited.add(pc)
    need(visited==set(sites),(f.name,'site never reached',set(sites)-visited))
    for (pc,info,bound),widths in sorted(aux.items()):
        service,reg,base,off,cap=info
        kind='limit' if cap else 'incoming' if min(widths)>0 else 'unreached'
        if extra_calls is not None:
            extra_calls.append('\t'.join(map(str,(f.mode,f.name,f'{pc:x}',service,reg,kind,
                        base,off,bound,','.join(map(str,sorted(widths)))))))
    print(f.name,'sites',len(sites),'cases',inputs,'steps',work,'bands',len(grouped))
    return [(pc,obj,lo,hi,min(starts),max(starts),width,len(starts))
            for (pc,obj,lo,hi,width),starts in sorted(grouped.items())]

def certificate(f,rows,table,sites):
    def row(pc,obj,lo,hi,first,last,width,k):
        table.append('\t'.join(map(str,(f.mode,f.name,f'{pc:x}',obj.base,obj.name,
                            lo,hi,obj.start,obj.start+obj.size,first,last,width,k,
                            'trace' if pc in sites else 'caller'))))
        bias=65536 if obj.base=='stack' else 0
        need(lo+bias>=0,lo)
        local='true' if bias else 'false'
        return (f'⟨{pc},{local},⟨{lo+bias},{hi+bias}⟩,⟨{obj.start+bias},{obj.start+obj.size+bias}⟩,'
                f'{first+bias},{last+bias},{width}⟩')
    n=f'{f.name}_{f.mode}'
    entries=',\n  '.join(row(*v) for v in rows)
    return f"""
def sites_{n} : List Band := [
  {entries}]
theorem bounds_{n} : Covers sites_{n} :=
  certificate (by decide +kernel)
#print axioms bounds_{n}
"""

def extra(program,rows,slices):
    f=program.f
    op=f.name
    n=f'{f.name}_{f.mode}'
    suffix=''
    if op=='collect':
        need(program.leaves==set(range(131)),program.leaves)
        need(program.edges=={(pc,k,delta,words)
                            for k in range(2,132)
                            for pc,delta,words in ((0x7bf,4*(k//2),k-k//2),(0x85b,0,k//2))},n)
        print('recursive transfers',len(program.edges),'distinct leaf offsets',len(program.leaves))
        edges=[]
        for pc,parent,delta,child in sorted(program.edges):
            slices.append(f'{f.mode}\t{pc:x}\t{parent}\t{delta}\t{child}')
            edges.append(f'⟨{pc},{parent},{delta},{child}⟩')
        contents=',\n  '.join(edges)
        suffix+=f"""
def edges_{n} : List Slice := [
  {contents}]
theorem leaf_{n} : SafeLeaves edges_{n} :=
  index_bounds (by decide +kernel)
#print axioms leaf_{n}
theorem recursive_{n} : Indexed edges_{n} :=
  checked_indices leaf_{n}
#print axioms recursive_{n}
"""
    if op=='ch_valid':
        need(program.validCounts=={(p.n,n) for p in profiles for n in range(1,p.n+1)},n)
        print('validation initialized prefixes',len(program.validCounts))
    if any(obj.base=='stack' for _,obj,*_ in rows):
        reserved={(0,8)}
        if f.slots:
            reserved.add((f.lo,f.hi-f.lo))
            suffix+=f"""
def frame_{n} : Layout :=
  {layout(f,program.steps)}
theorem extended_{n} : Extends frame_{n} sites_{n} :=
  extend bounds_{n} (by decide +kernel) (by decide +kernel)
#print axioms extended_{n}
"""
        if program.ctx and program.ctx.base=='stack':
            reserved.add((program.ctx.delta,effects(f.mode)['ch_init'][0]))
        for j in f.depth:
            d=f.depth[j]
            i=f.rows[j]
            if i.op=='push':
                reserved.add((-d-8,8))
            if i.op=='call':
                reserved.add((-65536,65536-d))
        areas=', '.join(span(a,b) for a,b in sorted(reserved))
        suffix+=f"""
def reserved_{n} : List Span := [{areas}]
theorem protected_{n} : PreservesReserved reserved_{n} sites_{n} :=
  protected_writes bounds_{n} (by decide +kernel)
#print axioms protected_{n}
"""
    return suffix


def route_certificate(mode,tested,used,table):
    symbols=sorted({caller for caller,pc,args in used})
    def triple(args):
        service,k,n=args
        return f'({SERVICES.index(service)},{k},{n})'
    approved=',\n  '.join(triple(a) for a in sorted(tested))
    requests=[]
    for symbol,pc,args in sorted(used):
        need(args in tested,(symbol,pc,args))
        index=symbols.index(symbol)
        requests.append(f'⟨{index},{pc},{triple(args)}⟩')
        table.append('\t'.join(map(str,(mode,index,symbol,f'{pc:x}',SERVICES.index(args[0]),*args))))
    invocations=',\n  '.join(requests)
    print('helpers',len(tested),'tested input pairs,',len(used),'distinct requests at',
          len({(n,pc) for n,pc,_ in used}),'call sites')
    return f"""
def tested_{mode} : List Shape := [
  {approved}]
def calls_{mode} : List Request := [
  {invocations}]
theorem routed_{mode} : Routed tested_{mode} calls_{mode} :=
  routes (by decide +kernel)
#print axioms routed_{mode}
"""


def read():
    old=(TRACE/'Ranges.tsv').read_text().splitlines()
    report=(TRACE/'Report.txt').read_text().splitlines()
    need(f'Ranges.tsv {len(old)-1} {sha((TRACE/"Ranges.tsv").read_bytes())}' in report,'site digest')
    todo={}
    for rec in csv.DictReader(old,delimiter='\t'):
        site=(int(rec['mode']),rec['symbol'],int(rec['pc'],16))
        need(site not in todo,site)
        todo[site]=rec
    return old,report,todo

def write(path,source):
    with path.open('x') as out:
        out.write(source)
    print(path.name,sha(path.read_bytes()))

def main(out):
    old,report,todo=read()
    table=['mode\tsymbol\tpc\tbase\tobject\twindow-lo\twindow-hi\tobject-lo\tobject-hi\t'
           'first-start\tlast-start\twidth\tstarts\tlist']
    covered=['mode\tsymbol\tpc\tclass\tstage\tbands\ttheorem']
    routes=['mode\tcaller-id\tcaller\tpc\tservice-id\tservice\tother-input\toutput-length']
    extra_calls=['mode\tsymbol\tpc\tcallee\toutput-arg\tkind\tbase\toffset\tcapacity\twidths']
    setup_table=['mode\ttag\twords\tbits\tsalt-bits\tpk\tsk\tct\tmessage\tp\torder\thalf\t'
                 'one\ttwo\trr\tfactor\tfactors']
    slices=['mode\tpc\tparent-count\tindex-pointer-byte-offset\tchild-count']
    for p in profiles:
        print('profile',p.tag,'n',p.n,'bits',p.bits,'salt',p.salt,'sizes',p.pk,p.sk,p.ct,p.msg)
    for mode in (32,16):
        abi(mode)
        print('CH_W',mode)
        source=f'import Widths\nnamespace {NS}\nset_option maxRecDepth 8192\nset_option maxHeartbeats 15000000\n'
        coverage=Counter()
        tested,used=set(),set()
        total=sum(w==mode for w,_,_ in todo)
        for unit,digest,code,funcs in objects(mode):
            match=f'{unit}.o {digest} text {code}'
            need(match in report,match)
            print(match)
            if unit=='field':
                init,bits,add=[Function(mode,unit,k,funcs[k]) for k in ('ch_init','ch_bits','ch_add')]
                source+=render(init,bits,add,digest,setup_table)
            for name,insns in funcs.items():
                f=Function(mode,unit,name,insns)
                sites={}
                for j in sorted(f.depth):
                    i=f.rows[j]
                    site=mode,name,i.pc
                    if site in todo:
                        rec=todo[site]
                        op=rec['operation'].split(' output ')[0]
                        need(op==i.op+' '+i.args and int(rec['C line'])==i.src,(i,rec))
                        sites[i.pc]=rec
                if not sites:
                    need(all(i.args not in SERVICES for i in insns if i.op in ('call','tail')),name)
                    continue
                if name=='ch_clear':
                    rows=[]
                    verify_clear(f,sites)
                    print('ch_clear sites 1 direct loop proof clear_bounds')
                else:
                    program=Program(f)
                    if name=='ch_write':
                        verify_write(f)
                    rows=bands(program,sites,extra_calls)
                    tested.update(program.tested)
                    used.update(program.used)
                    source+=certificate(f,rows,table,sites)
                    source+=extra(program,rows,slices)
                for pc,rec in sites.items():
                    coverage[rec['class']]+=1
                    theorem='clear_bounds' if name=='ch_clear' else f'bounds_{name}_{mode}'
                    covered.append('\t'.join(map(str,(mode,name,f'{pc:x}',rec['class'],
                        section(f,rec) or 'entry',sum(v[0]==pc for v in rows),theorem))))
                    del todo[mode,name,pc]
        aux={tuple(tokens[1:3]):tokens[5] for entry in extra_calls[1:]
             if (tokens:=entry.split('\t'))[0]==str(mode)}
        counts=Counter(aux.values())
        need(counts=={'limit':23,'incoming':14,'unreached':1},counts)
        print('additional helper sites',' '.join(k+'='+str(n) for k,n in sorted(counts.items())))
        source+=route_certificate(mode,tested,used,routes)
        source+=f'end {NS}\n'
        write(out/f'Ranges{mode}.lean',source)
        print('coverage',' '.join(k+'='+str(n) for k,n in sorted(coverage.items())))
        print('covered',sum(coverage.values()),'of',total,'remaining',total-sum(coverage.values()))
    need(not todo,todo)
    write(out/'HelperBounds.tsv','\n'.join(extra_calls)+'\n')
    write(out/'Setup.tsv','\n'.join(setup_table)+'\n')
    write(out/'Coverage.tsv','\n'.join(covered)+'\n')
    write(out/'Transfers.tsv','\n'.join(routes)+'\n')
    write(out/'Slices.tsv','\n'.join(slices)+'\n')
    write(out/'Bands.tsv','\n'.join(table)+'\n')
    write(out/'Remaining.tsv','\n'.join([old[0]]+['\t'.join(rec.values()) for rec in todo.values()])+'\n')

if __name__=='__main__':
    main(Path(sys.argv[1]))
