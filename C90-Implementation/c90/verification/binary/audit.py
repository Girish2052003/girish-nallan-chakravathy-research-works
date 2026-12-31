#!/usr/bin/env python3
"""Dependency screen on a pinned GCC x86-64 build. Read README before use."""
from collections import deque
from pathlib import Path
import hashlib
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
FILES = 'action chord field point shake'.split()
FLAGS = ('-std=c90 -pedantic-errors -Wall -Wextra -Werror -O2 -fno-inline '
         '-fno-ipa-cp -fno-ipa-sra -fno-ipa-ra -fno-optimize-sibling-calls '
         '-fno-omit-frame-pointer -fno-tree-vectorize -mno-sse -mno-mmx').split()
P,S,C = 'public','unknown','public-buffer'
ARG = ['rdi','rsi','rdx','rcx','r8','r9']
CLOBBER = ARG + ['r10','r11','rax','flags']

# Integer argument registers only. p = public value/address, c = public
# address with publicly readable contents, s = arbitrary scalar.
# ABI stack arguments are public pointers and lengths. Payload memory
# defaults to unknown even when the pointer itself is public.
CONTRACTS = dict(
    pick='ppps',keep='pps',below='ppp',exponents='cpppp',output='ppp',
    fold='cp',base_action='cpp',append='cppp',message='cpp',pop='cppp',
    draw_message='cppp',translate='cppp',apply_pad='cpppp',hash='cppppp',
    encrypt='cppppp',ch_keygen='pppppp',ch_encaps='pppppp',ch_decaps='pppppp',
    prefix_count='pp',ratio_term='cpppp',differential='cpppp',twice='cppp',
    quotient='cpppp',carriers='cppp',start_curve='cpp',multiple='cpppp',
    slot='cppppp',finish_curve='cpp',ch_act='cppp',ch_param='cppp',
    select_words='ppsp',add_words='pppp',sub_words='pppp',pad='pp',
    reduce_once='cp',ch_clear='pp',ch_set='ps',ch_select='pps',
    ch_lt='pp',ch_cmp='pp',ch_zero='p',ch_bits='c',ch_at='cp',
    ch_read='ppp',ch_write='ppp',ch_scale='pp',ch_div='cp',
    ch_iadd='ppp',ch_isub='ppp',ch_add='cppp',ch_sub='cppp',ch_half='cpp',
    ch_mul='cppp',ch_sqr='cpp',power='cppp',ch_mont='cpp',ch_norm='cpp',
    ch_inv='cpp',ch_leg='cp',
    rotate='ssp',xor_lane='ssss',wipe='pp',permute='p',half_at='pp',
    absorb='pps',ch_shake='pppp')
EXCLUDED = dict(ch_init='pp',ch_valid='pp',unpack='pppp',ch_bound='pp',
                collect='pppppp',ch_get_sizes='pp')
EXTERNAL = dict(memcpy='ppp',memset='psp',rng='ppp')
SIG = {**CONTRACTS,**EXCLUDED,**EXTERNAL}
PUBLIC_RET = set(EXTERNAL) | set(EXCLUDED) | {'ch_bits','ch_at','ch_div','prefix_count','half_at'}
API = {'ch_keygen','ch_encaps','ch_decaps'}
REG = {}
for group in ('rax eax ax al','rbx ebx bx bl','rcx ecx cx cl','rdx edx dx dl',
              'rsi esi si sil','rdi edi di dil','rbp ebp bp bpl','rsp esp sp spl',
              *(f'r{i} r{i}d r{i}w r{i}b' for i in range(8,16))):
    names=group.split()
    for name,bits in zip(names,(64,32,16,8)):
        REG[name]=(names[0],bits)
REG['rip']=('rip',64)

def require(condition,detail):
    if not condition:
        raise ValueError(detail)

def combine(*values):
    return S if S in values else P

def join(a,b):
    if a==b:
        return a
    return combine(a,b)

def public_args(contract):
    state={'rsp':P,'rip':C}
    for reg,kind in zip(ARG,contract):
        if kind!='s':
            state[reg]=C if kind=='c' else P
    return state

