"""Generate a dependency certificate for the seven C90 implementation units.

Only the syntax in these files is supported. Reject unsupported operations.
Storage is an entire object, including its array elements and struct members.
Address calculations are public obligations distinct from the stored bytes.
"""
from pathlib import Path
from dataclasses import dataclass
from functools import lru_cache
import hashlib
import tempfile
import subprocess
from collections import Counter
import re
from pycparser import c_parser, c_ast as C, c_generator

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
FILES = ("field.c","shake.c","point.c","action.c","chord.c","checked/checked.c","tape/tape.c")
MODES = {"lp64":(64,False), "short":(64,True), "ilp32":(32,False)}
# Only pointee bytes can differ at an entry. Callbacks introduce further high
# bytes. The cursor in tape_read has public metadata and private payload.
ENTRY = {
    "ch_get_sizes":("s",), "ch_clear":("p",),
    "ch_keygen":("pk","sk"), "ch_encaps":("ct","key"),
    "ch_decaps":("key","sk"), "ch_checked_keygen":("dst",),
    "ch_checked_encaps":("dst",), "ch_checked_decaps":("dst","sk"),
    "ch_tape_keygen_bytes":(), "ch_tape_encaps_bytes":(),
    "ch_tape_keygen":("dst","tape"), "ch_tape_encaps":("dst","tape"),
    "tape_read":("out",)
}
show = c_generator.CGenerator().visit

def need(ok, what):
    if not ok:
        raise ValueError(what)

def digest(s):
    return hashlib.sha256(s.encode("ascii")).hexdigest()

def members(n):
    yield n
    for _,c in n.children():
        yield from members(c)

def parse(mode):
    width,small = MODES[mode]
    result = {}
    manifest = []
    with tempfile.TemporaryDirectory() as work:
        d = Path(work)
        (d/"limits.h").write_text("#define CHAR_BIT 8\n#define UINT_MAX 4294967295UL\n"
                                  f"#define ULONG_MAX {2**width-1}UL\n")
        ty = "long" if width == 64 else "int"
        (d/"stddef.h").write_text(f"#ifndef SIZE_T\n#define SIZE_T\ntypedef unsigned {ty} size_t;\n#endif\n")
        (d/"string.h").write_text("")
        flags = ["cc","-E","-std=c90","-nostdinc","-I",work,"-I",str(ROOT)]
        if small:
            flags.append("-DCH_SMALL")
        for file in FILES:
            raw = subprocess.check_output(flags+[str(ROOT/file)],text=True)
            tree = c_parser.CParser().parse(raw)
            manifest.append(f"{mode} {file} {digest(show(tree))}")
            for item in tree.ext:
                if isinstance(item,C.FuncDef):
                    name = item.decl.name
                    need(name not in result, name)
                    result[name] = item
                else:
                    need(isinstance(item,C.Typedef) or
                         (isinstance(item,C.Decl) and isinstance(item.type,C.FuncDecl)),show(item))
    need(len(result) == 81,len(result))
    sender = list(members(result["ch_encaps"]))
    draw = list(members(result["draw_message"]))
    need([compact(n) for n in sender if isinstance(n,C.Assignment) and
          compact(n.lvalue)=="found"] == ["found=draw_message(&c,&m,rng,state)"],"draw binding")
    need([compact(n) for n in sender if isinstance(n,C.If) and "found" in compact(n.cond)]
          == ["if(found==(-2)){ch_clear(&m,sizeof(m));return-2;}"],"failure projection")
    need([compact(n) for n in draw if isinstance(n,C.Return)] ==
          ["return-2;","return(int)found;"],"draw exits")
    need([compact(n) for n in draw if isinstance(n,C.Assignment) and
          compact(n.lvalue)=="found"] == ["found=0","found|=valid"],"draw bit")
    return result, manifest

def formals(n):
    return n.decl.type.args.params

def pointer(p):
    return isinstance(p.type,(C.PtrDecl,C.ArrayDecl))

def compact(n):
    return "".join(show(n).split())

