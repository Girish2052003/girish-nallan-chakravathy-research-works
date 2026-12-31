"""Per-instruction control graph, exact stack depth and fixed spill intervals."""
from collections import deque
from dataclasses import dataclass
import re
from capture import need

WIDTH={'BYTE':1,'WORD':2,'DWORD':4,'QWORD':8,'XMMWORD':16}
JUMPS={'jne','je','ja','jae','jb','jbe','js','jns','jmp'}
STACK=re.compile(r'(?:(BYTE|WORD|DWORD|QWORD|XMMWORD) PTR )?\[rsp(\+\w+\*[1248])?([+-]0x[0-9a-f]+)?\]')

def successors(rows):
    by_pc={i.pc:j for j,i in enumerate(rows)}
    succ=[]
    for j,i in enumerate(rows):
        if i.op in ('ret','tail'):
            arcs=[]
        elif i.op in JUMPS:
            arcs=[by_pc[int(i.args,16)]]
            if i.op!='jmp':
                arcs.append(j+1)
        else:
            arcs=[j+1]
        succ.append(arcs)
    return succ

def change(i):
    need(not re.search(r'\b(?:esp|sp|spl)\b',i.args),i)
    if i.op=='push':
        return 8
    if i.op=='pop':
        need(i.args!='rsp',i)
        return -8
    if i.args.startswith('rsp,'):
        need(i.op in ('add','sub'),i)
        return int(i.args[4:],0)*(1 if i.op=='sub' else -1)
    return 0

def depths(rows,succ):
    depth={0:0}
    work=deque([0])
    while work:
        j=work.popleft()
        i=rows[j]
        after=depth[j]+change(i)
        need(after>=0 and after%8==0,i)
        if i.op in ('ret','tail'):
            need(after==0,i)
        if i.op=='call':
            need(after%16==8,('unaligned call',i))
        for k in succ[j]:
            need(k<len(rows) and depth.get(k,after)==after,('inconsistent stack pointer',i))
            if k not in depth:
                depth[k]=after
                work.append(k)
    need(all(i.op=='nop' or j in depth for j,i in enumerate(rows)),'unreachable non-padding')
    return depth

@dataclass(frozen=True)
class Access:
    kind: str
    offset: int
    width: int

def access(i,depth):
    """Signed displacement from the function entry stack pointer."""
    terms=STACK.findall(i.args)
    need(len(terms)==i.args.count('[rsp') and len(terms)<=1,i)
    if terms:
        width,idx,offset=terms[0]
        address=int(offset or '0',0)-depth
        if i.spill:
            need(not idx and width and i.op!='lea',i)
            return Access('spill',address,WIDTH[width])
        if i.op=='lea':
            return Access('address',address,1)
        return Access('indexed' if idx else 'direct',address,WIDTH[width])
    need(not i.spill,i)
    if re.search(r'\brsp\b',i.args) and not i.args.startswith('rsp,'):
        need(i.op=='mov' and i.args.endswith(',rsp'),i)
        return Access('address',-depth,1)
    return None

class Function:
    def __init__(self,mode,unit,name,rows):
        self.mode,self.unit,self.name,self.rows=mode,unit,name,rows
        self.succ=successors(rows)
        self.depth=depths(rows,self.succ)
        self.access={j:access(rows[j],d) for j,d in self.depth.items()}
        pred={j:set() for j in self.depth}
        for j in self.depth:
            for k in self.succ[j]:
                pred[k].add(j)
        self.pred=pred
        self.stack_args=set()
        self.guarded_scans=0
        self.provider_tests=set()
        for j in self.depth:
            i=rows[j]
            if i.op=='call' and (i.args=='rax' or 'QWORD PTR' in i.args):
                need(name in ('ch_keygen','ch_encaps'),i)
                gap=[] if name=='ch_encaps' else [
                    ('mov','r9,QWORD PTR [rsp+0x18]'),('mov','r8,QWORD PTR [rsp+0x20]')]
                k=j+1+len(gap)
                need([(x.op,x.args) for x in rows[j+1:k]]==gap and
                     (rows[k].op,rows[k].args)==('test','eax,eax') and rows[k+1].op=='je' and
                     all(pred[m]=={m-1} for m in range(j+1,k+2)),i)
                self.provider_tests.add(k)
            if i.op=='bsr':
                # Fallthrough from TEST r,r / JE is the only predecessor.
                # Either width of the tested subregister establishes nonzero.
                reg=i.args.split(',')[1]
                tested=rows[j-2].args.split(',')
                need(j>=2 and pred[j]=={j-1} and pred[j-1]=={j-2} and
                     rows[j-1].op=='je' and j not in self.succ[j-1][:1] and
                     rows[j-2].op=='test' and tested==[tested[0]]*2 and
                     reg in ('eax','edx') and tested[0] in (reg,reg[1:]),i)
                self.guarded_scans+=1
            if i.op=='call' and i.args=='collect':
                # Only internal call with a seventh argument. Track it at
                # its push and check the straight-line suffix to the call.
                k=j
                while k>0 and rows[k].op!='push':
                    need(pred[k]=={k-1} and (k==j or (rows[k].op in ('mov','sub','lea') and not change(rows[k]))),i)
                    if k<j:
                        need('[' not in rows[k].args.split(',')[0] or rows[k].spill,rows[k])
                    k-=1
                need(rows[k].op=='push' and self.depth[k]+8==self.depth[j],i)
                self.stack_args.add(k)
        self.slots=sorted({(a.offset,a.width) for a in self.access.values()
                           if a and a.kind=='spill'})
        self.frame=max(self.depth.values())
        self.boundaries=[]
        if not self.slots:
            self.lo=self.hi=0
            return
        self.lo=min(o for o,w in self.slots)
        self.hi=max(o+w for o,w in self.slots)
        need(-self.frame-128<=self.lo<self.hi<=0,(name,'frame'))
        for j,d in self.depth.items():
            i=rows[j]
            a=self.access[j]
            if a and a.kind!='spill':
                need(a.offset>=self.hi,(name,'overlap with ordinary object',self.hi,i,a))
                self.boundaries.append((i.pc,a.kind,a.offset,a.width))
            if i.op=='call':
                need(-d<=self.lo,(name,'callee stack',i))
                self.boundaries.append((i.pc,'call',-d,0))
            if i.op in ('push','pop'):
                start=-d-8 if i.op=='push' else -d
                need(start>=self.hi or start+8<=self.lo,(name,'stack overlap',i))
                self.boundaries.append((i.pc,i.op,start,8))
