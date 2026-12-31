"""Replay the source-boundary checks, C90 fixtures and serial CBMC suite.

Supply an output directory. CBMC, CC, I386_HEADERS, MEMORY_KB, and
SECONDS_PER_CASE can be overridden. Z3 must be available on PATH.
"""
import hashlib
import os
from pathlib import Path
import re
import resource
import subprocess
import sys
import tempfile


HERE = Path(__file__).resolve().parent
LIB = HERE.parent.parent
CC = os.environ.get('CC', 'cc')
CBMC = os.environ.get('CBMC', 'cbmc')
TIMEOUT = int(os.environ.get('SECONDS_PER_CASE', '1200'))
MEMORY = int(os.environ.get('MEMORY_KB', '3300000')) * 1024
MODELS = [
    ('LP64', ['--arch', 'x86_64', '--LP64'], (1, 17, 25, 33)),
    ('ILP32', ['--arch', 'i386', '--ILP32', '-DCH_SMALL'], (1, 33, 49, 65)),
    ('LP64-small', ['--arch', 'x86_64', '--LP64', '-DCH_SMALL'], (1, 33, 49, 65)),
]
CFLAGS = ['-std=c90', '-pedantic-errors', '-Wall', '-Wextra', '-Werror', '-O3']
COMMON = [
    '--c89', '--unwinding-assertions', '--bounds-check', '--pointer-check',
    '--pointer-overflow-check', '--signed-overflow-check', '--div-by-zero-check',
    '--undefined-shift-check', '--drop-unused-functions', '--slice-formula',
]


def limit():
    resource.setrlimit(resource.RLIMIT_AS, (MEMORY, MEMORY))


def stage(work):
    files = [LIB / name for name in ('field.c', 'internal.h', 'chord.h')]
    files += [HERE / name for name in (
        'check-c.py', 'extract.py', 'columns.c', 'iterate.c', 'arithmetic.c',
        'bound.c', 'scalar.c',
    )]
    digests = []
    for path in files:
        data = path.read_bytes()
        (work / path.name).write_bytes(data)
        digests.append(hashlib.sha256(data).hexdigest() + '  ' +
                       os.path.relpath(path, HERE))
    return '\n'.join(digests) + '\n'


def fixtures(report):
    with (report / 'native.txt').open('w') as stream:
        def run(*cmd):
            subprocess.run(cmd, check=True, stdout=stream, stderr=subprocess.STDOUT)
        run(CC, '--version')
        run(sys.executable, '-IBS', 'extract.py')
        for mode, counts in [('-UCH_SMALL', MODELS[0][2]), ('-DCH_SMALL', MODELS[1][2])]:
            run(CC, *CFLAGS, '-DNATIVE', mode, 'columns.c', '-o', 'columns')
            run('./columns')
            for n in counts:
                run(CC, *CFLAGS, '-DNATIVE', mode, f'-DWORDS={n}', 'iterate.c', '-o', 'iterate')
                run('./iterate')


def cases(counts):
    # Each tuple contains source stem, driver, solver, active count, square row.
    for name in ('base', 'first', 'middle', 'second', 'last'):
        yield 'columns', name, 'sat', None, None
    for name in ('word', 'at', 'bits', 'scalar', 'select', 'divhalf'):
        yield 'scalar', name, 'sat', None, None
    for name in ('compare', 'scale', 'divide'):
        yield 'scalar', name, 'z3', None, None
    yield 'arithmetic', 'wrappers', 'z3', counts[-1], None
    for n in counts:
        yield 'iterate', 'round', 'z3', n, None
        yield 'iterate', 'multiplication', 'sat', n, None
        for name in ('mask', 'plus', 'carry', 'minus', 'borrow', 'half'):
            yield 'arithmetic', name, 'sat', n, None
        for name in ('reduction', 'fadd', 'fsub'):
            yield 'arithmetic', name, 'z3', n, None
        if n == 1:
            for name in ('modsum', 'moddiff'):
                yield 'arithmetic', name, 'sat', n, None
    for name in ('validator', 'finish'):
        yield 'bound', name, 'sat', None, None
    for row in range(counts[-1]):
        yield 'bound', 'window', 'z3', None, row


def verify(report):
    props = done = 0
    with ((report / 'checks.tsv').open('w') as table,
          (report / 'properties.txt').open('w') as log):
        for command in ([CBMC, '--version'], ['z3', '--version']):
            subprocess.run(command, check=True, stdout=log)
        print('ABI\tsource\tfunction\tsolver\twords\trow\tunwind\tproperties\tresult', file=table)
        for model, abi, counts in MODELS:
            args = list(abi)
            if model == 'ILP32' and os.environ.get('I386_HEADERS'):
                args += ['-I' + os.environ['I386_HEADERS'], '-I/usr/include/x86_64-linux-gnu']
            for source, name, solver, n, row in cases(counts):
                size = str(n) if n is not None else '-'
                index = str(row) if row is not None else '-'
                bound = '135' if source == 'bound' else '70'
                tag = '\t'.join([model, source, name, solver, size, index, bound])
                cmd = ['timeout', '-k', '15', str(TIMEOUT), CBMC, *args, *COMMON,
                       '-I.', source + '.c', '--function', name + '_case', '--unwind', bound]
                if n is not None:
                    cmd += [f'-DWORDS={n}']
                if row is not None:
                    cmd += [f'-DROW={row}']
                if solver == 'z3':
                    cmd += ['--z3']
                print(tag, flush=True)
                output = subprocess.run(
                    cmd, stderr=subprocess.STDOUT, stdout=subprocess.PIPE,
                    stdin=subprocess.DEVNULL, text=True, preexec_fn=limit,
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
                props += int(count[1])
                done += 1
        print(f'{done} successful CBMC calls, {props} property instances.', flush=True)


def main():
    if len(sys.argv) != 2:
        raise SystemExit('Usage: python3 -IBS check-c.py OUTPUT_DIRECTORY')
    report = Path(sys.argv[1]).resolve()
    report.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        (report / 'sources.sha256').write_text(stage(work))
        os.chdir(work)
        fixtures(report)
        verify(report)


if __name__ == '__main__':
    main()
