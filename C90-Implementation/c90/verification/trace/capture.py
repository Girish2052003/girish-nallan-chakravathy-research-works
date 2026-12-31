"""Pin annotated GCC instruction locations to unchanged library objects."""
from dataclasses import dataclass
from hashlib import sha256
from pathlib import Path
import re
import struct
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
C90 = HERE.parents[1]
UNITS = 'chord action point field shake'.split()
FLAGS = '-O3 -std=c90 -pedantic-errors -Wall -Wextra -Werror'.split()
ENV = {'LC_ALL':'C', 'PATH':'/usr/bin:/bin', 'SOURCE_DATE_EPOCH':'1'}

def need(cond, message):
    if not cond:
        raise ValueError(message)

def tool(*argv):
    return subprocess.check_output(argv, cwd=C90, env=ENV, text=True)

def sha(b):
    return sha256(b).hexdigest()

def string(table, i):
    return table[i:table.index(0,i)].decode('ascii')

def allocated(obj):
    """ELF allocated section bytes and relocation targets independent of symbol indices."""
    b=obj.read_bytes()
    need(b[:6]==b'\x7fELF\x02\x01' and b[16:20]==b'\x01\x00\x3e\x00','ELF64 x86-64 relocatable')
    start=struct.unpack_from('<Q',b,40)[0]
    entry,count,strings=struct.unpack_from('<HHH',b,58)
    need(entry==64 and 0<strings<count,'bad section table')
    sec=[struct.unpack_from('<IIQQQQIIQQ',b,start+i*64) for i in range(count)]
    def payload(i):
        _,typ,_,_,off,n,*_=sec[i]
        return bytes(n) if typ==8 else b[off:off+n]
    keys=[string(payload(strings),r[0]) for r in sec]
    chunks={}
    refs=[]
    for i,(_,typ,flags,_,_,size,link,info,align,entsize) in enumerate(sec):
        if flags&2:
            need(keys[i] not in chunks,keys[i])
            chunks[keys[i]]=(typ,flags,align,payload(i))
        if typ not in (4,9) or not (sec[info][2]&2):
            continue
        need(typ==4 and entsize==24 and size%24==0 and sec[link][1]==2,'expected RELA')
        syms=payload(link)
        names=payload(sec[link][6])
        for off,ident,addend in struct.iter_unpack('<QQq',payload(i)):
            n,k,vis,idx,val,sz=struct.unpack_from('<IBBHQQ',syms,24*(ident>>32))
            refs.append((keys[info],off,ident&0xffffffff,addend,string(names,n),
                         k,vis,keys[idx] if idx<count else idx,val,sz))
    return chunks,refs

def annotate(src,dst):
    labels={}
    body=[]
    line=0
    for raw in src.read_text().splitlines():
        loc=re.match(r'^# \w+\.c:(\d+):',raw)
        if loc:
            line=int(loc[1])
        if re.match(r'^\s+[a-z]',raw):
            label=f'trace_site_{len(labels)}'
            labels[label]=(line,raw.partition('#')[2].strip())
            body.append(label+':')
        body.append(raw)
    dst.write_text('\n'.join(body)+'\n')
    return labels

@dataclass(frozen=True)
class Insn:
    pc: int
    op: str
    args: str
    src: int
    note: str
    raw: bytes
    @property
    def spill(self):
        return '%sfp' in self.note
    @property
    def label(self):
        return f'{self.pc:x} {self.op} {self.args}'.rstrip()

