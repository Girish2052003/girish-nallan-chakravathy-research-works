"""Audit previously unprinted theorem dependencies in temporary Lean files."""
from pathlib import Path
import os
import re
import subprocess
import sys
import tempfile

ROOT=Path(__file__).resolve().parents[1]
A=ROOT/'assurance'
V=ROOT/'c90'/'verification'
STD=[A/'standalone',A/'codec',A/'fields',A/'sampling',V/'control',V/'binary',V/'stack']
MATH=[A/'formal',A/'fields',V/'completion',V/'projective',V/'extract',V/'model']
decl=re.compile(r'^(?:@\[[^]]+\] +)?(?:private )?(?:theorem|lemma) +(\w+)',re.M)
reported=re.compile(r'^#print axioms (\w+)$',re.M)


def check(kind):
    if kind not in ('std','mathlib'):
        raise SystemExit('Use std or mathlib')
    dirs=STD if kind=='std' else MATH
    modules={p.stem:p for d in dirs for p in d.glob('*.lean')}
    complete=set()
    with tempfile.TemporaryDirectory() as tmp:
        env=os.environ.copy()
        env['LEAN_PATH']=tmp+os.pathsep+env.get('LEAN_PATH','')
        target=Path(tmp)
        def run(name):
            if name in complete:
                return
            path=modules[name]
            text=path.read_text()
            for dep in re.findall(r'^import (\w+)$',text,re.M):
                if dep in modules:
                    run(dep)
            extra=[n for n in decl.findall(text) if n not in reported.findall(text)]
            if kind=='mathlib' and path.parent==A/'fields':
                extra=[]
            if extra:
                start=text.rindex('\nend ')
                checks=''.join('\n#print axioms '+n for n in extra)
                text=text[:start]+'\n'+checks+text[start:]
            copy=target/path.name
            copy.write_text(text)
            p=subprocess.run(['lean','-DwarningAsError=true','-j2','--root='+tmp,
                              '-o',str(copy.with_suffix('.olean')),str(copy)],
                             env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
            if p.returncode or 'sorryAx' in p.stdout:
                print(p.stdout,flush=True)
                raise SystemExit('Failed '+path.name)
            lines=[s for s in p.stdout.splitlines() if s.startswith("'") and 'axioms' in s]
            if extra:
                print(path.relative_to(ROOT),flush=True)
                last=lines[-len(extra):]
                names=[s.split("'")[1].split('.')[-1] for s in last]
                if extra!=names:
                    raise ValueError((extra,names))
                print(*last,sep='\n',flush=True)
            complete.add(name)

        subprocess.run(['lean','--version'],check=True)
        for name,path in sorted(modules.items()):
            if kind=='mathlib' and path.parent==A/'fields':
                continue
            if set(decl.findall(path.read_text()))-set(reported.findall(path.read_text())):
                run(name)
    print('Helper audit passed for',kind)


if __name__=='__main__':
    check(sys.argv[1])
