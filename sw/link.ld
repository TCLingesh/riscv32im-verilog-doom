ENTRY(_start)
MEMORY {
    IMEM (rx)  : ORIGIN = 0x00000000, LENGTH = 4M
    DMEM (rwx) : ORIGIN = 0x00000000, LENGTH = 16M
}
SECTIONS {
    .text 0x00000000 : { *(.text.start) *(.text*) } > IMEM
    .rodata 0x00000000 : AT(0x01000000) {
        LONG(0); LONG(0); LONG(0); LONG(0);
        . = ALIGN(4); *(.rodata*) *(.srodata*) . = ALIGN(4);
    } > DMEM
    .data : AT(0x01000000 + SIZEOF(.rodata)) {
        . = ALIGN(4); *(.data*) *(.sdata*) . = ALIGN(4);
    } > DMEM
    .bss : {
        . = ALIGN(4); __bss_start = .;
        *(.bss*) *(.sbss*) *(COMMON)
        . = ALIGN(4); __bss_end = .;
    } > DMEM
    /DISCARD/ : { *(.eh_frame*) *(.comment*) }
    _stack_top = 0x00FFFFFC;
}