def parse(dump):
    require('file format elf64-x86-64' in dump,'unexpected target')
    functions={}
    for line in dump.splitlines():
        if line.endswith('>:'):
            name=line.split('<')[1][:-2]
            require(name not in functions,name)
            rows=functions[name]=[]
        elif not line.strip() or 'file format' in line or line=='Disassembly of section .text:':
            continue
        else:
            m=re.fullmatch(r'\s*([0-9a-f]+):\s+(\S+)(.*)',line)
            require(m,line)
            pc,op,rest=m.groups()
            rel=re.search(r'R_X86_64_PLT32\s+(\w+)-0x4$',rest)
            if 'R_X86_64' in rest:
                require((op=='call' and rel) or
                        (op=='lea' and 'R_X86_64_PC32' in rest and '.rodata' in rest), line)
            args=re.split(r'#|\t[0-9a-f]+:',rest)[0].strip()
            if op=='call':
                target=re.fullmatch(r'[0-9a-f]+ <(\w+)>',args)
                require(rel or target or args in REG,line)
                args=rel[1] if rel else target[1] if target else args
            elif op.startswith('j'):
                require(re.fullmatch(r'[0-9a-f]+ <[^>]+>',args),line)
                args=args.split()[0]
            rows.append((int(pc,16),op,args))
    return functions

def analyze(name,rows,contract,spills=True,ctx=None):
    """Fixed point over CFG edges. Absence of a key denotes unknown."""
    index={pc:i for i,(pc,_,_) in enumerate(rows)}
    require(len(index)==len(rows),name)
    states={0:public_args(contract)}
    work=deque([0])
    events=set()
    warnings=set()
    edges=set()
    def send(i):
        require(0<=i<len(rows),('fallthrough',name,hex(pc)))
        edges.add((idx,i))
        if i not in states:
            states[i]=dict(r)
        else:
            old=states[i]
            common={k:join(v,r[k]) for k,v in old.items() if k in r}
            if old==common:
                return
            states[i]=common
        work.append(i)
    while work:
        idx=work.popleft()
        r=dict(states[idx])
        pc,op,args=rows[idx]
        a=[x.strip() for x in args.split(',')]
        def watch(kind,tag):
            events.add((pc,kind))
            if tag==S:
                warnings.add((pc,kind,op,args))
        def get(reg):
            return r.get(reg,S)
        def put(key,tag):
            if tag==S:
                r.pop(key,None)
            else:
                r[key]=tag
        def addr(expr,access):
            match=re.fullmatch(r'(?:[A-Z]+ PTR (?:ds:|es:)?)?\[(.+)\]',expr)
            require(match,expr)
            terms=match[1]
            require(re.fullmatch(r'(?:[a-z0-9]+|\*|\+|-)+',terms),terms)
            regs=[]
            for term in re.split(r'[+*-]',terms):
                if term in REG:
                    regs.append(REG[term][0])
                else:
                    require(re.fullmatch('0x[0-9a-f]+|[0-9]+',term),term)
            values=[get(x) for x in regs]
            tag=combine(*values)
            if access:
                watch('address',tag)
            if tag==P and regs and get(regs[0])==C and values.count(C)==1:
                return C
            return tag
        def frame(expr):
            m=re.fullmatch(r'(BYTE|WORD|DWORD|QWORD) PTR \[rbp([+-]0x[0-9a-f]+)\]',expr)
            if not m or not spills:
                return None
            return (int(m[2],16),{'BYTE':1,'WORD':2,'DWORD':4,'QWORD':8}[m[1]])
        def read(x):
            if x in ("ah","bh","ch","dh"):
                return get("r"+x[0]+"x")
            if x in REG:
                b,width=REG[x]
                if width==8:
                    return r.get('lo:'+b,get(b))
                return get(b)
            if re.fullmatch(r'-?(0x[0-9a-f]+|\d+)',x):
                return P
            origin=addr(x,True)
            f=frame(x)
            if f:
                offset,size=f
                if name in API:
                    require(ctx is not None, 'missing frame layout')
                    if (offset,size) in ((ctx,1),(ctx+0x220,8),(ctx+0x228,8),
                                        (ctx+0x230,8),(16,8),(24,8),(32,8)):
                        return P
                return get(f)
            return P if origin==C else S
        def write(x,tag):
            if x in REG:
                b,width=REG[x]
                r.pop('lo:'+b,None)
                if width<32:
                    put('lo:'+b,tag)
                    tag=combine(tag,get(b))
                if width<64 and tag==C:
                    tag=P
                put(b,tag)
                return
            addr(x,True)
            f=frame(x)
            if f:
                off,size=f
                for cell in list(r):
                    if isinstance(cell,tuple) and cell[0]<off+size and off<cell[0]+cell[1]:
                        del r[cell]
                put(f,tag)
        def flags(t):
            put('flags',t)
        if op in ('cs','data16','nop','xchg'):
            require(op=='nop' or 'nop' in args or (op=='xchg' and a[0]==a[1]),args)
        elif op=='lea':
            write(a[0],addr(a[1],False))
        elif op in ('mov','movabs','movsx','movzx'):
            write(a[0],read(a[1]))
        elif op in ('cmp','test','bt'):
            require(op!='bt' or a[0] in REG, args)
            flags(combine(*map(read,a)))
        elif op in ('and','or','xor','sbb','add','sub','neg','not','imul',
                    'rol','shrd','shr','shl','sar','bsr'):
            require(len(a)>=2 or op in ('neg','not'),(op,args))
            inputs=a[1:] if op=='imul' and len(a)==3 else a
            v=combine(*map(read,inputs))
            if op=='sbb':
                v=combine(v,get('flags'))
            if op in ('xor','sub') and a[0]==a[1]:
                v=P
            if op in ('bsr','rol','sar','shr','shl','shrd'):
                watch('scan' if op=='bsr' else 'shift-count',read(a[-1]))
            if op=='bsr':
                v=combine(v,read(a[0]))
            dest=v
            if op in ('add','sub') and read(a[0])==C and re.fullmatch('0x[0-9a-f]+|[0-9]+',a[1]):
                dest=C
            write(a[0],dest)
            if op!='not':
                unknown = op in ('imul','rol','bsr') or (op in ('shr','shl','sar','shrd') and a[-1]!='1')
                flags(S if unknown else v)
        elif op=='div':
            v=combine(read(a[0]),get('rdx'),get('rax'))
            watch('divide',v)
            write('rdx',v)
            write('rax',v)
            flags(S)
        elif op.startswith('set'):
            write(a[0],get('flags'))
        elif op.startswith('cmov'):
            write(a[0],combine(get('flags'),*map(read,a)))
        elif op in ('push','pop','leave','ret'):
            watch('stack',get('rsp'))
            if op=='pop':
                write(a[0],S)
            if op=='push':
                read(a[0])
            if op=='leave':
                watch('stack',get('rbp'))
                write('rsp',get('rbp'))
                write('rbp',S)
            if op=='ret':
                continue
        elif op=='rep':
            require(args.startswith(('movs ','stos ')),args)
            watch('repeat',get('rcx'))
            for ptr in (['rdi','rsi'] if args.startswith('movs ') else ['rdi']):
                watch('address',get(ptr))
                write(ptr,combine(get(ptr),get('rcx')))
            write('rcx',P)
        elif op=='call':
            watch('stack',get('rsp'))
            callee=args
            if callee in REG:
                require(name in ('draw_message','ch_keygen'),name)
                watch('indirect',read(callee))
                callee='rng'
            require(callee in SIG,callee)
            for reg,kind in zip(ARG,SIG[callee]):
                if kind!='s':
                    watch('call:'+callee+':'+reg,get(reg))
            for reg in CLOBBER:
                put(reg,S)
                r.pop('lo:'+reg,None)
            if callee in PUBLIC_RET or (name=='ch_encaps' and callee in ('ch_zero','ch_cmp')):
                write('rax',P)
        elif op in ('je','jne','ja','jae','jb','jbe','jns','js','jmp'):
            if op!='jmp':
                watch('branch',get('flags'))
            send(index[int(args,16)])
            if op=='jmp':
                continue
        else:
            raise ValueError((name,hex(pc),op,args))
        send(idx+1)
    return states,edges,events,warnings

