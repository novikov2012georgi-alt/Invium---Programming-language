NASM = nasm
QEMU = qemu-system-x86_64

ifneq ($(MSYSTEM),)
INVM    = build/invm.exe
RUNINVM = ./$(INVM)
OVMF    = $(shell cygpath -m $(MINGW_PREFIX)/share/qemu/edk2-x86_64-code.fd)
MKDIR   = mkdir -p $1
COPY    = cp $1 $2
RMDIR   = rm -rf build
export MSYS2_ARG_CONV_EXCL = *
else ifeq ($(OS),Windows_NT)
SHELL   = cmd.exe
INVM    = build\invm.exe
RUNINVM = $(INVM)
OVMF    = C:/Program Files/qemu/share/edk2-x86_64-code.fd
MKDIR   = if not exist $(subst /,\,$1) mkdir $(subst /,\,$1)
COPY    = copy /Y $(subst /,\,$1) $(subst /,\,$2) >nul
RMDIR   = if exist build rmdir /S /Q build
else
INVM    = build/invm.exe
RUNINVM = wine $(INVM)
OVMF    = /usr/share/OVMF/OVMF_CODE_4M.fd
MKDIR   = mkdir -p $1
COPY    = cp $1 $2
RMDIR   = rm -rf build
endif

all: build/boot.bin

build:
	$(call MKDIR,build)

SOURCES = $(wildcard ../main.asm ../*/*.asm ../*/*.inc)

$(INVM): $(SOURCES) | build
	$(NASM) -f bin -I../ ../main.asm -o build/invm.exe

build/boot.bin: boot.invm $(INVM)
	$(RUNINVM) boot.invm build/boot.bin

run: build/boot.bin
	$(call MKDIR,build/esp/EFI/BOOT)
	$(call COPY,build/boot.bin,build/esp/EFI/BOOT/BOOTX64.EFI)
	$(QEMU) -drive "if=pflash,format=raw,readonly=on,file=$(OVMF)" -drive format=raw,file=fat:rw:build/esp -net none $(QEMUFLAGS)

clean:
	$(RMDIR)

.PHONY: all run clean
