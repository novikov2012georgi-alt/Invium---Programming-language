statement:
    KEY "BITS", do_bits
    KEY "import", do_import
    KEY "DEF", do_def
    KEY "TARGET", do_target
    KEY "segment", do_segment
    call need_target
    cmp dword [rsi], 'move'
    jne .not_move
    mov al, [rsi+4]
    call is_ident
    jc .not_move
    add rsi, 4
    call trim
    jmp do_move
.not_move:
    KEY "loadEA", do_lea
    KEY "loadTR", do_ltr
    KEY "invalidateTLBE", do_invlpg
    KEY "logicalIOR", do_ior
    KEY "logicalEOR", do_eor
    KEY "shiftLL", do_shl
    KEY "block", do_block
    KEY "pause", do_pause
    KEY "bitTaS", do_bts
    KEY "bitTaR", do_btr
    KEY "bitTest", do_bt
    KEY "jumpIC", do_jc
    KEY "repeatSO", do_rep
    KEY "moveSQ", do_movsq
    KEY "moveSD", do_movsd
    KEY "storeSD", do_stosd
    KEY "ret", do_ret
    KEY "clearIF", do_clearif
    KEY "setIF", do_setif
    KEY "stop", do_stop
    KEY "InterruptRQ", do_iretq
    KEY "LocalGDTR", do_lgdt
    KEY "LoadIDTR", do_lidt
    KEY "readFromMSR", do_rdmsr
    KEY "writeToMSR", do_wrmsr
    KEY "syscall", do_syscall
    KEY "sysret64", do_sysret64
    KEY "sysret32", do_sysret32
    KEY "swapGSBR", do_swapgs
    KEY "take", do_take
    KEY "send", do_send
    KEY "call", do_call
    KEY "jump", do_jump
    KEY "if", do_if
    KEY "length", do_length
    KEY "compare", do_compare
    KEY "defineWord", do_word
    KEY "defineByte", do_byte
    jmp do_math

do_import:
    cmp byte [rsi], '"'
    jne .bad
    inc rsi
    mov rbx, rsi
.find:
    cmp byte [rbx], 0
    je .bad
    cmp byte [rbx], '"'
    je .found
    inc rbx
    jmp .find
.found:
    cmp rbx, rsi
    je .bad
    cmp byte [rbx+1], 0
    jne .bad
    mov byte [rbx], 0
    cmp dword [depth], MAX_DEPTH
    jae .deep
    cmp dword [nfiles], MAX_FILES
    jae .many

    mov eax, [nfiles]
    imul eax, PATH_SIZE
    lea rdi, [file_names+rax]
    lea r8, [rdi+PATH_SIZE-1]

    mov al, [rsi]
    cmp al, '/'
    je .name
    cmp al, '\'
    je .name
    cmp byte [rsi+1], ':'
    je .name

    mov eax, [cur_file]
    imul eax, PATH_SIZE
    lea r9, [file_names+rax]
    mov r10, r9
    mov r11, r9
.scan:
    mov al, [r10]
    test al, al
    jz .prefix
    inc r10
    cmp al, '/'
    je .slash
    cmp al, '\'
    jne .scan
.slash:
    mov r11, r10
    jmp .scan
.prefix:
    cmp r9, r11
    jae .name
    mov al, [r9]
    inc r9
    stosb
    jmp .prefix
.name:
    cmp rdi, r8
    jae .long
    mov al, [rsi]
    inc rsi
    stosb
    test al, al
    jnz .name

    mov eax, [depth]
    mov [stack_pos+rax*8], r12
    mov [stack_end+rax*8], r13
    mov ecx, [lineno]
    mov [stack_line+rax*4], ecx
    mov ecx, [cur_file]
    mov [stack_file+rax*4], ecx
    inc dword [depth]

    mov eax, [nfiles]
    mov [cur_file], eax
    inc dword [nfiles]
    mov dword [lineno], 0
    imul eax, PATH_SIZE
    lea rcx, [file_names+rax]
    call load_file
    jmp next_line
.bad:
    FAIL 'use: import "file"'
.deep:
    FAIL "import is nested too deep"
.many:
    FAIL "too many imports"
.long:
    FAIL "import path is too long"

do_bits:
    KEY "64", .ok
    FAIL "only BITS 64 is supported"
