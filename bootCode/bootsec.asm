
%ifidn __OUTPUT_FORMAT__, bin
    ORG 0x7c00
%endif
start:
    jmp short bootsecStart       ; Jump over the BPB (2 bytes)
    nop                  ; 3rd byte

; --- FAT12 BIOS Parameter Block ---
oem_identifier      db "MSWIN4.1"    ; 8 bytes (Name of the formatter)
bytes_per_sector    dw 512
sectors_per_cluster db 1
reserved_sectors    dw 1             ; The bootsector itself
fat_count           db 2
dir_entries_count   dw 224
total_sectors       dw 2880          ; 1.44MB floppy
media_descriptor    db 0xF0          ; 3.5" Floppy
sectors_per_fat     dw 9
sectors_per_track   dw 18
head_count          dw 2
hidden_sectors      dd 0
large_sectors       dd 0

; --- Extended Boot Record ---
drive_number        db 0x00          ; Will be overwritten by BIOS anyway
reserved            db 0
signature           db 0x29
volume_id           dd 0x12345678
volume_label        db "DARWIN   OS" ; 11 bytes
system_id           db "FAT12   "    ; 8 bytes
SECTION .text

 VIDEO_MEMORY equ 0xB8000
 WHITE_ON_BLACK equ 0x0F

BITS 16

bootsecStart:
    cli
    xor ax, ax	; zero out
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, STACK	; set stack addres
    mov bp, sp
    jmp 0:main	; far jump for cs

main:
    sti
    mov [BOOT_DRV], dl
    call clear_screen

    mov ah, 3
    mov ch, 0x20
    mov cl, 0x45
    mov dh, 0x11
    mov dl, 0
    int 0x1a

    ; 1. Get the time from BIOS
    mov ah, 0x02
    int 0x1a        ; Returns CH=Hours, CL=Minutes, DH=Seconds (all in BCD)

    ; 2. Print Hours
    mov al, ch
    call print_bcd_byte

    ; 3. Print Separator
    mov al, ':'
    call print_char

    ; 4. Print Minutes
    mov al, cl
    call print_bcd_byte

    ; 5. Print Separator
    mov al, ':'
    call print_char

    ; 6. Print Seconds
    mov al, dh
    call print_bcd_byte

    mov ax, 0xa
    call print_char
    mov ax, 0xd
    call print_char

    mov ax, RM_MSG
    call print_cstring

    call load_kernel

    call pm_switch

    hlt


print_bcd_byte:
    push ax
    shr al, 4
    add al, '0'
    call print_char
    pop ax
    and al, 0x0F
    add al, '0'
    call print_char
    ret

; constants
    KERNEL_OFFSET equ 0x1000
    STACK equ 0x9000

; variables
    BOOT_DRV db 0

    %include "pre32_functions/print_char.asm"
    %include "pre32_functions/print_cstring.asm"
    %include "pre32_functions/clear_screen.asm"
    %include "pre32_functions/load_sectors.asm"
    %include "pre32_functions/pm_switch.asm"
    %include "pre32_functions/load_kernel.asm"
    %include "pre32_functions/print_newline.asm"
    %include "gdt/gdt.asm"
    %include "post32_functions/print_string_pm.asm"


; real mode part
BITS 32 ; pm_switch lands here
BEGIN_PM:

	mov eax, PM_LANDED_MSG	; print success message
	call print_string_pm
	call KERNEL_OFFSET	; call into our kernel

	hlt			; halt - shouldn't execute


; strings
RM_MSG: db "Real mode entered.", 0
PM_LANDED_MSG: db "Protected mode entered successfully!", 0

times 510 - ($ - $$) db 0
dw 0xAA55