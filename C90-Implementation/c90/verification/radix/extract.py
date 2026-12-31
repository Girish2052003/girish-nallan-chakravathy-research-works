"""Copy exact source slices. Validate the loop controls and the source digests."""
from hashlib import sha256
from pathlib import Path

source = Path('chord.c').read_bytes()
if (sha256(source).hexdigest() !=
        '9f93b2c32f81c5eb263b1af7f0d70aa7b91f7bfd762366ea8c8aa44b5ba9411c'):
    raise SystemExit('Review the changed chord.c before updating this extractor')
if (sha256(Path('field.c').read_bytes()).hexdigest() !=
        '2c40dcc810324e0199013f380714a99d74b7fe93c283ff9a6304f490ea0bf222'):
    raise SystemExit('Review the changed field.c before updating this extractor')


def save(name, start, end):
    piece = source[start:end]
    if not piece.strip() or piece.count(b'{') != piece.count(b'}'):
        raise SystemExit('Unbalanced or missing statements in ' + name)
    Path(name + '.inc').write_bytes(piece)
    print(name, 'lines', source[:start].count(b'\n')+1,
          'through', source[:end].count(b'\n'), sha256(piece).hexdigest())
    return piece


a = source.index(b'static void append(')
p = source.index(b'static void pop(', a)
m = source.index(b'static void message(', p)
append = save('append', a, source.index(b'\n}\n', a)+3)
pop = save('pop', p, source.index(b'\n}\n', p)+3)
outer = b'    for (i = 0; i < n; ++i) {\n'
product = b'        for (j = 0; j < m && i+j < n; ++j) {\n'
propagate = b'        while (i+j < n) {\n'
bitloop = b'        for (j = 8; j != 0; --j) {\n'
end = b'        }\n'
ap = source.index(b'    m = c->sizes.pk_bytes;', a)
ao = source.index(outer, ap)
aj = source.index(product, ao)
ak = source.index(propagate, aj)
at = source.index(b'    memcpy(acc, out, n);', ak)
init = save('start', ap, ao)
mul = save('multiply', aj+len(product), source.index(end, aj))
carry = save('propagate', ak+len(propagate), source.index(end, ak))
tail = save('finish', at, source.index(b'\n}', at)+1)
row = save('row', ao+len(outer), at-len(b'    }\n'))
if (row != b'        carry = 0;\n' + product + mul + end + propagate + carry + end
        or append != source[a:ap]+init+outer+row+b'    }\n'+tail+b'}\n'):
    raise SystemExit('Unexpected append skeleton')
pi = source.index(b'    ch_set(v, 0);', p)
po = source.index(outer, p)
initial = save('initialize', pi, po)
pj = source.index(bitloop, po)
pt = source.index(b'    ch_clear(&t,', pj)
clear = save('clear', pt, source.index(b'\n}', pt)+1)
bit = save('bit', pj+len(bitloop), source.index(end, pj))
byte = save('byte', po+len(outer), pt-len(b'    }\n'))
if (byte != b'        q = 0;\n'+bitloop+bit+end+b'        a[i] = (unsigned char)q;\n'
        or pop != source[p:pi]+initial+outer+byte+b'    }\n'+clear+b'}\n'):
    raise SystemExit('Unexpected pop skeleton')
print('Both sets of loop statements reconstruct the original bodies.')
