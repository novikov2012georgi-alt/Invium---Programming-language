emit:
    test rcx, rcx
    jz .ret
    cmp rcx, OUT_MAX
    ja too_big_out
    mov rdi, [outpos]
    mov rax, [outbuf_ptr]
    test rdi, rdi
    jz too_big_out
    test rax, rax
    jz too_big_out
    cmp rdi, rax
    jb too_big_out
    add rax, OUT_MAX
    cmp rdi, rax
    jae too_big_out
    sub rax, rdi
    cmp rcx, rax
    ja too_big_out
    rep movsb
    mov [outpos], rdi
.ret:
    ret

emit_byte:
    push rsi
    push rcx
    mov [num], al
    lea rsi, [num]
    mov ecx, 1
    call emit
    pop rcx
    pop rsi
    ret

emit_u32:
    push rsi
    push rcx
    mov [num], eax
    lea rsi, [num]
    mov ecx, 4
    call emit
    pop rcx
    pop rsi
    ret

emit_op:
    mov al, bl
    shl al, 3
    or al, 0x40
    test r10b, 8
    jz .b
    or al, 4
.b:
    test r11b, 8
    jz .rex
    or al, 1
.rex:
    cmp al, 0x40
    je .op
    call emit_byte
.op:
    cmp r9d, 0xFF
    jbe .one
    mov eax, r9d
    shr eax, 8
    call emit_byte
.one:
    mov al, r9b
    jmp emit_byte

emit_rr:
    mov bl, 1
    call emit_op
    mov al, r10b
    and al, 7
    shl al, 3
    mov cl, r11b
    and cl, 7
    or al, cl
    or al, 0xC0
    jmp emit_byte

emit_ri:
    mov al, 0x48
    test r10b, 8
    jz .rex
    or al, 1
.rex:
    call emit_byte
    mov bl, 0x81
    cmp r15b, 0x80
    jb .op
    cmp r8d, 127
    jg .op
    cmp r8d, -128
    jl .op
    mov bl, 0x83
.op:
    mov al, bl
    call emit_byte
    mov al, r11b
    shl al, 3
    mov cl, r10b
    and cl, 7
    or al, cl
    or al, 0xC0
    call emit_byte
    cmp bl, 0x83
    je .short
    mov eax, r8d
    jmp emit_u32
.short:
    mov al, r8b
    jmp emit_byte

emit_mem:
    call emit_op
    mov cl, r11b
    and cl, 7
    mov bh, cl
    mov bl, 0x80
    test r15b, r15b
    jnz .modrm
    mov bl, 0x00
    cmp bh, 5
    jne .modrm
    mov bl, 0x40
.modrm:
    mov al, r10b
    and al, 7
    shl al, 3
    or al, bl
    or al, cl
    call emit_byte
    cmp bh, 4
    jne .disp
    mov al, 0x24
    call emit_byte
.disp:
    cmp bl, 0x80
    je .d32
    cmp bl, 0x40
    jne .ret
    xor al, al
    jmp emit_byte
.d32:
    mov eax, r8d
    jmp emit_u32
.ret:
    ret

emit_zeros:
    cmp ecx, 0
    jle .d
    cmp ecx, 0x10000
    ja .d
.l:
    push rcx
    xor al, al
    call emit_byte
    pop rcx
    dec ecx
    jnz .l
.d: ret

align_out:
    call cur_off
    neg eax
    dec edx
    and eax, edx
    mov ecx, eax
    jmp emit_zeros

cur_off:
    mov rax, [outpos]
    sub rax, [code_base]
    ret

copy_name:
    mov rcx, LABEL_SIZE - 1
.l:
    mov al, [rsi]
    call is_ident
    jnc .end
    test rcx, rcx
    jz .long
    stosb
    inc rsi
    dec rcx
    jmp .l
.end:
    mov byte [rdi], 0
    ret
.long:
    FAIL "label is too long"

define_label:
    push rsi
    call find_label
    pop rsi
    jc .update
    cmp dword [nlabels], MAX_LABELS
    jae .full
    mov eax, [nlabels]
    imul eax, LABEL_SIZE
    lea rdi, [label_name+rax]
    push rsi
    call copy_name
    pop rsi
    call cur_off
    mov ecx, [nlabels]
    mov [label_off+rcx*8], rax
    mov byte [label_def+rcx], 1
    cmp byte [entry_set], 0
    jne .inc
    mov [entry_off], rax
    mov byte [entry_set], 1
.inc:
    inc dword [nlabels]
    ret
.update:
    cmp byte [label_def+rax], 0
    jne .twice
    mov byte [label_def+rax], 1
    push rax
    call cur_off
    pop rcx
    mov [label_off+rcx*8], rax
    cmp byte [entry_set], 0
    jne .d
    mov [entry_off], rax
    mov byte [entry_set], 1
.d: ret
.full:
    FAIL "too many labels"
.twice:
    FAIL "label is defined twice"

ensure_label:
    push rsi
    call find_label
    jnc .new
    pop rsi
    stc
    ret
.new:
    pop rsi
    cmp dword [nlabels], MAX_LABELS
    jae .full
    mov eax, [nlabels]
    mov edx, eax
    imul eax, LABEL_SIZE
    lea rdi, [label_name+rax]
    push rsi
    call copy_name
    pop rsi
    mov qword [label_off+rdx*8], 0
    inc dword [nlabels]
    mov eax, edx
    stc
    ret
.full:
    FAIL "too many labels"

find_label:
    xor ecx, ecx
