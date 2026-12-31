"""Print the independent forward test-field action table as C90."""
from pathlib import Path
import sys

source = (Path(sys.argv[1]) if len(sys.argv) > 1 else
          Path(__file__).resolve().parents[3] / 'research-isogenies' / 'round18')
if not (source / 'test_small_action.py').is_file():
    raise SystemExit('Pass the Round 18 directory as the first argument.')
sys.path.insert(0, str(source.resolve()))
from test_small_action import DEGREES, P, member, velu_step

domain = [a for a in range(P) if member(a)]
if len(domain) != 27 or P != 419 or DEGREES != (3, 5, 7):
    raise ValueError('Wrong test profile')
print('/* Generated with table.py from the independent affine reference. */')
print('static const unsigned affine[27][7] = {')
for i, a in enumerate(domain):
    row = [a] + [velu_step(a, q, sign) for q in DEGREES for sign in (1, -1)]
    if not all(v in domain for v in row):
        raise ValueError('Image not in the reference domain')
    print('    {' + ', '.join(map(str, row)) + '}' + (',' if i+1 < len(domain) else ''))
print('};')