.ok:
    call need_end
    jmp next_line

do_def:
    KEY "rel", .ok
    FAIL "only DEF rel is supported"
.ok:
    call need_end
    jmp next_line

do_target:
    KEY "uefi", .uefi
    KEY "aux", .app
    KEY "kernel", .kern
    FAIL "TARGET must be uefi, aux or kernel"
.uefi:
    mov al, 0
    jmp .ok
.app:
    mov al, 1
    jmp .ok
.kern:
    mov al, 2
.ok:
    mov [target_kind], al
    call need_end
    cmp byte [has_target], 0
    jne .twice
    mov byte [has_target], 1
    cmp byte [target_kind], 0
    jne .aux
    call write_pe_header
    jmp next_line
.aux:
    call write_aux_header
    jmp next_line
.twice:
    FAIL "TARGET is written twice"

do_segment:
    call need_target
    KEY ".executable", .code
    KEY ".data", .data
    FAIL "unknown segment"
.code:
    call need_end
    cmp byte [data_set], 0
    jne .late
    jmp .align
.data:
    call need_end
    cmp byte [target_kind], 1
    jne .align
    cmp byte [data_set], 0
    jne .align
    mov edx, 4096
    call align_out
    call cur_off
    mov [data_off], rax
    mov byte [data_set], 1
    jmp next_line
.align:
    mov edx, 16
    call align_out
    jmp next_line
.late:
    FAIL "in an aux app .executable must come before .data"

do_move:
    mov rbx, rsi
.find:
    cmp byte [rbx], 0
    je .none
    cmp byte [rbx], '-'
    jne .n
    cmp byte [rbx+1], '>'
    je .found
.n:
    inc rbx
    jmp .find
.none:
    FAIL "expected ->"
.found:
    mov r14, rsi
    lea rsi, [rbx+2]
    call trim
    mov byte [rbx], 0

    call parse_sreg
    jc .to_sreg
    KEY "accumulator", .to_acc
    KEY "accumulatorExtended", .to_acc
    KEY "accumulatorLow", .to_al
    KEY "controlRegister2", .to_cr2
    KEY "controlRegister3", .to_cr3

    call skip_mem_open
    jc .store

    call parse_reg
    jnc .bad
    mov r10b, al
    call need_end

    mov rsi, r14
    call trim

    KEY "dword", .dword
    KEY "word", .word
    KEY "byte", .byte

    call skip_mem_open
    jc .qword

    KEY "controlRegister2", .from_cr2
    KEY "controlRegister3", .from_cr3
    call parse_reg
    jc .regreg

    call parse_num
    jnc .bad
    mov r8, rax
    call need_end

    movsxd rax, r8d
    cmp rax, r8
    je .simm32
    mov rax, r8
    shr rax, 32
    jz .uimm32
    mov al, 0x48
    test r10b, 8
    jz .abs_rex
    or al, 1
.abs_rex:
    call emit_byte
    mov al, r10b
    and al, 7
    or al, 0xB8
    call emit_byte
    mov eax, r8d
    call emit_u32
    mov rax, r8
    shr rax, 32
    call emit_u32
    jmp next_line
.uimm32:
    test r10b, 8
    jz .mov32
    mov al, 0x41
    call emit_byte
.mov32:
    mov al, r10b
    and al, 7
    or al, 0xB8
    call emit_byte
    mov eax, r8d
    call emit_u32
    jmp next_line
.simm32:
    mov al, 0x48
    test r10b, 8
    jz .imm1
    or al, 1
.imm1:
    call emit_byte
    mov al, 0xC7
    call emit_byte
    mov al, r10b
    and al, 7
    or al, 0xC0
    call emit_byte
    mov eax, r8d
    call emit_u32
    jmp next_line

.to_sreg:
    mov r10b, al
    call need_end
    cmp r10b, 1
    je .cs_write
    mov rsi, r14
    call trim
    KEY "accumulator", .sreg_src
    KEY "accumulatorExtended", .sreg_src
    jmp .acc_only
.sreg_src:
    call need_end
    mov al, 0x8E
    jmp .sreg_modrm

