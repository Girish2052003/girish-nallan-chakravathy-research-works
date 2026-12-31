"""Check hashes and agreement of stored CBMC reports. This does not run CBMC."""
from hashlib import sha256
import os
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
SRC = Path(os.environ.get('C90', HERE.parents[1]))
REPORT = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE / 'results'


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def verify():
    sources = 'action.c field.c point.c shake.c chord.c chord.h internal.h shake.h'.split()
    controls = ['cases.c', 'run.sh', 'targets.txt']
    inputs = [SRC / name for name in sources] + [HERE / name for name in controls]
    hashes = [f'{sha256(path.read_bytes()).hexdigest()}  {path.name}' for path in inputs]
    require((REPORT / 'sources.sha256').read_text().splitlines() == hashes,
            'CBMC inputs differ from the recorded manifest.')
    targets = {}
    for line in (HERE / 'targets.txt').read_text().splitlines():
        driver, bound, model = line.split()
        require(driver not in targets and re.fullmatch('[a-z]+', driver),
                f'Unexpected driver name in {line!r}')
        require(int(bound) > 0 and model in ('both', 'LP64', 'ILP32'),
                f'Unexpected bound or model in {line!r}')
        targets[driver] = (bound, model)
    require(targets, 'No selected drivers.')
    rows = []
    for model, platform in [('LP64', 'x86_64'), ('ILP32', 'i386')]:
        for driver, (bound, supported) in targets.items():
            if supported not in ('both', model):
                continue
            rows.append(f'{model} {driver} {bound} PASS')
            log = REPORT / f'{model}-{driver}.txt'
            text = log.read_text()
            require(f'Adding CPROVER library ({platform})' in text,
                    f'Unexpected platform in {log}')
            require(text.rstrip().endswith('VERIFICATION SUCCESSFUL') and
                    re.search(r'^\*\* 0 of [1-9][0-9]* failed ', text, re.M) and
                    'FAILURE' not in text, f'Missing successful solver result in {log}')
    summary = (REPORT / 'summary.txt').read_text().splitlines()
    require(len(summary) >= 2 and summary[1:] == ['model case unwind result', *rows],
            'The summary and the target list disagree.')
    print(f'{len(inputs)} input hashes match. {len(rows)} recorded reports agree with the summary.')
    print('This consistency check did not rerun CBMC.')


if __name__ == '__main__':
    verify()
