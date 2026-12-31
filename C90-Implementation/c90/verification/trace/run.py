"""Rebuild both default library object sets and generate Lean certificates."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
import argparse
from collections import Counter
import subprocess
from capture import C90, FLAGS, HERE, ENV, tool, sha, need, objects
from certify import HEADER, FOOTER, contracts, analyze, generate
from depend import SIG, EXTERN
from frame import Function
from fixtures import tests
from certify import regions, library, signature
from provenance import inspect

def abi(mode):
    source='''
#include "internal.h"
#include <stddef.h>
#define CHECK(field, n) typedef char validate_##field[offsetof(ch_ctx,field)==(n) ? 1 : -1]
CHECK(n,0);
CHECK(primes,4);
CHECK(words,0x210);
CHECK(profile,0x214);
CHECK(salt_bits,0x218);
CHECK(sizes,0x220);
CHECK(p,0x240);
typedef char fixed_sizes[sizeof(ch_num)==(CH_W==32 ? 132U : 130U) &&
    sizeof(ch_ctx)==(CH_W==32 ? 1376U : 1360U) &&
    offsetof(ch_ctx,half)==0x240+2*sizeof(ch_num) && sizeof(unsigned long)==8 &&
    CH_PK_MAX==129 && CH_M_MAX==258 && CH_CT_MAX==498 && CH_G_MAX==178 &&
    CH_SK_MAX==66 && CH_KEY_BYTES==32 && CH_MAX_N==131 ? 1 : -1];
typedef char data_model[sizeof(unsigned)==4 && sizeof(size_t)==8 &&
    sizeof(void *)==8 && sizeof(ch_word)*8==CH_W && CH_W==WIDTH ? 1 : -1];
typedef char fields[offsetof(ch_sizes,pk_bytes)==0 && offsetof(ch_sizes,sk_bytes)==8 &&
    offsetof(ch_sizes,ct_bytes)==16 && offsetof(ch_sizes,m_bytes)==24 ? 1 : -1];
'''
    extra=['-DCH_SMALL'] if mode==16 else []
    subprocess.run(['gcc',*FLAGS,*extra,'-DWIDTH='+str(mode),'-x','c','-fsyntax-only','-'],
                   cwd=C90,env=ENV,check=True,input=source,text=True)

def match_sampler(f):
    r=f.rows
    j=next(j for j,i in enumerate(r) if i.pc==0x111f)
    def check(k,op,arg):
        need((r[k].op,r[k].args)==(op,arg),r[k])
    check(j-1,'call','append')
    check(j,'movzx','r9d,BYTE PTR [rsp+0x170]')
    k=j+1
    join=k+16
    entry={join-1}
    for t in (127,63,31,15,7,3,1):
        check(k,'cmp',f'r9d,{t:#x}')
        need(r[k+1].op=='ja' and f.succ[k+1][1]==k+2,r[k+1])
        taken=f.succ[k+1][0]
        check(taken,'mov',f'r9d,{2*t+1:#x}')
        check(taken+1,'jmp',f'{r[join].pc:x}')
        need(f.pred[taken]=={k+1} and f.pred[taken+1]=={taken},r[taken])
        entry.add(taken+1)
        k+=2
    check(k,'sbb','r9d,r9d')
    check(k+1,'add','r9d,0x1')
    need(f.pred[join]==entry and all(f.pred[t]=={t-1} for t in range(j,join)),f.name)
    print(f'mask slice {r[j].pc:x}..{r[join].pc:x} 7 thresholds, 8 exits to common join')

COLUMNS=('sites','padding','arcs','branch','address','stack','count','target','call',
         'stack-argument','shift','divide','bit-scan','bit-index','slots','spill-stores',
         'spill-refs','overlap','frame-checks','assumptions')

def metrics(f,steps,arcs,inputs):
    result=Counter(sites=len(steps),padding=len(f.rows)-len(steps),
                   arcs=len(arcs),slots=len(f.slots),assumptions=len(inputs))
    result['frame-checks']=len(f.boundaries)
    for s in steps.values():
        result.update(s.watch.keys())
        result['spill-stores']+=int(s.i.spill and s.store)
        result['spill-refs']+=int(s.i.spill)
        result['overlap']+=sum(e.origin.endswith(':overlap') for e in s.effects)
    need(result['bit-scan']==f.guarded_scans and result['target']==len(f.provider_tests),f.name)
    need(set(result)<=set(COLUMNS),result.keys())
    return result

def format_counts(counts):
    return ' '.join(str(counts[k]) for k in COLUMNS)

def build(mode,review,directory,obligations):
    print()
    print('CH_W',mode,'flags',' '.join(FLAGS+(['-DCH_SMALL'] if mode==16 else [])))
    abi(mode)
    seen=set()
    calls=Counter()
    totals=Counter()
    premises=Counter()
    layouts=0
    pointers=Counter()
    memory='import Footprints\nnamespace Chord.C90.Trace\n'
    bounds=[]
    for unit,digest,code,funcs in objects(mode):
        print(unit+'.o',digest,'text',code)
        print('symbol',*COLUMNS,'frame-depth spill-zone')
        source=HEADER
        for symbol,rows in funcs.items():
            need(symbol in SIG and symbol not in seen,symbol)
            seen.add(symbol)
            f=Function(mode,unit,symbol,rows)
            inputs=review.pop((mode,symbol),{})
            steps,arcs=analyze(f,inputs)
            locations,ctx,frame=inspect(f,steps,inputs,obligations,bounds)
            memory+=regions(f,ctx,frame)
            pointers.update(locations)
            counts=metrics(f,steps,arcs,inputs)
            totals.update(counts)
            premises.update(k for k,_,_,_ in inputs.values())
            calls.update(s.call for s in steps.values() if s.call)
            layouts+=int(bool(f.slots))
            limits=f'[{f.lo},{f.hi})' if f.slots else '-'
            print(symbol,format_counts(counts),f.frame,limits)
            if symbol=='ch_encaps':
                match_sampler(f)
            source+=generate(f,steps,arcs)
        name='Build'+str(mode)+unit.capitalize()+'.lean'
        target=directory/name
        with target.open('x') as out:
            out.write(source+FOOTER)
        print('generated',name,sha(target.read_bytes()))
    need(set(SIG)==seen,('missing symbols',set(SIG)-seen))
    need(set(calls)-seen==set(EXTERN),calls)
    extra=directory/f'Build{mode}Memory.lean'
    with extra.open('x') as out:
        out.write(memory+'\n'.join(bounds)+FOOTER)
    print('generated',extra.name,sha(extra.read_bytes()))
    nested=directory/f'Build{mode}Library.lean'
    with nested.open('x') as out:
        out.write(library(mode))
    print('generated',nested.name,sha(nested.read_bytes()))
    print('functions',len(seen),'layouts',layouts)
    print('locations',' '.join(f'{k}={n}' for k,n in sorted(pointers.items())))
    print('counts',*COLUMNS)
    print('total',format_counts(totals))
    print('sources',' '.join(f'{k}={n}' for k,n in sorted(premises.items())))
    print('external',' '.join(f'{k}={calls[k]}' for k in sorted(EXTERN)))
    print('internal transfers',sum(calls[k] for k in seen))
    print('unresolved observation dependencies after site contracts 0')

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('out',type=Path,help='existing temporary directory for generated Lean proofs')
    args=parser.parse_args()
    print('Conditional object trace analysis')
    for exe in ('gcc','objdump','nm'):
        print(tool(exe,'--version').splitlines()[0])
    print(tool('gcc','-dumpmachine').strip())
    print('Inputs.tsv',sha((HERE/'Inputs.tsv').read_bytes()))
    print('synthetic regression checks',tests())
    sig=args.out/'BuildABI.lean'
    with sig.open('x') as out:
        out.write(signature())
    print('generated',sig.name,sha(sig.read_bytes()))
    review=contracts()
    obligations=['mode\tsymbol\tpc\tclass\tbase\tC line\toperation\tnote']
    for mode in (32,16):
        build(mode,review,args.out,obligations)
    pending=args.out/'Ranges.tsv'
    with pending.open('x') as out:
        out.write('\n'.join(obligations)+'\n')
    print('Ranges.tsv',len(obligations)-1,sha(pending.read_bytes()))
    need(not review,review)

if __name__=='__main__':
    main()