.to_acc:
    call need_end
    mov rsi, r14
    call trim
    call parse_sreg
    jc .from_sreg
    call skip_mem_open
    jc .load_ax
    call parse_num
    jnc .bad
    mov r8, rax
    call need_end
    cmp r8, 65535
    jg .acc_range
    cmp r8, -32768
    jl .acc_range
    mov al, 0x66
    call emit_byte
    mov al, 0xB8
    call emit_byte
    mov eax, r8d
    call emit_word
    jmp next_line
.load_ax:
    call parse_mem
    call need_end
    mov al, 0x66
    call emit_byte
    mov r10b, 0
    mov r9d, 0x8B
    mov bl, 0
    call emit_mem
    jmp next_line
.to_al:
    call need_end
    mov rsi, r14
    call trim
    call skip_mem_open
    jc .load_al
    call parse_num
    jnc .bad
    mov r8, rax
    call need_end
    cmp r8, 255
    jg .acc_range
    cmp r8, -128
    jl .acc_range
    mov al, 0xB0
    call emit_byte
    mov al, r8b
    call emit_byte
    jmp next_line
.load_al:
    call parse_mem
    call need_end
    mov r10b, 0
    mov r9d, 0x8A
    mov bl, 0
    call emit_mem
    jmp next_line
.from_sreg:
    mov r10b, al
    call need_end
    mov al, 0x66
    call emit_byte
    mov al, 0x8C
.sreg_modrm:
    call emit_byte
    mov al, r10b
    shl al, 3
    or al, 0xC0
    call emit_byte
    jmp next_line
.cs_write:
    FAIL "codeSegment cannot be written with move, use InterruptRQ"
.acc_only:
    FAIL "a segment register is loaded from accumulator"
.acc_range:
    FAIL "value does not fit in accumulator"

.to_cr3:
    mov r9b, 0xD8
    jmp .to_cr
.to_cr2:
    mov r9b, 0xD0
.to_cr:
    call need_end
    mov rsi, r14
    call trim
    call parse_reg
    jnc .bad
    mov r10b, al
    call need_end
    mov r11b, 0x22
    jmp .cr2
.from_cr3:
    mov r9b, 0xD8
    jmp .from_cr
.from_cr2:
    mov r9b, 0xD0
.from_cr:
    call need_end
    mov r11b, 0x20
.cr2:
    test r10b, 8
    jz .cr2_op
    mov al, 0x41
    call emit_byte
.cr2_op:
    mov al, 0x0F
    call emit_byte
    mov al, r11b
    call emit_byte
    mov al, r10b
    and al, 7
    or al, r9b
    call emit_byte
    jmp next_line

.regreg:
    mov r11b, al
    call need_end
    mov r9d, 0x89
    xchg r10b, r11b
    call emit_rr
    jmp next_line

.qword:
    mov r9d, 0x8B
    mov bl, 1
    jmp .load
.dword:
    call skip_mem_open
    jnc .bad
    mov r9d, 0x8B
    mov bl, 0
    jmp .load
.byte:
    call skip_mem_open
    jnc .bad
    mov r9d, 0x0FB6
    mov bl, 0
    jmp .load
.word:
    call skip_mem_open
    jnc .bad
    mov r9d, 0x0FB7
    mov bl, 0
.load:
    mov r14b, bl
    call parse_mem
    call need_end
    mov bl, r14b
    call emit_mem
    jmp next_line

.store:
    call parse_mem
    call need_end
    mov rsi, r14
    call trim
    mov r14b, 1
    KEY "accumulatorLow", .store_al
    KEY "accumulatorExtended", .store_ax
    KEY "accumulator", .store_ax
    KEY "dword", .sdword
    jmp .ssrc
.store_al:
    call need_end
    mov r9d, 0x88
    jmp .store_acc
.store_ax:
    call need_end
    mov al, 0x66
    call emit_byte
    mov r9d, 0x89
.store_acc:
    mov r10b, 0
    mov bl, 0
    call emit_mem
    jmp next_line
.sdword:
    mov r14b, 0
.ssrc:
    call parse_reg
    jnc .bad
    mov r10b, al
    call need_end
    mov r9d, 0x89
    mov bl, r14b
    call emit_mem
    jmp next_line

.bad:
    FAIL "bad move operands"

parse_sreg:
    KEY "extraSegment", .es
    KEY "codeSegment", .cs
    KEY "stackSegment", .ss
    KEY "dataSegment", .ds
    KEY "fS", .fs
    KEY "gS", .gs
    clc
    ret
