#!/usr/bin/env python3
"""Translate the private arithmetic blocks, rejecting changes to control.

Requires pycparser 3.00 and the adjacent public ladder preprocessor. Value
bindings use *old* operands for same-location updates. The translation
assumes that distinct local names and point-array cells are disjoint.
"""
import hashlib
import importlib.util
from pathlib import Path
import sys
import subprocess
import tempfile
from pycparser import c_ast as C, c_parser

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('public_ladder', HERE.parent/'abscissa/source.py')
public = importlib.util.module_from_spec(spec)
spec.loader.exec_module(public)
show, need, require = public.show, public.need, public.require

WATCH = ('ratio_term', 'quotient', 'slot', 'carriers', 'finish_curve', 'prefix_count',
         'ch_act', 'multiple', 'select_words', 'ch_select', 'ch_set', 'ch_inv', 'ch_leg',
         'ch_div', 'ch_scale', 'ch_isub', 'ch_zero', 'power', 'ch_read', 'ch_write',
         'ch_norm', 'ch_mont', 'ch_param')


def lower(stmts, inputs, outputs, indent=2):
    # Persistent names stand for reads of a complete digit vector before any store.
    env = dict(inputs)
    lines = []
    for node in stmts:
        need(isinstance(node, C.FuncCall) and isinstance(node.name, C.ID), show(node))
        op = node.name.name
        args = list(map(show, node.args.exprs))
        if op == 'ch_select':
            dst, src, bit = args
            rhs = f'pick c {env[dst]} {env[src]} {env[bit]}'
        elif op == 'ratio_term':
            ctx, dst, base, exponent, prod = args
            need(ctx == 'c' and exponent == 'ell', show(node))
            rhs = f'ratioTerm c {env[base]} ell {env[prod]}'
        else:
            fn, arity = public.OPS[op]
            ctx, dst, *src = args
            need(ctx == 'c' and len(src) == arity, show(node))
            rhs = ' '.join([fn, 'c', *(env[s] for s in src)])
        name = f'w{len(lines)}'
        lines.append(' ' * indent + f'let {name} := {rhs}')
        env[dst] = name
    names = ', '.join(env[p] for p in outputs)
    lines.append(' ' * indent + ('(' + names + ')' if len(outputs) > 1 else names))
    return '\n'.join(lines)


def loop(node, i, start, cond):
    need(isinstance(node, C.For), show(node))
    require(node.init, f'{i} = {start}')
    require(node.cond, cond)
    require(node.next, '++' + i)
    return node.stmt.block_items


def exact(stmts, *forms):
    need(len(stmts) == len(forms), 'unexpected statement count')
    for s, expected in zip(stmts, forms):
        require(s, expected)


def gate(node):
    if isinstance(node, C.BinaryOp) and node.op == '&':
        return '(' + gate(node.left) + ' && ' + gate(node.right) + ')'
    key = ''.join(show(node).split())
    return {'(unsigned)(e!=0)': 'decide (e ≠ 0)',
            '(unsigned)(1-ch_zero(&kernel.z))': '!(zero c B.2)',
            '(unsigned)(1-ch_zero(&kernel.x))': '!(zero c B.1)',
            '(unsigned)(1-ch_zero(&candidate.d))': '!(zero c F.2)'}[key]


