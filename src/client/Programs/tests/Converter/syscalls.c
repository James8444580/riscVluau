
#include <stddef.h>
#include <stdint.h>
#include <errno.h>
#include <stddef.h>
#include <sys/types.h>
#include <errno.h>

#define UART_BASE 0x10010000
extern char _heap_start;
extern char _heap_end;

void *_sbrk(ptrdiff_t incr)
{
    static uintptr_t heap_break = 0;

    uintptr_t start = (uintptr_t)&_heap_start;
    uintptr_t limit = (uintptr_t)&_heap_end;

    if (heap_break == 0)
        heap_break = start;

    uintptr_t old_break = heap_break;

    if (incr >= 0)
    {
        uintptr_t amount = (uintptr_t)incr;

        if (amount > limit - heap_break)
        {
            errno = ENOMEM;
            return (void *)-1;
        }

        heap_break += amount;
    }
    else
    {
        uintptr_t amount = (uintptr_t)(-(incr + 1)) + 1;

        if (amount > heap_break - start)
        {
            errno = ENOMEM;
            return (void *)-1;
        }

        heap_break -= amount;
    }

    return (void *)old_break;
}
volatile unsigned int *uart = (volatile unsigned int *)UART_BASE;

int _write(int file, const char *ptr, int len)
{
    (void)file;

    for (int i = 0; i < len; i++)
    {
        uart[0] = (unsigned char)ptr[i];
    }

    return len;
}

int _read(int file, char *ptr, int len)
{
    (void)file;

    int i = 0;

    while (i < len)
    {
        unsigned int status = *(volatile unsigned int *)0x10010008;

        if (!(status & 1))
            break;

        ptr[i++] = *(volatile unsigned int *)0x10010004;
    }

    return i;
}