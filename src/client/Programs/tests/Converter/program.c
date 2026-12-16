
#include <stdint.h>
#include <stdio.h>
#include "gpu.h"

#define SCREEN_WIDTH  320
#define SCREEN_HEIGHT 200
#define FRAME_COUNT   100

#define FRAMEBUFFER ((volatile uint32_t *)0x10040000)
#define CLOCK (*(volatile uint32_t *)0x10080000)

// Draw a full-screen rectangle through the GPU
static void gpu_frame(uint32_t colour) {
    GPU_X = 0;
    GPU_Y = 0;
    GPU_WIDTH = SCREEN_WIDTH;
    GPU_HEIGHT = SCREEN_HEIGHT;
    GPU_COLOR = colour;
    GPU_COMMAND = GPU_DRAW_RECT;
    GPU_COMMAND = GPU_PRESENT;
}

// Write every pixel directly
static void direct_frame(uint32_t colour) {
    for (int i = 0; i < SCREEN_WIDTH * SCREEN_HEIGHT; i++) {
        FRAMEBUFFER[i] = colour;
    }
}

static void print_results(
    const char *name,
    uint32_t elapsed_us,
    uint32_t frames
) {
    if (elapsed_us == 0) {
        printf("%s: timer resolution too low\n", name);
        return;
    }

    float seconds = elapsed_us / 1000000.0f;
    float fps = frames / seconds;
    float pixels_per_second =
        (float)SCREEN_WIDTH * SCREEN_HEIGHT * frames / seconds;

    printf("\n%s\n", name);
    printf("Elapsed: %.3f ms\n", elapsed_us / 1000.0f);
    printf("FPS: %.2f\n", fps);
    printf("Pixel throughput: %.2f pixels/sec\n",
           pixels_per_second);
}

int main(void) {
    printf("GPU vs direct framebuffer benchmark\n");
    printf("Resolution: %dx%d\n", SCREEN_WIDTH, SCREEN_HEIGHT);
    printf("Frames: %d\n", FRAME_COUNT);

    uint32_t start, end;

    // GPU benchmark
    start = CLOCK;

    for (uint32_t i = 0; i < FRAME_COUNT; i++) {
        uint32_t colour = 0xFF000000 |
            ((i * 3 & 255) << 16) |
            ((i * 5 & 255) << 8) |
            (i * 7 & 255);

        gpu_frame(colour);
    }

    end = CLOCK;
    uint32_t gpu_elapsed = end - start;

    print_results("GPU rectangle drawing",
                  gpu_elapsed, FRAME_COUNT);

    // Direct framebuffer benchmark
    start = CLOCK;

    for (uint32_t i = 0; i < FRAME_COUNT; i++) {
        uint32_t colour = 0xFF000000 |
            ((i * 3 & 255) << 16) |
            ((i * 5 & 255) << 8) |
            (i * 7 & 255);

        direct_frame(colour);
    }

    end = CLOCK;
    uint32_t direct_elapsed = end - start;

    print_results("Direct framebuffer writing",
                  direct_elapsed, FRAME_COUNT);

    printf("\nBenchmark complete!\n");

    return 0;
}
