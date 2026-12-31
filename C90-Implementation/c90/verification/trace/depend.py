"""Relational dependency transfer for the x86-64 subset emitted by this build."""
from collections import defaultdict,deque
from dataclasses import dataclass
import re
from capture import need
from frame import JUMPS

# Register parameters, System V AMD64. P covers the value passed in the
# register, not memory contents. S permits arbitrary data.
SIG=dict(append='pppp',pop='pppp',translate='pppp',apply_pad='ppppp',encrypt='pppppp',
         ch_keygen='ppppppp',ch_encaps='ppppppppp',ch_decaps='ppppppp',
         ratio_term='ppppp',differential='ppppp',twice='pppp',multiple='ppppp',
         collect='ppppppp',ch_act='pppp',ch_valid='pp',ch_param='pppp',
         ch_clear='pp',ch_set='ps',ch_select='pps',ch_lt='pp',ch_cmp='pp',ch_zero='p',
         ch_bits='p',ch_at='pp',ch_read='ppp',ch_write='ppp',ch_scale='pp',ch_div='pp',
         ch_iadd='ppp',ch_isub='ppp',ch_add='pppp',ch_sub='pppp',ch_half='ppp',
         ch_mul='pppp',power='pppp',ch_sqr='ppp',ch_mont='ppp',ch_norm='ppp',ch_inv='ppp',
         ch_leg='pp',ch_init='pp',ch_get_sizes='pp',ch_bound='pp',permute='p',ch_shake='pppp')
EXTERN=dict(memcpy='ppp',memset='psp',rng='ppp')
ARG=['rdi','rsi','rdx','rcx','r8','r9']
REG={}
# Three slices per integer register. The high slice covers bits 16..63.
# A 32-bit write defines the whole register via zero extension. Reading
# bits 0..31 conservatively includes all high bits.
for j,group in enumerate(('rax eax ax al','rbx ebx bx bl','rcx ecx cx cl','rdx edx dx dl',
                          'rsi esi si sil','rdi edi di dil','rbp ebp bp bpl','rsp esp sp spl',
                          *(f'r{i} r{i}d r{i}w r{i}b' for i in range(8,16)))):
    for name,b in zip(group.split(),(7,7,3,1)):
        REG[name]=b<<(3*j)
    if j<4:
        REG['abcd'[j]+'h']=2<<(3*j)
VEC=[f'xmm{i}' for i in range(16)]
for j,v in enumerate(VEC):
    REG[v]=1<<(48+j)
CF,ZF,SF,OF=(1<<j for j in range(64,68))
FLAGS=CF|ZF|SF|OF
PRIV=68

def bits(mask):
    while mask:
        b=mask&-mask
        yield b
        mask^=b

def combine(items):
    result=0
    for v in items:
        result|=v
    return result

CLOBBER=FLAGS|combine(REG[r] for r in ARG+['r10','r11','rax']+VEC)
def parameters(name):
    contract=SIG[name] if name in SIG else EXTERN[name]
    return combine(REG[r] for r,t in zip(ARG,contract) if t=='p')

def condition(code):
    return {'e':ZF,'ne':ZF,'s':SF,'ns':SF,'b':CF,'ae':CF,'be':CF|ZF,
            'a':CF|ZF,'g':ZF|SF|OF}[code]

def tag(f,i,what):
    return f'{f.name}@{i.pc:x}:{what}'

@dataclass(frozen=True)
class Write:
    dest: int
    reads: int
    origin: str

