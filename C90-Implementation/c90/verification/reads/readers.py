"""Public integer and validation operand contracts for the pinned binaries."""
from capture import need
from machine import Program
from provenance import memory,address
from limits import limb
from finalize import following

def division(f):
    short=f.mode==16
    expected=['mov esi,esi','lea rcx,[rdi+0x80]','xor edx,edx',
              'movzx eax,WORD PTR [rcx]' if short else 'mov eax,DWORD PTR [rcx]',
              'shl rdx,0x10' if short else 'shl rdx,0x20',
              'mov r8,rcx','sub rcx,0x2' if short else 'sub rcx,0x4',
              'or rax,rdx','xor edx,edx','div rsi',
              'mov WORD PTR [rcx+0x2],ax' if short else 'mov DWORD PTR [rcx+0x4],eax',
              'cmp rdi,r8','jne 640' if short else 'jne 500','mov eax,edx','ret']
    code=[i for i in f.rows if i.op!='nop']
    need([(i.op+' '+i.args).strip() for i in code]==expected and
         code[3].pc==(0x640 if short else 0x500),f.name)

def readonly(p,pcs):
    f=p.f
    for j in p.relevant(pcs):
        step=p.steps[j]
        if step.call:
            q=p.positions[j].get('rsi')
            need(step.call=='ch_mul' and q and q.base=='stack',step.i)
        elif step.store:
            q=address(memory(step.i),p.positions[j])
            need(q and q.base=='stack',step.i)
    print('read-only argument',f.name,'read sites',len(pcs),'ancestor instructions',len(p.relevant(pcs)))

def shape(f,pcs):
    p=Program(f)
    if f.name=='ch_div':
        division(f)
    elif f.name in ('ch_bits','power'):
        readonly(p,pcs)
    elif f.name=='ch_bound':
        successors=following(f,{j for j in p.ins if f.rows[j].pc in pcs})
        need(all(not p.ins[j].store and not p.ins[j].callee for j in successors),f.name)
    elif f.name=='ch_valid':
        j,=[k for k in p.ins if p.ins[k].callee=='memset']
        need(f.pred[j]=={j-1} and f.rows[j-1].args=='esi,esi' and f.rows[j-1].op=='xor',f.name)
    else:
        need(f.name=='collect' and [i.label for i in f.rows if i.pc==0x6c8]==
             ['6c8 mov BYTE PTR [r15],0x1'],f.name)

def input_reads(f,tables):
    mode=f.mode
    name=f.name
    if name not in ('ch_div','ch_bits','power','ch_valid','collect','ch_bound'):
        return ''
    pcs={int(site.split('@')[1].split(':')[0],16) for w,site,role,status,_ in tables['Sources']
         if w==mode and site.startswith(name+'@') and status in ('scalar','seen/index','comparison')}
    need(pcs,name)
    shape(f,pcs)
    records=[row for row in tables['Bounds'] if row[:2]==(mode,name)]
    chosen=[(j,row) for j,row in enumerate(records) if int(row[2],16) in pcs]
    need({int(row[2],16) for j,row in chosen}==pcs,pcs)
    tag=f'{name}_{mode}'
    width=mode//8
    n=limb(mode)
    for j,row in chosen:
        tables['DataUses'].append((mode,name,row[2],j,row[3],row[4],row[7],row[8],row[11]))
    if name in ('ch_div','ch_bits','power'):
        arg='arg3' if name=='power' else 'arg0'
        need(all(row[3]==arg and row[4]=='number' for _,row in chosen),tag)
        items=', '.join(f'⟨{j},{int(row[2],16)}⟩' for j,row in chosen)
        if name=='ch_div':
            need(len(chosen)==1,tag)
            return f"""
theorem inplace_{tag} : InPlace fetch_{tag} {items} {width} :=
  in_place (by decide +kernel) (by decide +kernel)
#print axioms inplace_{tag}
"""
        return f"""
def scalar_{tag} : List Selection := [{items}]
theorem inputs_{tag} : ScalarReads {n} {width} fetch_{tag} scalar_{tag} :=
  scalar_reads (by decide +kernel)
#print axioms inputs_{tag}
"""
    if name in ('ch_valid','collect'):
        listed=[]
        for j,row in chosen:
            pc=int(row[2],16)
            size=int(row[11])
            base=row[3]
            need((name,base,size) in (('collect','arg3',4),('collect','arg5',1),
                 ('ch_valid','stack',1)),row)
            start=int(row[7])+(65536 if base=='stack' else 0)
            count=(int(row[8])-int(row[7]))//size
            listed.append(f'⟨{j},{pc},{start},{count},{size}⟩')
        entries=',\n  '.join(listed)
        return f"""
def data_{tag} : List ArrayUse := [
  {entries}]
theorem active_{tag} : ArrayUses fetch_{tag} data_{tag} :=
  array_uses (by decide +kernel)
#print axioms active_{tag}
"""
    need(name=='ch_bound' and {row[4] for _,row in chosen}=={'square','target'},name)
    result=''
    for obj,pos,size,fn,val,cond in (
        ('target',-440,n,
         f'(fun xs => (Limbs.scale (2^64) (256^{width}) 4 xs 0).1)',
         '(fun x => 4*x)',
         f'(fun xs => 4*Montgomery.number (256^{width}) xs < (256^{width})^xs.length)'),
        ('square',-296,n*2,f'(Limbs.square (2^64) (256^{width}))','(fun x => x*x)','(fun _ => True)')):
        items=', '.join(f'⟨{j},{int(row[2],16)}⟩' for j,row in chosen if row[4]==obj)
        token=f'{obj}_{tag}'
        result+=f"""
def operands_{token} : List Selection := [{items}]
theorem values_{token} :
    ChecksValue {65536+pos} {size} {width} fetch_{tag} operands_{token}
      {fn} {val} {cond} :=
  checks_{obj} (by decide +kernel) (by decide +kernel)
#print axioms values_{token}
"""
    return result
