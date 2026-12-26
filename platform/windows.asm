next_arg:
    lea r8, [rdi+511]
.sp:
    cmp byte [rsi], ' '
    jne .go
    inc rsi
    jmp .sp
.go:
    xor ebx, ebx
.ch:
    mov al, [rsi]
    test al, al
    jz .done
    inc rsi
    cmp al, '"'
    jne .nq
    xor ebx, 1
    jmp .ch
.nq:
    cmp al, ' '
    jne .put
    test ebx, ebx
    jz .done
.put:
    cmp rdi, r8
    jae .ch
    stosb
    jmp .ch
.done:
    mov byte [rdi], 0
    ret

open_file:
    xor r9d, r9d
    mov r15, rsp
    and rsp, -16
    sub rsp, 64
    mov [rsp+32], r10
    mov qword [rsp+40], 0x80
    mov qword [rsp+48], 0
    call [CreateFileA]
    mov rsp, r15
    ret

print:
    push rsi
    mov ecx, -11
    API GetStdHandle
    pop rsi
    mov rbx, rax
    call strlen
    mov r8, rcx
    mov rcx, rbx
    mov rdx, rsi
    lea r9, [count]
    mov r15, rsp
    and rsp, -16
    sub rsp, 64
    mov qword [rsp+32], 0
    call [WriteFile]
    mov rsp, r15
    ret
