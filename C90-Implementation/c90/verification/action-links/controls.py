#!/usr/bin/env python3
"""Exercise the frontend on edited in-memory ASTs, leaving C untouched."""
from copy import deepcopy
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from source import functions, need, show, translate

fs = functions(64, False)
good = translate(fs)
need(good == (HERE / 'ActionSource.lean').read_text(), 'control baseline')


def reject(name, edit):
    xs = deepcopy(fs)
    edit(xs)
    try:
        translate(xs)
    except ValueError:
        print('Rejected changed control:', name)
        return
    raise RuntimeError(f'unnoticed control change: {name}')


def different(name, edit):
    xs = deepcopy(fs)
    edit(xs)
    out = translate(xs)
    need(out != good, name)
    print('Changed value translation:', name)
    return out


def quotient(xs):
    return xs['quotient'].body.block_items[21].stmt.block_items


def slot(xs):
    return xs['slot'].body.block_items


def change_factor(xs):
    op = quotient(xs)[4].stmt.block_items[4].name
    need(show(op) == 'ch_sub', 'denominator operation')
    op.name = 'ch_add'


def change_select(xs):
    cell = slot(xs)[20].args.exprs[1].expr.field
    need(show(cell) == 'd', 'selected denominator')
    cell.name = 'n'


def change_source(xs):
    cell = xs['carriers'].body.block_items[28].args.exprs[1].expr.name
    need(show(cell) == 'tmp', 'saved numerator')
    xs['carriers'].body.block_items[28].args.exprs[1] = deepcopy(
        xs['carriers'].body.block_items[27].args.exprs[0])


def wrong_round(xs):
    op = xs['ch_act'].body.block_items[17].cond.right
    need(show(op) == '56', 'round count')
    op.value = '55'


def wrong_direction(xs):
    op = slot(xs)[22].rvalue.expr
    need(op.op == '-', 'residual operator')
    op.op = '+'


def wrong_kernel(xs):
    op = quotient(xs)[5].cond
    need(op.op == '<', 'last kernel check')
    op.op = '<='


def wrong_mask(xs):
    op = xs['ch_param'].body.block_items[19]
    need(op.op == '&=', 'point parameter mask')
    op.op = '|='


reject('55 rounds', wrong_round)
reject('opposite residual update', wrong_direction)
reject('extra kernel iteration', wrong_kernel)
reject('wrong digest mask', wrong_mask)
different('candidate denominator input', change_select)
different('overwritten swap input', change_source)
mutated = different('image denominator operation', change_factor)
# The altered module still type-checks. The proof of the product
# invariant must fail if it imports this module instead of the original.
sys.stdout.flush()
Path(sys.argv[1]).write_text(mutated)
