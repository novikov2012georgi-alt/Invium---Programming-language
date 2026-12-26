fail:
    push rsi
    call print_line_number
    pop rsi
die:
    call print
    lea rsi, [m_nl]
    call print
    mov ecx, 1
    API ExitProcess

fail_unknown:
    call print_line_number
    lea rsi, [m_unk]
    call print
    lea rsi, [line]
    call print
    lea rsi, [m_br]
    jmp die

print_line_number:
    cmp dword [cur_file], 0
    je .plain
    lea rsi, [m_error]
    call print
    mov eax, [cur_file]
    imul eax, PATH_SIZE
    lea rsi, [file_names+rax]
    call print
    lea rsi, [m_in_line]
    call print
    jmp .number
.plain:
    lea rsi, [m_line]
    call print
.number:
    mov eax, [lineno]
    lea rsi, [num+15]
    mov byte [rsi], 0
    mov ecx, 10
.d:
    xor edx, edx
    div ecx
    add dl, '0'
    dec rsi
    mov [rsi], dl
    test eax, eax
    jnz .d
    call print
    lea rsi, [m_colon]
    jmp print

usage:       lea rsi, [m_usage]
             jmp die
io_error:    lea rsi, [m_io]
             jmp die
too_big:     lea rsi, [m_big]
             jmp die
too_big_out: lea rsi, [m_big_out]
             jmp die
long_line:   lea rsi, [m_long]
             jmp die

m_usage   db "usage: invm input.invm output.bin",0
m_io      db "error: cannot open, read or write file",0
m_big     db "error: input file is too big",0
m_big_out db "error: output is too big",0
m_long    db "error: line is too long",0
m_line    db "error: line ",0
m_error   db "error: ",0
m_in_line db ": line ",0
m_colon   db ": ",0
m_nl      db 13,10,0
m_unk     db "unknown stmt: [",0
m_br      db "]",0
