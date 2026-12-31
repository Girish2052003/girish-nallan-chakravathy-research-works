"""Replay the ch_init cutpoint and the repeated-doubling alias checks."""
import hashlib
import math
import os
from pathlib import Path
import re
import runpy
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
TOOLS = runpy.run_path(str(HERE / 'check-c.py'))
LIB = TOOLS['LIB']
PROFILES = (0, 128, 192, 256)


def stage(work, report):
    files = [LIB / name for name in ('field.c', 'internal.h', 'chord.h')]
    files += [HERE / name for name in (
        'init.c', 'check-init.py', 'check-c.py', 'extract.py', 'Schedules.lean',
    )]
    files.append(LIB.parent / 'assurance' / 'fields' / 'Certificates.lean')
    with (report / 'init.sha256').open('w') as stream:
        for path in files:
            data = path.read_bytes()
            (work / path.name).write_bytes(data)
            print(hashlib.sha256(data).hexdigest(), ' ' + os.path.relpath(path, HERE), file=stream)


def fragments(log):
    # Also verifies the source digest and emits the original LOW macro.
    subprocess.run([sys.executable, '-IBS', 'extract.py'], stdout=log, check=True)
    source = Path('field.c').read_bytes()
    signature = b'int ch_init(ch_ctx *c, unsigned profile)\n{\n'
    start = source.index(signature) + len(signature)
    cut = source.index(b'    for (i = 0; i < c->words * CH_W; ++i)\n', start)
    end = source.index(b'\n}\n', cut) + 1
    for name, body in [('prelude', source[start:cut]), ('doublings', source[cut:end])]:
        Path(name + '.inc').write_bytes(body)
        print(name, hashlib.sha256(body).hexdigest(), file=log, flush=True)


def presets(profile, bits):
    lean = Path('Schedules.lean').read_text()
    expected = re.findall(
        rf'^theorem profile{profile}_{bits} : Profile \(2\^{bits}\) (\d+) (\d+) (\d+)\n'
        r' (0x[\da-f]+)\n (0x[\da-f]+)\n (0x[\da-f]+)\n', lean, re.M)
    if len(expected) != 1:
        raise SystemExit('Missing or ambiguous profile literal')
    n, cap, f, p, one, rr = [int(x, 0) for x in expected[0]]
    if profile:
        cert = Path('Certificates.lean').read_text()
        top, last = re.findall(
            rf'^def factors{profile} := through(\d+) \+\+ \[(\d+)\]$', cert, re.M)[0]
        body = re.findall(rf'^def through{top} : List Nat := \[([0-9, ]+)\]$', cert, re.M)[0]
        factors = [int(x) for x in body.split(',')] + [int(last)]
    else:
        factors = [3, 5, 7]
    radix = 1 << (n * bits)
    if (p != 4 * math.prod(factors) - 1 or 4 * p >= radix or
            one != radix % p or rr != radix * radix % p or (p * f + 1) % (1 << bits)):
        raise SystemExit('Inconsistent Lean field or Montgomery literals')
    constants = {
        'PROFILE': profile, 'LIMB_BITS': bits, 'CAPACITY': cap, 'WORDS': n,
        'FACTOR': f, 'FACTORS': len(factors),
        'SALT': 4 * profile + 1 - len(factors) if profile else 8,
    }
    with Path('presets.inc').open('w') as out:
        for name, value in constants.items():
            print(f'#define {name} {value}UL', file=out)
        print('static const unsigned primes[] = {' +
              ','.join(map(str, factors)) + '};', file=out)
        for name, value in [
            ('modulus', p), ('order', p+1), ('half', (p+1)//2),
            ('one', one), ('two', (2*one) % p), ('rr', rr),
        ]:
            if value >= 1 << (cap*bits):
                raise SystemExit('Context constant exceeds capacity')
            digits = [(value >> (i*bits)) % (1 << bits) for i in range(cap)]
            text = ','.join(f'{d}UL' for d in digits)
            print('static const ch_num ' + name + ' = {{' + text + '}};', file=out)


def flags(p):
    return ['-DCH_TEST_TINY'] if p == 0 else []


def native(report):
    with (report / 'init-native.txt').open('w') as log:
        fragments(log)
        for w, flag in [(32, '-UCH_SMALL'), (16, '-DCH_SMALL')]:
            for p in PROFILES:
                presets(p, w)
                cmd = [TOOLS['CC'], *TOOLS['CFLAGS'], '-DNATIVE', flag, *flags(p),
                       'init.c', '-o', 'init']
                subprocess.run(cmd, check=True)
                subprocess.run(['./init'], stdout=log, check=True)


def verify(report):
    with ((report / 'init-properties.txt').open('w') as log,
          (report / 'init.tsv').open('w') as table):
        print('ABI\tprofile\tfunction\tsolver\tunwind\tproperties\tresult', file=table)
        for model, abi, counts in TOOLS['MODELS']:
            args = list(abi)
            if model == 'ILP32' and os.environ.get('I386_HEADERS'):
                args += ['-I' + os.environ['I386_HEADERS'], '-I/usr/include/x86_64-linux-gnu']
            for p in PROFILES:
                presets(p, 32 if counts[-1] == 33 else 16)
                for name, solver, unwind in [('prelude', 'sat', '372'), ('doubles', 'z3', '70')]:
                    tag = '\t'.join([model, str(p), name, solver, unwind])
                    print(tag, flush=True)
                    cmd = ['timeout', '-k', '15', str(TOOLS['TIMEOUT']), TOOLS['CBMC'],
                           *args, *TOOLS['COMMON'], *flags(p), '-I.', 'init.c',
                           '--function', name + '_case', '--unwind', unwind]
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
        raise SystemExit('Usage: python3 -IBS check-init.py OUTPUT_DIRECTORY [--native-only]')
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