class Step:
    def __init__(self,f,j):
        i=f.rows[j]
        self.i=i
        self.effects=[]
        self.watch=defaultdict(int)
        self.call=None
        self.store=False
        self.origins=set()
        access=f.access[j]
        op=i.op
        args=i.args
        a=args.split(',')
        def watch(k,mask):
            self.watch[k]|=mask
        def assign(mask,deps,origin=''):
            if mask:
                self.effects.append(Write(mask,deps,origin))
        def location(x,touch=True):
            m=re.fullmatch(r'(?:(?:BYTE|WORD|DWORD|QWORD|XMMWORD) PTR )?\[(.+)\]',x)
            need(m,x)
            deps=0
            for token in re.split(r'[+*-]',m[1]):
                if token in REG:
                    deps|=REG[token]
                else:
                    need(re.fullmatch(r'0x[0-9a-f]+|\d+|rip',token),token)
            if touch:
                watch('address',deps)
            return deps
        def slot():
            need(access and access.kind=='spill',i)
            t=(access.offset,access.width)
            return 1<<(PRIV+f.slots.index(t))
        def read(x):
            if x in REG:
                return REG[x]
            if re.fullmatch(r'-?(0x[0-9a-f]+|\d+)',x):
                return 0
            deps=location(x)
            if i.spill:
                deps|=slot()
            elif x.find('[rip')<0:
                if access and 8<=access.offset and access.kind=='direct':
                    need(access.offset+access.width<=8*(len(SIG[f.name])-5) and
                         set(SIG[f.name][6:])=={'p'},('stack arg',i))
                else:
                    self.origins.add(tag(f,i,'memory'))
            return deps
        def write(x,deps,origin=''):
            if x in REG:
                assign(REG[x],deps,origin)
            else:
                location(x)
                self.store=True
                if i.spill:
                    m=slot()
                    for k,(off,width) in enumerate(f.slots):
                        b=1<<(PRIV+k)
                        if (b!=m and off<access.offset+access.width and access.offset<off+width):
                            assign(b,0,tag(f,i,'overlap'))
                    assign(m,deps,origin)
        def source():
            need(len(self.origins)<=1, i)
            return next(iter(self.origins),'')
        if op=='nop':
            pass
        elif op=='lea':
            write(a[0],location(a[1],False))
        elif op in ('mov','movabs','movsx','movzx','movsxd','movd','movq','movaps','movups',
                    'movdqa','movdqu'):
            deps=read(a[1])
            write(a[0],deps,source())
        elif op in ('pand','por','pxor','pcmpeqb','pshufd','pshuflw','psrldq','psrlq',
                    'punpckhbw','punpckhdq','punpckhwd','punpcklbw','punpckldq','punpcklwd',
                    'movhlps'):
            inputs=a[1:] if op in ('pshufd','pshuflw') else a
            deps=combine(read(x) for x in inputs)
            if op in ('pxor','pcmpeqb') and a[0]==a[1]:
                deps=0
            if op.startswith('ps'):
                need(re.fullmatch(r'0x[0-9a-f]+|\d+',a[-1]),i)
            write(a[0],deps,source())
        elif op in ('cmp','test','bt','btc'):
            deps=combine(read(x) for x in a)
            if j in f.provider_tests:
                # The only public part of the ABI result is TEST EAX,EAX's
                # zero flag. Success values and the other flags may differ.
                assign(ZF,0,tag(f,i,'provider-zero'))
                assign(FLAGS&~ZF,deps)
            elif op in ('bt','btc'):
                need(a[0] in REG or (op=='btc' and a[1]=='0x1f'),i)
                watch('bit-index',read(a[1]))
                assign(CF,deps,source())
                assign(ZF|SF|OF,0,tag(f,i,'undefined-flags'))
                if op=='btc':
                    write(a[0],deps,source())
            else:
                assign(FLAGS,deps,source())
        elif op in ('add','sub','and','or','xor','sbb','neg','not','imul','bsr',
                    'shl','shr','shrd','rol','sar'):
            need(len(a)>=2 or op in ('neg','not'),i)
            operands=a[1:] if op=='imul' and len(a)==3 else a
            deps=combine(read(x) for x in operands)
            if op in ('xor','sub') and a[0]==a[1]:
                deps=0
            if op=='sbb':
                deps|=CF
            if op=='bsr':
                # On zero source the architectural destination is undefined.
                # All observed bsr sites use the same source and destination.
                watch('bit-scan',read(a[1]))
                need(a[0]==a[1],i)
            if op in ('shl','shr','shrd','rol','sar'):
                watch('shift',read(a[-1]))
            write(a[0],deps,source())
            if op=='not':
                pass
            elif op=='imul':
                assign(CF|OF,deps,source())
                assign(SF|ZF,0,tag(f,i,'undefined-flags'))
            elif op=='bsr':
                assign(ZF,deps,source())
                assign(CF|OF|SF,0,tag(f,i,'undefined-flags'))
            elif op in ('shl','shr','shrd','rol','sar'):
                if a[-1] in ('0x1','1') and op!='rol':
                    assign(FLAGS,deps,source())
                elif op=='shr' and args=='rdx,0x38' and f.unit=='tape':
                    # The count is exactly 56 in 64 bits. ZF is defined by
                    # the result. In particular OF is not defined here.
                    assign(ZF,deps,source())
                    assign(FLAGS&~ZF,0,tag(f,i,'shift-flags'))
                else:
                    assign(FLAGS,0,tag(f,i,'shift-flags'))
            else:
                assign(FLAGS,deps,source())
        elif op=='div':
            deps=REG['rdx']|REG['rax']|read(a[0])
            need(a[0] in REG,i)
            watch('divide',deps)
            assign(REG['rdx']|REG['rax'],deps)
            assign(FLAGS,0,tag(f,i,'undefined-flags'))
        elif op.startswith('set'):
            write(a[0],condition(op[3:]))
        elif op.startswith('cmov'):
            deps=combine(read(x) for x in a)|condition(op[4:])
            write(a[0],deps,source())
        elif op in ('push','pop','ret'):
            watch('stack',REG['rsp'])
            if op=='pop':
                write(a[0],0,tag(f,i,'restore'))
            if op=='push':
                dep=read(a[0])
                if j in f.stack_args:
                    need(not self.origins,i)
                    watch('stack-argument',dep)
        elif op=='rep':
            need(args in ('movs QWORD PTR es:[rdi],QWORD PTR ds:[rsi]',
                          'stos QWORD PTR es:[rdi],rax'),i)
            m=REG['rdi']|(REG['rsi'] if args.startswith('movs') else 0)
            watch('address',m)
            watch('count',REG['rcx'])
            assign(REG['rcx'],0)
            assign(m,m|REG['rcx'])
            self.store=True
        elif op in ('call','tail'):
            watch('stack',REG['rsp'])
            callee=args
            if args in REG or '[' in args:
                need(f.name in ('ch_keygen','ch_encaps') and op=='call',i)
                watch('target',read(args))
                need(not self.origins,i)
                callee='rng'
            self.call=callee
            public=parameters(callee)
            watch('call',public)
            if op=='call':
                ret=REG['rax']
                assign(ret,public,tag(f,i,'result-'+callee))
                assign(CLOBBER&~ret,0,tag(f,i,'clobber-'+callee))
        elif op in JUMPS:
            if op!='jmp':
                watch('branch',condition(op[1:]))
        else:
            raise ValueError(f'unsupported instruction {i}')
        self.kills=combine(e.dest for e in self.effects)
        need(self.kills==sum(e.dest for e in self.effects),('overlap',i))
        self.observed=combine(self.watch.values())
        self.clobber=self.kills&CLOBBER

