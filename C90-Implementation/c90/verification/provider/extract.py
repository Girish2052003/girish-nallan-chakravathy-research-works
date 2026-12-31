"""Generate the connected provider/consumer slice for CBMC."""
from pathlib import Path
import re
ROOT=Path(__file__).resolve().parents[2]

def select(file,names):
    text=(ROOT/file).read_text()
    result=[]
    for name in names.split():
        matches=re.findall(r"^(?:static )?(?:void|unsigned|int) "+name+r"\([^{};]*\)\n\{.*?^\}\n",text,re.M|re.S)
        if len(matches)!=1:
            raise ValueError(name)
        result.append(matches[0])
    return "\n".join(result)

def emit():
    tape=(ROOT/"tape/tape.c").read_text()
    line="    memcpy(out, cursor->next, n);"
    event="    observe(out, cursor->next, n, cursor->left, cursor->width);\n"
    if tape.count(line)!=1:
        raise ValueError(line)
    amended=tape.replace(line,event+line)
    if amended.replace(event,"")!=tape:
        raise ValueError("observer")
    return ("\n".join([select("field.c","ch_get_sizes"),
        select("chord.c","output ch_keygen draw_message ch_encaps"),
        select("checked/checked.c","finish ch_checked_keygen ch_checked_encaps"),amended]))

if __name__=="__main__":
    print(emit(),end="")
