"""Distance variant for the public validator under two arithmetic contracts.

Only the guard on p.x and its successor are redirected to typed summaries.
The abstract symbols have no axioms. The intended active-array interpretation
is checked in ../zmod/Scan.lean.
"""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import add
def source():
    unit=add.action()
    start,end=unit.spans["ch_valid"]
    p=unit.notes[start]
    unit.notes[start]=p.replace("/*@ ",r"""/*@ requires 2 < modulus(c->profile);
    requires decoded(c->two,c->profile) == 2;
    """)
    loop=next(k for k in unit.notes if start<k<end and "loop assigns i,count,t,bound" in unit.notes[k])
    unit.notes[loop]=unit.notes[loop].replace('loop assigns',r'''loop invariant 0 <= decoded(p.x,c->profile) < modulus(c->profile);
    loop assigns''').replace(' */',r'''
    loop variant distance(p.x,c->profile); */''')
    ann=r"""
/*@ axiomatic Coordinate {
        logic integer decoded(ch_num x, integer profile);
        logic integer modulus(integer profile);
    }
    logic integer distance(ch_num x, integer profile) =
        decoded(x,profile) == 0 ? 0 : modulus(profile) - decoded(x,profile);
*/
/*@ requires \valid_read(c) && \valid_read(x);
    requires 0 <= decoded(*x,c->profile) < modulus(c->profile);
    assigns \nothing;
    ensures \result == 0 <==> decoded(*x,c->profile) != 0; */
int scan_zero(const ch_ctx *c, const ch_num *x);

/*@ requires \valid_read(c) && \valid(r) && \separated(c,r) && r == x && y == &c->one;
    requires 2 < modulus(c->profile);
    requires 0 <= decoded(*r,c->profile) < modulus(c->profile);
    assigns *r;
    ensures decoded(*r,c->profile) ==
           (\old(decoded(*r,c->profile)) + 1 == modulus(c->profile)
             ? 0 : \old(decoded(*r,c->profile)) + 1); */
void scan_add(const ch_ctx *c, ch_num *r, const ch_num *x, const ch_num *y);
"""
    code=unit.finish()
    i=code.index(unit.notes[start])
    orig=code[i:]
    changed=orig.replace('while (!ch_zero(&p.x))','while (!scan_zero(c,&p.x))').replace('ch_add(c, &p.x','scan_add(c, &p.x')
    add.check(changed.count("scan_zero(")==1 and changed.count("scan_add(")==1,"scan")
    restored=changed.replace('scan_zero(c,&p.x)','ch_zero(&p.x)').replace('scan_add(c, &p.x','ch_add(c, &p.x')
    add.check(restored==orig,"scan adapters")
    return add.annotated('point')+add.LAWS+add.adapt_action(code[:i]+ann+changed)
