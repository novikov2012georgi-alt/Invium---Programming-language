section .hdr start=0 vstart=IMAGE_BASE
    db 'MZ'
    times 0x3C-2 db 0
    dd 0x40
    db 'PE',0,0
    dw 0x8664, 1
    dd 0,0,0
    dw 0xF0, 0x23
opt:
    dw 0x20B
    db 0,0
    dd 0,0,0
    dd 0x1000 + (start - code_start)
    dd 0x1000
    dq IMAGE_BASE
    dd 0x1000, 0x200
    dw 6,0, 0,0, 6,0
    dd 0
    dd IMAGE_SIZE, 0x200, 0
    dw 3, 0
    dq 0x100000, 0x10000, 0x100000, 0x1000
    dd 0, 16
    dd 0,0
    dd 0x1000 + (imports - code_start), 40
    times 14 dd 0,0
    db '.all',0,0,0,0
    dd VIRT_SIZE, 0x1000, RAW_SIZE, 0x200
    dd 0,0
    dw 0,0
    dd 0xE00000E0
    times 0x200-($-$$) db 0
