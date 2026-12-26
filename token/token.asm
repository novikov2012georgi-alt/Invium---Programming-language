is_ident:
    cmp al, '_'
    je .yes
    cmp al, '.'
    je .yes
    cmp al, '0'
    jb .no
    cmp al, '9'
    jbe .yes
    mov ah, al
    or ah, 0x20
    cmp ah, 'a'
    jb .no
    cmp ah, 'z'
    ja .no
.yes:
    stc
    ret
.no:
    clc
    ret

match:
    mov rbx, rsi
.l:
    mov al, [rdi]
    test al, al
    jz .end
    cmp al, [rbx]
    jne .no
    inc rdi
    inc rbx
    jmp .l
.end:
    cmp byte [rdi-1], '"'
    je .yes
    mov al, [rbx]
    call is_ident
    jc .no
.yes:
    mov rsi, rbx
    call trim
    stc
    ret
.no:
    clc
    ret
