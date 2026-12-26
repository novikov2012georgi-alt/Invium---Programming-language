bits 64
default rel

%include "common/macros.inc"
%include "platform/pe_compiler.inc"

section .code start=0x200 vstart=IMAGE_BASE+0x1000
code_start:

start:
    cld
    xor eax, eax
    mov [nlabels], eax
    mov [nfixups], eax
    mov [has_target], al
    mov [entry_set], al
    mov [lineno], eax
    mov [depth], eax
    mov [nfiles], eax
    mov [cur_file], eax

    xor ecx, ecx
    mov edx, OUT_MAX
    mov r8d, 0x1000
    mov r9d, 0x04
    API VirtualAlloc
    test rax, rax
    jz io_error
    mov [outbuf_ptr], rax
    mov [outpos], rax

    API GetCommandLineA
    mov rsi, rax
    lea rdi, [arg0]
    call next_arg
    lea rdi, [arg1]
    call next_arg
    lea rdi, [arg2]
    call next_arg
    cmp byte [arg2], 0
    je usage

    lea rsi, [arg1]
    lea rdi, [file_names]
    mov ecx, PATH_SIZE
    rep movsb
    mov dword [nfiles], 1
    lea rcx, [file_names]
    call load_file
    jmp next_line

load_file:
    mov edx, 0x80000000
    mov r8d, 1
    mov r10d, 3
    call open_file
    cmp rax, -1
    je .open_error
    mov rbx, rax
    xor ecx, ecx
    mov edx, IN_MAX + 16
    mov r8d, 0x1000
    mov r9d, 0x04
    API VirtualAlloc
    test rax, rax
    jz io_error
    mov [inbuf_ptr], rax
    mov rcx, rbx
    mov rdx, rax
    mov r8d, IN_MAX
    lea r9, [count]
    mov r15, rsp
    and rsp, -16
    sub rsp, 64
    mov qword [rsp+32], 0
    call [ReadFile]
    mov rsp, r15
    test eax, eax
    jz io_error
    mov rcx, rbx
    API CloseHandle
    mov eax, [count]
    cmp eax, IN_MAX
    jae too_big
    mov r12, [inbuf_ptr]
    lea r13, [r12+rax]
    cmp eax, 3
    jb .done
    cmp word [r12], 0xBBEF
    jne .done
    cmp byte [r12+2], 0xBF
    jne .done
    add r12, 3
.done:
    ret
.open_error:
    cmp dword [depth], 0
    je io_error
    dec dword [depth]
    mov eax, [depth]
    mov ecx, [stack_line+rax*4]
    mov [lineno], ecx
    mov ecx, [stack_file+rax*4]
    mov [cur_file], ecx
    FAIL "cannot open imported file"

%include "lexer/lexer.asm"
%include "token/token.asm"
%include "parser/parser.asm"
%include "codegen/emit.asm"
%include "codegen/output.asm"
%include "platform/windows.asm"
%include "errors/errors.asm"

%include "platform/imports.inc"
%include "common/data.inc"
