# Project Directories
SRC_DIR = $(CURDIR)
KER_DIR = $(SRC_DIR)/kernel
BUILD_DIR = $(SRC_DIR)/images
OBJ_DIR = $(BUILD_DIR)/obj
DEBUG_DIR = $(SRC_DIR)/debug
BOOT_DIR = $(SRC_DIR)/bootCode

# Files
INPUT_FILE = $(BOOT_DIR)/bootsec.asm
BIN_OUT = $(BUILD_DIR)/bootsec.bin
IMG_OUT = $(BUILD_DIR)/darwin.img
BOOT_ELF_OUT = $(DEBUG_DIR)/darwinBoot.elf
KERNEL_BIN_OUT = $(BUILD_DIR)/kernel.bin
KERNEL_ELF_OUT = $(DEBUG_DIR)/kernel.elf

# ==========================================
# Auto-Detect C Source Files
# ==========================================
# 1. Find all .c files in the kernel directory and its subdirectories
C_SOURCES = $(shell find $(KER_DIR) -name '*.c')

# 2. Translate their paths from .c to .o in the obj directory
C_OBJS = $(patsubst $(KER_DIR)/%.c, $(OBJ_DIR)/%.o, $(C_SOURCES))

# 3. Master list of objects (Manual ASM + Auto C)
OBJS = $(OBJ_DIR)/k_entry.o \
       $(OBJ_DIR)/interrupts.o \
       $(OBJ_DIR)/gdt_flush.o \
       $(C_OBJS)

# Tools
NASM = nasm
CC = /usr/local/opt/llvm/bin/clang
LD = /usr/local/bin/lld -flavor gnu

# Flags
NASM_FLAGS = -I$(SRC_DIR)/
CFLAGS = -target i686-pc-none-elf -m32 -ffreestanding -fno-pie -fno-stack-protector -mno-red-zone -Wall -Wextra -g -O0 -fno-omit-frame-pointer -I$(KER_DIR)/include

LDFLAGS_BIN = -m elf_i386 -T kernel/linker.ld --oformat binary
LDFLAGS_ELF = -m elf_i386 -T kernel/linker.ld

# Default target
all: prepare $(BIN_OUT) $(BOOT_ELF_OUT) $(KERNEL_ELF_OUT) $(KERNEL_BIN_OUT) $(IMG_OUT)

# Build Image
image: $(IMG_OUT)

# ==========================================
# 1. Compile Assembly Files into ELF Objects
# ==========================================
$(OBJ_DIR)/k_entry.o: $(BOOT_DIR)/k_entry.asm
	$(NASM) -f elf32 $< -o $@

$(OBJ_DIR)/interrupts.o: $(KER_DIR)/kernelASM/interrupts.asm
	$(NASM) -f elf32 $< -o $@

$(OBJ_DIR)/gdt_flush.o: $(KER_DIR)/kernelASM/gdt_flush.asm
	$(NASM) -f elf32 $< -o $@

# ==========================================
# 2. Compile C Files into ELF Objects (AUTO)
# ==========================================
$(OBJ_DIR)/%.o: $(KER_DIR)/%.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

# ==========================================
# 3. Link everything into the Kernel Binary AND an ELF for debugging
# ==========================================
# For the debugger (Keep the ELF format, do NOT use --oformat binary)
$(KERNEL_ELF_OUT): $(OBJS)
	$(LD) $(LDFLAGS_ELF) $^ -o $@

# For the OS Image (Strip to flat binary for the bootloader to jump to)
$(KERNEL_BIN_OUT): $(OBJS)
	$(LD) $(LDFLAGS_BIN) $^ -o $@

# ==========================================
# 4. OS Image Creation & Utilities
# ==========================================
prepare:
	@mkdir -p $(BUILD_DIR)
	@mkdir -p $(OBJ_DIR)
	@mkdir -p $(DEBUG_DIR)

$(BIN_OUT): $(INPUT_FILE)
	$(NASM) -f bin $< -o $@ $(NASM_FLAGS) -I$(BOOT_DIR)

# This is just for debugging the bootsector itself
$(BOOT_ELF_OUT): $(INPUT_FILE)
	$(NASM) -f elf32 -g -F dwarf $(abspath $(INPUT_FILE)) -o $(BOOT_ELF_OUT) -I$(SRC_DIR)/bootCode

$(IMG_OUT): $(BIN_OUT) $(KERNEL_BIN_OUT)
	dd if=/dev/zero of=$@ bs=512 count=2880
	dd if=$(BIN_OUT) of=$@ conv=notrunc
	dd if=$(KERNEL_BIN_OUT) of=$@ bs=512 seek=1 conv=notrunc

clean:
	rm -rf $(BUILD_DIR)/* $(DEBUG_DIR)/*

# Run QEMU frozen (-S) and waiting for a debugger connection on port 1234 (-s)
run: all
	qemu-system-i386 -drive format=raw,file=$(IMG_OUT)

.PHONY: all prepare clean run image