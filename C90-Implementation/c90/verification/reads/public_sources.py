"""Read relocations and compare every public profile with a fresh native snapshot."""
import csv
from pathlib import Path
from tempfile import TemporaryDirectory
from capture import FLAGS, allocated, need, tool, sha
from profilecheck import native
from limits import context

class Constants:
    def __init__(self,mode,unit,digest,funcs,records):
        flags=FLAGS+(['-DCH_SMALL'] if mode==16 else [])
        with TemporaryDirectory() as tmp:
            obj=Path(tmp)/f'{unit}.o'
            tool('gcc',*flags,'-c',unit+'.c','-o',str(obj))
            need(sha(obj.read_bytes())==digest,'relocation object mismatch')
            chunks,refs=allocated(obj)
        links={ref[1]:ref for ref in refs if ref[0]=='.text' and ref[2]==2}
        self.rip={}
        self.lea={}
        self.rotations=None
        for symbol,insns in funcs.items():
            for i in insns:
                if '[rip' not in i.args:
                    continue
                need(i.args.endswith('[rip+0x0]') and i.raw[-4:]==bytes(4),i)
                ref=links.pop(i.pc+len(i.raw)-4)
                name=ref[7]
                start=ref[8]+ref[3]+4
                typ,flags,align,raw=chunks[name]
                need(typ==1 and flags&3==2 and name.startswith('.rodata') and
                     start>=0 and start<len(raw),(ref,typ,flags))
                if i.op=='lea':
                    need(symbol=='permute' and name=='.rodata' and len(raw)==484,(i,ref))
                    self.lea[i.pc]=start
                    self.rotations=raw[384:]
                else:
                    self.rip[i.pc]=(name,start,len(raw),align)
                records.append((mode,unit,symbol,f'{i.pc:x}',i.op,name,start,len(raw),align,sha(raw)))
        need(not links,links)
        if unit=='shake':
            need(self.lea=={0x9:0,0x360:384,0xd21:384},self.lea)
        else:
            need(not self.lea,unit)

def snapshots(mode,digest,ranges):
    original=(ranges/'Report.txt').read_text()
    table=ranges/'Setup.tsv'
    need('Setup.tsv '+sha(table.read_bytes()) in original,'profile results digest')
    records=native(mode,digest)
    views=[]
    tags=[]
    for row in list(csv.reader(table.read_text().splitlines(),delimiter='\t'))[1:]:
        if int(row[0])!=mode:
            continue
        tag=int(row[1])
        tags.append(tag)
        bits,raw=records.pop(tag)
        need(bits==int(row[3]) and len(raw)==context(mode) and
             'native match '+sha(raw) in original,(mode,tag))
        prefix=int.from_bytes(raw[:576],'little')
        cfg=','.join(row[:-1])+',['+row[-1]+']'
        views.append('⟨⟨'+cfg+'⟩,'+str(prefix)+'⟩')
        print('matched setup',tag,'context',sha(raw),'prefix',sha(raw[:576]))
    need(tags==[128,192,256] and not records,tags)
    joined=',\n  '.join(views)
    return f"""
def images_{mode} : List Image := [
  {joined}]
theorem public_{mode} : PublicMetadata images_{mode} :=
  public_metadata (by decide +kernel) (by decide +kernel)
theorem modes_{mode} : (images_{mode}.map fun a => (a.cfg.tag, a.cfg.mode)) =
    [(128,{mode}),(192,{mode}),(256,{mode})] := by decide +kernel
#print axioms public_{mode}
#print axioms modes_{mode}
"""

def rotations(mode,table):
    need(len(table)==100,mode)
    print('SHAKE rotation table',sha(table))
    return f"""
def rotation_bytes_{mode} : Nat := {int.from_bytes(table,'little')}
theorem rotation_{mode} : PublicRotations rotation_bytes_{mode} :=
  public_rotations (by decide +kernel) (by decide +kernel)
#print axioms rotation_{mode}
"""
