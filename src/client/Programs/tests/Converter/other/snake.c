#include <stdint.h>
#include <stdbool.h>
#include "gpu.h"
#define BLACK  0xFF000000
#define GREEN  0xFF00FF00
#define RED  0xFF0000FF
#define BLUE 0xFFFF0000
#define WHITE  0xFFFFFFFF
#define GREY   0xFF303030
#define SCREEN_WIDTH 160
#define SCREEN_HEIGHT 120
#define IMAGE_COMMAND (*(volatile uint32_t*)0x10060000)
#define IMAGE_SOURCE  (*(volatile uint32_t*)0x10060004)
#define IMAGE_LENGTH  (*(volatile uint32_t*)0x10060008)
#define SCREEN_BASE 0x10040000
#define KEYBOARD_BASE 0x10020000
#define KEYBOARD (*(volatile uint32_t*)KEYBOARD_BASE)
#define TIMER (*(volatile uint32_t*)0x10080000)
#define RNG (*(volatile uint32_t*)0x10090000)
#define UART (*(volatile char*)0x10010000)

#define KEY_W     (1u << 0)
#define KEY_A     (1u << 1)
#define KEY_S     (1u << 2)
#define KEY_D     (1u << 3)
#define KEY_SPACE (1u << 4)
#define SCREEN ((volatile uint32_t*)SCREEN_BASE)
#define IMAGE_CLEAR_COLOR (*(volatile uint32_t*)0x1006000C)
static uint32_t image[SCREEN_WIDTH * SCREEN_HEIGHT];
uint32_t greencell[8 * 8];
uint32_t celloutline[8 * 8];
uint32_t apple[8*8];

int isKeyHeld(uint32_t key)
{
    return (KEYBOARD & key) != 0;
}


void print(const char *text) {
    while (*text) {
        UART = *text;
        text++;
    }
}
void printNumber(int number)
{
    if (number < 0) {
        UART = '-';
        number = -number;
    }

    if (number >= 10) {
        printNumber(number / 10);
    }

    UART = '0' + (number % 10);
}
void createoutline(uint32_t *image, int HEIGHT, int WIDTH, int color, int bgcolor) {
    for (int y = 0; y < HEIGHT; y++) {
        for (int x = 0; x< WIDTH; x++){
            if (y ==0 || y == (HEIGHT-1) || x == 0 || x == (WIDTH -1) ){
                image[y * WIDTH + x] = color;
            }
            else{
                image[y*WIDTH+x] = bgcolor;
            }
        }
    }
}
void initialiseImages(void){
    for (int i = 0; i < 64; i++)
    {
        greencell[i] = GREEN;
        apple[i] = RED;
    }
    //generate the cell outline
    createoutline(celloutline,8,8,GREEN,BLACK);
}
void setPixel(int x, int y, uint32_t colour)
{
    if (x < 0 || x >= SCREEN_WIDTH ||
        y < 0 || y >= SCREEN_HEIGHT)
        return;

    SCREEN[y * SCREEN_WIDTH + x] = colour;
}

void loadImage(uint32_t *imageAddress, uint32_t length)
{
    IMAGE_SOURCE = (uint32_t)imageAddress;
    IMAGE_LENGTH = length;
    IMAGE_COMMAND = 1;
}

void drawImage(
    const uint32_t *image,
    int x,
    int y,
    int width,
    int height
) {
    GPU_SOURCE = (uint32_t)image;
    GPU_WIDTH = width;
    GPU_HEIGHT = height;
    GPU_X = x;
    GPU_Y = y;

    GPU_COMMAND = GPU_DRAW_IMAGE;
}
void clearScreen(uint32_t colour)
{
    IMAGE_CLEAR_COLOR = colour;
    IMAGE_COMMAND = 2;
}
int snakeoccupied[300];
int snakelength = 1;
int appleloc;
bool generateapple(void) {
    int start = RNG % 300;

    for (int offset = 0; offset < 300; offset++) {
        int candidate = (start + offset) % 300;

        int occupied = 0;

        for (int i = 0; i < snakelength; i++) {
            if (snakeoccupied[i] == candidate) {
                occupied = 1;
                break;
            }
        }

        if (!occupied) {
            appleloc = candidate;

            int randomx = candidate % 20;
            int randomy = candidate / 20;
            print("Apple position: ");
            printNumber(appleloc);
            print("\n");
            drawImage(apple, randomx * 8, randomy * 8, 8, 8);

            return true;
        }
    }

    return false;
}
int main(void)
{
    initialiseImages();
    clearScreen(BLACK);
    //drawImage(greencell,0,0,8,8);
    
    for (int y=0; y < 15; y++){
        for (int x=0; x < 20; x++){
            drawImage(celloutline,x*8,y*8,8,8);
        }
    }
    //{0:+x,1:+y,2:-x,3:-y}
    int facing = 2;
    int held = 0;
    int currentx = 10;
    int currenty = 7;
    
    snakeoccupied[0] = currentx + currenty * 20;
    drawImage(greencell, currentx * 8, currenty * 8, 8, 8);
    generateapple();

    while (1){
        //gameplay loop
        //Record keyboard changes
        int currentlyheld = KEYBOARD;
        int newheld = (currentlyheld ^ held)&currentlyheld;
        
        held = currentlyheld;
        if (KEY_D & newheld){
            facing = 0b0001;
        }else if (KEY_S & newheld){
            facing = 0b0010;
        }else if (KEY_A & newheld){
            facing = 0b0100;
        }else if (KEY_W & newheld){
            facing = 0b1000;
        }
        //print("FACING: ");
       // printNumber(facing);
        //print("\n");
        //draw next cell
        
        currentx += (((facing & 1)!= 0) - ((facing & 4) != 0));
        currenty += ((facing & 2) != 0) - ((facing & 8) != 0);
        //print("HEAD X: ");
        //printNumber(currentx);
       // print(" Y: ");
        //printNumber(currenty);
        //print("\n");
        if (currentx >= 20 || currenty >= 15 ||
            currentx < 0 || currenty < 0){
            clearScreen(RED);
            while (1){
            }
        }
        //check apple
        int collideapple = 0;
        if (currentx+ currenty * 20 == appleloc){
            collideapple = 1;
        }
        int currentpos = currentx + currenty * 20;
        for (int i = 0; i < (snakelength - !collideapple); i++){
            if ((currentpos == snakeoccupied[i]) && facing != 0){
                clearScreen(RED);
                while (1){}
            }
        }
        
        
        
        //update occupied stuff
        if (collideapple) {
            snakelength++;
        } else {
            int oldtail = snakeoccupied[0];  // Save the tail's current position
        
            int tailx = oldtail % 20;
            int taily = oldtail / 20;
        
            //print("Erasing tail at X: ");
            //printNumber(tailx);
            //print(" Y: ");
            //printNumber(taily);
            //print("\n");
        
            drawImage(celloutline, tailx * 8, taily * 8, 8, 8);
            //shift snake occupied
            for (int i = 0; i < snakelength - 1; i++) {
                snakeoccupied[i] = snakeoccupied[i + 1];
            }
        }
        drawImage(greencell, currentx * 8, currenty * 8, 8, 8);
        snakeoccupied[snakelength - 1] = currentx + currenty * 20;
        
        if (collideapple) {
            generateapple();
        }
       
        int currenttime = TIMER;
        while ((uint32_t)(TIMER - (uint32_t)currenttime) < 250)
{
}
    }

    return 0;
}