.es:
    mov al, 0
    stc
    ret
.cs:
    mov al, 1
    stc
    ret
.ss:
    mov al, 2
    stc
    ret
.ds:
    mov al, 3
    stc
    ret
.fs:
    mov al, 4
    stc
    ret
.gs:
    mov al, 5
    stc
    ret

do_lea:
    mov rbx, rsi
.find:
    cmp byte [rbx], 0
    je .none
    cmp byte [rbx], '-'
    jne .n
    cmp byte [rbx+1], '>'
    je .found
.n:
    inc rbx
    jmp .find
.none:
    FAIL "expected ->"
.found:
    mov r14, rsi
    lea rsi, [rbx+2]
    call trim
    call parse_reg
    jnc .bad
    mov r10b, al
    call need_end
    mov rsi, r14
    call trim
    mov byte [rbx], 0
    call skip_mem_open
    jnc .bad
    call trim
    call ensure_label
    mov edx, eax
    call skip_ident
    call expect_mem_close
    cmp word [rsi], "->"
    jne .bad
    mov al, 0x48
    test r10b, 8
    jz .l1
    or al, 4
.l1:
    call emit_byte
    mov al, 0x8D
    call emit_byte
    mov al, r10b
    and al, 7
    shl al, 3
    or al, 0x05
    call emit_byte
    xor ebx, ebx
    call add_fixup
    jmp next_line
.bad:
    FAIL "bad loadEA"

do_call:
    call skip_mem_open
    jc .mem
    call parse_reg
    jnc .label
    mov r11b, al
    call need_end
    test r11b, 8
    jz .rrex
    mov al, 0x41
    call emit_byte
.rrex:
    mov al, 0xFF
    call emit_byte
    mov al, r11b
    and al, 7
    or al, 0xD0
    call emit_byte
    jmp next_line
.label:
    cmp byte [rsi], 0
    je .bad
    call ensure_label
    mov edx, eax
    call skip_ident
    call need_end
    mov al, 0xE8
    call emit_byte
    xor ebx, ebx
    call add_fixup
    jmp next_line
.mem:
    call parse_mem
    call need_end
    mov r10b, 2
    mov r9d, 0xFF
    mov bl, 0
    call emit_mem
    jmp next_line
.bad:
    FAIL "bad call"

do_ret:
    call need_end
    mov al, 0xC3
    call emit_byte
    jmp next_line

do_clearif:
    call need_end
    mov al, 0xFA
    call emit_byte
    jmp next_line

do_setif:
    call need_end
    mov al, 0xFB
    call emit_byte
    jmp next_line

do_stop:
    call need_end
    mov al, 0xF4
    call emit_byte
    jmp next_line

do_length:
    call need_end
    mov al, 0x31
    call emit_byte
    mov al, 0xC0
    call emit_byte
    mov al, 0x80
    call emit_byte
    mov al, 0x3C
    call emit_byte
    mov al, 0x06
    call emit_byte
    mov al, 0x00
    call emit_byte
    mov al, 0x74
    call emit_byte
    mov al, 0x05
    call emit_byte
    mov al, 0x48
    call emit_byte
    mov al, 0xFF
    call emit_byte
    mov al, 0xC0
    call emit_byte
    mov al, 0xEB
    call emit_byte
    mov al, 0xF5
    call emit_byte
    jmp next_line

do_compare:
    call need_end
    mov al, 0x51
    call emit_byte
    mov al, 0x52
    call emit_byte
    mov al, 0x31
    call emit_byte
    mov al, 0xC0
    call emit_byte
    mov al, 0x8A
    call emit_byte
    mov al, 0x0C
    call emit_byte
    mov al, 0x06
    call emit_byte
    mov al, 0x8A
    call emit_byte
    mov al, 0x14
    call emit_byte
    mov al, 0x07
    call emit_byte
    mov al, 0x38
    call emit_byte
    mov al, 0xD1
    call emit_byte
    mov al, 0x75
    call emit_byte
    mov al, 0x09
    call emit_byte
    mov al, 0x84
    call emit_byte
    mov al, 0xC9
    call emit_byte
    mov al, 0x74
    call emit_byte
    mov al, 0x0D
    call emit_byte
    mov al, 0x48
    call emit_byte
    mov al, 0xFF
    call emit_byte
    mov al, 0xC0
    call emit_byte
    mov al, 0xEB
    call emit_byte
    mov al, 0xED
    call emit_byte
    mov al, 0x0F
    call emit_byte
    mov al, 0xB6
    call emit_byte
    mov al, 0xC1
    call emit_byte
    mov al, 0x0F
    call emit_byte
    mov al, 0xB6
    call emit_byte
    mov al, 0xD2
    call emit_byte
    mov al, 0x29
    call emit_byte
    mov al, 0xD0
    call emit_byte
    mov al, 0x5A
    call emit_byte
    mov al, 0x59
    call emit_byte
    jmp next_line

