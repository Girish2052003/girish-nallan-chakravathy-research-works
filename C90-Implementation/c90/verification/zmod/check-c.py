"""Verify the composition that connects the arithmetic with chord.c."""
from pathlib import Path
import hashlib
import os
import re
import runpy
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
COMMON_SCRIPT = HERE.parent / 'limbs' / 'check-c.py'
TOOLS = runpy.run_path(str(COMMON_SCRIPT))
LIB = TOOLS['LIB']


def stage(work, report):
    files = [LIB / name for name in ('field.c', 'internal.h', 'chord.h', 'chord.c')]
    files += [COMMON_SCRIPT, HERE / 'pad.c', HERE / 'check-c.py']
    with (report / 'sources.sha256').open('w') as stream:
        for path in files:
            data = path.read_bytes()
            if path != COMMON_SCRIPT:
                (work / path.name).write_bytes(data)
            print(hashlib.sha256(data).hexdigest(), ' ' + os.path.relpath(path, HERE), file=stream)


def fragments(log):
    field = Path('field.c').read_bytes()
    chord = Path('chord.c').read_bytes()
    if (hashlib.sha256(field).hexdigest() !=
            '2c40dcc810324e0199013f380714a99d74b7fe93c283ff9a6304f490ea0bf222' or
            hashlib.sha256(chord).hexdigest() !=
            '9f93b2c32f81c5eb263b1af7f0d70aa7b91f7bfd762366ea8c8aa44b5ba9411c'):
        raise SystemExit('Review field.c and chord.c before changing source digests')
    for name, source, start, end in (
            ('wrappers', field, b'void ch_sqr(', b'/* Exponents here'),
            ('pair', chord, b'typedef struct { ch_num x, y;', b'static void output('),
            ('fold', chord, b'static void fold(', b'static int base_action('),
            ('translate', chord, b'static void translate(', b'static int apply_pad('),
            ('apply', chord, b'static int apply_pad(', b'static void hash(')):
        first = source.index(start)
        last = source.index(end, first)
        body = source[first:last]
        Path(name + '.inc').write_bytes(body)
        print(name, hashlib.sha256(body).hexdigest(), file=log, flush=True)


def native(report):
    with (report / 'native.txt').open('w') as log:
        fragments(log)
        for flag in ['-UCH_SMALL', '-DCH_SMALL']:
            cmd = [TOOLS['CC'], *TOOLS['CFLAGS'], '-DNATIVE', flag, 'pad.c', '-o', 'pad']
            subprocess.run(cmd, check=True)
            subprocess.run(['./pad'], stdout=log, check=True)


def verify(report):
    with ((report / 'properties.txt').open('w') as log,
          (report / 'checks.tsv').open('w') as table):
        print('ABI\tfunction\tsolver\tunwind\tproperties\tresult', file=table)
        for command in ([TOOLS['CBMC'], '--version'], ['z3', '--version']):
            subprocess.run(command, check=True, stdout=log)
        for model, abi, _ in TOOLS['MODELS']:
            args = list(abi)
            if model == 'ILP32' and os.environ.get('I386_HEADERS'):
                args += ['-I' + os.environ['I386_HEADERS'], '-I/usr/include/x86_64-linux-gnu']
            for name in ('route', 'path', 'fold', 'apply', 'undo'):
                solver = 'sat' if name in ('route', 'path') else 'z3'
                unwind = '820' if name == 'path' else '140'
                tag = '\t'.join([model, name, solver, unwind])
                print(tag, flush=True)
                cmd = ['timeout', '-k', '15', str(TOOLS['TIMEOUT']), TOOLS['CBMC'],
                       *args, *TOOLS['COMMON'], '-I.', 'pad.c',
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
