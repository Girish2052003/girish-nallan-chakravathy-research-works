"""Synthetic negative and positive checks for the analysis front end."""
from capture import Insn,need
from frame import Function
from depend import classify
from certify import analyze

def sample(*program):
    rows=[]
    for j,line in enumerate(program):
        body,_,note=line.partition('#')
        op,_,arg=body.partition(' ')
        rows.append(Insn(j,op,arg,0,note,b''))
    # ch_set has a public RDI and private RSI in our ABI signature.
    return Function(32,'fixture','ch_set',rows)

def tests():
    n=0
    def taint(kind,*instructions):
        nonlocal n
        f=sample(*instructions)
        _,_,demands=classify(f)
        need(any(k==kind for sites in demands.values() for _,k in sites),(kind,instructions))
        n+=1
    def fail(*instructions):
        nonlocal n
        try:
            analyze(sample(*instructions),{})
        except (ValueError,KeyError):
            n+=1
            return
        raise ValueError(('accepted invalid fixture',instructions))
    def good(*instructions):
        nonlocal n
        analyze(sample(*instructions),{})
        n+=1
    taint('branch','test esi,esi','je 3','nop','ret')
    taint('address','mov al,BYTE PTR [rdi+rsi*1]','ret')
    taint('shift','mov rcx,rsi','shl rdi,cl','ret')
    taint('divide','xor eax,eax','xor edx,edx','div esi','ret')
    taint('call','tail ch_clear')
    taint('count','mov rcx,rsi','rep stos QWORD PTR es:[rdi],rax','ret')
    taint('address','mov rax,rsi','xor al,al','mov rdi,QWORD PTR [rax]','ret')
    taint('branch','movzx eax,BYTE PTR [rdi]','test eax,eax','je 4','nop','ret')
    taint('address','mov rax,rdi','test rdi,rdi','jne 4','mov rax,rsi',
          'mov rdi,QWORD PTR [rax]','ret')
    taint('address','mov rax,rdi','mov r8,QWORD PTR [rax]','mov rax,rsi',
          'test rdi,rdi','jne 1','ret')
    taint('address','mov QWORD PTR [rsp-0x8],rdi#%sfp',
          'mov DWORD PTR [rsp-0x4],esi#%sfp','mov rax,QWORD PTR [rsp-0x8]#%sfp',
          'mov r8,QWORD PTR [rax]','ret')
    taint('address','mov rax,QWORD PTR [rsp-0x8]#%sfp','mov r8,QWORD PTR [rax]','ret')
    taint('address','mov rax,rdi','sub rsp,0x8','call ch_set','add rsp,0x8',
          'mov r8,QWORD PTR [rax]','ret')
    good('xor esi,esi','mov r8,QWORD PTR [rsi+rdi*1]','ret')
    good('mov QWORD PTR [rsp-0x8],rdi#%sfp','mov rax,QWORD PTR [rsp-0x8]#%sfp',
         'mov r8,QWORD PTR [rax]','ret')
    fail('mov QWORD PTR [rsp-0x8],rdi#%sfp','lea rax,[rsp-0x8]','ret')
    fail('mov QWORD PTR [rsp-0x8],rdi#%sfp','mov DWORD PTR [rsp-0x4],esi','ret')
    fail('sub rsp,0x8','mov QWORD PTR [rsp-0x8],rdi#%sfp','call ch_set',
         'add rsp,0x8','ret')
    fail('test edi,edi','je 3','sub rsp,0x8','ret')
    fail('call ch_set','ret')
    fail('sub rsp,0x8','call unknown_helper','add rsp,0x8','ret')
    fail('sub rsp,0x8','call rax','add rsp,0x8','ret')
    fail('bsr eax,eax','ret')
    fail('unsupported rax','ret')
    fail('cmp DWORD PTR [rdi],0x0','je 3','nop','ret')
    return n