def translate(fs):
    ratio, q, slot, carriers, finish, _, act = (
        fs[n].body.block_items for n in WATCH[:7])
    startPower = lower(ratio[2:5], {'product':'prod'}, ['&t'])
    exact(ratio[5:], 'pow = *base',
          '''while (ell != 0) { if (ell & 1U) ch_mul(c,&t,&t,&pow);
          ell >>= 1; if (ell != 0) ch_sqr(c,&pow,&pow); }''', '*out = t')
    require(q[17], 'minus = (plus = c->one)')
    init = loop(q[18], 'j', 0, 'j < 2')
    require(init[0], 'num[j] = (den[j] = c->one)')
    pair = {'&p[j].x':'P.1', '&p[j].z':'P.2'}
    uv = lower(init[1:], pair, ['&u[j]', '&v[j]'])
    exact(q[19:21], 'prev = (cur = *kernel)', 'last = (ell-1)/2')
    body = loop(q[21], 'i', 1, 'i <= last')
    factors = lower(body[:2], {'&cur.x':'P.1', '&cur.z':'P.2'}, ['&m', '&n'])
    m = {'&m':'M.1','&n':'M.2'}
    combine = lower(body[2:4], {**m, '&minus':'D.1','&plus':'D.2'}, ['&minus', '&plus'])
    nd = {'&num[j]':'N.1','&den[j]':'N.2'}
    combinePair = lower(loop(body[4], 'j', 0, 'j < 2'),
                        {**m, **nd, '&u[j]':'U.1', '&v[j]':'U.2'}, list(nd))
    exact(body[5:], '''if (i < last) {
        if (i == 1) twice(c, &next, kernel, f);
        else differential(c, &next, &cur, kernel, &prev);
        prev = cur; cur = next; }''')
    update = lower(q[22:26], {'&f->n':'F.1', '&f->d':'F.2','&minus':'D.1','&plus':'D.2'},
                   ['&n', '&f->d'])
    require(q[26], 'f->n = n')
    image = lower(loop(q[27], 'j', 0, 'j < 2'), {**nd, **pair}, list(pair))
    need(len(q) == 28, 'quotient tail')
    exact(slot[8:11], 'e = *rem', 'neg = (unsigned) ((((unsigned long)e) >> 15) & 1UL)',
          'kernel = p[0]')
    seed = lower(slot[11:13], {'&kernel.x':'P.1', '&kernel.z':'P.2',
                 '&p[1].x':'Q.1', '&p[1].z':'Q.2', 'neg':'b'}, ['&kernel.x','&kernel.z'])
    exact(slot[13:18], '(void) multiple(c, &kernel, &kernel, k, f)', 'ch_set(&degree, ell)',
          '''for(j=0;j<2;++j) { (void) multiple(c, &p[j], &p[j], &degree, f);
          image[j] = p[j]; }''', 'candidate = *f',
          'quotient(c, &candidate, ell, &kernel, image)')
    require(slot[18].lvalue, 'used')
    need(slot[18].op == '=', 'slot gate')
    used = gate(slot[18].rvalue)
    commit = lower(slot[19:21], {'&f->n':'F.1','&f->d':'F.2','&candidate.n':'G.1',
                    '&candidate.d':'G.2','used':'b'}, ['&f->n','&f->d'])
    select = lower(loop(slot[21], 'j', 0, 'j < 2'),
                   {**pair,'&image[j].x':'Q.1','&image[j].z':'Q.2','used':'b'}, list(pair))
    exact(slot[22:], '*rem = (signed char)(e - (((int)used) * (1 - (2 * ((int)neg)))))')
    exact(carriers[8:12], 'ch_param(c,&r,a,step)', 'base = (unsigned)ch_zero(a)',
          'ch_set(&zero,0)', 'p[0].x = *a')
    first = lower(carriers[12:16], {'&r':'r','&c->one':'k.unit','&p[0].x':'a',
                  'base':'(zero c a)'}, ['&p[0].x','&p[0].z'])
    second = lower(carriers[16:19], {'a':'a','&p[0].x':'P.1','&p[0].z':'P.2',
                   '&zero':'(cleared c)'}, ['&u', '&p[1].x'])
    require(carriers[19], 'p[1].z = p[0].z')
    orient = lower(carriers[20:25], {'&u':'u', '&p[0].x':'P.1','&p[0].z':'P.2'}, ['&t'])
    exact(carriers[25:27], 'swap = ((unsigned)(1-ch_leg(c,&t))) >> 1', 'tmp = p[0]')
    swap = lower(carriers[27:], {'&p[0].x':'x','&p[1].x':'y','&tmp.x':'x','swap':'b'},
                 ['&p[0].x','&p[1].x'])
    require(finish[2], 'ok = ch_inv(c,&t,&f->d)')
    out = lower(finish[3:7], {'&t':'inv','&f->n':'n','&c->two':'(two k)'}, ['a'])
    exact(finish[7:], 'return ok;')
    exact(fs['ch_inv'].body.block_items[2:], 'ok = 1 - ch_zero(a)', 'ch_set(&k,2)',
          'ch_isub(&k,&c->p,&k)', 'power(c,r,a,&k)', 'return ok;')
    exact(fs['ch_norm'].body.block_items[1:], 'ch_set(&u,1)', 'ch_mul(c,r,a,&u)')
    exact(fs['ch_param'].body.block_items[:11],
          'static const unsigned char prefix[] = {67,104,111,114,100,47,112,97,105,114,47,118,49,0}',
          'unsigned char frame[(((sizeof(prefix))+2)+129)+2]', 'unsigned char raw[129]',
          'size_t off', 'size_t len', 'unsigned bits', 'ch_num t',
          'memcpy(frame,prefix,sizeof(prefix))', 'off=sizeof(prefix)',
          'frame[off++] = (unsigned char)(c->profile >> 8)',
          'frame[off++] = (unsigned char)c->profile')
    exact(fs['ch_param'].body.block_items[11:24], 'bits = ch_bits(&c->p)',
          'len = (bits+7)/8', 'ch_norm(c,&t,a)', 'ch_write(frame+off,len,&t)', 'off += len',
          'frame[off++] = (unsigned char)(step >> 8)', 'frame[off++] = (unsigned char)step',
          'ch_shake(raw,len,frame,off)',
          'raw[0] &= (unsigned char)(255U >> (((len*8)+1)-bits))', 'ch_read(r,raw,len)',
          'ch_set(&t,2)', 'ch_select(r,&t,ch_lt(r,&t))', 'ch_mont(c,r,r)')
    exact(fs['prefix_count'].body.block_items[1:],
          'cap = (round<18)?(131):((round<24)?(24):((round<32)?(6):(1)))',
          'return (n<cap)?(n):(cap);')
    exact(act[12:17], 'if ((c->n==0)||(c->n>131)) return 0;',
          'for (i=0;i<c->n;++i) w.rem[i] = e[i];','w.current = *a',
          'ok = ch_lt(a,&c->p)', 'step = 0')
    outer = loop(act[17], 'round', 0, 'round < 56')
    need(len(outer) == 2, 'round loop')
    require(outer[0], 'stop = prefix_count(c->n,round)')
    require(outer[1].init, 'start = 0')
    require(outer[1].cond, 'start < stop')
    require(outer[1].next, 'start += 24')
    exact(outer[1].stmt.block_items[:2], 'end = start+24', 'if(end>stop)end=stop;')
    exact(act[18:], 'for(i=0;i<c->n;++i) ok &= (unsigned)(w.rem[i]==0);',
          'ch_set(&zero,0)', 'ch_select(&w.current,&zero,1U-ok)', '*out=w.current',
          'ch_clear(&w,sizeof(w))', 'return (int)ok;')
    # This loop supplies the positive-scalar calls and their data dependencies.
    inn = act[17].stmt.block_items[1].stmt.block_items
    exact(inn[2:], 'carriers(c,w.p,&w.current,step++)', 'start_curve(c,&w.f,&w.current)',
          'ch_set(&k,1)', 'cof=c->order',
          '''for(i=start;i<end;++i){ch_scale(&k,c->primes[i]);
          (void) ch_div(&cof,c->primes[i]);}''',
          '''for(j=0;j<2;++j) (void) multiple(c,&w.p[j],&w.p[j],&cof,&w.f);''',
          '''for(i=start;i<end;++i){(void) ch_div(&k,c->primes[i]);
          slot(c,&w.f,w.p,&k,c->primes[i],&w.rem[i]);}''',
          'ok &= (unsigned)finish_curve(c,&w.current,&w.f)')
    return f"""/- Generated from action.c with source.py. Digit call expressions use the
    parsed operands. Control recursion is the reviewed loop translation. -/
import ActionWords

namespace Chord.ActionLinks.Source
open Chord.Abscissa.Array Chord.C90.Limbs Chord.C90.ZWords
variable {{h : ℕ}} {{c : FieldCtx h}}

def seedPower (c : FieldCtx h) (prod : Digits) :=
{startPower}

def powerLoop (c : FieldCtx h) (t b : Digits) (ell : ℕ) : Digits :=
  if _hz : ell = 0 then t else
    let u := if ell % 2 = 1 then mul c t b else t
    let k := ell / 2
    powerLoop c u (if k = 0 then b else square c b) k
termination_by ell
decreasing_by omega

def ratioTerm (c : FieldCtx h) (b : Digits) (ell : ℕ) (prod : Digits) :=
  powerLoop c (seedPower c prod) b ell

def inputs (c : FieldCtx h) (P : Point) :=
{uv}

def factors (c : FieldCtx h) (P : Point) :=
{factors}

def combine (c : FieldCtx h) (D M : Point) :=
{combine}

def extend (c : FieldCtx h) (N U M : Point) :=
{combinePair}

def update (c : FieldCtx h) (F : Point) (ell : ℕ) (D : Point) :=
{update}

def image (c : FieldCtx h) (P N : Point) :=
{image}

structure Triple where
  f : Point
  left : Point
  right : Point

def initial (k : Constants c) : Triple :=
  let pair := (k.unit,k.unit)
  ⟨pair,pair,pair⟩

def push (c : FieldCtx h) (U V P : Point) (A : Triple) : Triple :=
  let M := factors c P
  ⟨combine c A.f M, extend c A.left U M, extend c A.right V M⟩

/-- Process the remaining visits beginning at i ≥ 2. At i=last no next
    point is computed. The accumulator receives both image products. -/
def more (c : FieldCtx h) (U V B : Point) : ℕ → Point → Point → Triple → Triple
  | 0, _, _, A => A
  | n+1, prev, cur, A =>
    let T := push c U V cur A
    if n = 0 then T else
      more c U V B n cur (Chord.Abscissa.Array.Source.sum c prev cur B) T

def products (k : Constants c) (F B L R : Point) (ell : ℕ) : Triple :=
  let U := inputs c L
  let V := inputs c R
  match (ell-1)/2 with
  | 0 => initial k
  | n+1 =>
    let T := push c U V B (initial k)
    if n = 0 then T else
      more c U V B n B (Chord.Abscissa.Array.Source.double c F B) T

def quotient (k : Constants c) (F B L R : Point) (ell : ℕ) : Triple :=
  let A := products k F B L R ell
  ⟨update c F ell A.f, image c L A.left, image c R A.right⟩

def choose (c : FieldCtx h) (P Q : Point) (b : Bool) :=
{seed}

def used (c : FieldCtx h) (e : ℤ) (B F : Point) :=
  {used}

def chooseCurve (c : FieldCtx h) (F G : Point) (b : Bool) :=
{commit}

def chooseImage (c : FieldCtx h) (P Q : Point) (b : Bool) :=
{select}

def primary (k : Constants c) (a r : Digits) :=
{first}

def secondary (c : FieldCtx h) (a : Digits) (P : Point) :=
{second}

def rhs (c : FieldCtx h) (u : Digits) (P : Point) :=
{orient}

def exchange (c : FieldCtx h) (x y : Digits) (b : Bool) :=
{swap}

def finish (k : Constants c) (inv n : Digits) :=
{out}

end Chord.ActionLinks.Source
"""


