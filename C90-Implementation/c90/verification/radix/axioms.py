"""Ensure the Lean log contains an axiom report for each local declaration."""
from pathlib import Path
import re
import sys

log = Path(sys.argv[1]).read_text()
names = set()
for arg in sys.argv[2:]:
    source = Path(arg).read_text()
    for name in re.findall(r'(?m)^(?:theorem|def|structure)\s+(\w+)\b', source):
        if name in names:
            raise SystemExit(f'Duplicate local declaration {name}')
        names.add(name)
        tag = f"'Chord.C90.Radix.{name}' "
        if log.count(tag) != 1:
            raise SystemExit(f'Missing or duplicate axiom report for {name}')
        report = log.split(tag, 1)[1].splitlines()[0]
        if report == 'does not depend on any axioms':
            continue
        match = re.fullmatch(r'depends on axioms: \[([^\]]+)\]', report)
        if not match or set(match.group(1).split(', ')) - {
            'propext', 'Classical.choice', 'Quot.sound'
        }:
            raise SystemExit(f'Unexpected axioms for {name} in {report}')
if 'sorryAx' in log or not names:
    raise SystemExit('Incomplete Lean report')
print(f'Checked all {len(names)} local declaration axiom reports.')