do_iretq:
    call need_end
    mov al, 0x48
    call emit_byte
    mov al, 0xCF
    call emit_byte
    jmp next_line

do_rdmsr:
    call need_end
    mov al, 0x0F
    call emit_byte
    mov al, 0x32
    call emit_byte
    jmp next_line

do_wrmsr:
    call need_end
    mov al, 0x0F
    call emit_byte
    mov al, 0x30
    call emit_byte
    jmp next_line

do_syscall:
    call need_end
    mov al, 0x0F
    call emit_byte
    mov al, 0x05
    call emit_byte
    jmp next_line

do_sysret64:
    call need_end
    mov al, 0x48
    call emit_byte
    mov al, 0x0F
    call emit_byte
    mov al, 0x07
    call emit_byte
    jmp next_line

do_sysret32:
    call need_end
    mov al, 0x0F
    call emit_byte
    mov al, 0x07
    call emit_byte
    jmp next_line

do_swapgs:
    call need_end
    mov al, 0x0F
    call emit_byte
    mov al, 0x01
    call emit_byte
    mov al, 0xF8
    call emit_byte
    jmp next_line

do_lgdt:
    mov r10b, 2
    jmp do_table
do_lidt:
    mov r10b, 3
do_table:
    call skip_mem_open
    jnc .bad
    push r10
    call parse_mem
    pop r10
    call need_end
    mov r9d, 0x0F01
    mov bl, 0
    call emit_mem
    jmp next_line
.bad:
    FAIL "expected [register]"

do_invlpg:
    mov r10b, 7
    jmp do_table

do_ltr:
    KEY "accumulatorExtended", .ok
    KEY "accumulator", .ok
    FAIL "use: loadTR accumulatorExtended"
.ok:
    call need_end
    mov al, 0x0F
    call emit_byte
    mov al, 0
    call emit_byte
    mov al, 0xD8
    call emit_byte
    jmp next_line

split_arrow:
    mov rbx, rsi
.find:
    cmp byte [rbx], 0
    je .none
    cmp word [rbx], "->"
    je .found
    inc rbx
    jmp .find
.none:
    FAIL "expected ->"
.found:
    mov byte [rbx], 0
    mov r14, rsi
    lea rsi, [rbx+2]
    call trim
    ret

do_ior:
    mov r9d, 0x09
    mov r11b, 1
    jmp do_logic
do_eor:
    mov r9d, 0x31
    mov r11b, 6
do_logic:
    call split_arrow
    call parse_reg
    jnc .bad
    mov r10b, al
    call need_end
    mov rsi, r14
    call trim
    call parse_reg
    jnc .imm
    mov r14b, al
    call need_end
    mov r11b, r10b
    mov r10b, r14b
    call emit_rr
    jmp next_line
.imm:
    call parse_num
    jnc .bad
    call need_imm32
    mov r8d, eax
    call need_end
    mov r15b, 0x80
    call emit_ri
    jmp next_line
.bad:
    FAIL "use: logicalIOR source -> register"

do_shl:
    call split_arrow
    call parse_reg
    jnc .bad
    mov r11b, al
    call need_end
    mov rsi, r14
    call trim
    call parse_num
    jnc .bad
    mov r8, rax
    call need_end
    cmp r8, 63
    ja .bad
    mov r10b, 4
    mov r9d, 0xC1
    call emit_rr
    mov al, r8b
    call emit_byte
    jmp next_line
.bad:
    FAIL "use: shiftLL 0..63 -> register"

