
#include <stddef.h>
#include <stdint.h>
#include <errno.h>
#include <sys/types.h>
#include <sys/stat.h>
#include <stdio.h>
#include "dma.h"

#define UART_BASE 0x10010000u

#define WAD_ADDRESS 0x80800000u
#define WAD_SIZE    29102220u
#define WAD_FD      3

extern char _heap_start;
extern char _heap_end;

volatile unsigned int *uart =
    (volatile unsigned int *)UART_BASE;

/* ---------------- HEAP ---------------- */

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

        if (heap_break > limit || amount > limit - heap_break)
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

/* ---------------- UART ---------------- */

int _write(int file, const char *ptr, int len)
{
    (void)file;

    for (int i = 0; i < len; i++)
        uart[0] = (unsigned char)ptr[i];

    return len;
}

/* ---------------- WAD FILE ---------------- */

static int wad_open = 0;
static uint32_t wad_position = 0;

static int is_wad_name(const char *name)
{
    if (!name)
        return 0;

    /* Find filename after any directory separator */
    const char *base = name;

    for (const char *p = name; *p; p++)
    {
        if (*p == '/' || *p == '\\')
            base = p + 1;
    }

    const char expected[] = "freedoom2.wad";

    for (int i = 0; expected[i]; i++)
    {
        char c = base[i];

        if (c >= 'A' && c <= 'Z')
            c += 'a' - 'A';

        if (c != expected[i])
            return 0;
    }

    return base[13] == '\0';;
}

int _open(const char *name, int flags, int mode)
{
    (void)flags;
    (void)mode;

    _write(1, "OPEN: ", 6);

    if (name)
    {
        for (int i = 0; name[i]; i++)
            uart[0] = name[i];
    }

    _write(1, "\n", 1);

    if (is_wad_name(name))
    {
        wad_open = 1;
        wad_position = 0;
        return WAD_FD;
    }

    errno = ENOENT;
    return -1;
}
static void fast_copy(uint8_t *d, const volatile uint8_t *s, uint32_t n)
{
    if ((((uintptr_t)d ^ (uintptr_t)s) & 3) == 0)
    {
        while (n && ((uintptr_t)d & 3)) { *d++ = *s++; n--; }

        uint32_t *dw = (uint32_t *)d;
        const volatile uint32_t *sw = (const volatile uint32_t *)s;
        while (n >= 4) { *dw++ = *sw++; n -= 4; }

        d = (uint8_t *)dw;
        s = (const volatile uint8_t *)sw;
    }
    while (n--) *d++ = *s++;
}
int _read(int file, char *ptr, int len)
{
    if (file == WAD_FD)
    {
        if (!wad_open)
        {
            errno = EBADF;
            return -1;
        }

        if (len <= 0)
            return 0;

        if (wad_position >= WAD_SIZE)
            return 0;

        uint32_t remaining = WAD_SIZE - wad_position;
        uint32_t amount = (uint32_t)len;

        if (amount > remaining)
            amount = remaining;

        const uint8_t *src = (const uint8_t *)(WAD_ADDRESS + wad_position);

        if (amount >= 256)
            dma_memcpy(ptr, src, amount);
        else
            fast_copy((uint8_t *)ptr, (const volatile uint8_t *)(WAD_ADDRESS + wad_position), amount);

        wad_position += amount;

        return (int)amount;
    }

    /* UART input */
    if (file == 0)
    {
        int i = 0;

        while (i < len)
        {
            unsigned int status =
                *(volatile unsigned int *)0x10010008;

            if (!(status & 1))
                break;

            ptr[i++] =
                *(volatile unsigned int *)0x10010004;
        }

        return i;
    }

    errno = EBADF;
    return -1;
}

off_t _lseek(int file, off_t offset, int whence)
{
    if (file != WAD_FD || !wad_open)
    {
        errno = EBADF;
        return -1;
    }

    int64_t position;

    if (whence == SEEK_SET)
        position = offset;
    else if (whence == SEEK_CUR)
        position = (int64_t)wad_position + offset;
    else if (whence == SEEK_END)
        position = (int64_t)WAD_SIZE + offset;
    else
    {
        errno = EINVAL;
        return -1;
    }

    if (position < 0 || position > WAD_SIZE)
    {
        errno = EINVAL;
        return -1;
    }

    wad_position = (uint32_t)position;
    return (off_t)wad_position;
}

int _close(int file)
{
    if (file == WAD_FD && wad_open)
    {
        wad_open = 0;
        wad_position = 0;
        return 0;
    }

    errno = EBADF;
    return -1;
}

int _fstat(int file, struct stat *st)
{
    if (file == WAD_FD && wad_open)
    {
        st->st_mode = S_IFREG | 0444;
        st->st_size = WAD_SIZE;
        return 0;
    }

    errno = EBADF;
    return -1;
}
int _isatty(int file)
{
    return file == 0 || file == 1 || file == 2;
}
