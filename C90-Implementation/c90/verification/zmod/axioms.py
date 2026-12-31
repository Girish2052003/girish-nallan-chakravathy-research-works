"""Enforce the axiom reports for each local theorem and selected data."""
from pathlib import Path
import re
import sys

log = Path(sys.argv[1]).read_text()
names = set()
reports = set()
for arg in sys.argv[2:]:
    source = Path(arg).read_text()
    names.update(re.findall(r'(?m)^theorem\s+(\w+)\b', source))
    reports.update(re.findall(r'(?m)^#print axioms\s+(\w+)\b', source))

if not names or not names.issubset(reports) or 'sorryAx' in log:
    raise SystemExit('Missing or incomplete axiom report')
for name in reports:
    tag = f"'Chord.C90.ZWords.{name}' "
    if log.count(tag) != 1:
        raise SystemExit(f'Missing or duplicate report for {name}')
    report = log.split(tag, 1)[1].splitlines()[0]
    if report == 'does not depend on any axioms':
        continue
    match = re.fullmatch(r'depends on axioms: \[([^\]]+)\]', report)
    if not match or set(match.group(1).split(', ')) - {
        'propext', 'Classical.choice', 'Quot.sound'
    }:
        raise SystemExit(f'Unexpected axioms for {name} in {report}')

print(f'Checked all {len(names)} local theorems and {len(reports - names)} additional definitions.')
