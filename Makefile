RISCV_PREFIX ?= riscv64-unknown-elf-
CC           := $(RISCV_PREFIX)gcc
OBJCOPY      := $(RISCV_PREFIX)objcopy

CFLAGS := -march=rv32im -mabi=ilp32 -O2 -ffreestanding -nostdlib \
	      -Isw -Isw/include -Isw/doomgeneric

VERILOG_SRCS := $(wildcard rtl/*.v)
PORT_SRCS    := sw/start.S sw/doomgeneric_riscv.c sw/libc_stub.c sw/wad_data.c
DOOM_SRCS    := $(filter-out sw/doomgeneric/doomgeneric_%.c sw/doomgeneric/i_main.c \
	            sw/doomgeneric/i_allegro%.c sw/doomgeneric/i_sdl%.c \
	            sw/doomgeneric/gusconf.c, $(wildcard sw/doomgeneric/*.c))

.PHONY: all run clean
all: build/program.hex build/data.hex build/obj_dir/Vtop

build:
	mkdir -p build

build/doom.elf: sw/link.ld $(PORT_SRCS) $(DOOM_SRCS) | build
	$(CC) $(CFLAGS) -T sw/link.ld $(PORT_SRCS) $(DOOM_SRCS) -lgcc -o $@

build/program.hex: build/doom.elf
	$(OBJCOPY) -O binary -j .text $< build/text.bin
	hexdump -v -e '1/4 "%08x\n"' build/text.bin > $@

build/data.hex: build/doom.elf
	$(OBJCOPY) -O binary -j .rodata -j .data $< build/data.bin
	hexdump -v -e '1/4 "%08x\n"' build/data.bin > $@

build/obj_dir/Vtop: $(VERILOG_SRCS) $(abspath sim/sim_main.cpp) | build
	verilator -O3 --cc --exe --build -j 0 --Mdir build/obj_dir \
	    -CFLAGS "$$(sdl2-config --cflags) -O3" -LDFLAGS "$$(sdl2-config --libs)" \
	    --top-module top $(VERILOG_SRCS) $(abspath sim/sim_main.cpp)

run: all
	cd build && ./obj_dir/Vtop

clean:
	rm -rf build
