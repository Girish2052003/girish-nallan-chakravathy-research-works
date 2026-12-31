"""Run a complete symbolic append row at every public width pair."""
import hashlib
import os
from pathlib import Path
import re
import runpy
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
RADIX = runpy.run_path(str(HERE / 'check-c.py'))
TOOLS = RADIX['TOOLS']


def check(log, table):
    for model, abi, _ in TOOLS['MODELS']:
        # No ch_word or CH_SMALL occurs in the extracted row.
        if model == 'LP64-small':
            continue
        args = list(abi)
        if model == 'ILP32' and os.environ.get('I386_HEADERS'):
            args += ['-I' + os.environ['I386_HEADERS'], '-I/usr/include/x86_64-linux-gnu']
        for profile, _, _, m, msg, ct in RADIX['PROFILES']:
            for n in (msg, ct):
                bound = n + 2
                tag = '\t'.join(map(str, (model, profile, m, n, bound)))
                print(tag, flush=True)
                cmd = ['timeout', '-k', '15', str(TOOLS['TIMEOUT']), TOOLS['CBMC'],
                       *args, *TOOLS['COMMON'], '-I.', 'row.c', '--function', 'row_case',
                       '--unwind', str(bound), f'-DDIGIT={m}', f'-DBYTES={n}']
                out = subprocess.run(cmd, stderr=subprocess.STDOUT, stdout=subprocess.PIPE,
                                     stdin=subprocess.DEVNULL, text=True, preexec_fn=TOOLS['limit'])
                print('\n###', tag, file=log)
                print(out.stdout, end='', file=log, flush=True)
                count = re.search(r'^\*\* 0 of (\d+) failed\b', out.stdout, re.M)
                ok = (out.returncode == 0 and count and int(count[1]) > 0 and
                      'VERIFICATION SUCCESSFUL' in out.stdout.splitlines() and
                      'assertioni+j==n:SUCCESS' in out.stdout.replace(' ', ''))
                print(tag, count[1] if count else '-', 'PASS' if ok else 'INCOMPLETE',
                      sep='\t', file=table, flush=True)
                if not ok:
                    raise SystemExit('Incomplete CBMC check: ' + tag + '\n' + out.stdout[-1600:])


def main():
    if len(sys.argv) != 2:
        raise SystemExit('Usage: python3 -IBS check-row.py OUTPUT_DIRECTORY')
    report = Path(sys.argv[1]).resolve()
    report.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        files = [HERE / 'row.c', HERE / 'extract.py', HERE / 'check-c.py',
                 HERE / 'check-row.py', RADIX['COMMON_SCRIPT'],
                 TOOLS['LIB'] / 'field.c', TOOLS['LIB'] / 'chord.c']
        with (report / 'rows.sha256').open('w') as stream:
            for path in files:
                data = path.read_bytes()
                if path.suffix == '.c' or path.name == 'extract.py':
                    (work / path.name).write_bytes(data)
                print(hashlib.sha256(data).hexdigest(), ' ' + os.path.relpath(path, HERE), file=stream)
        os.chdir(work)
        with ((report / 'rows.txt').open('w') as log, (report / 'rows.tsv').open('w') as table):
            print('ABI\tprofile\tm\tn\tunwind\tproperties\tresult', file=table)
            subprocess.run([TOOLS['CBMC'], '--version'], stdout=log, check=True)
            subprocess.run([sys.executable, '-IBS', 'extract.py'], stdout=log, check=True)
            check(log, table)


if __name__ == '__main__':
    main()
