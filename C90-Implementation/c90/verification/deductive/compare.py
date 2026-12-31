"""Structural check of the WP adapters in every proof configuration.

Remove comments by preprocessing. Undo the individually reviewed changes
on the resulting AST. Match node types, attributes, child edges and order.
No pretty-printed equivalence or implicit acceptance of unknown changes.
"""
from pathlib import Path
from copy import deepcopy
from collections import Counter
import json
import hashlib
import sys
import subprocess
import tempfile
from pycparser import c_parser, c_ast as C, c_generator
HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import add
import handoff
import prove
ROOT = add.ROOT
show = c_generator.CGenerator().visit

def need(ok,key):
    if not ok:
        raise ValueError(key)

def tree(x):
    return [type(x).__name__,[(k,getattr(x,k)) for k in x.attr_names],
            [(k,tree(child)) for k,child in x.children()]]

def digest(x):
    return hashlib.sha256(json.dumps(tree(x),separators=(",",":")).encode()).hexdigest()

def walk(n):
    yield n
    for _,x in n.children():
        yield from walk(x)

def compact(n):
    return "".join(show(n).split())

def parse(root,width,small,source,intbits=32):
    (root/"limits.h").write_text(f"#define CHAR_BIT 8\n#define UINT_MAX {2**intbits-1}UL\n"
                                 f"#define ULONG_MAX {2**width-1}UL\n")
    (root/"stddef.h").write_text("#ifndef HAVE_SIZE\n#define HAVE_SIZE\ntypedef unsigned "
        +("long" if width==64 else "int")+" size_t;\n#endif\n")
    (root/"string.h").write_text("")
    (root/"assert.h").write_text("")
    flags = ["cc","-E","-P","-std=c90","-nostdinc","-I",str(root)]
    for inc in (ROOT,ROOT/"checked",ROOT/"tape"):
        flags += ["-I",str(inc)]
    if small:
        flags.append("-DCH_SMALL")
    data = subprocess.check_output(flags+["-x","c","-"],input=source,text=True)
    return c_parser.CParser().parse(data)

def functions(t):
    return {f.decl.name:f for f in t.ext if isinstance(f,C.FuncDef)}

def split(helper,args,expected_count):
    typ = "unsigned" if helper.decl.name=="nibble" else "int"
    result = helper.decl.type.type
    need(helper.decl.storage==["static"] and isinstance(result,C.TypeDecl) and
         not result.quals and result.type.names==[typ],show(helper.decl))
    need([v.name for v in helper.decl.type.args.params]==args,show(helper.decl))
    argtype = "int" if helper.decl.name=="status_ch_encaps" else "unsigned"
    need(all(compact(v)==argtype+v.name for v in helper.decl.type.args.params),helper.decl.name)
    leaves = []
    def block(n):
        need(isinstance(n,C.Compound) and n.block_items,show(n))
        for st in n.block_items[:-1]:
            need(isinstance(st,C.If) and st.iffalse is None and
                 isinstance(st.cond,C.BinaryOp) and st.cond.op=="==" and
                 isinstance(st.cond.left,C.ID) and st.cond.left.name in args and
                 isinstance(st.cond.right,C.Constant),show(st))
            block(st.iftrue)
        leaf = n.block_items[-1]
        need(isinstance(leaf,C.Return),show(leaf))
        leaves.append(leaf.expr)
    block(helper.body)
    need(len(leaves)==expected_count and len({digest(s) for s in leaves})==1,
         (helper.decl.name,len(leaves)))
    return deepcopy(leaves[0])

VIEWS = {"ch_clear":("unsignedchar*p","p"), "wipe":("unsignedchar*ptr","ptr"),
         "finish":("unsignedchar*dst","dst"), "tape_read":("ch_cursor*state","state")}
RENAME = {"ch_clear":"clear_bytes","wipe":"wipe_bytes"}
WORK = {"ch_act":"action_work","apply_pad":"pad_work","encrypt":"encrypt_work",
        "ch_keygen":"keygen_work","ch_decaps":"decaps_work"}
CALLS = {"clear_bytes":"ch_clear","wipe_lanes":"wipe","copy_bytes":"memcpy",
         "zero_bytes":"memset","init_lanes":"memset","init_square":"memset",
         "arbitrary_fill":"rng"}
for tag in list(WORK.values())+["ch_keypair","ch_packet","ch_shared","cursor","num","pair"]:
    CALLS["erase_"+tag] = "ch_clear"
for tag in ("ch_keypair","ch_packet","ch_shared"):
    CALLS["finish_"+tag] = "finish"

