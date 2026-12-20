#include "dma.h"
#include <stdint.h>

#define DMA_SOURCE      (*(volatile uint32_t *)(DMA_BASE + 0x00))
#define DMA_DESTINATION (*(volatile uint32_t *)(DMA_BASE + 0x04))
#define DMA_LENGTH      (*(volatile uint32_t *)(DMA_BASE + 0x08))
#define DMA_COMMAND     (*(volatile uint32_t *)(DMA_BASE + 0x0C))
#define DMA_TARGET     (*(volatile uint32_t *)(DMA_BASE + 0x10))
void dma_memcpy(void *destination, const void *source, uint32_t length)
{
    DMA_TARGET = 0;
    DMA_SOURCE = (uint32_t)(uintptr_t)source;
    DMA_DESTINATION = (uint32_t)(uintptr_t)destination;
    DMA_LENGTH = length;

    DMA_COMMAND = DMA_START;
}