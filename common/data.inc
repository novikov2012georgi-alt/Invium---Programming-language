section .bss nobits vfollows=.code
bss_start:
arg0        resb 512
arg1        resb 512
arg2        resb 512
line        resb 1024
num         resb 16
count       resd 1
lineno      resd 1
outpos      resq 1
outbuf_ptr  resq 1
inbuf_ptr   resq 1
has_target  resb 1
entry_set   resb 1
code_base   resq 1
entry_off   resq 1
nlabels     resd 1
nfixups     resd 1
label_name  resb MAX_LABELS*LABEL_SIZE
label_off   resq MAX_LABELS
fixup_pos   resq MAX_FIXUPS
fixup_lab   resd MAX_FIXUPS
fixup_kind  resb MAX_FIXUPS
fixup_line  resd MAX_FIXUPS
label_def   resb MAX_LABELS
fixup_file  resb MAX_FIXUPS
depth       resd 1
nfiles      resd 1
cur_file    resd 1
stack_pos   resq MAX_DEPTH
stack_end   resq MAX_DEPTH
stack_line  resd MAX_DEPTH
stack_file  resd MAX_DEPTH
file_names  resb MAX_FILES*PATH_SIZE
target_kind resb 1
data_set    resb 1
data_off    resq 1
bss_end:

VIRT_SIZE  equ 0x40000
IMAGE_SIZE equ 0x1000 + VIRT_SIZE
