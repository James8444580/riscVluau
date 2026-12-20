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

    _end = .;
    end = .;

    _stack_top = 0x84000000;

    /* WAD occupies 0x80800000 .. 0x80C006B4 */
    _heap_start = 0x81D31000;
    _heap_end   = _stack_top - 0x10000;

    ASSERT(_end < 0x80800000, "program overlaps WAD")
}