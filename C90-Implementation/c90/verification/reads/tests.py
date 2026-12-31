"""Positive and rejection fixtures for the read inventory and bounds."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from run_reads import Function, Program, classify, Inspect, need, region, scalar
from capture import Insn
from machine import Inputs
from forward import recipes
from readers import division

def program(*instructions,name='ch_set'):
    rows=[Insn(j,*s.partition(' ')[::2],0,'',b'') for j,s in enumerate(instructions)]
    return Program(Function(32,'field',name,rows))

def rejects(action):
    try:
        action()
    except ValueError:
        return
    raise AssertionError('accepted invalid input')

def main():
    p=program('mov BYTE PTR [rdi],dl','and BYTE PTR [rdi],al',
              'movzx eax,BYTE PTR [rdi]','lea rax,[rdi+0x1]','ret')
    loads=classify(p)
    need({k:r.kind for k,r in loads.items()}=={1:'RMW',2:'data',4:'return'},loads)
    q=program('mov ecx,0x3','rep movs QWORD PTR es:[rdi],QWORD PTR ds:[rsi]','ret')
    rep=classify(q)[1]
    need(rep.kind=='repeat' and rep.span==24,rep)
    split=program('test esi,esi','je 3','add rdi,0x2','movzx eax,BYTE PTR [rdi]','ret')
    visit=Inspect(split,{3:classify(split)[3]})
    need(visit.execute('case',Inputs(split),{},{3})[3]==
         {('arg0',0,1),('arg0',2,1)},'branch coverage')
    bad=program('movzx eax,BYTE PTR [rdi+rax*1]','ret')
    watch=Inspect(bad,{0:classify(bad)[0]})
    rejects(lambda:watch.execute('unknown',Inputs(bad),{},{0}))
    over=program('mov eax,DWORD PTR [rdi+0x81]','ret',name='ch_at')
    rejects(lambda:region(over,classify(over)[0],'arg0',129,4,None))
    def indexed(last):
        index=program('cmp esi,'+hex(last),'ja 5','mov eax,esi','shr eax,0x5',
                      'mov eax,DWORD PTR [rdi+rax*4]','ret',name='ch_at')
        return scalar(index,classify(index)[4])
    need(len(indexed(0x41f))==33,'guarded index')
    rejects(lambda:indexed(0x420))
    rejects(lambda:division(over.f))
    roots={'ch_encaps':500}
    links=[('ch_encaps',5,'ch_valid',True,500),('ch_valid',7,'collect',False,0)]
    plan=recipes(roots,links,{'collect'})
    need(plan=={'collect':('ch_encaps',[0,1])},'wrong path to consumer')
    rejects(lambda:recipes(roots,links[:1],{'collect'}))
    print('Read inventory, CFG, guard and range fixtures passed.')

if __name__=='__main__':
    main()