def selftest():
    def unknown(seq,contract='pp',spills=True):
        rows=[(i,*line.split(' ',1)) for i,line in enumerate(seq+['ret '])]
        return {kind for _,kind,_,_ in analyze('fixture',rows,contract,spills)[3]}
    require('branch' in unknown(['test edi,edi','je 2'],'s'),'secret test')
    require('branch' in unknown(['mov eax,DWORD PTR [rdi]','cmp eax,1','jne 3']),'payload')
    require('address' in unknown(['mov al,BYTE PTR [rdi+rsi*1]'],'ps'),'index')
    require('repeat' in unknown(['rep movs QWORD PTR es:[rdi],QWORD PTR ds:[rsi]']),'count')
    require('call:ch_zero:rdi' in unknown(['call ch_zero'],'s'),'argument')
    require('divide' in unknown(['div rsi']),'division')
    require('branch' in unknown(['xor eax,eax','test edi,edi','je 4','mov eax,esi',
                                 'test eax,eax','jne 6'],'ps'),'merge')
    require('address' in unknown(['xor eax,eax','mov ebx,DWORD PTR [rdi+rax*4]',
                                   'mov eax,esi','test edi,edi','jne 1'],'ps'),'back edge')
    require('address' in unknown(['xor eax,eax','mov al,BYTE PTR [rdi]',
                                   'mov ebx,DWORD PTR [rax]']),'partial register')
    require(not unknown(['test esi,esi','je 3','mov ebx,DWORD PTR [rdi]']),'public control')
    try:
        unknown(['unhandled rax'])
    except ValueError:
        pass
    else:
        raise ValueError('unsupported instruction accepted')
    print('Fixture checks passed')

