"""Generate concrete dependency and spill proof obligations for Lean."""
from collections import defaultdict
from capture import HERE, UNITS, need
from depend import SIG, PRIV, REG, parameters, classify

SYMBOLS=sorted(SIG)
ORDINAL={name:k+1 for k,name in enumerate(SYMBOLS)}

def signature():
    need(REG['rsp']==7<<21,'RSP slices')
    masks=[0]+[parameters(name)|REG['rsp'] for name in SYMBOLS]
    return ('import Nested\nnamespace Chord.C90.Trace\n'
            'def buildSignature (n : Nat) : Nat :=\n'
            f'  [{",".join(map(str,masks))}].getD n 0\n'+FOOTER)

def library(mode):
    imports=''.join(f'import Build{mode}{unit.capitalize()}\n' for unit in UNITS)
    bodies=',\n  '.join(f'{name}_{mode}_body' for name in SYMBOLS)
    return imports+f"""
namespace Chord.C90.Trace
private def absent : Body buildSignature := ⟨0,[],rfl,rfl⟩
def code{mode} (n : Nat) : Body buildSignature :=
  [absent,
  {bodies}].getD n absent
def library{mode} : Library := ⟨buildSignature,code{mode}⟩
theorem nested_{mode} : NestedAgreement library{mode} := nested_trace _
#print axioms nested_{mode}
"""+FOOTER

def contracts():
    rows=defaultdict(dict)
    header='mode\tsite\tclass\tC line\toperation\tGCC note'
    head,*entries=(HERE/'Inputs.tsv').read_text().splitlines()
    need(head==header,head)
    for line in entries:
        mode,source,kind,c,operation,note=line.split('\t')
        symbol=source.split('@')[0]
        need(mode in ('16','32') and symbol in SIG,line)
        need(kind in ('provider-status','destination','initialization','validation',
            'ciphertext','recipient-key','bound-byte','public-scalar','rotation',
            'prime','profile'),line)
        key=(int(mode),symbol)
        need(source not in rows[key],line)
        rows[key][source]=(kind,int(c),operation,note)
    return rows

def analyze(f,review):
    cold,_,origins=classify(f)
    need(set(origins)==set(review),(f.name,'changed assumptions',set(origins)^set(review)))
    sites={e.origin:s.i for s in cold.values() for e in s.effects if e.origin}
    for source,(category,c,op,note) in review.items():
        i=sites[source]
        need(source.endswith((':memory',':provider-zero')) or ':result-' in source,source)
        need((i.src,i.op+' '+i.args,i.note or '-')==(c,op,note),source)
    # The second run assumes public data only at the explicit reviewed sites.
    steps,states,remaining=classify(f,public=set(review))
    need(not remaining,(f.name,remaining))
    universe=(1<<(PRIV+len(f.slots)))-1
    known={j:universe^sum(st) for j,st in states.items()}
    need(known[0]==parameters(f.name)|REG['rsp'],f.name)
    arcs=[]
    for j in sorted(steps):
        s=steps[j]
        reads=produces=0
        for e in s.effects:
            if (not e.origin or e.origin in review) and not (e.reads & ~known[j]):
                produces|=e.dest
                reads|=e.reads
        need(not s.observed & ~known[j],s.i)
        out=(known[j] & ~s.kills)|produces
        for k in f.succ[j] or [None]:
            if k is None:
                # The final instruction (RET or tail transfer) is observed too.
                need(s.i.op in ('ret','tail') and s.i.pc<0x100000,s.i)
                dest,required=0x100000+s.i.pc,0
            else:
                dest,required=f.rows[k].pc,known[k]
            need(not required & ~out,(s.i,dest))
            target=ORDINAL.get(s.call,0)
            if target:
                need(not (parameters(s.call)|REG['rsp']) & ~s.observed,s.i)
            arcs.append((s.i.pc,known[j],dest,required,s.observed,reads,s.kills,produces,
                         target,'true' if s.i.op=='tail' else 'false'))
    return steps,arcs

def span(off,w):
    bias=65536
    need(-bias<=off<off+w<=bias,(off,w))
    return f'⟨{bias+off},{bias+off+w}⟩'