# These cells are inputs. Low inputs, including public pointer values, are
# shared between runs. The private cell also represents fresh callback bytes.
@dataclass(frozen=True)
class Cell:
    ctx: tuple
    idx: int
    high: bool

PUBLIC = Cell((),0,False)
PRIVATE = Cell((),0,True)

class Pass:
    def __init__(self, owner, key):
        self.owner = owner
        self.key = key
        self.name,high,groups = key
        self.node = owner.functions[self.name]
        self.params = formals(self.node)
        self.ptr = {a.name for a in self.params if pointer(a)}
        self.alias = {}
        self.arrays = set()
        self.locals = {x.name for x in self.params}
        self.events = []
        self.calls = []
        self.count = 0
        self.env = {}
        self.inputs = []
        self.meta = {}
        self.public_projection = 0
        for p,group,secret in zip(self.params,groups,high,strict=True):
            obj = self.params[group].name
            if group != len(self.inputs):
                need(pointer(p) and obj in self.ptr and self.env[obj].high == secret,p.name)
                self.alias[p.name] = obj
            else:
                self.env[obj] = self.fresh(secret, obj)
            self.inputs.append(self.env[obj])
        self.env["$return"] = PUBLIC
        for n in self.node.body.block_items:
            if isinstance(n,C.Decl):
                need(n.name not in self.locals,n.name)
                self.locals.add(n.name)
                if isinstance(n.type,C.PtrDecl):
                    self.ptr.add(n.name)
                else:
                    if isinstance(n.type,C.ArrayDecl):
                        self.arrays.add(n.name)
                    self.env[n.name] = PUBLIC
        self.stmt(self.node.body)
        self.end = [self.env[self.base(a.name)] for a in self.params]
        self.ret = self.env["$return"]
        need(self.public_projection == int(self.name=="ch_encaps"), self.name)

    def fresh(self,secret,n):
        self.count += 1
        self.meta[self.count] = n
        return Cell(self.key,self.count,secret)

    def edge(self,node,op,dst,src):
        src = tuple(dict.fromkeys(src))
        self.events.append((node.coord.line,op,dst,src))

    def observe(self,node,op,src):
        self.edge(node,op,PUBLIC,src)

    def base(self,n):
        return self.alias.get(n,n)

    def set(self,node,op,obj,inputs):
        # Monotone even on complete overwrites. Preserve dependencies of
        # fields, skipped paths and earlier writes to the same object.
        src = [self.env[obj],*inputs]
        v = self.fresh(any(x.high for x in src),obj)
        self.env[obj] = v
        self.edge(node,op,v,src)
        return [v]

    def array(self,n):
        if isinstance(n,C.ID):
            return n.name in self.ptr or n.name in self.arrays
        if isinstance(n,C.StructRef):
            # value-level decay is needed on pointer offsets and ++ only;
            # data arguments at calls are typed separately by the callee.
            return compact(n) in ("w.raw","w.msg","w.pk","cursor->next","cursor.next")
        if isinstance(n,C.BinaryOp) and n.op in ("+","-"):
            return self.array(n.left)
        return False

    def place(self,n):
        # Resolve the aggregate containing this lvalue. Every dynamic index
        # or offset is an observation, even if the access only writes.
        if isinstance(n,C.ID):
            need(n.name in self.locals,n.name)
            return self.base(n.name)
        if isinstance(n,C.StructRef):
            if n.type=="->":
                self.observe(n,"indirect",[PUBLIC])
            if compact(n)=="cursor->next":
                need(self.name=="tape_read",show(n))
            return self.place(n.name)
        if isinstance(n,C.ArrayRef):
            obj = self.place(n.name)
            self.observe(n,"index",self.expr(n.subscript))
            return obj
        if isinstance(n,C.UnaryOp) and n.op=="*":
            self.observe(n,"indirect",[PUBLIC])
            return self.addr(n.expr)
        raise ValueError(("place",self.name,show(n)))

    def addr(self,n):
        if isinstance(n,C.UnaryOp):
            if n.op=="&":
                return self.place(n.expr)
            if n.op in ("p++","++"):
                need(isinstance(n.expr,C.ID) and n.expr.name in self.ptr,show(n))
                self.observe(n,"advance",[PUBLIC])
                return self.place(n.expr)
        if isinstance(n,C.Cast):
            need(isinstance(n.to_type.type,C.PtrDecl),show(n))
            return self.addr(n.expr)
        if isinstance(n,C.BinaryOp) and n.op in ("+","-"):
            x = self.addr(n.left)
            self.observe(n,"offset",self.expr(n.right))
            return x
        if isinstance(n,C.FuncCall):
            need(n.name.name=="half_at",show(n))
            self.call(n)
            return self.addr(n.args.exprs[0])
        if isinstance(n,C.ID):
            need(self.array(n),("pointer",self.name,show(n)))
            return self.place(n)
        if isinstance(n,C.StructRef):
            # Reviewed array members passed by decay. Address-of a scalar
            # member takes the '&' path above.
            need(compact(n) in {"w.rem","w.e","w.raw","w.p","w.pk","w.check",
                                "w.msg","w.encoded","dst->pk","dst->sk","dst->ct",
                                "dst->key","cursor->next"},("member",self.name,show(n)))
            return self.place(n)
        raise ValueError(("addr",self.name,show(n)))

    def alias_local(self,n,name,expr):
        need(name not in self.alias and name not in self.env and
             (self.name,name,compact(expr)) in {
                 ("ch_clear","q","(volatileunsignedchar*)p"),
                 ("wipe","p","(volatileunsignedchar*)ptr"),
                 ("finish","p","(volatileunsignedchar*)dst"),
                 ("tape_read","cursor","(ch_cursor*)state")},show(n))
        self.alias[name] = self.addr(expr)
        self.observe(n,"alias",[PUBLIC])

    def binary(self,n,op,a,b):
        if op in ("&&","||"):
            self.observe(n,"short",a)
        elif op in ("<<",">>"):
            self.observe(n,"shift",b)
        elif op in ("/","%"):
            self.observe(n,"divide",a+b)
        else:
            need(op in {"+","-","*","|","&","^","<",">","<=",">=","==","!="},op)
        return a+b

    def expr(self,n):
        if isinstance(n,C.Constant):
            return [PUBLIC]
        if isinstance(n,C.ID):
            if n.name == "tape_read":
                return [PUBLIC]
            need(n.name in self.locals,show(n))
            return [PUBLIC if self.array(n) else self.env[self.base(n.name)]]
        if isinstance(n,(C.ArrayRef,C.StructRef)):
            return [self.env[self.place(n)]]
        if isinstance(n,C.Cast):
            need(not isinstance(n.to_type.type,C.PtrDecl),show(n))
            return self.expr(n.expr)
        if isinstance(n,C.UnaryOp):
            if n.op=="sizeof":
                return [PUBLIC]  # no variable-length arrays in C90
            if n.op=="*":
                self.observe(n,"indirect",[PUBLIC])
                return [self.env[self.addr(n.expr)]]
            if n.op=="&":
                self.addr(n)
                return [PUBLIC]
            if n.op in ("p++","p--","++","--"):
                if self.array(n.expr):
                    self.observe(n,"advance",[PUBLIC])
                    return [PUBLIC]
                obj = self.place(n.expr)
                return self.set(n,"increment",obj,[])
            need(n.op in ("+","-","~","!"),show(n))
            return self.expr(n.expr)
        if isinstance(n,C.BinaryOp):
            if self.name=="ch_encaps" and compact(n)=="found==(-2)":
                self.public_projection += 1
                self.observe(n,"failure-flag",[PUBLIC])
                return [PUBLIC]
            return self.binary(n,n.op,self.expr(n.left),self.expr(n.right))
        if isinstance(n,C.TernaryOp):
            test = self.expr(n.cond)
            self.observe(n,"ternary",test)
            return test+self.expr(n.iftrue)+self.expr(n.iffalse)
        if isinstance(n,C.Assignment):
            if isinstance(n.lvalue,C.ID) and n.lvalue.name in self.ptr:
                need(n.op=="=",show(n))
                self.alias_local(n,n.lvalue.name,n.rvalue)
                return [PUBLIC]
            if compact(n.lvalue) in ("cursor.next","cursor->next"):
                need(compact(n) in ("cursor.next=tape","cursor->next+=n"),show(n))
                dep = self.expr(n.rvalue)
                self.observe(n,"pointer-store",dep)
                return self.set(n,"store",self.place(n.lvalue),dep)
            obj = self.place(n.lvalue)
            src = self.expr(n.rvalue)
            if n.op!="=":
                src = self.binary(n,n.op[:-1],[self.env[obj]],src)
            return self.set(n,"store",obj,src)
        if isinstance(n,C.FuncCall):
            return self.call(n)
        raise ValueError(("expr",self.name,show(n)))

    def call(self,n):
        need(isinstance(n.name,C.ID),show(n))
        name = n.name.name
        args = n.args.exprs
        if name in ("memcpy","memset","rng"):
            need(len(args)==3,name)
            if name=="rng":
                need(self.name in ("draw_message","ch_keygen"),self.name)
                self.observe(n,"provider",self.expr(n.name)+self.expr(args[0])+self.expr(args[2]))
                self.set(n,"random",self.addr(args[1]),[PRIVATE])
                return [PUBLIC]
            dst = self.addr(args[0])
            self.observe(n,"length",self.expr(args[2]))
            if name=="memset":
                src = self.expr(args[1])
            elif compact(args[1])=="cursor->next":
                need(self.name=="tape_read",show(n))
                self.observe(n,"cursor",[self.env[self.addr(args[1])]])
                src = [PRIVATE]
            else:
                src = [self.env[self.addr(args[1])]]
            self.set(n,name,dst,src)
            return [PUBLIC]
        fs = formals(self.owner.functions[name])
        bases,refs = [],[]
        for arg,p in zip(args,fs,strict=True):
            if pointer(p):
                obj = self.addr(arg)
                bases.append(obj)
                refs.append([self.env[obj]])
            else:
                bases.append(None)
                refs.append(self.expr(arg))
        groups = tuple(bases.index(x) if x else i for i,x in enumerate(bases))
        key = (name,tuple(any(x.high for x in src) for src in refs),groups)
        self.calls.append(key)
        if name==self.name:
            need(name=="collect" and key==self.key and not any(key[1]),key)
            other = self
        else:
            other = self.owner.compute(key)
        for arg,to in zip(refs,other.inputs,strict=True):
            self.edge(n,"argument",to,arg)
        if other is self:
            # Recursive collect is restricted to public arguments and
            # public effects. Verify this again on the completed pass.
            self.observe(n,"recursive-public",[v for arg in refs for v in arg])
            return [PUBLIC]
        for j,obj in enumerate(bases):
            if obj and groups[j]==j:
                self.set(n,"after-"+name,obj,[other.end[j]])
        return [other.ret]

    def loop(self,n):
        if isinstance(n,C.For) and n.init:
            self.expr(n.init)
        before = self.env.copy()
        guess = {k:v.high for k,v in before.items()}
        # Tentative traversals only compute the invariant. Keep the final
        # graph with the back edge and the independent entry edge.
        saved = self.count,len(self.events),len(self.calls)
        for _ in range(len(before)+1):
            self.count,j,k = saved
            del self.events[j:]
            del self.calls[k:]
            self.env = {o:self.fresh(h,o) for o,h in guess.items()}
            head = self.env.copy()
            self.observe(n,"loop",self.expr(n.cond))
            self.stmt(n.stmt)
            if isinstance(n,C.For) and n.next:
                self.expr(n.next)
            out = {o:v.high for o,v in self.env.items()}
            if out==guess:
                for o,v in head.items():
                    self.edge(n,"phi",v,[before[o],self.env[o]])
                return
            need(all(out[o] or not guess[o] for o in out),self.name)
            guess = out
        raise ValueError("loop invariant")

    def stmt(self,n):
        if n is None or isinstance(n,(C.Break,C.EmptyStatement)):
            return
        if isinstance(n,C.Compound):
            for x in n.block_items or []:
                self.stmt(x)
        elif isinstance(n,C.Decl):
            need(n.name in self.locals,n.name)
            if n.init:
                if n.name in self.ptr:
                    self.alias_local(n,n.name,n.init)
                else:
                    need(all(isinstance(x,(C.InitList,C.Constant)) for x in members(n.init)),show(n))
        elif isinstance(n,C.If):
            self.observe(n,"branch",self.expr(n.cond))
            self.stmt(n.iftrue)
            self.stmt(n.iffalse)
        elif isinstance(n,(C.For,C.While)):
            self.loop(n)
        elif isinstance(n,C.Switch):
            self.observe(n,"switch",self.expr(n.cond))
            self.stmt(n.stmt)
        elif isinstance(n,(C.Case,C.Default)):
            if isinstance(n,C.Case):
                need(isinstance(n.expr,C.Constant),show(n))
            for s in n.stmts:
                self.stmt(s)
        elif isinstance(n,C.Return):
            self.set(n,"result","$return",self.expr(n.expr))
        else:
            self.expr(n)

