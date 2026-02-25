[bits 16]
print_char:
    pusha          ; Save all registers (safest for BIOS calls)
    mov ah, 0x0e   ; BIOS teletype
    mov bh, 0x00   ; Page 0
    mov bl, 0x07   ; Optional: Light gray attribute (some BIOSes need this)
    int 0x10
    popa           ; Restore all registers
    ret