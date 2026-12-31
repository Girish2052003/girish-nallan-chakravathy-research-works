"""Instrument the reviewed action.c to recover each KAT's deterministic slot observations."""
from pathlib import Path
import argparse
import hashlib
import os
import re
import subprocess
import tempfile

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]

def probe():
    source=(ROOT/'action.c').read_bytes()
    if hashlib.sha256(source).hexdigest()!='90ff4fdc880db30b51f6a26bce043ac03bc1ec96597378b8704c8dd20de46daf':
        raise ValueError('review the probes after action source changes')
    s=source.decode()
    s='#include <stdio.h>\n#include <assert.h>\nstatic unsigned ready;\n'+s
    def inject(before,after):
        nonlocal s
        if s.count(before)!=1:
            raise ValueError(before)
        s=s.replace(before,after)
    s,n=re.subn(r'\(void\)(multiple\(.*?\));',r'assert(\1);',s)
    if n!=3:
        raise ValueError('expected three intermediate multiplications')
    inject('    tmp = p[0];', '''    assert(!ch_zero(&p[0].x) && !ch_zero(&p[1].x));
    assert(!ch_zero(&p[0].z) && ch_leg(c, &t) != 0);
    tmp = p[0];''')
    inject('    ch_select(&f->n, &candidate.n, used);','''    ready = !ch_zero(&kernel.z) && !ch_zero(&kernel.x) && !ch_zero(&candidate.d);
    assert(used == (unsigned)(ready && e != 0));
    ch_select(&f->n, &candidate.n, used);''')
    inject('    step = 0;', '''    fprintf(stderr, "begin %u", c->profile);
    for (i = 0; i < c->n; ++i) fprintf(stderr, " %d", (int)e[i]);
    fprintf(stderr, "\\n");
    step = 0;''')
    inject('        stop = prefix_count(c->n, round);','''        stop = prefix_count(c->n, round);
        fprintf(stderr, "round %u ", round);''')
    inject('                slot(c, &w.f, w.p, &k, c->primes[i], &w.rem[i]);',
           '''                slot(c, &w.f, w.p, &k, c->primes[i], &w.rem[i]);
                fprintf(stderr, "%u", ready);''')
    inject('            ok &= (unsigned)finish_curve(c, &w.current, &w.f);\n        }',
           '''            ok &= (unsigned)finish_curve(c, &w.current, &w.f);
            assert(ok == 1);
        }
        fprintf(stderr, "\\n");''')
    inject('    *out = w.current;', '''    fprintf(stderr, "end %u %u\\n", step, ok);
    *out = w.current;''')
    return s

def run(profile):
    assert profile in ('128','192','256')
    with tempfile.TemporaryDirectory() as tmp:
        path=Path(tmp)/'record.c'
        path.write_text(probe())
        exe=Path(tmp)/'run'
        cmd=[os.environ.get('CC','cc'),'-std=c90','-O3','-pedantic-errors','-Wall','-Wextra','-Werror','-DCH_TEST_TINY',
             '-I',str(ROOT),str(path),'field.c','point.c','shake.c','chord.c','tests/kat.c','-o',str(exe)]
        subprocess.run(cmd,cwd=ROOT,check=True)
        proof=subprocess.run([str(exe),profile],stderr=subprocess.PIPE, text=True)
        if proof.returncode:
            raise RuntimeError(proof.stderr[-400:])
        if proof.stderr.count('begin ')!=11 or proof.stderr.count('end ')!=11:
            raise ValueError('action count')
        return proof.stderr

if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--record',action='store_true',help='write new records instead of comparing')
    parser.add_argument('profiles',nargs='*')
    args=parser.parse_args()
    for profile in args.profiles or ['128','192','256']:
        if profile not in ('128','192','256'):
            parser.error('expected 128, 192, or 256')
        data=run(profile).encode('ascii')
        filename=HERE/(profile+'.txt')
        if args.record:
            filename.write_bytes(data)
        elif filename.read_bytes()!=data:
            raise SystemExit('visit record mismatch for profile '+profile)
        print(profile,'action records',hashlib.sha256(data).hexdigest(),flush=True)