class Analysis:
    def __init__(self,mode):
        self.functions,self.manifest = parse(mode)
        self.compute = lru_cache(None)(lambda key:Pass(self,key))
        self.reached = {}
        self.roots = []
        for f,secrets in ENTRY.items():
            fs = formals(self.functions[f])
            need(set(secrets)<={p.name for p in fs if pointer(p)},f)
            key = f,tuple(p.name in secrets for p in fs),tuple(range(len(fs)))
            self.roots.append(key)
            self.schedule(key)
        need({k[0] for k in self.reached}==set(self.functions),"unvisited function")
        for key,p in self.reached.items():
            if key[0]=="collect":
                need(not any(x.high for x in p.end+[p.ret]),key)
                need(not any(x.high for _,_,d,s in p.events for x in (d,*s)),key)
        for k in self.roots:
            p = self.reached[k]
            for secret,arg in zip(k[1],p.inputs,strict=True):
                p.edge(p.node,"entry",arg,[PRIVATE if secret else PUBLIC])

    def schedule(self,key):
        if key not in self.reached:
            p = self.compute(key)
            self.reached[key] = p
            for k in p.calls:
                self.schedule(k)

def render(a):
    rows = ["context\tline\toperation\tdestination\tsources"]
    keys = sorted(a.reached)
    places = {}
    alloc = 1
    names = {PUBLIC:0,PRIVATE:1}
    descriptions = ["0 public input","1 private inputs and provider contents"]
    for key in keys:
        p = a.reached[key]
        name,high,groups = key
        label = name+"."+("".join(str(int(x)) for x in high))+"."+"".join(map(str,groups))
        need(label not in places.values(),label)
        places[key] = label
        used = {u for _,_,d,s in p.events for u in (d,*s) if u.ctx==key}
        used.update(p.inputs)
        used.update(p.end)
        used.add(p.ret)
        for u in sorted(used,key=lambda x:x.idx):
            if u.ctx==key:
                need(u.idx<=p.count and u not in names,u)
                names[u] = 2*alloc+int(u.high)
                descriptions.append(f"{names[u]} {label} {p.meta[u.idx]}.{u.idx}")
                alloc += 1
    rules = []
    kinds = Counter()
    for key in keys:
        p = a.reached[key]
        for line,kind,d,src in p.events:
            args = [names[v] for v in src]
            dst = names[d]
            need(dst != 1 and len(src)>0,kind)
            need(dst%2==1 or all(v%2==0 for v in args),(places[key],line,kind))
            rules.append((dst,args))
            if dst==0:
                kinds[kind] += 1
            rows.append(f"{places[key]}\t{line}\t{kind}\t{dst}\t"+",".join(map(str,args)))
    need(len(set(places.values()))==len(keys), "labels")
    report = [f"functions {len(a.functions)} contexts {len(keys)} cells {len(names)}",
              f"rules {len(rules)} observations {sum(kinds.values())}"]
    report += [f"{k} {v}" for k,v in sorted(kinds.items())]
    return {"RULES.tsv":"\n".join(rows)+"\n","CELLS.txt":"\n".join(descriptions)+"\n",
            "TOTALS.txt":"\n".join(report)+"\n"},rules

