"""Replay extracted C90 fixtures and the serial CBMC source obligations."""
import hashlib
import math
import os
from pathlib import Path
import random
import re
import runpy
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
COMMON_SCRIPT = HERE.parent / 'limbs' / 'check-c.py'
TOOLS = runpy.run_path(str(COMMON_SCRIPT))
LIB = TOOLS['LIB']
PROFILES = (
    (0, 5, 7, 1, 2, 4),
    (128, 379, 701, 65, 130, 250),
    (192, 569, 607, 97, 194, 374),
    (256, 739, 911, 129, 258, 498),
)


def stage(work, report):
    files = [LIB / name for name in ('field.c', 'internal.h', 'chord.h', 'chord.c')]
    files += [COMMON_SCRIPT, HERE / 'extract.py', HERE / 'fixtures.c',
              HERE / 'cuts.c', HERE / 'check-c.py']
    with (report / 'sources.sha256').open('w') as stream:
        for path in files:
            data = path.read_bytes()
            if path != COMMON_SCRIPT:
                (work / path.name).write_bytes(data)
            print(hashlib.sha256(data).hexdigest(), ' ' + os.path.relpath(path, HERE), file=stream)


def reference(p, top, last, m, n):
    primes = [x for x in range(3, top+1, 2)
              if all(x % y for y in range(3, math.isqrt(x)+1, 2))]
    base = 2 * math.prod(primes) * last
    rng = random.Random(10000*p+n)
    limit = 256**n
    data = bytearray()
    expected = bytearray()
    truncated = 0
    noncanonical = 0
    values = [
        (0, 0), (0, base-1), (base-1, base-1), (base, 0),
        (0, base), (limit-1, 256**m-1),
        (limit-1, base-1), (limit-1, 0), divmod(limit-1, base), divmod(limit, base),
    ]
    while len(values) < 128:
        if len(values) % 8 == 0:
            values.append((rng.randrange(limit), rng.randrange(base, 256**m)))
        elif len(values) % 2:
            values.append(divmod(rng.randrange(limit), base))
        else:
            values.append((rng.randrange(limit), rng.randrange(base)))
    for a, v in values:
        data.extend(a.to_bytes(n, 'big'))
        data.extend(v.to_bytes(m, 'big'))
        t = a*base+v
        truncated += t >= limit
        noncanonical += v >= base
        z = t % limit
        expected.extend(z.to_bytes(n, 'big'))
        for x in (z, a):
            q, r = divmod(x, base)
            expected.extend(q.to_bytes(n, 'big'))
            expected.extend(r.to_bytes(m, 'big'))
    return data, expected, truncated, noncanonical


def native(report):
    with (report / 'native.txt').open('w') as log:
        subprocess.run([TOOLS['CC'], '--version'], stdout=log, check=True)
        subprocess.run([sys.executable, '-IBS', 'extract.py'], stdout=log, check=True)
        print('limb_bits  profile  m  n  records  wraps  digits_ge_base  SHA256 of verified output',
              file=log, flush=True)
        for bits, mode in [(32, '-UCH_SMALL'), (16, '-DCH_SMALL')]:
            cmd = [TOOLS['CC'], *TOOLS['CFLAGS'], mode, '-DCH_TEST_TINY',
                   'fixtures.c', '-o', 'fixtures']
            subprocess.run(cmd, check=True)
            for p, top, last, m, msg, ct in PROFILES:
                for which, n in enumerate((msg, ct)):
                    inputs, expected, wraps, outside = reference(p, top, last, m, n)
                    actual = subprocess.run(
                        ['./fixtures', str(p), str(which)], check=True,
                        input=inputs, stdout=subprocess.PIPE,
                    ).stdout
                    if actual != expected:
                        raise SystemExit(f'Native disagreement at {bits} bits, profile {p}, n={n}')
                    print(bits, p, m, n, 128, wraps, outside, hashlib.sha256(actual).hexdigest(),
                          file=log, flush=True)


def cases():
    for _, _, _, m, msg, ct in PROFILES:
        for n in (msg, ct):
            yield 'setup', 'sat', m, n, 510
            yield 'finish', 'sat', m, n, 510
    for name in ('multiply', 'propagate', 'bit', 'slot'):
        yield name, 'z3', None, None, 70
    yield 'byte', 'sat', None, None, 70
    yield 'inject', 'sat', None, None, 70
    yield 'clear', 'sat', None, None, 140


def verify(report):
    with ((report / 'properties.txt').open('w') as log,
          (report / 'checks.tsv').open('w') as table):
        print('ABI\tfunction\tsolver\tm\tn\tunwind\tproperties\tresult', file=table)
        for command in ([TOOLS['CBMC'], '--version'], ['z3', '--version']):
            subprocess.run(command, check=True, stdout=log)
        for model, abi, _ in TOOLS['MODELS']:
            args = list(abi)
            if model == 'ILP32' and os.environ.get('I386_HEADERS'):
                args += ['-I' + os.environ['I386_HEADERS'], '-I/usr/include/x86_64-linux-gnu']
            for name, solver, m, n, unwind in cases():
                tag = '\t'.join([model, name, solver, str(m or '*'), str(n or '*'), str(unwind)])
                print(tag, flush=True)
                cmd = ['timeout', '-k', '15', str(TOOLS['TIMEOUT']), TOOLS['CBMC'],
                       *args, *TOOLS['COMMON'], '-I.', 'cuts.c',
                       '--function', name + '_case', '--unwind', str(unwind)]
                if n is not None:
                    cmd += [f'-DDIGIT={m}', f'-DBYTES={n}']
                if solver == 'z3':
                    cmd += ['--z3']
                output = subprocess.run(
                    cmd, stderr=subprocess.STDOUT, stdout=subprocess.PIPE,
                    stdin=subprocess.DEVNULL, text=True, preexec_fn=TOOLS['limit'],
                )
                print('\n###', tag, file=log)
                print(output.stdout, end='', file=log, flush=True)
                count = re.search(r'^\*\* 0 of (\d+) failed\b', output.stdout, re.M)
                ok = (output.returncode == 0 and count and int(count[1]) > 0 and
                      'VERIFICATION SUCCESSFUL' in output.stdout.splitlines())
                print(tag, count[1] if count else '-', 'PASS' if ok else 'INCOMPLETE',
                      sep='\t', file=table, flush=True)
                if not ok:
                    raise SystemExit('Incomplete CBMC check: ' + tag + '\n' + output.stdout[-1600:])


def main():
    if len(sys.argv) not in (2, 3) or (len(sys.argv) == 3 and sys.argv[2] != '--native-only'):
        raise SystemExit('Usage: python3 -IBS check-c.py OUTPUT_DIRECTORY [--native-only]')
    report = Path(sys.argv[1]).resolve()
    report.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        stage(work, report)
        os.chdir(work)
        native(report)
        if len(sys.argv) == 2:
            verify(report)


if __name__ == '__main__':
    main()