do_pause:
    call need_end
    mov al, 0xF3
    call emit_byte
    mov al, 0x90
    call emit_byte
    jmp next_line

do_block:
    mov rbx, rsi
.find:
    cmp byte [rbx], 0
    je .bad
    cmp word [rbx], "->"
    je .found
    inc rbx
    jmp .find
.found:
    add rbx, 2
.space:
    cmp byte [rbx], ' '
    jne .operand
    inc rbx
    jmp .space
.operand:
    cmp byte [rbx], '['
    jne .bad
    KEY "bitTaS", .bts
    KEY "bitTaR", .btr
.bad:
    FAIL "use: block bitTaS register -> [register] (or bitTaR)"
.bts:
    mov al, 0xF0
    call emit_byte
    jmp do_bts
.btr:
    mov al, 0xF0
    call emit_byte
    jmp do_btr

do_bts:
    mov r9d, 0x0FAB
    jmp do_bit
do_btr:
    mov r9d, 0x0FB3
    jmp do_bit
do_bt:
    mov r9d, 0x0FA3
do_bit:
    call split_arrow
    push rsi
    mov rsi, r14
    call trim
    call parse_reg
    jnc .bad
    mov r10b, al
    call need_end
    pop rsi
    call skip_mem_open
    jnc .reg
    call parse_mem
    call need_end
    mov bl, 1
    call emit_mem
    jmp next_line
.reg:
    call parse_reg
    jnc .bad
    mov r11b, al
    call need_end
    call emit_rr
    jmp next_line
.bad:
    FAIL "use: bitTest register -> [register]"

do_jc:
    call ensure_label
    mov edx, eax
    call skip_ident
    call need_end
    mov al, 0x0F
    call emit_byte
    mov al, 0x82
    call emit_byte
    xor ebx, ebx
    call add_fixup
    jmp next_line

do_rep:
    KEY "moveSQ", .movsq
    KEY "moveSD", .movsd
    KEY "storeSD", .stosd
    FAIL "use: repeatSO moveSQ, moveSD or storeSD"
.movsq:
    mov al, 0xF3
    call emit_byte
    jmp do_movsq
.movsd:
    mov al, 0xF3
    call emit_byte
    jmp do_movsd
.stosd:
    mov al, 0xF3
    call emit_byte
    jmp do_stosd

do_movsq:
    call need_end
    mov al, 0x48
    call emit_byte
    mov al, 0xA5
    call emit_byte
    jmp next_line

do_movsd:
    call need_end
    mov al, 0xA5
    call emit_byte
    jmp next_line

do_stosd:
    call need_end
    mov al, 0xAB
    call emit_byte
    jmp next_line

do_take:
    call parse_size
    call parse_port
    cmp word [rsi], "->"
    jne bad_port_io
    add rsi, 2
    call trim
    call need_rax
    mov r10b, 0xE4
    jmp emit_port_io

do_send:
    call parse_size
    call need_rax
    cmp word [rsi], "->"
    jne bad_port_io
    add rsi, 2
    call trim
    call parse_port
    mov r10b, 0xE6

emit_port_io:
    call need_end
    cmp r14b, 2
    jne .opcode
    mov al, 0x66
    call emit_byte
.opcode:
    mov al, r10b
    cmp r14b, 1
    je .size_done
    or al, 1
.size_done:
    test r15b, r15b
    jz .imm
    or al, 8
    call emit_byte
    jmp next_line
.imm:
    call emit_byte
    mov al, r8b
    call emit_byte
    jmp next_line

parse_size:
    KEY "byte", .byte
    KEY "word", .word
    KEY "dword", .dword
    FAIL "expected byte, word or dword"
.byte:
    mov r14b, 1
    ret
.word:
    mov r14b, 2
    ret
.dword:
    mov r14b, 4
    ret

parse_port:
    call parse_reg
    jnc .number
    cmp al, 2
    jne bad_port_io
    mov r15b, 1
    ret
.number:
    call parse_num
    jnc bad_port_io
    cmp rax, 255
    ja bad_port_io
    mov r8d, eax
    xor r15d, r15d
    ret

need_rax:
    call parse_reg
    jnc bad_port_io
    test al, al
    jnz bad_port_io
    ret

