"""Eva checks of initialized state at private-action helper boundaries."""
from pathlib import Path
import argparse
import re
import subprocess
import sys
import tempfile
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import add
import context
from handoff import need, sha

ENTRY={"quotient":(0,), "slot":(0,), "ch_act":(75,104,131), "linked":(75,104,131)}

# The summaries check full initialization before every read of a number
# and make their outputs unknown, initialized bytes. No oracle for curves.
def check(ptr):
    return "    /*@ assert \\initialized("+ptr+"); */\n"

def fill(ptr):
    return f"    Frama_C_make_unknown((char *)({ptr}),sizeof *({ptr}));\n"

def procedure(signature,reads,writes,extra="",end=""):
    return (signature+"\n{\n"+"".join(check(x) for x in reads)+extra+
            "".join(fill(x) for x in writes)+end+"}\n\n")

def arithmetic():
    double=["ch_add","ch_sub","ch_mul"]
    parts=[]
    for f in double:
        parts.append(procedure("void "+f+"(const ch_ctx *c,ch_num *r,const ch_num *a,const ch_num *b)",
                               ["a","b"],["r"]))
    parts.append(procedure("void ch_sqr(const ch_ctx *c,ch_num *r,const ch_num *a)",["a"],["r"]))
    for f in ("ch_div","ch_scale"):
        ret="unsigned" if f=="ch_div" else "void"
        parts.append(procedure(ret+" "+f+"(ch_num *a,unsigned x)",["a"],["a"],
                    "    /*@ assert 3 <= x <= 911; */\n",
                    "    return Frama_C_unsigned_int_interval(0,x-1);\n" if f=="ch_div" else ""))
    parts.append(procedure("void ch_set(ch_num *a,unsigned x)",[],["a"]))
    parts.append(procedure("int ch_zero(const ch_num *a)",["a"],[],end="    return Frama_C_int_interval(0,1);\n"))
    parts.append(procedure("unsigned ch_lt(const ch_num *a,const ch_num *b)",["a","b"],[],
                           end="    return Frama_C_unsigned_int_interval(0,1);\n"))
    parts.append(procedure("void ch_select(ch_num *dst,const ch_num *src,unsigned bit)",["dst","src"],["dst"]))
    parts.append(procedure("static void twice(const ch_ctx *c,point *out,const point *p,const curve *f)",
                           ["p","f"],["out"]))
    parts.append(procedure("static void differential(const ch_ctx *c,point *out,const point *p,const point *q,const point *diff)",
                           ["p","q","diff"],["out"]))
    parts.append(procedure("static void ratio_term(const ch_ctx *c,ch_num *out,const ch_num *base,unsigned ell,const ch_num *product)",
                           ["base","product"],["out"]))
    parts.append(procedure("static int multiple(const ch_ctx *c,point *out,const point *p,const ch_num *k,const curve *f)",
                           ["p","k","f"],["out"],"    /*@ assert out == p; */\n",
                           "    return Frama_C_int_interval(0,1);\n"))
    parts.append(procedure("static void carriers(const ch_ctx *c,point p[2],const ch_num *a,unsigned step)",
                           ["a"],["p","p+1"]))
    parts.append(procedure("static void start_curve(const ch_ctx *c,curve *f,const ch_num *a)",["a"],["f"]))
    parts.append(procedure("static int finish_curve(const ch_ctx *c,ch_num *a,const curve *f)",["f"],["a"],
                           end="    return Frama_C_int_interval(0,1);\n"))
    parts.append("void ch_clear(void *dst,size_t n) { }\n")
    return "".join(parts)

def source(name,n,mutant=False):
    a=add.Unit("action")
    begin=a.text[:a.spans["start_curve"][0]]
    def fragment(key):
        start=a.spans[key][0]
        return a.text[start:a.text.index("\n}",start)+2]+"\n"
    quotient=procedure("static void quotient(const ch_ctx *c,curve *f,unsigned ell,const point *kernel,point p[2])",
            ["f","kernel","p","p+1"],["f","p","p+1"],"    /*@ assert 3 <= ell <= 911; */\n")
    slot=procedure("static void slot(const ch_ctx *c,curve *f,point p[2],const ch_num *k,unsigned ell,signed char *rem)",
            ["f","p","p+1","k","rem"],["f","p","p+1"],
            "    /*@ assert 3 <= ell <= 911; */\n    /*@ assert -8 <= *rem <= 7; */\n",
            "    *rem=(signed char)Frama_C_int_interval(-8,7);\n")
    text=begin+'#include "__fc_builtin.h"\n'+arithmetic()
    run="""
int completed;
int main(void)
{
    ch_ctx c;
    curve f;
    point p[2],kernel;
    ch_num k,a,out;
    unsigned i,ell;
    int status;
    signed char rem,e[CH_MAX_N];
"""
    run+=fill("&c")
    if name in ("quotient","slot"):
        run+=fill("&f")+fill("&p[0]")+fill("&p[1]")+fill("&kernel")+fill("&k")
        run+="    ell=Frama_C_unsigned_int_interval(3,911);\n"
        if name=="quotient":
            text+=fragment("quotient")
            run+="    quotient(&c,&f,ell,&kernel,p);\n"
        else:
            text+=quotient+fragment("slot")
            run+="    rem=(signed char)Frama_C_int_interval(-8,7);\n    slot(&c,&f,p,&k,ell,&rem);\n"
            run+=check("&rem")
        run+=check("&f")+check("&p[0]")+check("&p[1]")
    else:
        text+=slot if name=="ch_act" else quotient+fragment("slot")
        text+="#define ROUNDS 56\n"+fragment("prefix_count")+fragment("ch_act")
        need("#define ROUNDS 56\n"+fragment("prefix_count") in a.text,"rounds")
        run+=fill("&a")+f"    c.n={n};\n"
        run+="""    for(i=0;i<c.n;++i){
        c.primes[i]=Frama_C_unsigned_int_interval(3,911);
        e[i]=(signed char)Frama_C_int_interval(-8,7);
    }
    status=ch_act(&c,&out,&a,e);
"""
        run+=check("&out")
    result=text+run+"    completed=1;\n    /*@ assert completed == 1; */\n    return 0;\n}\n"
    if mutant:
        line={"quotient":"    minus = plus = c->one;", "slot":"    candidate = *f;",
              "ch_act":"    w.current = *a;", "linked":"    image[j] = p[j];"}[name]
        need(result.count(line)==1,"mutation")
        result=result.replace(line,"")
    return result