def layout(f,steps):
    zone=span(f.lo,f.hi-f.lo)
    cells=[f'⟨{span(off,w)},{PRIV+k}⟩' for k,(off,w) in enumerate(f.slots)]
    ordinary={span(f.hi,65536-f.hi)}
    for _,kind,off,w in f.boundaries:
        if kind=='call':
            ordinary.add(span(-65536,65536+off))
        else:
            ordinary.add(span(off,w))
    writes=[]
    for j in sorted(steps):
        s=steps[j]
        if s.i.spill and s.store:
            a=f.access[j]
            writes.append(f'⟨{span(a.offset,a.width)},{s.kills}⟩')
    return f'⟨{zone},\n [{",".join(cells)}],\n [{",".join(sorted(ordinary))}],\n [{",".join(writes)}]⟩'

HEADER="""import SpillLayout
import BuildABI
namespace Chord.C90.Trace
set_option maxRecDepth 16384
set_option maxHeartbeats 30000000
private def edge (p u q v observe reads kills produces callee : Nat) (tail : Bool) : Arc :=
  ⟨⟨p,u⟩,⟨q,v⟩,observe,reads,kills,produces,callee,tail⟩
"""

def generate(f,steps,arcs):
    stem=f'{f.name}_{f.mode}'
    # Small chunks keep kernel reduction linear enough on large CFGs.
    # Appending preserves checked edges, including edges between chunks.
    code=""
    names=[]
    for j in range(0,len(arcs),64):
        name=f'{stem}_part{len(names)}'
        names.append(name)
        part=arcs[j:j+64]
        entries=',\n '.join('edge '+' '.join(str(n) for n in row) for row in part)
        code+=f"""
private def {name} : List Arc := [
 {entries}]
private theorem {name}_ok : {name}.all valid = true := by decide +kernel
private theorem {name}_links : {name}.all (linked buildSignature) = true := by decide +kernel
"""
    proof=names[0]+'_ok'
    links=names[0]+'_links'
    for name in names[1:]:
        proof=f'checked_append ({proof}) {name}_ok'
        links=f'links_append ({links}) {name}_links'
    code+=f"""
def {stem}_graph : List Arc := {" ++ ".join(names)}
def {stem}_body : Body buildSignature :=
  ⟨{arcs[0][0]},{stem}_graph,({proof}),({links})⟩
theorem {stem}_trace : Safe {stem}_graph ∧ Compares {stem}_graph :=
  checked_trace {stem}_body.checked
#print axioms {stem}_trace
"""
    if f.slots:
        code+=f"""
def {stem}_frame : Layout :=
 {layout(f,steps)}
theorem {stem}_spills : ProtectedLayout {stem}_frame := certifyLayout (by decide +kernel)
#print axioms {stem}_spills
"""
    return code

FOOTER="end Chord.C90.Trace\n"

def guard(stem,off,w,others):
    """Treat the entire protected zone as a single byte range."""
    zone=span(off,w)
    ranges=', '.join(span(o,width) for o,width in sorted(others))
    return f"""
def {stem}_regions : Layout :=
  ⟨{zone},[⟨{zone},0⟩],[{ranges}],[]⟩
theorem {stem}_stable : ProtectedLayout {stem}_regions :=
  certifyLayout (by decide +kernel)
#print axioms {stem}_stable
"""

def regions(f,c,frame):
    from provenance import API, effects
    stem=f'{f.name}_{f.mode}'
    code=''
    if f.slots:
        # Exact effective addresses plus classified fixed helper outputs.
        code+=guard(stem+'_ordinary',f.lo,f.hi-f.lo,frame)
    if f.name in API:
        # After the successful initialization. All fixed compiler spill
        # stores are outside the context as well as ordinary destinations.
        context=(c.delta,effects(f.mode)['ch_init'][0])
        need(context in frame,context)
        ordinary=(frame-{context})|set(f.slots)
        for pc,kind,off,w in f.boundaries:
            if kind=='call':
                ordinary.add((-65536,65536+off))
            if kind=='push':
                ordinary.add((off,w))
        code+=guard(stem+'_context',*context,ordinary)
    return code
