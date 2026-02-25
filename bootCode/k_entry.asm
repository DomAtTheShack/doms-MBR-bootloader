[bits 32]
global _start
extern k_main

; Reserve 4KB for our temporary Page Directory
section .bss
align 4096
boot_page_directory:
    resb 4096

; ---> NEW: Reserve 16KB for the Kernel Stack <---
align 16
stack_bottom:
    resb 16384 ; 16 KB of empty space
stack_top:

section .text
_start:
    ; 1. Calculate physical address of page directory
    mov edi, (boot_page_directory - 0xC0000000)

    ; 2. Clear out the directory
    mov ecx, 1024
    xor eax, eax
    rep stosd

    ; Restore EDI pointer back to start
    mov edi, (boot_page_directory - 0xC0000000)

    ; 3. Identity Map the first 4MB (Virtual 0x0 -> Physical 0x0)
    mov dword [edi], 0x00000083

    ; 4. Map the Higher Half (Virtual 0xC0000000 -> Physical 0x0)
    mov dword [edi + 0xC00], 0x00000083

    ; 5. Enable 4MB Pages (PSE)
    mov eax, cr4
    or eax, 0x00000010
    mov cr4, eax

    ; 6. Load the directory into the CPU
    mov cr3, edi

    ; 7. TURN ON PAGING!
    mov eax, cr0
    or eax, 0x80000000
    mov cr0, eax

    ; 8. Do an absolute jump into the Higher Half
    lea eax, [higher_half]
    jmp eax

higher_half:
    ; ---> NEW: Point ESP to our safe, Higher-Half mapped stack! <---
    mov esp, stack_top

    xor ebp, ebp
    ; We are now officially floating at 0xC000xxxx!
    call k_main
    jmp $