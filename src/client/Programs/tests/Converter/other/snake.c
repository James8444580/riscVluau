
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

#define WIDTH 320
#define HEIGHT 200
#define BYTES_PER_PIXEL 4
#define FRAME_SIZE (WIDTH * HEIGHT * BYTES_PER_PIXEL)
#define TIMER (*(volatile uint32_t*)0x10080000)
#define FRAMES 100

// Reserve a staging area in guest RAM.
// Adjust this address to a safe, unused RAM location.
#define STAGING_ADDRESS ((volatile uint32_t*)0x81000000)

static uint32_t source[WIDTH * HEIGHT];

int main(void)
{
    volatile uint32_t *destination = STAGING_ADDRESS;

    // Fill source with test data.
    for (int i = 0; i < WIDTH * HEIGHT; i++) {
        source[i] = 0xFF123456u + (uint32_t)i;
    }

    uint32_t start = TIMER;

    for (int frame = 0; frame < FRAMES; frame++) {
        memcpy((void*)destination, source, FRAME_SIZE);
    }

    uint32_t end = TIMER;

    double elapsed_seconds =
        (double)(end - start) / CLOCKS_PER_SEC;

    double fps = FRAMES / elapsed_seconds;
    double mb_per_second =
        ((double)FRAME_SIZE * FRAMES) /
        elapsed_seconds / 1000000.0;

    printf("Frames: %d\n", FRAMES);
    printf("Frame size: %d bytes\n", FRAME_SIZE);
    printf("Elapsed: %.3f seconds\n", elapsed_seconds);
    printf("FPS: %.2f\n", fps);
    printf("Copy throughput: %.2f MB/s\n", mb_per_second);

    return 0;
}