def functions(width, small):
    fs = public.translation(width, small)
    with tempfile.TemporaryDirectory() as work:
        root = Path(work)
        (root / "limits.h").write_text(
            "#define CHAR_BIT 8\n#define UINT_MAX 4294967295UL\n"
            f"#define ULONG_MAX {2**width-1}UL\n")
        (root / "stddef.h").write_text(
            "#ifndef PARSE_SIZE\n#define PARSE_SIZE\ntypedef unsigned long size_t;\n#endif\n")
        (root / "string.h").write_text("")
        opts = ["cc", "-E", "-std=c90", "-nostdinc", "-I", work, "-I", str(public.ROOT)]
        if small:
            opts.append("-DCH_SMALL")
        text = subprocess.check_output(opts + [str(public.ROOT / 'point.c')], text=True)
        for node in c_parser.CParser().parse(text).ext:
            if isinstance(node, C.FuncDef):
                need(node.decl.name not in fs, node.decl.name)
                fs[node.decl.name] = node
    w = 32 if width == 64 and not small else 16
    write = loop(fs['ch_write'].body.block_items[2], 'i', 0, 'i < len')
    exact(write, f'k = ((unsigned)(i % ({w}/8)))*8',
          f'out[(len-1)-i] = (i < ((((1030+{w})-1)/{w})*({w}/8))) ? '
          f'((unsigned char)(a->v[i/({w}/8)] >> k)) : (0)')
    return fs


def derive(width, small):
    fs = functions(width, small)
    tag = 'small64' if small else f'ulong{width}'
    digests = ''.join(hashlib.sha256(show(fs[n]).encode()).hexdigest() +
                      f'  {tag}/{n}\n' for n in WATCH)
    return digests, translate(fs)


def main():
    parsed = [derive(32, False), derive(64, False), derive(64, True)]
    need(len({x[1] for x in parsed}) == 1, 'different private action translations')
    pin = ''.join(row[0] for row in parsed)
    if sys.argv[1:] == ['--review']:
        print(pin, end='')
        return
    need(not sys.argv[1:], 'usage: source.py [--review]')
    need(pin == (HERE / 'Reviewed.sha256').read_text(), 'private control template changed')
    print(parsed[0][1], end='')


if __name__ == '__main__':
    main()
