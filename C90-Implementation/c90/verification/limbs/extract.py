"""Materialize the exact ch_mul, power and ch_bound fragments.

Run next to a fresh copy of the checked field.c. Any change to the pinned
file, control skeleton, or low-digit macro requires explicit review.
"""
from hashlib import sha256
from pathlib import Path

source = Path('field.c').read_bytes()
expected = '2c40dcc810324e0199013f380714a99d74b7fe93c283ff9a6304f490ea0bf222'
if sha256(source).hexdigest() != expected:
    raise SystemExit('field.c changed. Review the source boundary before replay.')
prefix = b'''void ch_mul(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b)
{
    ch_num t;
    unsigned i, j, n;
    unsigned long carry, high, z, m, x;
    n = c->words;
    ch_set(&t, 0);
    for (i = 0; i < n; ++i) {
'''
suffix = b'''    }
    reduce_once(c, &t);
    *r = t;
}
'''
macro = b'#define LOW(x) ((ch_word)((x) & CH_MASK))\n'
if any(source.count(marker) != 1 for marker in (prefix, suffix, macro)):
    raise SystemExit('Unexpected C source layout')
start = source.index(prefix) + len(prefix)
end = source.index(suffix, start)
body = source[start:end]
if not body or body.count(b'{') != body.count(b'}'):
    raise SystemExit('Malformed C loop body')
Path('iteration.inc').write_bytes(macro + body + b'#undef LOW\n')
print('ch_mul outer-loop body, inclusive source lines',
      source[:start].count(b'\n')+1, 'through', source[:end].count(b'\n'))
print('SHA256 of copied statements', sha256(body).hexdigest())

power_start = source.index(b'static void power(')
power_end = source.index(b'int ch_get_sizes(', power_start)
power = source[power_start:power_end]
Path('power.inc').write_bytes(power)
print('Power and return-code control, inclusive source lines',
      source[:power_start].count(b'\n')+1, 'through', source[:power_end].count(b'\n'))
print('SHA256 of copied functions', sha256(power).hexdigest())

# Cutpoints retain each original statement between loop controls.
lines = body.splitlines(keepends=True)
upper = b'        for (j = 0; j < n; ++j) {\n'
lower = b'        for (j = 1; j < n; ++j) {\n'
close = b'        }\n'
blocks = {
    'base': b''.join(lines[:2]), 'left': b''.join(lines[3:6]),
    'middle': b''.join(lines[7:11]), 'right': b''.join(lines[12:15]),
    'last': b''.join(lines[16:]),
}
rebuilt = (blocks['base'] + upper + blocks['left'] + close + blocks['middle']
           + lower + blocks['right'] + close + blocks['last'])
if rebuilt != body:
    raise SystemExit('The CIOS cutpoints no longer reassemble the exact loop.')
Path('low.inc').write_bytes(macro)
for name, statements in blocks.items():
    Path(name + '.inc').write_bytes(statements)
print('Verified reconstruction of the outer body from the five CIOS blocks.')

# Split ch_bound at the outer loop, retaining the whole inner scan and
# the whole comparison, including the early return conditions.
skeleton = b'''int ch_bound(const ch_ctx *c, const ch_num *a)
{
    ch_word square[2 * CH_LIMBS];
    ch_num target;
    unsigned i, j;
    unsigned long carry, z;
    memset(square, 0, sizeof square);
    for (i = 0; i < CH_LIMBS; ++i) {
'''
begin = source.index(skeleton) + len(skeleton)
outer_end = source.index(b'    }\n    target = c->p;', begin)
tail = outer_end + len(b'    }\n')
finish = source.index(b'\n}\n#undef LOW', tail)
pieces = {'square': source[begin:outer_end], 'compare': source[tail:finish] + b'\n'}
if (skeleton + pieces['square'] + b'    }\n' + pieces['compare']
        + b'}\n#undef LOW\n' != source[begin-len(skeleton):]):
    raise SystemExit('The two ch_bound fragments no longer span the function.')
for name, data in pieces.items():
    Path(name + '.inc').write_bytes(data)
    print('SHA256 of ch_bound', name, sha256(data).hexdigest())

