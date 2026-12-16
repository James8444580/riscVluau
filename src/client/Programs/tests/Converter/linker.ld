ENTRY(_start)

SECTIONS
{
    . = 0x80000000;

    .text :
    {
        KEEP(*(.text.init))
        *(.text*)
        . = ALIGN(4);
    }

    .rodata :
    {
        *(.rodata*)
        *(.srodata*)
        . = ALIGN(4);
    }

    .data :
    {
        *(.data*)
        *(.sdata*)
        . = ALIGN(4);
    }

    .bss (NOLOAD) :
    {
        __bss_start = .;
        *(.sbss*)
        *(.bss*)
        *(COMMON)
        . = ALIGN(4);
        __bss_end = .;
    }
    .heap (NOLOAD) :
    {
        . = ALIGN(16);
        _heap_start = .;
        . = . + 0x100000;
        _heap_end = .;
    }

    _end = .;
    end = .;

    _heap_start = ALIGN(16);
    _heap_end = _stack_top - 0x10000;

    _stack_top = 0x82000000;
}