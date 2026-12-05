#include <SDL2/SDL.h>
#include <iostream>
#include "Vtop.h"
#include "Vtop_top.h"
#include "Vtop_datamem.h"
#include "verilated.h"

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    Vtop* top = new Vtop;

    if (SDL_Init(SDL_INIT_VIDEO) < 0) {
        std::cerr << "SDL_Init failed: " << SDL_GetError() << "\n";
        return 1;
    }

    SDL_Window* window = SDL_CreateWindow(
        "RV32IM CPU - 320x200 Framebuffer",
        SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED,
        640, 400, SDL_WINDOW_SHOWN
    );
    SDL_Renderer* renderer = SDL_CreateRenderer(window, -1, SDL_RENDERER_ACCELERATED);
    SDL_Texture* texture = SDL_CreateTexture(
        renderer, SDL_PIXELFORMAT_ARGB8888, SDL_TEXTUREACCESS_STREAMING, 320, 200
    );

    // Reset CPU for 10 cycles
    top->rst = 1;
    top->clk = 0;
    top->key_input = 0;
    for (int i = 0; i < 20; i++) {
        top->clk = !top->clk;
        top->eval();
    }
    top->rst = 0;

    bool running = true;
    uint32_t keys = 0;
    SDL_Event e;

    while (running && !Verilated::gotFinish()) {
        // Run 50,000 clock cycles per event-poll batch
        for (int i = 0; i < 50000; i++) {
            top->clk = 1;
            top->eval();

            if (top->frame_ready) {
                SDL_UpdateTexture(texture, NULL, &top->top->u_dmem->fb[0], 320 * sizeof(uint32_t));
                SDL_RenderClear(renderer);
                SDL_RenderCopy(renderer, texture, NULL, NULL);
                SDL_RenderPresent(renderer);
            }

            top->clk = 0;
            top->eval();
        }

        while (SDL_PollEvent(&e)) {
            if (e.type == SDL_QUIT) running = false;
            if (e.type == SDL_KEYDOWN || e.type == SDL_KEYUP) {
                bool pressed = (e.type == SDL_KEYDOWN);
                uint32_t bit = 0;
                switch (e.key.keysym.sym) {
                    case SDLK_UP:     case SDLK_w: bit = (1 << 0); break; // Forward
                    case SDLK_DOWN:   case SDLK_s: bit = (1 << 1); break; // Backward
                    case SDLK_LEFT:   case SDLK_a: bit = (1 << 2); break; // Turn Left
                    case SDLK_RIGHT:  case SDLK_d: bit = (1 << 3); break; // Turn Right
                    case SDLK_LCTRL:  case SDLK_RCTRL: case SDLK_z: bit = (1 << 4); break; // Fire
                    case SDLK_SPACE:               bit = (1 << 5); break; // Use / Open Door
                    case SDLK_RETURN:              bit = (1 << 6); break; // Enter
                    case SDLK_ESCAPE:              bit = (1 << 7); break; // Menu / Esc
                    case SDLK_y:                   bit = (1 << 8); break; // Confirm Quit
                    default: break;
                }
                if (pressed) keys |= bit;
                else         keys &= ~bit;
                top->key_input = keys;
            }
        }
    }

    SDL_DestroyTexture(texture);
    SDL_DestroyRenderer(renderer);
    SDL_DestroyWindow(window);
    SDL_Quit();
    delete top;
    return 0;
}