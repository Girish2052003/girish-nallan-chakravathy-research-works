from dataclasses import dataclass
from capture import need
from provenance import memory,address,immediate,width,Ptr

@dataclass(frozen=True)
class Load:
    j:int
    pc:int
    kind:str
    op:str
    span:int
    loc:object
    expr:str

def classify(p):
    rows={}
    for j in sorted(p.ins):
        ins=p.ins[j]
        i=ins.i
        if i.op=='rep':
            if not i.args.startswith('movs'):
                continue
            expr='[rsi]'
            loc=p.positions[j].get('rsi')
            n=8*immediate(p.f,p.steps,j,'rcx','ecx')
            kind='repeat'
        elif i.op in ('pop','ret'):
            expr='[rsp]'
            loc=Ptr('stack',-ins.depth)
            n=8
            kind='return' if i.op=='ret' else 'restore'
        elif ins.callee=='memcpy':
            expr='[rsi]'
            loc=p.positions[j].get('rsi')
            n=0
            kind='memcpy'
        else:
            expr=memory(i)
            if not expr or i.op=='lea':
                continue
            need('address' in p.steps[j].watch,i)
            if ins.store and i.op.startswith('mov'):
                need(i.args.startswith(expr+','),i)
                continue
            n=width(expr)
            loc=address(expr,p.positions[j])
            kind=('spill' if i.spill else 'rip' if '[rip' in expr else
                  'RMW' if ins.store else 'data')
        need(i.pc not in rows,i)
        rows[i.pc]=Load(j,i.pc,kind,i.label,n,loc,expr)
    return rows


def buffers(p):
    rows={}
    for j in sorted(p.ins):
        ins=p.ins[j]
        name=ins.callee
        if name in ('ch_read','ch_write','ch_shake'):
            expr='[rsi]' if name=='ch_read' else '[rdx]'
            i=ins.i
            rows[i.pc]=Load(j,i.pc,name,i.label,0,None,expr)
    return rows
