"""Shape and layout rejection fixtures for the argument checks."""
from pathlib import Path
from types import SimpleNamespace
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from check_args import compartment,names,to_context,need

def rejects(action):
    try:
        action()
    except ValueError:
        return
    raise AssertionError('unexpectedly accepted invalid argument descriptor')

def main():
    for mode,n in ((32,132),(16,130)):
        need(len(names(mode))==45,'missing signature')
        setup=SimpleNamespace(f=SimpleNamespace(mode=mode,name='ch_keygen'),
                              ctx=SimpleNamespace(base='stack',delta=-1600))
        def local(start):
            return compartment(setup,(-2300,-48),'N','stack',start,start,'fixture')
        need(local(-1600-n)[4]=='local storage','touch boundary')
        rejects(lambda:local(-1599-n))
        rejects(lambda:local(-2301))
        need(to_context(mode,'N',576+n)[2]=='ctx.order','context order')
        rejects(lambda:to_context(mode,'N',576+1))
        rejects(lambda:to_context(mode,'C',4))
        pair=SimpleNamespace(f=SimpleNamespace(mode=mode,name='multiple'),ctx=None)
        def select(delta):
            return compartment(pair,(-1024,-48),'N','arg2',delta,delta,'fixture')
        need(select(0)[4]==select(n)[4]=='component','pair projection')
        rejects(lambda:select(1))
        rejects(lambda:select(2*n))
    print('Argument layout and signature fixtures passed.')

if __name__=='__main__':
    main()
