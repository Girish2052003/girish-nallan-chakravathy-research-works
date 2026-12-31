#!/usr/bin/env python3
"""Pin the normalized blocks for the two local value refinements."""
import hashlib
from pathlib import Path
import subprocess
import sys
import tempfile

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
from audit import ROOT,FLAGS,tool,parse,require

def relative(rows):
    start=rows[0][0]
    for pc,op,args in rows:
        if op.startswith('j'):
            args=f'{int(args,16)-start:x}'
        yield pc-start,(op+' '+args).strip()

def block(rows,start,expected):
    require(start in rows,('missing block',start))
    pc=list(rows).index(start)
    actual=list(rows.values())[pc:pc+len(expected)]
    require(actual==expected,(hex(start),expected,actual))

def check(small):
    mode=16 if small else 32
    extra=['-DCH_SMALL'] if small else []
    # Public bound is stored at RBP-0x336. Check the ABI offsets of
    # every ch_ctx field used for its construction.
    offset='0x344' if small else '0x348'
    abi=('#include "internal.h"\n#include <stddef.h>\n'
         'typedef char m[offsetof(ch_ctx,sizes)+offsetof(ch_sizes,m_bytes)==0x238?1:-1];\n'
         'typedef char pk[offsetof(ch_ctx,sizes)+offsetof(ch_sizes,pk_bytes)==0x220?1:-1];\n'
         'typedef char h[offsetof(ch_ctx,half)=='+offset+'?1:-1];\n'
         'typedef char w[CH_W=='+str(mode)+'?1:-1];\n')
    subprocess.run(['gcc',*FLAGS,*extra,'-x','c','-fsyntax-only','-'],cwd=ROOT,
                   env={'LC_ALL':'C','PATH':'/usr/bin:/bin'},text=True,check=True,input=abi)
    with tempfile.TemporaryDirectory() as tmp:
        obj=Path(tmp)/'chord.o'
        tool(['gcc',*FLAGS,*extra,'-c','chord.c','-o',str(obj)])
        digest=hashlib.sha256(obj.read_bytes()).hexdigest()
        report=(HERE/'Report.txt').read_text().split(f'## CH_W={mode}')[1].split('##')[0]
        require('OBJECT chord.o '+digest in report, 'object differs from main audit')
        parsed=parse(tool(['objdump','-drw','-Mintel','--no-show-raw-insn',str(obj)]))
    rows=dict(relative(parsed['draw_message']))
    enc=dict(relative(parsed['ch_encaps']))
    block(rows,0x08,['lea r15,[rbp-0x336]','mov r14,rdi'])
    block(rows,0x21,['mov rbx,QWORD PTR [rdi+0x238]'])
    block(rows,0x53,['call memset','mov rsi,QWORD PTR [r14+0x220]','mov rdi,rbx',
                     'lea rdx,[r14+'+offset+']','sub rdi,rsi','add rdi,r15',
                     'call ch_write','xor esi,esi','mov rdi,r12','call ch_set',
                     'mov rcx,r12','mov rdx,rbx','mov rsi,r15','mov rdi,r14','call append',
                     'mov edx,0x9','mov eax,0xff','movzx ecx,BYTE PTR [rbp-0x336]',
                     'mov r8d,eax','shr eax,1','cmp eax,ecx','jb ae','sub edx,0x1','jne a0'])
    block(rows,0xba,['xor r12d,r12d','mov rdi,rax','mov DWORD PTR [rbp-0x364],r8d',
                     'mov r14d,0x100'])
    block(rows,0x102,['call below','mov ecx,0x1','mov rdx,rbx','mov rsi,r13',
                      'sub ecx,r12d','mov rdi,QWORD PTR [rbp-0x348]','mov r15d,eax',
                      'and ecx,eax','or r12d,r15d','call pick','sub r14d,0x1','je 180'])
    block(rows,0x143,['call rax','test eax,eax','jne e8'])
    block(rows,0x167,['mov eax,0xfffffffe','add rsp,0x358'])
    block(rows,0x1de,['mov eax,r12d','jmp 16c'])
    block(enc,0x146,['call draw_message','mov r13d,eax','cmp eax,0xfffffffe','je 1e8'])
    for name,position,op in [('draw_message',0xa7,'jb'),('ch_encaps',0x151,'je')]:
        absolute=parsed[name][0][0]+position
        require(f'REVIEW chord.o+0x{absolute:x} branch  {op} ' in report,
                ('missing review site',name))
    print('CH_W',mode,'chord.o',digest)
    for name,entries in [('draw_message',rows),('ch_encaps',enc)]:
        print(name,'base',hex(parsed[name][0][0]))
        for off,inst in entries.items():
            if name=='draw_message' or 0x146<=off<=0x151 or off>=0x1e8:
                print(f'  +{off:03x} {inst}')

if __name__=='__main__':
    check(False)
    check(True)