def union_origins(state,deps):
    return frozenset().union(*(state.get(b,()) for b in bits(deps)))

def classify(f,public=frozenset()):
    steps={j:Step(f,j) for j in f.depth}
    universe=(1<<(PRIV+len(f.slots)))-1
    entry=parameters(f.name)|REG['rsp']
    states={0:{b:frozenset([f'entry/{f.name}/{b.bit_length()-1}']) for b in bits(universe^entry)}}
    q=deque([0])
    while q:
        j=q.popleft()
        before=states[j]
        after=dict(before)
        for e in steps[j].effects:
            deps=union_origins(before,e.reads)
            if e.origin and e.origin not in public:
                deps=deps|{e.origin}
            for b in bits(e.dest):
                if deps:
                    after[b]=deps
                else:
                    after.pop(b,None)
        for k in f.succ[j]:
            if k not in states:
                states[k]=dict(after)
            else:
                changed=False
                for b,value in after.items():
                    old=states[k].get(b,frozenset())
                    if not value<=old:
                        states[k][b]=old|value
                        changed=True
                if not changed:
                    continue
            q.append(k)
    demands=defaultdict(set)
    for j,s in steps.items():
        for what,mask in s.watch.items():
            for v in union_origins(states[j],mask):
                demands[v].add((j,what))
    return steps,states,demands