def project(name,fn,helpers,typedefs,prep):
    counts = Counter()
    fn = deepcopy(fn)
    if name in VIEWS:
        expected,arg = VIEWS[name]
        ptr = fn.decl.type.args.params[0]
        need(compact(ptr)==expected and isinstance(ptr.type,C.PtrDecl),expected)
        ptr.type.type.type = C.IdentifierType(["void"])
        fn.decl.name = name
        fn.decl.type.type.declname = name
        counts["view"] += 1
    if name in WORK:
        var, = [v for v in fn.body.block_items if isinstance(v,C.Decl) and v.name=="w"]
        tag = WORK[name]
        need(var.type.type.names==[tag],name)
        var.type.type = deepcopy(typedefs[tag].type.type)
        counts["work"] += 1
    if name=="ch_init":
        st = fn.body.block_items
        i, = [j for j,x in enumerate(st) if isinstance(x,C.If) and compact(x.cond)=="!prepare(c,profile,&z)"]
        need(compact(st[i])=="if(!prepare(c,profile,&z))return0;","prepare call")
        pre = prep.body.block_items
        need([compact(x) for x in pre[-2:]]==["*initial=z","return1;"],"prepare exit")
        need([digest(x) for x in pre[:i]]==[digest(x) for x in st[:i]],"prepare locals")
        st[i:i+1] = deepcopy(pre[i:-2])
        counts["prelude"] += 1
    if name in ("ch_keygen","ch_encaps","ch_decaps"):
        helper = "status_"+name
        ret = fn.body.block_items[-1]
        spec = {"ch_keygen":(["complete","found"],7),"ch_decaps":(["invalid","ok","match"],15),
                "ch_encaps":(["found","ok"],7)}[name]
        need(compact(ret)=="return"+helper+"("+",".join(spec[0])+");",name)
        ret.expr = split(helpers[helper],*spec)
        counts["status"] += 1
    for n in walk(fn.body):
        if isinstance(n,C.Assignment) and isinstance(n.rvalue,C.FuncCall) and n.rvalue.name.name=="nibble":
            need(name=="exponents" and n.op=="=" and compact(n.lvalue)=="v","update")
            args = n.rvalue.args.exprs
            need(len(args)==3 and compact(args[0])=="v" and compact(args[2])=="j","nibble args")
            rhs = split(helpers["nibble"],["v","b","j"],141)
            need(compact(rhs)=="v|(b<<j)",show(rhs))
            rhs.right.left = args[1]
            n.op,n.rvalue = "|=",rhs.right
            counts["nibble"] += 1
        if not isinstance(n,C.FuncCall):
            continue
        op = n.name.name
        if op in ("taped_sender","taped_packet"):
            need(name==("ch_tape_keygen" if op=="taped_sender" else "ch_tape_encaps"),name)
            n.name.name = name.replace("_tape","_checked")
            n.args.exprs.insert(-1,C.ID("tape_read"))
            counts["cursor"] += 1
        elif op in CALLS:
            n.name.name = CALLS[op]
            counts[op] += 1
    return fn,counts

def compare(work,mode,width,small):
    def read(src):
        return parse(work,width,small,src,16 if mode=="INT16" else 32)
    stages = {"field":"field","shake":"shake","point":"point","action":"action",
              "chord":"chord","checked":"tape","tape":"tape"}
    prep = functions(read(handoff.generate()))["prepare"]
    rows = []
    allnames = set()
    for unit,stage in stages.items():
        shipping = functions(read(add.source(unit).read_text()))
        need(set(shipping)==set(getattr(add,unit)().spans),unit)
        model={"LP64":"lp64","LP64-small":"short","ILP32":"ilp32","INT16":"int16"}[mode]
        scope={"chord":"api","tape":"boundary"}.get(stage,stage)
        t = read(prove.metadata(scope,model)[2])
        coded = functions(t)
        if unit=="chord":
            helpers=functions(read(prove.metadata("chord",model)[2]))
            for k in prove.inputs("chord")[1]+prove.inputs("scalars")[1]:
                need(tree(coded[k])==tree(helpers[k]),"changed helper in API "+k)
        typedefs = {n.name:n for n in t.ext if isinstance(n,C.Typedef)}
        for name,original in shipping.items():
            adapted = coded[RENAME.get(name,name)]
            value,counts = project(name,adapted,coded,typedefs,prep)
            need(name not in allnames,name)
            if tree(original)!=tree(value):
                import difflib
                print("\n".join(difflib.unified_diff(show(original).splitlines(),show(value).splitlines()))[:850],
                      file=sys.stderr)
                raise ValueError("adapter mismatch for "+mode+" "+name)
            words = " ".join(f"{k}={v}" for k,v in sorted(counts.items()))
            rows.append(f"{mode} {name} {digest(original)} {digest(adapted)} "+(words or "identity"))
            allnames.add(name)
    need(len(allnames)==81,mode)
    return rows

def audit():
    rows = []
    with tempfile.TemporaryDirectory() as work:
        for mode,width,small in (("LP64",64,False),("LP64-small",64,True),("ILP32",32,False),("INT16",32,False)):
            rows += compare(Path(work),mode,width,small)
    text = "\n".join(rows)+"\n"
    if sys.argv[1:]==["--emit"]:
        print(text,end="")
        return
    need(sys.argv[1:]==[] and (HERE/"MATCH.txt").read_text()==text,"adapter record changed")
    print(f"Matched {len(rows)} projected C syntax trees in four WP layouts, "
          f"{sum(x.endswith('identity') for x in rows)} unchanged")

if __name__=="__main__":
    audit()
