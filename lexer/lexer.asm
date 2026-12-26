next_line:
    cmp r12, r13
    jae end_of_file
    inc dword [lineno]
    lea rdi, [line]
    xor ebx, ebx
.copy:
    cmp r12, r13
    jae .end
    mov al, [r12]
    inc r12
    cmp al, 10
    je .end
    cmp al, 13
    je .copy
    cmp al, '\'
    jne .noesc
    test ebx, ebx
    jz .noesc
    cmp r12, r13
    jae .put
    cmp byte [r12], 10
    je .put
    cmp byte [r12], 13
    je .put
    lea rdx, [line+1022]
    cmp rdi, rdx
    jae long_line
    stosb
    mov al, [r12]
    inc r12
    jmp .put
.noesc:
    cmp al, '"'
    jne .nq
    xor ebx, 1
.nq:
    test ebx, ebx
    jnz .put
    cmp al, ';'
    jne .put
    cmp r12, r13
    jae .put
    cmp byte [r12], ';'
    jne .put
.skip:
    cmp r12, r13
    jae .end
    mov al, [r12]
    inc r12
    cmp al, 10
    jne .skip
    jmp .end
.put:
    lea rdx, [line+1023]
    cmp rdi, rdx
    jae long_line
    cmp al, 9
    jne .st
    mov al, ' '
.st:
    stosb
    jmp .copy
.end:
    mov byte [rdi], 0
    lea rsi, [line]
    call trim
    cmp byte [rsi], 0
    je next_line
    mov rbx, rsi
.lbl:
    mov al, [rbx]
    call is_ident
    jnc .lbl_end
    inc rbx
    jmp .lbl
.lbl_end:
    cmp rbx, rsi
    je statement
    cmp byte [rbx], ':'
    jne statement
    call need_target
    call define_label
    lea rsi, [rbx+1]
    call trim
    cmp byte [rsi], 0
    je next_line
    jmp statement

trim:
    cmp byte [rsi], ' '
    jne .r
    inc rsi
    jmp trim
.r:
    call strlen
.back:
    test rcx, rcx
    jz .done
    cmp byte [rsi+rcx-1], ' '
    jne .done
    dec rcx
    mov byte [rsi+rcx], 0
    jmp .back
.done:
    ret

strlen:
    xor ecx, ecx
.l:
    cmp byte [rsi+rcx], 0
    je .d
    inc rcx
    jmp .l
.d: ret

end_of_file:
    cmp dword [depth], 0
    je finish
    dec dword [depth]
    mov eax, [depth]
    mov r12, [stack_pos+rax*8]
    mov r13, [stack_end+rax*8]
    mov ecx, [stack_line+rax*4]
    mov [lineno], ecx
    mov ecx, [stack_file+rax*4]
    mov [cur_file], ecx
    jmp next_line