def proof(rules):
    lines = ["import Flow","namespace ChordFlow","set_option maxHeartbeats 2000000"]
    refs = []
    for i in range(0,len(rules),60):
        name = f"b{i}"
        lines.append(f"def {name} : List Rule := [")
        lines.append(",\n".join("⟨"+str(d)+", "+str(s)+"⟩" for d,s in rules[i:i+60])+"]")
        lines.append(f"theorem ok{name} : valid {name} = true := by decide +kernel")
        refs.append(name)
    steps = 0
    while len(refs)>1:
        acc = []
        for j in range(0,len(refs)-1,2):
            name = f"g{steps}"
            l,r = refs[j:j+2]
            lines.append(f"def {name} := {l} ++ {r}")
            lines.append(f"theorem ok{name} : valid {name} = true := join ok{l} ok{r}")
            acc.append(name)
            steps += 1
        if len(refs)%2:
            acc.append(refs[-1])
        refs = acc
    book = refs[0]
    lines += [f"theorem certified (prog : Nat → Instr) (uses : ∀ i, permits {book} (prog i))",
              "    (fuel pc : Nat) (x y : Memory) (h : Agree x y) :",
              "    Same (run prog fuel pc x) (run prog fuel pc y) :=",
              f"  sound ok{book} prog uses fuel pc x y h",
              "#print axioms certified",
              "theorem indexedCertificate (site : Nat → Nat) (eval : Nat → List Nat → Nat)",
              "    (next : Nat → Nat → Nat) (fuel pc : Nat) (x y : Memory) (h : Agree x y) :",
              f"    Same (run (program {book} site eval next) fuel pc x)",
              f"         (run (program {book} site eval next) fuel pc y) :=",
              f"  indexedSound ok{book} site eval next fuel pc x y h",
              "#print axioms indexedCertificate","end ChordFlow"]
    return "\n".join(lines)+"\n"

