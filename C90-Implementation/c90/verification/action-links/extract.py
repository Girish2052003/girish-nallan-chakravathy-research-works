#!/usr/bin/env python3
"""Emit exact C functions and reversible single-iteration cuts for CBMC."""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
action = (ROOT / 'action.c').read_bytes()
field = (ROOT / 'field.c').read_bytes()


def need(cond, message):
    if not cond:
        raise ValueError(message)


def body(src, name):
    marker = rb'^(?:static )?(?:void|int|unsigned) ' + name.encode() + rb'\('
    pos = list(re.finditer(marker, src, re.M))
    need(len(pos) == 1, name)
    i = pos[0].start()
    j = src.index(b'\n}\n', i) + 3
    block = src[i:j]
    need(block.count(b'{') == block.count(b'}'), name)
    return block


def cut(source, replacements):
    result = source
    for old, new in replacements:
        need(result.count(old) == 1 and new not in result, old)
        result = result.replace(old, new)
    restored = result
    for old, new in reversed(replacements):
        restored = restored.replace(new, old)
    need(restored == source, 'irreversible loop cut')
    return result


def quotient():
    return cut(body(action, 'quotient'), [
        (b'    for (i = 1; i <= last; ++i) {',
         b'    i = enter(last, &minus, &plus, num, den, u, v, &prev, &cur);\n'
         b'    if (i <= last) {'),
        (b'    ch_sub(c, &t, &f->n, &f->d);',
         b'    leave(&prev, &cur);\n    ch_sub(c, &t, &f->n, &f->d);'),
    ])


def ladder():
    return cut(body(action, 'multiple'), [
        (b'    while (--bits != 0) {',
         b'    enter_ladder(&left, &right, &bits);\n    if (--bits != 0) {'),
        (b'    sum = *p;', b'    leave_ladder(&left, &right);\n    sum = *p;'),
    ])


def main():
    types = action[action.index(b'typedef struct {'):action.index(b'static void start_curve(')]
    parts = [b'#ifdef DECLARATIONS\n', types, b'#else\n',
             b'#if defined(SLOT) || defined(LADDER) || defined(CARRIERS)\n',
             field[field.index(b'#define LOW'):field.index(b'void ch_clear')],
             *(body(field, name) for name in ('ch_set', 'select_words', 'ch_select', 'ch_zero')),
             b'#endif\n',
             b'#ifdef PAIR\n' + body(action, 'twice') + body(action, 'differential') + b'#endif\n',
             b'#ifdef SLOT\n' + body(action, 'slot') + b'#endif\n',
             b'#ifdef RATIO\n' + body(action, 'ratio_term') + b'#endif\n',
             b'#ifdef QUOTIENT\n' + quotient() + b'#endif\n',
             b'#ifdef LADDER\n' + ladder() + b'#endif\n',
             b'#ifdef CARRIERS\n' + body(action, 'carriers') + b'#endif\n',
             b'#ifdef CURVE\n' + body(action, 'start_curve') + body(action, 'finish_curve') + b'#endif\n']
    # Function prototypes use the declarations above both the test and
    # source bodies. The private types are copied exactly once.
    parts.append(b'#endif\n')
    sys.stdout.buffer.write(b''.join(parts))


if __name__ == '__main__':
    main()
