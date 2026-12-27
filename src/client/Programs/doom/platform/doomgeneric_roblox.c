#include "../doomgeneric/i_video.h"
#include "../doomgeneric/doomgeneric.h"
#include "dma.h"
#include <stdint.h>
#include <stdio.h>
#include <i_video.h>
#ifndef CMAP256
#define CMAP256
#endif
#define TIMER (*(volatile uint32_t*)0x10080000)
#define KEYBOARD_BASE 0x10020000u
#define KEYBOARD_STATUS (*(volatile uint32_t *)(KEYBOARD_BASE + 0x00))
#define KEYBOARD_DATA   (*(volatile uint32_t *)(KEYBOARD_BASE + 0x04))

void DG_Init(void){}
void DG_SetWindowTitle(const char *title){}
void DG_DrawFrame(void)
{
    if (palette_changed) {
        DMA_SOURCE  = (uint32_t)(uintptr_t)colors;
        DMA_LENGTH  = 256 * 4;
        DMA_COMMAND = 3;                 // load palette
        palette_changed = false;
    }

    DMA_SOURCE      = (uint32_t)(uintptr_t)DG_ScreenBuffer;
    DMA_DESTINATION = 0;
    DMA_LENGTH      = DOOMGENERIC_RESX * DOOMGENERIC_RESY;   // 64000 bytes, 1 byte per pixel
    DMA_COMMAND     = 4;                 // draw indexed frame
    #include <stdio.h>
    static unsigned last = 0;
    static int frames = 0;
    if (++frames == 10) {
        unsigned now = *(volatile unsigned *)0x10080000;
        printf("10 frames in %u ms\n", (now - last) / 1000);
        last = now;
        frames = 0;
    }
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
    return 1;
}