bad_port_io:
    FAIL "use: take size port -> rax, send size rax -> port (port: rdx or 0..255)"

do_jump:
    call trim
    call ensure_label
    mov edx, eax
    call skip_ident
    mov al, 0xE9
    call emit_byte
    xor ebx, ebx
    call add_fixup
    call need_end
    jmp next_line

do_if:
    call trim
    call parse_reg
    jnc .bad
    mov r10b, al
    call trim

    mov r15b, 0x84
    cmp word [rsi], "=="
    je .two
    mov r15b, 0x85
    cmp word [rsi], "!="
    je .two
    mov r15b, 0x86
    cmp word [rsi], "<="
    je .two
    mov r15b, 0x83
    cmp word [rsi], ">="
    je .two
    mov r15b, 0x82
    cmp byte [rsi], '<'
    je .one
    mov r15b, 0x87
    cmp byte [rsi], '>'
    je .one
    jmp .bad
.two:
    inc rsi
.one:
    inc rsi
    call trim
    xor r9d, r9d
    call parse_reg
    jnc .num
    mov r11b, al
    mov r9b, 1
    jmp .target
.num:
    call parse_num
    jnc .bad
    call need_imm32
    mov r8d, eax
.target:
    call trim
    KEY "jump:", .gotj
    FAIL "expected jump:"
.gotj:
    call trim
    call ensure_label
    mov edx, eax
    call skip_ident
    call need_end

    test r9b, r9b
    jz .imm
    mov r9d, 0x39
    xchg r10b, r11b
    call emit_rr
    jmp .jcc
.imm:
    mov r11b, 7
    call emit_ri
.jcc:
    mov al, 0x0F
    call emit_byte
    mov al, r15b
    call emit_byte
    xor ebx, ebx
    call add_fixup
    jmp next_line

.bad:
    FAIL "bad if"

do_math:
    mov rbx, rsi
    xor edx, edx
.find:
    mov al, [rbx]
    test al, al
    jz .unknown
    cmp al, '['
    jne .a
    inc edx
.a:
    cmp al, ']'
    jne .b
    dec edx
.b:
    test edx, edx
    jnz .next
    cmp word [rbx], ">>"
    jne .c
    cmp byte [rbx+2], '='
    je .shr
.c:
    cmp byte [rbx+1], '='
    jne .next
    cmp al, '+'
    je .add
    cmp al, '-'
    je .sub
    cmp al, '&'
    je .and
    cmp al, '*'
    je .mul
    cmp al, '/'
    je .div
.next:
    inc rbx
    jmp .find
.unknown:
    jmp fail_unknown
.div:
    FAIL "/= outside [ ] is not supported yet"
.add:
    mov r9d, 0x01
    mov r11b, 0
    jmp .args
.sub:
    mov r9d, 0x29
    mov r11b, 5
    jmp .args
.and:
    mov r9d, 0x21
    mov r11b, 4
    jmp .args
.mul:
    mov r9d, 0
    jmp .args
.shr:
    mov r9d, 0xC1
    lea r14, [rbx+3]
    jmp .lhs
.args:
    lea r14, [rbx+2]
.lhs:
    mov byte [rbx], 0
    call trim
    call parse_reg
    jnc .bad
    mov r10b, al
    call need_end
    mov rsi, r14
    call trim
    call parse_reg
    jnc .imm

    mov r14b, al
    call need_end
    cmp r9b, 0xC1
    je .bad
    test r9b, r9b
    jz .mulrr
    mov r11b, r10b
    mov r10b, r14b
    call emit_rr
    jmp next_line
.mulrr:
    mov r11b, r14b
    mov r9d, 0x0FAF
    call emit_rr
    jmp next_line

.imm:
    call parse_num
    jnc .bad
    call need_imm32
    mov r8d, eax
    call need_end
    cmp r9b, 0xC1
    je .shift
    test r9b, r9b
    jz .mulimm
    xor r15d, r15d
    call emit_ri
    jmp next_line
.mulimm:
    mov r11b, r10b
    mov r9d, 0x69
    cmp r8d, 127
    jg .m32
    cmp r8d, -128
    jl .m32
    mov r9d, 0x6B
    call emit_rr
    mov al, r8b
    call emit_byte
    jmp next_line
.m32:
    call emit_rr
    mov eax, r8d
    call emit_u32
    jmp next_line
