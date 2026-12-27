#include <stddef.h>
#include <stdint.h>
#include <errno.h>
#include <sys/types.h>
#include <sys/stat.h>
#include <stdio.h>
#include <string.h>
#include <fcntl.h>
#include "dma.h"

#define UART_BASE 0x10010000u

#define WAD_ADDRESS 0x80800000u
#define WAD_SIZE    29102220u
#define WAD_FD      3

/* ---- RAM-backed save files ---- */
#ifndef SAVE_BASE
#define SAVE_BASE       0x80600000u   /* must match the Luau save device */
#endif
#define SAVE_DEVICE     0x100D0000u
#define SAVE_MAX_FILES  8
#define SAVE_CAP        0x30000u      /* 192 KB per file */
#define SAVE_DIR_SIZE   0x1000u
#define SAVE_NAME_LEN   32
#define USER_FD_BASE    4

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

/* ---------------- RAM FILES (saves) ---------------- */

typedef struct
{
    char     name[SAVE_NAME_LEN];
    uint32_t length;
    uint32_t used;
} save_entry_t;

typedef struct
{
    int      used;
    int      slot;
    uint32_t pos;
    int      dirty;
} ufile_t;

static ufile_t ufiles[SAVE_MAX_FILES];

static save_entry_t *save_dir(void)
{
    return (save_entry_t *)(uintptr_t)SAVE_BASE;
}

static uint8_t *save_data(int slot)
{
    return (uint8_t *)((uintptr_t)SAVE_BASE + SAVE_DIR_SIZE +
                       (uintptr_t)slot * SAVE_CAP);
}

static const char *base_name(const char *name)
{
    const char *base = name;

    for (const char *p = name; *p; p++)
    {
        if (*p == '/' || *p == '\\')
            base = p + 1;
    }

    return base;
}

static int save_find(const char *name)
{
    const char *base = base_name(name);
    save_entry_t *dir = save_dir();

    for (int i = 0; i < SAVE_MAX_FILES; i++)
    {
        if (dir[i].used && strncmp(dir[i].name, base, SAVE_NAME_LEN - 1) == 0)
            return i;
    }

    return -1;
}

static int save_alloc(const char *name)
{
    const char *base = base_name(name);
    save_entry_t *dir = save_dir();

    for (int i = 0; i < SAVE_MAX_FILES; i++)
    {
        if (!dir[i].used)
        {
            memset(dir[i].name, 0, SAVE_NAME_LEN);
            strncpy(dir[i].name, base, SAVE_NAME_LEN - 1);
            dir[i].length = 0;
            dir[i].used = 1;
            return i;
        }
    }

    return -1;
}

/* Only real save games are sent to the host, not temp.dsg or the config. */
static int should_commit(const char *name)
{
    const char *base = base_name(name);
    size_t n = strlen(base);

    if (n < 5 || strcmp(base + n - 4, ".dsg") != 0)
        return 0;

    return strcmp(base, "temp.dsg") != 0;
}

static void save_commit(int slot)
{
    *(volatile uint32_t *)(SAVE_DEVICE + 0x00) = (uint32_t)slot;
    *(volatile uint32_t *)(SAVE_DEVICE + 0x04) = 1;   /* 1 = commit file */
}
/* ---------------- UART ---------------- */

static int user_write(ufile_t *f, const char *ptr, int len)
{
    if (len <= 0)
        return 0;

    if ((uint64_t)f->pos + (uint64_t)len > SAVE_CAP)
    {
        errno = ENOSPC;
        return -1;
    }

    memcpy(save_data(f->slot) + f->pos, ptr, (size_t)len);
    f->pos += (uint32_t)len;
    f->dirty = 1;

    if (f->pos > save_dir()[f->slot].length)
        save_dir()[f->slot].length = f->pos;

    return len;
}

