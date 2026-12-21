#include "doomgeneric.h"

int main(int argc, char **argv)
{
    char *doom_args[] = {
        "doom",
        "-iwad",
        "freedoom2.wad"
    };

    doomgeneric_Create(3, doom_args);

    while (1)
    {
        doomgeneric_Tick();
    }

    return 0;
}