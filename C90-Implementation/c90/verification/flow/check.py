#!/usr/bin/env python3
"""Reconstructed pycparser frontend for the Chord action extraction.
This module checks the two preprocessor configurations only.
No timing or memory claims follow from parsing.
"""
from pathlib import Path
import subprocess
import tempfile
from pycparser import c_parser, c_ast as C

ROOT = Path(__file__).resolve().parents[2]
FILES = ['action.c']
functions = {}

def translation(width, tiny):
    if width not in (32,64):
        raise ValueError('unrecognized ABI width')
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        (work/'limits.h').write_text('#define CHAR_BIT 8\n#define UINT_MAX 4294967295UL\n'
            + f'#define ULONG_MAX {2**width-1}UL\n')
        (work/'stddef.h').write_text('#ifndef PARSE_SIZE\n#define PARSE_SIZE\n'
            'typedef unsigned long size_t;\n#endif\n')
        (work/'string.h').write_text('')
        inp = ''
        for f in FILES:
            source = (ROOT/f).read_text()
            inp += f'\n#line 1 "{f}"\n' + source + '\n'
        src = subprocess.check_output(['cc','-E','-std=c90','-nostdinc','-I',tmp,
            '-I',str(ROOT), *(['-DCH_TEST_TINY'] if tiny else []), '-x','c','-'],
            input=inp, text=True)
    ast = c_parser.CParser().parse(src)
    functions.clear()
    for f in ast.ext:
        if isinstance(f, C.FuncDef):
            name = f.decl.name
            if name in functions:
                raise ValueError('duplicate C function: '+name)
            functions[name] = f
