write_pe_header:
    mov rdi, [outbuf_ptr]
    xor eax, eax
    mov ecx, HDR_SIZE / 8
    rep stosq
    mov rdi, [outbuf_ptr]
    mov byte [rdi], 'M'
    mov byte [rdi+1], 'Z'
    mov dword [rdi+0x3C], 0x40
    mov byte [rdi+0x40], 'P'
    mov byte [rdi+0x41], 'E'
    mov word [rdi+0x44], 0x8664
    mov word [rdi+0x46], 1
    mov word [rdi+0x54], 0xF0
    mov word [rdi+0x56], 0x22
    mov word [rdi+0x58], 0x20B
    mov dword [rdi+0x68], 0x1000
    mov dword [rdi+0x6C], 0x1000
    mov dword [rdi+0x70], 0x400000
    mov dword [rdi+0x74], 0
    mov dword [rdi+0x78], 0x1000
    mov dword [rdi+0x7C], 0x1000
    mov dword [rdi+0x90], 0x2000
    mov dword [rdi+0x94], 0x1000
    mov word [rdi+0x9C], 10
    mov dword [rdi+0xA0], 0x10000
    mov dword [rdi+0xA4], 0
    mov dword [rdi+0xA8], 0x10000
    mov dword [rdi+0xAC], 0
    mov dword [rdi+0xB0], 0x10000
    mov dword [rdi+0xB4], 0
    mov dword [rdi+0xC4], 16
    mov dword [rdi+0x148], 0x6C6C612E
    mov dword [rdi+0x14C], 0
    mov dword [rdi+0x150], 0x1000
    mov dword [rdi+0x154], 0x1000
    mov dword [rdi+0x158], 0x1000
    mov dword [rdi+0x15C], 0x1000
    mov dword [rdi+0x16C], 0xE0000020
    mov rax, [outbuf_ptr]
    add rax, HDR_SIZE
    mov [outpos], rax
    mov [code_base], rax
    ret

patch_pe:
    mov rax, [outpos]
    mov r8, [outbuf_ptr]
    sub rax, r8
    mov r9, rax
    add rax, 0xFFF
    and rax, 0xFFFFFFFFFFFFF000
    mov rcx, rax
    sub rcx, r9
    cmp rcx, 0x2000
    ja .skip_pad
    cmp rcx, 0
    jle .skip_pad
    call emit_zeros
.skip_pad:
    mov rdi, [outbuf_ptr]
    mov rbx, [entry_off]
    add rbx, 0x1000
    mov [rdi+0x68], ebx
    mov rax, [outpos]
    sub rax, rdi
    mov [rdi+0x90], eax
    mov rcx, [outpos]
    sub rcx, [code_base]
    mov [rdi+0x150], ecx
    mov [rdi+0x158], ecx
    ret

write_aux_header:
    mov rdi, [outbuf_ptr]
    xor eax, eax
    mov ecx, AUX_HDR / 8
    rep stosq
    mov rdi, [outbuf_ptr]
    mov dword [rdi], 0x31585541
    mov word [rdi+4], 1
    movzx eax, byte [target_kind]
    mov [rdi+6], ax
    mov rax, rdi
    add rax, AUX_HDR
    mov [outpos], rax
    mov [code_base], rax
    ret

patch_aux:
    mov rdi, [outbuf_ptr]
    mov rax, [entry_off]
    mov [rdi+8], rax
    call cur_off
    mov [rdi+16], rax
    add rax, 0xFFF
    and rax, 0xFFFFFFFFFFFFF000
    mov [rdi+24], rax
    cmp byte [data_set], 0
    je .store
    mov rax, [data_off]
.store:
    mov [rdi+32], rax
    ret

finish:
    cmp byte [has_target], 0
    je .notarget
    call resolve_fixups
    cmp byte [target_kind], 0
    jne .aux
    call patch_pe
    jmp .write
.aux:
    call patch_aux
.write:
    lea rcx, [arg2]
    mov edx, 0x40000000
    xor r8d, r8d
    mov r10d, 2
    call open_file
    cmp rax, -1
    je io_error
    mov rbx, rax
    mov rcx, rax
    mov rdx, [outbuf_ptr]
    mov r8, [outpos]
    sub r8, rdx
    lea r9, [count]
    mov r15, rsp
    and rsp, -16
    sub rsp, 64
    mov qword [rsp+32], 0
    call [WriteFile]
    mov rsp, r15
    test eax, eax
    jz io_error
    mov rcx, rbx
    API CloseHandle
    xor ecx, ecx
    API ExitProcess
.notarget:
    FAIL "TARGET is missing"