.shift:
    cmp r8d, 63
    ja .bad
    mov r11b, r10b
    mov r10b, 5
    call emit_rr
    mov al, r8b
    call emit_byte
    jmp next_line
.bad:
    FAIL "bad math operands"

do_word:
    KEY 'utf16("', .str
    FAIL 'expected utf16("...")'
.str:
.back:
    cmp byte [rsi-1], '"'
    je .begin
    dec rsi
    jmp .back
.begin:
    xor r11d, r11d
.ch:
    cmp r11d, 1000
    jae .bad
    inc r11d
    mov al, [rsi]
    test al, al
    jz .bad
    cmp al, '"'
    je .close
    cmp al, '\'
    jne .plain
    mov al, [rsi+1]
    cmp al, 'a'
    je .newline
    cmp al, '\'
    je .literal
    cmp al, '"'
    je .literal
    FAIL "unknown escape"
.newline:
    mov ax, 0x000D
    call emit_word
    mov ax, 0x000A
    call emit_word
    add rsi, 2
    jmp .ch
.literal:
    movzx eax, al
    call emit_word
    add rsi, 2
    jmp .ch
.plain:
    movzx eax, al
    cmp al, 0x80
    jb .one
    cmp al, 0xC2
    jb .utf
    cmp al, 0xE0
    jb .two
    cmp al, 0xF0
    jae .utf
    and eax, 0x0F
    call utf8_next
    call utf8_next
    cmp eax, 0x800
    jb .utf
    mov ecx, eax
    and ecx, 0xF800
    cmp ecx, 0xD800
    je .utf
    jmp .one
.two:
    and eax, 0x1F
    call utf8_next
.one:
    call emit_word
    inc rsi
    jmp .ch
.utf:
    FAIL "bad UTF-8 or character above U+FFFF"
.close:
    cmp byte [rsi+1], ')'
    jne .bad
    add rsi, 2
    call trim
    cmp byte [rsi], ','
    jne .zero
    inc rsi
    call trim
    call parse_num
    jnc .bad
    cmp rax, 65535
    jg .bad
    cmp rax, -32768
    jl .bad
    call emit_word
    call need_end
    jmp next_line
.zero:
    xor eax, eax
    call emit_word
    call need_end
    jmp next_line
.bad:
    FAIL 'bad utf16("...") string'

do_byte:
.loop:
    call trim
    cmp byte [rsi], 0
    je .done
    call parse_num
    jnc .bad
    cmp rax, 255
    jg .range
    cmp rax, -128
    jl .range
    call emit_byte
    call trim
    cmp byte [rsi], ','
    jne .checkend
    inc rsi
    jmp .loop
.checkend:
    cmp byte [rsi], 0
    jne .bad
.done:
    jmp next_line
.bad:
    FAIL "bad defineByte"
.range:
    FAIL "value does not fit in a byte"

utf8_next:
    inc rsi
    movzx ecx, byte [rsi]
    mov edx, ecx
    and edx, 0xC0
    cmp edx, 0x80
    jne .bad
    and ecx, 0x3F
    shl eax, 6
    or eax, ecx
    ret
.bad:
    FAIL "bad UTF-8"

emit_word:
    push rsi
    push rcx
    mov [num], ax
    lea rsi, [num]
    mov ecx, 2
    call emit
    pop rcx
    pop rsi
    ret

need_end:
    cmp byte [rsi], 0
    jne .bad
    ret
.bad:
    FAIL "extra text at end of line"

need_target:
    cmp byte [has_target], 0
    je .bad
    ret
.bad:
    FAIL "write TARGET uefi before code"

parse_mem:
    call parse_reg
    jnc .bad
    mov r11b, al
    call trim
    xor r8d, r8d
    xor r15d, r15d
    cmp word [rsi], "+="
    je .disp
    cmp word [rsi], "-="
    jne .close
    add rsi, 2
    call trim
    call parse_num
    jnc .bad
    neg rax
    call need_imm32
    jmp .got
.disp:
    add rsi, 2
    call trim
    call parse_num
    jnc .bad
    call need_imm32
.got:
    mov r8d, eax
    mov r15b, 1
.close:
    call expect_mem_close
    ret
.bad:
    FAIL "bad memory operand"