def invoke(root,model,name,n,mutant=False):
    root.mkdir(exist_ok=False,parents=True)
    src=source(name,n,mutant)
    (root/"entry.c").write_text(src)
    arch,flag=context.MODELS[model][:2]
    opts=["-machdep",arch,"-eva","-eva-slevel","100000","-eva-precision","1",
          "-eva-no-show-progress","-eva-no-print","-cpp-extra-args="+flag+" -I"+str(add.ROOT),"entry.c"]
    proc=subprocess.run([context.EVA,*opts],cwd=root,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    (root/"log").write_text(proc.stdout)
    return proc.returncode,proc.stdout

def validate(log,src,negative):
    if negative:
        alarm=re.search(r"^\[eva:alarm\] entry.c:(\d+): Warning:\s+assertion got status invalid",log,re.M)
        need(alarm and "1 invalid" in log, log[-950:])
        line=src.splitlines()[int(alarm[1])-1]
        need("assert \\initialized(" in line,line)
        return
    need("[eva] done for function main" in log and "No errors or warnings raised during the analysis." in log
         and "  0 alarms generated by the analysis." in log
         and "100% of the logical properties reached have been proven." in log
         and "cannot evaluate" not in log,log[-1200:])
    result=[]
    for group in ("Assertions","Preconditions"):
        m=re.search(group+r"\s+([1-9]\d*) valid\s+0 unknown\s+0 invalid\s+(\d+) total",log)
        need(m and m[1]==m[2],log[-800:])
        result.append(int(m[1]))
    return result

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--inventory",action="store_true")
    parser.add_argument("--emit",action="store_true")
    parser.add_argument("--work",type=Path)
    args=parser.parse_args()
    file=HERE/"TRANSITIONS.txt"
    need(not (args.inventory and args.emit),"emission requires Eva")
    version="25.0-beta (Manganese)"
    expected=None if args.emit else file.read_text().splitlines()
    if not args.inventory:
        need(subprocess.check_output([context.EVA,"-version"],text=True).startswith(version),version)
    rows=[version]
    for f in ("action.c","internal.h","chord.h"):
        rows.append(f+" "+sha((add.ROOT/f).read_bytes()))
    totals=[0,0]
    valid=controls=0
    with tempfile.TemporaryDirectory() as work:
        root=(args.work or Path(work)).resolve()
        for model in context.MODELS:
            for name,counts in ENTRY.items():
                for n in counts:
                    label=f"{model}-{name}-{n}"
                    prefix=label+" "+sha(source(name,n).encode())
                    if args.inventory:
                        row=expected[len(rows)]
                        need(row.startswith(prefix+" "),row)
                        numbers=[int(x) for x in row.split()[2:]]
                    else:
                        print(label,flush=True,file=sys.stderr)
                        code,log=invoke(root/label,model,name,n)
                        need(code==0,log[-700:])
                        numbers=validate(log,source(name,n),False)
                    need(len(numbers)==2 and min(numbers)>=10,numbers)
                    rows.append(prefix+" "+" ".join(map(str,numbers)))
                    totals=[x+y for x,y in zip(totals,numbers)]
                    valid+=1
        for name,counts in ENTRY.items():
            n=counts[0]
            text=source(name,n,True)
            if not args.inventory:
                code,log=invoke(root/("negative-"+name),"lp64",name,n,True)
                need(code==0,log[-700:])
                validate(log,text,True)
            rows.append("Rejected "+name+" "+sha(text.encode()))
            controls+=1
    if args.emit:
        print("\n".join(rows))
    else:
        need(rows==expected,file)
    if not args.emit: print(f"Eva private transitions, {valid} analyses, {totals[0]} assertions, {totals[1]} preconditions, {controls} controls")

if __name__=="__main__":
    main()
