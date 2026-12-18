
#ifndef DMA_H
#define DMA_H

#include <stdint.h>

#define DMA_BASE        0x100C0000u

#define DMA_SOURCE      (*(volatile uint32_t *)(DMA_BASE + 0x00))
#define DMA_DESTINATION (*(volatile uint32_t *)(DMA_BASE + 0x04))
#define DMA_LENGTH      (*(volatile uint32_t *)(DMA_BASE + 0x08))
#define DMA_COMMAND     (*(volatile uint32_t *)(DMA_BASE + 0x0C))
#define DMA_DEST_MODE   (*(volatile uint32_t *)(DMA_BASE + 0x10))

#define DMA_START       1u
#define DMA_RESET       2u

void dma_memcpy(void *destination, const void *source, uint32_t length);

#endif