def generate():
    data = {}
    manifest = []
    for mode in MODES:
        a = Analysis(mode)
        manifest += a.manifest
        export,rules = render(a)
        if not data:
            data = export
        else:
            need(data==export,mode+" graph differs")
    text = proof(rules)
    manifest.append("certificate "+hashlib.sha256(text.encode()).hexdigest())
    data["INPUTS.txt"] = "\n".join(manifest)+"\n"
    return data,text

def control():
    class Toy:
        pass
    toy = Toy()
    toy.functions = {}
    toy.functions["example"] = c_parser.CParser().parse(
        "int example(int x) { int y; y = x; if (y) return 1; return 0; }").ext[0]
    p = Pass(toy,("example",(True,),(0,)))
    need(any(o=="branch" and any(v.high for v in deps)
             for _,o,t,deps in p.events),"unexpected public observation")
    return ("import Flow\nopen ChordFlow\n"
            "example : valid [⟨0, [1]⟩] = true := by decide +kernel\n")

def main():
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument("--emit",type=Path)
    parser.add_argument("--record",type=Path)
    args = parser.parse_args()
    data,text = generate()
    invalid = control()
    if args.record:
        args.record.mkdir(parents=True,exist_ok=True)
        need(args.record.resolve()!=HERE,"review before replacing")
    for name,value in data.items():
        if args.record:
            with (args.record/name).open("x") as f:
                f.write(value)
        else:
            need((HERE/name).read_text()==value,name+" differs")
    if args.emit:
        (args.emit/"Certificate.lean").write_text(text)
        (args.emit/"Negative.lean").write_text(invalid)
    print("Three C90 configurations agree on the source dependency graph.")
    print(data["TOTALS.txt"],end="")

if __name__=="__main__":
    main()
