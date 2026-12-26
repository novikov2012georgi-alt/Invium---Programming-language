IMAGE_BASE equ 0x400000
IN_MAX     equ 65536
OUT_MAX    equ 262144
MAX_LABELS equ 1024
MAX_FIXUPS equ 4096
LABEL_SIZE equ 64
PATH_SIZE  equ 512
MAX_FILES  equ 128
MAX_DEPTH  equ 8
HDR_SIZE   equ 0x1000
AUX_HDR    equ 64

%macro API 1
    mov r15, rsp
    and rsp, -16
    sub rsp, 64
    call [%1]
    mov rsp, r15
%endmacro

%macro EMITB 1-*
    jmp %%go
    %%s: db %1
    %%e:
    %%go:
    push rsi
    lea rsi, [%%s]
    mov rcx, %%e-%%s
    call emit
    pop rsi
%endmacro

%macro FAIL 1
    jmp %%go
    %%m: db %1, 0
    %%go:
    lea rsi, [%%m]
    jmp fail
%endmacro

%macro KEY 2
    jmp %%go
    %%k: db %1, 0
    %%go:
    lea rdi, [%%k]
    call match
    jc %2
%endmacro
