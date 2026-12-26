%define RVA(x) (0x1000 + (x) - code_start)
align 8
imports:
    dd RVA(ilt), 0, 0, RVA(dll), RVA(iat)
    times 5 dd 0
%macro THUNKS 0
    dq RVA(n_cmd), RVA(n_create), RVA(n_read), RVA(n_write)
    dq RVA(n_close), RVA(n_std), RVA(n_exit), RVA(n_valloc), 0
%endmacro
align 8
ilt: THUNKS
iat:
GetCommandLineA dq RVA(n_cmd)
CreateFileA     dq RVA(n_create)
ReadFile        dq RVA(n_read)
WriteFile       dq RVA(n_write)
CloseHandle     dq RVA(n_close)
GetStdHandle    dq RVA(n_std)
ExitProcess     dq RVA(n_exit)
VirtualAlloc    dq RVA(n_valloc)
                dq 0
%macro NAME 2
    align 2
    %1: dw 0
    db %2, 0
%endmacro
NAME n_cmd, "GetCommandLineA"
NAME n_create, "CreateFileA"
NAME n_read, "ReadFile"
NAME n_write, "WriteFile"
NAME n_close, "CloseHandle"
NAME n_std, "GetStdHandle"
NAME n_exit, "ExitProcess"
NAME n_valloc, "VirtualAlloc"
dll db "kernel32.dll",0

align 512, db 0
code_end:

RAW_SIZE   equ code_end - code_start
