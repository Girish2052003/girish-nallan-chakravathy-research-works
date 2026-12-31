"""Copy complete guard helpers and contiguous API prefixes without rewriting conditions."""
from pathlib import Path
import re
import sys

ROOT=Path(__file__).resolve().parents[2]

def body(file,name):
    text=(ROOT/file).read_bytes()
    signature=rb'^(?:static void|void|int) '+name.encode()+rb'\('
    found=list(re.finditer(signature,text,re.M))
    if len(found)!=1:
        raise ValueError(name)
    start=found[0].start()
    end=text.index(b'\n}\n',start)+3
    definition=text[start:end]
    if definition.count(b'{')!=definition.count(b'}'):
        raise ValueError(name)
    return definition

def prefix(file,name,until,unused,result):
    text=body(file,name)
    marker=b'\n    '+until.encode()+b'\n'
    if text.count(marker)!=1:
        raise ValueError(name)
    before=text[:text.index(marker)+1]
    if before.count(b'{')!=before.count(b'}')+1:
        raise ValueError(name)
    # sizeof avoids evaluating unused local variables from the omitted suffix.
    note=b'    /* End of copied prefix. */\n'
    for var in unused.split():
        note+=f'    (void)sizeof {var};\n'.encode()
    return before+note+f'    return {result};\n}}\n'.encode()

def main():
    pieces=[
      body('field.c','ch_clear'),
      body('field.c','ch_get_sizes'),
      b'#define ch_clear event_clear\n',
      body('chord.c','output'),
      b'#undef ch_clear\n',
      prefix('field.c','ch_init','c->profile = profile;','top last i j u z','init_success'),
      prefix('chord.c','ch_keygen','found = 0;',
             'w i found complete take ok state','ENTER_CORE'),
      prefix('chord.c','ch_encaps','ch_read(&u, pk, pk_len);',
             'u t m found ok state','ENTER_CORE'),
      prefix('chord.c','ch_decaps','invalid = (c.n & 1U) & (unsigned)((sk[0] & 240U) != 0);',
             'ok invalid diff match i','ENTER_CORE')]
    sys.stdout.buffer.write(b'\n'.join(pieces))

if __name__=='__main__':
    main()