def decode(obj,marks,code,*,tape=False):
    functions={}
    expect=0
    for line in tool('objdump','-drw','-Mintel',str(obj)).splitlines():
        if line.endswith('>:'):
            name=line.split('<')[1][:-2]
            need(name not in functions and re.fullmatch(r'\w+',name),name)
            rows=functions[name]=[]
        elif not line.strip() or 'file format' in line or line=='Disassembly of section .text:':
            continue
        else:
            m=re.fullmatch(r'\s*([0-9a-f]+):\t([0-9a-f ]+)\t(\S+)(.*)',line)
            need(m,line)
            hexpc,encoded,op,rest=m.groups()
            pc=int(hexpc,16)
            raw=bytes.fromhex(encoded)
            need(pc==expect and code[pc:pc+len(raw)]==raw,line)
            expect+=len(raw)
            rel=re.search(r'R_X86_64_PLT32\s+(\w+)-0x4$',rest)
            if '[rip' in rest:
                if tape and 'R_X86_64_PC32' not in rest:
                    # Only the two local function addresses in tape.o.
                    # Each RIP-relative LEA must encode &tape_read exactly.
                    prefix={'ch_tape_keygen':bytes.fromhex('488d15'),
                            'ch_tape_encaps':bytes.fromhex('4c8d05')}
                    need(name in prefix and op=='lea' and len(raw)==7 and
                         raw[:3]==prefix[name] and rest.endswith('# 0 <tape_read>') and
                         pc+7+int.from_bytes(raw[3:],'little',signed=True)==0 and
                         functions['tape_read'][0].pc==0,line)
                else:
                    need('R_X86_64_PC32' in rest,line)
            if 'R_X86_64' in rest:
                need((op in ('call','jmp') and rel) or
                     ('[rip' in rest and 'R_X86_64_PC32' in rest and
                      re.search(r'\s(?:\.rodata|\.LC\d+)[-+]0x[0-9a-f]+$',rest)),line)
            args=re.split(r'#|\t[0-9a-f]+:',rest)[0].strip()
            if op in ('cs','data16','nop','xchg'):
                need(op=='nop' or 'nop' in args or (op=='xchg' and args=='ax,ax'),line)
                op,args='nop',''
            if op=='call' or rel:
                direct=re.fullmatch(r'[0-9a-f]+ <(\w+)>',args)
                need(rel or direct or args=='rax' or re.fullmatch(r'QWORD PTR \[rsp\+0x[0-9a-f]+\]',args),line)
                if op=='jmp':
                    op='tail'
                args=rel[1] if rel else direct[1] if direct else args
            elif op.startswith('j'):
                target=re.fullmatch(r'([0-9a-f]+) <(\w+)(?:\+0x[0-9a-f]+)?>',args)
                need(target,line)
                if target[2]==name:
                    args=target[1]
                else:
                    need(op=='jmp' and '+' not in args,line)
                    op,args='tail',target[2]
            need(pc in marks or op=='nop',line)
            source,note=marks.pop(pc,(0,''))
            rows.append(Insn(pc,op,args,source,note,raw))
    need(not marks and expect==len(code),('decoding gap',marks))
    return functions

def objects(mode):
    need(mode in (16,32),mode)
    extra=['-DCH_SMALL'] if mode==16 else []
    flags=FLAGS+extra
    with tempfile.TemporaryDirectory() as tmp:
        tmp=Path(tmp)
        for unit in UNITS:
            obj=tmp/(unit+'.o')
            annotated=tmp/(unit+'-labels.o')
            asm=tmp/(unit+'.s')
            marked=tmp/(unit+'-labels.s')
            tool('gcc',*flags,'-c',unit+'.c','-o',str(obj))
            tool('gcc',*flags,'-S','-fverbose-asm',unit+'.c','-o',str(asm))
            labels=annotate(asm,marked)
            tool('gcc','-c',str(marked),'-o',str(annotated))
            binary=allocated(obj)
            need(binary==allocated(annotated),(unit,'annotated assembly changes allocated image'))
            anchors={}
            for line in tool('nm','-n',str(annotated)).splitlines():
                if ' trace_site_' in line:
                    where,kind,label=line.split()
                    address=int(where,16)
                    need(kind=='t' and address not in anchors,line)
                    anchors[address]=labels.pop(label)
            need(not labels,labels)
            code=binary[0]['.text'][-1]
            yield unit,sha(obj.read_bytes()),sha(code),decode(obj,anchors,code,tape=(unit=='tape'))

if __name__=='__main__':
    for w in (32,16):
        for unit,digest,code,funcs in objects(w):
            print(w,unit,digest,len(funcs),sum(map(len,funcs.values())))
