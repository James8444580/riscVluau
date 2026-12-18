#include "../doomgeneric/doomgeneric.h"
#include "dma.h"
#include <stdint.h>
#define TIMER (*(volatile uint32_t*)0x10080000)
#define KEYBOARD_BASE 0x10020000u
#define KEYBOARD_STATUS (*(volatile uint32_t *)(KEYBOARD_BASE + 0x00))
#define KEYBOARD_DATA   (*(volatile uint32_t *)(KEYBOARD_BASE + 0x04))

void DG_Init(void){}
void DG_SetWindowTitle(const char *title){}

void DG_DrawFrame(void)
{
    uint32_t frame_size =
        DOOMGENERIC_RESX *
        DOOMGENERIC_RESY *
        sizeof(pixel_t);

    DMA_SOURCE = (uint32_t)(uintptr_t)DG_ScreenBuffer;
    DMA_DESTINATION = 0;
    DMA_LENGTH = frame_size;
    DMA_DEST_MODE = 1;

    DMA_COMMAND = 1;
}
void DG_SleepMs(uint32_t ms){
    uint32_t start = TIMER /1000;
    while (1){
        if (start + ms < TIMER) {
            break;
        } 
    }
}
uint32_t DG_GetTicksMs(){
    return TIMER / 1000;
}
int DG_GetKey(int* pressed, unsigned char* key){
    if (KEYBOARD_STATUS == 0) return 0;
    uint32_t event = KEYBOARD_DATA;
    *key = event & 0xFF;
    *pressed = event >> 8 & 1;
}