def tool(argv):
    return subprocess.check_output(argv,cwd=ROOT,env={'LC_ALL':'C','PATH':'/usr/bin:/bin'},
                                   text=True)

def build(mode,extra):
    print('\n##',mode,*extra)
    ctx=-0x580 if extra else -0x590
    # Sizes are public fields of ch_ctx. Verify this translation unit's
    # layout rather than assuming offsets from the other limb mode.
    abi = ('#include "internal.h"\n#include <stddef.h>\n'
           'typedef char size_ok[offsetof(ch_ctx,sizes)==0x220 ? 1 : -1];\n'
           'typedef char pk_ok[offsetof(ch_sizes,pk_bytes)==0 ? 1 : -1];\n'
           'typedef char sk_ok[offsetof(ch_sizes,sk_bytes)==8 ? 1 : -1];\n'
           'typedef char ct_ok[offsetof(ch_sizes,ct_bytes)==16 ? 1 : -1];\n'
           'typedef char limb_ok[CH_W=='+('16' if extra else '32')+' ? 1 : -1];\n')
    subprocess.run(['gcc',*FLAGS,*extra,'-x','c','-fsyntax-only','-'],cwd=ROOT,
                   env={'LC_ALL':'C','PATH':'/usr/bin:/bin'},text=True,check=True,input=abi)
    seen=set()
    totals=[0]*7
    with tempfile.TemporaryDirectory() as tmp:
        for unit in FILES:
            obj=Path(tmp)/(unit+'.o')
            tool(['gcc',*FLAGS,*extra,'-c',unit+'.c','-o',str(obj)])
            digest=hashlib.sha256(obj.read_bytes()).hexdigest()
            print('\nOBJECT',unit+'.o',digest)
            dump=tool(['objdump','-drw','-Mintel','--no-show-raw-insn',str(obj)])
            functions=parse(dump)
            print('function                  insn  edges   jcc  mem   rep  unknown  strict-unknown')
            for name,rows in functions.items():
                require(name in SIG and name not in seen,name)
                seen.add(name)
                if name in EXCLUDED:
                    print(f'{name:<25} outside policy')
                    continue
                if name in API:
                    require(any(op=='lea' and args.endswith(f'[rbp-0x{-ctx:x}]')
                                for _,op,args in rows[:16]), ('context base',name))
                states,edges,events,warn=analyze(name,rows,CONTRACTS[name],ctx=ctx)
                strict=analyze(name,rows,CONTRACTS[name],False)[3]
                counts=[len(states),len(edges),*(sum(k==target for _,k in events)
                           for target in ['branch','address','repeat']),len(warn),len(strict)]
                totals=[a+b for a,b in zip(counts,totals)]
                print(f'{name:<25}'+''.join(f'{v:5d}' for v in counts[:5])+
                      f'{counts[5]:8d} {counts[6]:10d}')
                for pc,kind,op,args in sorted(warn):
                    print(f'  REVIEW {unit}.o+0x{pc:x} {kind}  {op} {args}')
                    pos=next(i for i,row in enumerate(rows) if row[0]==pc)
                    for where,instr,operands in rows[max(0,pos-5):pos+1]:
                        print(f'    {where:x} {instr} {operands}')
                if strict:
                    addresses={pc for pc,_,_,_ in strict}
                    print('  strict sites '+' '.join(f'{pc:x}' for pc in sorted(addresses)))
    require(seen==set(CONTRACTS)|set(EXCLUDED),('symbol mismatch',set(SIG)-seen))
    print('\nTOTAL analyzed functions',len(CONTRACTS),'excluded',len(EXCLUDED))
    print('reachable=%d edges=%d jcc=%d mem=%d rep=%d unknown=%d strict-unknown=%d'%tuple(totals))

def main():
    selftest()
    print(tool(['gcc','--version']).splitlines()[0])
    print(tool(['objdump','--version']).splitlines()[0])
    print('CFLAGS',' '.join(FLAGS))
    build('CH_W=32',[])
    build('CH_W=16',['-DCH_SMALL'])
    print('\nReports include unresolved obligations. See README.md.')
if __name__=='__main__':
    main()
