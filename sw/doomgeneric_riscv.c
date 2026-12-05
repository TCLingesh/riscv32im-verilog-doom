#include <stdint.h>
#include "doomkeys.h"
#include "doomgeneric.h"

#define FB_BASE     ((volatile uint32_t *)0x20000000)
#define CYCLE_REG   ((volatile uint32_t *)0x10000004)
#define FRAME_TRIG  ((volatile uint32_t *)0x10000008)
#define KEY_REG     ((volatile uint32_t *)0x1000000C)

static uint32_t prev_keys = 0;

void DG_Init(void) {
    // SDL2 window is already initialized by sim_main.cpp
}

void DG_DrawFrame(void) {
    for (int i = 0; i < DOOMGENERIC_RESX * DOOMGENERIC_RESY; i++) {
        FB_BASE[i] = 0xFF000000U | DG_ScreenBuffer[i];
    }
    *FRAME_TRIG = 1;
}

uint32_t DG_GetTicksMs(void) {
    // Scale hardware cycle count into milliseconds (~15 MHz simulated clock rate)
    return (*CYCLE_REG) / 15000U;
}

void DG_SleepMs(uint32_t ms) {
    uint32_t start = DG_GetTicksMs();
    while ((DG_GetTicksMs() - start) < ms) { }
}

int DG_GetKey(int *pressed, unsigned char *doomKey) {
    uint32_t cur = *KEY_REG;
    uint32_t diff = cur ^ prev_keys;
    if (!diff) return 0;

    static const unsigned char key_map[9] = {
        KEY_UPARROW,
        KEY_DOWNARROW,
        KEY_LEFTARROW,
        KEY_RIGHTARROW,
        KEY_FIRE,
        KEY_USE,
        KEY_ENTER,
        KEY_ESCAPE,
        'y'
    };

    for (int bit = 0; bit < 9; bit++) {
        if (diff & (1U << bit)) {
            uint32_t mask = (1U << bit);
            *pressed = (cur & mask) ? 1 : 0;
            *doomKey = key_map[bit];
            prev_keys ^= mask;
            return 1;
        }
    }
    return 0;
}

void DG_SetWindowTitle(const char *title) {
    (void)title;
}

int main(void) {
    char *argv[] = { "doom", "-iwad", "doom1.wad", NULL };
    doomgeneric_Create(3, argv);
    while (1) {
        doomgeneric_Tick();
    }
    return 0;
}