#ifndef GPU_H
#define GPU_H

#include <stdint.h>

#define GPU_BASE 0x100A0000

// GPU registers
#define GPU_COMMAND (*(volatile uint32_t *)(GPU_BASE + 0x00))
#define GPU_SOURCE  (*(volatile uint32_t *)(GPU_BASE + 0x04))
#define GPU_WIDTH   (*(volatile uint32_t *)(GPU_BASE + 0x08))
#define GPU_HEIGHT  (*(volatile uint32_t *)(GPU_BASE + 0x0C))
#define GPU_X       (*(volatile uint32_t *)(GPU_BASE + 0x10))
#define GPU_Y       (*(volatile uint32_t *)(GPU_BASE + 0x14))
#define GPU_COLOR   (*(volatile uint32_t *)(GPU_BASE + 0x18))
#define GPU_STATUS  (*(volatile uint32_t *)(GPU_BASE + 0x1C))

// GPU commands
#define GPU_CLEAR       1
#define GPU_DRAW_IMAGE  2
#define GPU_DRAW_RECT   3
#define GPU_PRESENT     4

#endif
