"""Verify the complete replay and retain raw reports grouped by ABI."""
from pathlib import Path
import hashlib
import re
import runpy
import sys

HERE = Path(__file__).resolve().parent
TOOLS = runpy.run_path(str(HERE / 'check-c.py'))
MODELS = TOOLS['MODELS']
if len(sys.argv) != 3:
    raise SystemExit('Usage: python3 -IBS records.py REPLAY_DIRECTORY DESTINATION')
src = Path(sys.argv[1])
dest = Path(sys.argv[2])
dest.mkdir(parents=True, exist_ok=True)


def check_manifest(name):
    for line in (src / name).read_text().splitlines():
        digest, rel = line.split('  ', 1)
        if hashlib.sha256((HERE / rel).read_bytes()).hexdigest() != digest:
            raise SystemExit('Source changed since replay: ' + rel)


def expected(init):
    for model, _, sizes in MODELS:
        if init:
            for profile in (0, 128, 192, 256):
                yield f'{model}\t{profile}\tprelude\tsat\t372'
                yield f'{model}\t{profile}\tdoubles\tz3\t70'
        else:
            for source, name, solver, n, row in TOOLS['cases'](sizes):
                bound = 135 if source == 'bound' else 70
                count = str(n) if n is not None else '-'
                index = str(row) if row is not None else '-'
                yield f'{model}\t{source}\t{name}\t{solver}\t{count}\t{index}\t{bound}'


def verify(init):
    table = 'init.tsv' if init else 'checks.tsv'
    filename = 'init-properties.txt' if init else 'properties.txt'
    log = (src / filename).read_text()
    rows = (src / table).read_text().splitlines()[1:]
    blocks = log.split('\n### ')[1:]
    tags = list(expected(init))
    if not len(blocks) == len(rows) == len(tags):
        raise SystemExit('Missing or extra checks in ' + table)
    total = 0
    for row, tag, block in zip(rows, tags, blocks):
        match = re.search(r'^\*\* 0 of (\d+) failed\b', block, re.M)
        if (not block.startswith(tag + '\n') or not match or
                'VERIFICATION SUCCESSFUL' not in block.splitlines() or
                row != tag + '\t' + match[1] + '\tPASS'):
            raise SystemExit('Inconsistent solver evidence for ' + tag)
        total += int(match[1])
    print(f'{table}  {len(tags)} successful calls  {total} property instances')
    return log


for manifest in ['sources.sha256', 'init.sha256']:
    check_manifest(manifest)
log = verify(False)
verify(True)
for name in ['sources.sha256', 'init.sha256', 'checks.tsv', 'init.tsv',
             'native.txt', 'init-native.txt', 'init-properties.txt']:
    (dest / name).write_bytes((src / name).read_bytes())
# Concatenating the parts in order reproduces the original text verbatim.
starts = [0] + [log.index('\n### ' + model + '\t') for model, _, _ in MODELS[1:]]
for i, (model, _, _) in enumerate(MODELS):
    stop = starts[i+1] if i+1 < len(starts) else len(log)
    (dest / f'{i+1}-{model}.txt').write_text(log[starts[i]:stop])