.l:
    cmp ecx, [nlabels]
    jae .no
    mov eax, ecx
    imul eax, LABEL_SIZE
    lea rdi, [label_name+rax]
    push rsi
    push rcx
    call strcmp
    pop rcx
    pop rsi
    jc .yes
    inc ecx
    jmp .l
.yes:
    mov eax, ecx
    stc
    ret
.no:
    clc
    ret

strcmp:
    push rsi
.l:
    mov al, [rsi]
    mov ah, [rdi]
    test al, al
    jz .check
    cmp al, ':'
    je .check
    cmp al, ' '
    je .check
    cmp al, ']'
    je .check
    cmp al, ','
    je .check
    cmp al, ah
    jne .no
    inc rsi
    inc rdi
    jmp .l
.check:
    test ah, ah
    jnz .no
    pop rsi
    stc
    ret
.no:
    pop rsi
    clc
    ret

add_fixup:
    cmp dword [nfixups], MAX_FIXUPS
    jae .full
    mov ecx, [nfixups]
    mov rax, [outpos]
    mov [fixup_pos+rcx*8], rax
    mov [fixup_lab+rcx*4], edx
    mov [fixup_kind+rcx], bl
    mov eax, [lineno]
    mov [fixup_line+rcx*4], eax
    mov eax, [cur_file]
    mov [fixup_file+rcx], al
    inc dword [nfixups]
    xor eax, eax
    call emit_u32
    ret
.full:
    FAIL "too many fixups"

resolve_fixups:
    xor ecx, ecx
.l:
    cmp ecx, [nfixups]
    jae .d
    mov edx, [fixup_lab+rcx*4]
    cmp byte [label_def+rdx], 0
    je .unknown
    mov rax, [label_off+rdx*8]
    mov rdi, [fixup_pos+rcx*8]
    mov rsi, rdi
    sub rsi, [code_base]
    add rsi, 4
    sub rax, rsi
    mov [rdi], eax
    inc ecx
    jmp .l
.d: ret
.unknown:
    mov eax, [fixup_line+rcx*4]
    mov [lineno], eax
    movzx eax, byte [fixup_file+rcx]
    mov [cur_file], eax
    FAIL "unknown label"

skip_ident:
.l:
    mov al, [rsi]
    call is_ident
    jnc .d
    inc rsi
    jmp .l
.d:
    call trim
    ret

parse_reg:
    KEY "rax", .r0
    KEY "rcx", .r1
    KEY "rdx", .r2
    KEY "rbx", .r3
    KEY "rBE", .r3
    KEY "rsp", .r4
    KEY "rbp", .r5
    KEY "rsi", .r6
    KEY "rdi", .r7
    KEY "r8", .r8
    KEY "r9", .r9
    KEY "r10", .r10
    KEY "r11", .r11
    KEY "r12", .r12
    KEY "r13", .r13
    KEY "r14", .r14
    KEY "r15", .r15
    clc
    ret
.r0: mov al, 0
     stc
     ret
.r1: mov al, 1
     stc
     ret
.r2: mov al, 2
     stc
     ret
.r3: mov al, 3
     stc
     ret
.r4: mov al, 4
     stc
     ret
.r5: mov al, 5
     stc
     ret
.r6: mov al, 6
     stc
     ret
.r7: mov al, 7
     stc
     ret
.r8: mov al, 8
     stc
     ret
.r9: mov al, 9
     stc
     ret
.r10: mov al, 10
      stc
      ret
.r11: mov al, 11
      stc
      ret
.r12: mov al, 12
      stc
      ret
.r13: mov al, 13
      stc
      ret
.r14: mov al, 14
      stc
      ret
.r15: mov al, 15
      stc
      ret

parse_num:
    push rdx
    push rdi
    xor eax, eax
    xor ebx, ebx
    cmp byte [rsi], '-'
    jne .pos
    inc rsi
    mov bl, 1
.pos:
    mov edi, 10
    cmp byte [rsi], '0'
    jne .first
    cmp byte [rsi+1], 'x'
    je .hex
    cmp byte [rsi+1], 'X'
    jne .first
.hex:
    add rsi, 2
    mov edi, 16
.first:
    call digit_value
    jnc .bad
.loop:
    call digit_value
    jnc .done
    mul rdi
    jc .overflow
    add rax, rcx
    jc .overflow
    inc rsi
    jmp .loop
.done:
    test bl, bl
    jz .ok
    mov rcx, 0x8000000000000000
    cmp rax, rcx
    ja .overflow
    neg rax
.ok:
    call trim
    pop rdi
    pop rdx
    stc
    ret
.bad:
    pop rdi
    pop rdx
    clc
    ret
.overflow:
    FAIL "number is too big"

digit_value:
    movzx ecx, byte [rsi]
    cmp cl, '0'
    jb .no
    cmp cl, '9'
    ja .alpha
    sub ecx, '0'
    stc
    ret
.alpha:
    cmp edi, 16
    jne .no
    or cl, 0x20
    cmp cl, 'a'
    jb .no
    cmp cl, 'f'
    ja .no
    sub ecx, 'a' - 10
    stc
    ret
.no:
    clc
    ret

need_imm32:
    push rcx
    movsxd rcx, eax
    cmp rcx, rax
    pop rcx
    jne .bad
    ret
.bad:
    FAIL "number does not fit in 32 bits"

skip_mem_open:
    cmp byte [rsi], '['
    jne .no
    inc rsi
    call trim
    stc
    ret
.no:
    clc
    ret

expect_mem_close:
    call trim
    cmp byte [rsi], ']'
    jne .bad
    inc rsi
    call trim
    ret
.bad:
    FAIL "expected ]"
