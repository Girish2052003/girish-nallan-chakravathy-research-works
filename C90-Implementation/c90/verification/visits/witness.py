from pathlib import Path
import sys
def require(test):
    if not test: raise ValueError('invalid visit data')
def proof(label):
    n={128:75,192:104,256:131}[label]
    lines=Path(__file__).with_name(str(label)+'.txt').read_text().splitlines()
    require(len(lines)==11*58)
    for k in range(11):
        block=lines[k*58:(k+1)*58]
        b=block[0].split()
        require(b[:2]==['begin',str(label)] and len(b)==n+2)
        digits=[int(d)+8 for d in b[2:]]
        require(all(0<=d<16 for d in digits))
        masks=[0]*n
        for r,line in enumerate(block[1:-1]):
            kind,idx,data=line.split()
            cap=n if r<18 else 24 if r<24 else 6 if r<32 else 1
            require(kind=='round' and idx==str(r) and len(data)==min(n,cap))
            for i,flag in enumerate(data):
                require(flag in '01')
                masks[i]|=int(flag)<<r
        end,steps,ok=block[-1].split()
        require(end=='end')
        name=f'p{label}call{k+1}'
        print(f'def {name} : List Entry := [')
        print(',\n'.join(f'  ({d},{m})' for d,m in zip(digits,masks))+']')
        print(f'theorem {name}_pass : pass {n} {int(steps)} {int(ok)} {name} = true := by')
        print('  decide +kernel')
        print(f'#print axioms {name}_pass')
        print(f'theorem {name}_replay : replay {n} {name} := by')
        print(f'  exact replay_of_pass {name}_pass (by decide +kernel)')
        print(f'#print axioms {name}_replay')
if __name__=='__main__':
    print('import Reconstruct\nnamespace Chord.C90.Witness')
    print('set_option maxRecDepth 8192\nset_option maxHeartbeats 2000000')
    for p in (map(int,sys.argv[1:]) if len(sys.argv)>1 else [128,192,256]): proof(p)
    print('end Chord.C90.Witness')