static ufile_t *user_file(int fd)
{
    int index = fd - USER_FD_BASE;

    if (index < 0 || index >= SAVE_MAX_FILES || !ufiles[index].used)
        return 0;

    return &ufiles[index];
}
int _write(int file, const char *ptr, int len)
{
    if (file >= USER_FD_BASE)
    {
        ufile_t *f = user_file(file);

        if (!f)
        {
            errno = EBADF;
            return -1;
        }

        return user_write(f, ptr, len);
    }

    for (int i = 0; i < len; i++)
        uart[0] = (unsigned char)ptr[i];

    return len;
}
int _unlink(const char *name)
{
    _write(1, "UNLINK ", 7);
    for (int i = 0; name[i]; i++) uart[0] = name[i];
    _write(1, "\n", 1);
    int slot = save_find(name);

    if (slot < 0)
    {
        errno = ENOENT;
        return -1;
    }

    save_dir()[slot].used = 0;
    save_dir()[slot].length = 0;
    return 0;
}


int _rename(const char *from, const char *to)
{
    _write(1, "RENAME\n", 7);
    int src = save_find(from);

    if (src < 0)
    {
        errno = ENOENT;
        return -1;
    }

    int dst = save_find(to);

    if (dst >= 0 && dst != src)
    {
        save_dir()[dst].used = 0;
        save_dir()[dst].length = 0;
    }

    memset(save_dir()[src].name, 0, SAVE_NAME_LEN);
    strncpy(save_dir()[src].name, base_name(to), SAVE_NAME_LEN - 1);

    if (should_commit(to))
        save_commit(src);

    return 0;
}

int _link(const char *from, const char *to){
    return _rename(from, to);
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

    /* Save files live in RAM */
    int slot = save_find(name);
    int writing = (flags & (O_WRONLY | O_RDWR)) != 0;

    if (slot < 0)
    {
        if (!(flags & O_CREAT))
        {
            errno = ENOENT;
            return -1;
        }

        slot = save_alloc(name);

        if (slot < 0)
        {
            errno = ENOSPC;
            return -1;
        }
    }
    else if (writing && (flags & O_TRUNC))
    {
        save_dir()[slot].length = 0;
    }

    for (int i = 0; i < SAVE_MAX_FILES; i++)
    {
        if (!ufiles[i].used)
        {
            ufiles[i].used = 1;
            ufiles[i].slot = slot;
            ufiles[i].dirty = 0;
            ufiles[i].pos = (flags & O_APPEND) ? save_dir()[slot].length : 0;
            return USER_FD_BASE + i;
        }
    }

    errno = EMFILE;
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

    if (file >= USER_FD_BASE)
    {
        ufile_t *f = user_file(file);

        if (!f)
        {
            errno = EBADF;
            return -1;
        }

        uint32_t length = save_dir()[f->slot].length;

        if (len <= 0 || f->pos >= length)
            return 0;

        uint32_t amount = (uint32_t)len;

        if (amount > length - f->pos)
            amount = length - f->pos;

        memcpy(ptr, save_data(f->slot) + f->pos, amount);
        f->pos += amount;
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
    if (file >= USER_FD_BASE)
    {
        ufile_t *f = user_file(file);

        if (!f)
        {
            errno = EBADF;
            return -1;
        }

        int64_t target;

        if (whence == SEEK_SET)
            target = offset;
        else if (whence == SEEK_CUR)
            target = (int64_t)f->pos + offset;
        else if (whence == SEEK_END)
            target = (int64_t)save_dir()[f->slot].length + offset;
        else
        {
            errno = EINVAL;
            return -1;
        }

        if (target < 0 || target > (int64_t)SAVE_CAP)
        {
            errno = EINVAL;
            return -1;
        }

        f->pos = (uint32_t)target;
        return (off_t)f->pos;
    }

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
    if (file >= USER_FD_BASE)
    {
        ufile_t *f = user_file(file);

        if (!f)
        {
            errno = EBADF;
            return -1;
        }

        if (f->dirty && should_commit(save_dir()[f->slot].name))
            save_commit(f->slot);

        f->used = 0;
        return 0;
    }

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
    if (file >= USER_FD_BASE)
    {
        ufile_t *f = user_file(file);

        if (!f)
        {
            errno = EBADF;
            return -1;
        }

        st->st_mode = S_IFREG | 0644;
        st->st_size = save_dir()[f->slot].length;
        return 0;
    }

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