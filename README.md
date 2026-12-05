# DOOM Game on a Custom RV32IM RISC-V Processor

[![ISA](https://img.shields.io/badge/ISA-RV32IM-blue.svg)](#processor-architecture)
[![HDL](https://img.shields.io/badge/HDL-Verilog-green.svg)](#hardware-modules-rtl)
[![Simulator](https://img.shields.io/badge/Simulator-Verilator%20%2B%20SDL2-orange.svg)](#simulation-harness-sim)
[![Software](https://img.shields.io/badge/Firmware-Bare--Metal%20doomgeneric-red.svg)](#bare-metal-software-stack-sw)

Shareware **DOOM (`doomgeneric`)** running bare-metal—with zero operating system, zero standard library, and zero filesystem—on a custom **single-cycle RV32IM RISC-V CPU** written in Verilog and simulated in **Verilator** with real-time **SDL2** video output and keyboard input.

---

## Table of Contents

1. [System Overview & Architecture](#system-overview--architecture)
2. [How Bare-Metal DOOM Runs on This CPU](#how-bare-metal-doom-runs-on-this-cpu)
3. [Memory Map & MMIO Peripherals](#memory-map--mmio-peripherals)
4. [Repository Structure](#repository-structure)
5. [Hardware Modules (`rtl/`)](#hardware-modules-rtl)
6. [Simulation Harness (`sim/`)](#simulation-harness-sim)
7. [Bare-Metal Software Stack (`sw/`)](#bare-metal-software-stack-sw)
8. [Prerequisites, Build & Controls](#prerequisites-build--controls)

---

## System Overview & Architecture

The design uses a **Harvard memory architecture** separating 32-bit instruction fetches (`IMEM`) from byte-addressable data/peripheral transactions (`DMEM`). Every RV32IM instruction completes in a single clock cycle, allowing Verilator to simulate millions of instructions per second and render interactive 320×200 frames in SDL2.

```mermaid
flowchart LR
    subgraph SW["Bare-Metal Firmware (sw/)"]
        BOOT["start.S<br/>Stack & .bss Init"] --> ENGINE["doomgeneric Engine<br/>3D BSP Renderer & AI"]
        WAD["wad_data.c<br/>Embedded doom1.wad"] --> ENGINE
        LIBC["libc_stub.c<br/>Heap & In-Memory VFS"] <--> ENGINE
        ENGINE <--> HAL["doomgeneric_riscv.c<br/>DG_* Hardware Hooks"]
    end

    subgraph CPU["Single-Cycle RV32IM Core (rtl/)"]
        PC["PC_module + Adder"] --> IMEM["Instructmem<br/>(program.hex)"]
        IMEM --> DEC["control_unit<br/>(maindecode + ALUdecode)"]
        IMEM --> REG["Register File<br/>(32 x 32-bit)"]
        IMEM --> IMM["sign_ext<br/>(I/S/B/U/J Imm)"]
        REG --> ALU["Alu<br/>(RV32I + MUL/DIV/REM)"]
        IMM --> ALU
        ALU --> DMEM["datamem + MMIO<br/>(data.hex)"]
        DMEM --> REG
    end

    subgraph SIM["Verilator + SDL2 Bridge (sim/)"]
        SDL["sim_main.cpp<br/>SDL2 Window & Keyboard"]
    end

    HAL -- "320x200 ARGB Pixels<br/>& Frame Strobe" --> DMEM
    DMEM -- "fb[] + frame_ready" --> SDL
    SDL -- "9-bit key_input" --> DMEM
    DMEM -- "UART / Ticks / Keys" --> HAL
```

### Single-Cycle Instruction Execution Flow

Within each rising edge of `clk`, an instruction passes through five combinational stages before updating architectural state (`PC`, `Register`, and `datamem`):

1. **Instruction Fetch (IF):** `PC_module` supplies the current 32-bit byte address to `Instructmem`, which outputs the 32-bit machine word (`inst[31:0]`). In parallel, an `Adder` computes `PC + 4`.
2. **Decode & Register Read (ID):**
   - `maindecode` inspects the 7-bit opcode (`inst[6:0]`) to classify the instruction format (R, I, Load, Store, Branch, `JAL`, `JALR`, `LUI`, `AUIPC`).
   - `ALUdecode` combines `funct3` (`inst[14:12]`) and `funct7` (`inst[31:25]`, including `7'b0000001` for RV32M) to select one of 19 ALU operations.
   - `Register` reads `rs1` (`inst[19:15]`) and `rs2` (`inst[24:20]`) asynchronously, while `sign_ext` extracts and sign-extends the instruction's immediate field.
3. **Execute & Target Calculation (EX):**
   - `mux2` selects Operand B (`rs2` data or sign-extended immediate).
   - `Alu` computes arithmetic, logical, shift, comparison, signed/unsigned multiplication (`MUL*`), or signed/unsigned division/remainder (`DIV*`, `REM*`).
   - A second `Adder` computes `PC + imm` for branch and `AUIPC` targets.
4. **Memory & MMIO Access (MEM):** For `LB`/`LH`/`LW`/`LBU`/`LHU` and `SB`/`SH`/`SW`, `datamem` decodes the upper address bits to route reads/writes either to the 16 MB data RAM or to memory-mapped I/O registers and the framebuffer.
5. **Writeback & PC Update (WB):**
   - `mux4` selects the destination register (`rd`) value from ALU result, load data, `PC + 4` (for `JAL`/`JALR`), or immediate/PC-relative output.
   - `mux2`/`mux4` updates `PC` with `PC + 4`, branch target (`PC + imm`), or jump target (`(rs1 + imm) & ~1` for `JALR`).

---

## How Bare-Metal DOOM Runs on This CPU

Porting DOOM to a custom CPU without Linux or a C standard library requires solving four system-level challenges:

1. **Dual-Image Harvard Linking (`sw/link.ld`):**
   `riscv64-unknown-elf-objcopy` splits `doom.elf` into two separate flat hex images loaded at simulation startup:
   - `build/program.hex` (`.text`) is loaded into `Instructmem` starting at `0x00000000`.
   - `build/data.hex` (`.rodata` + `.data`) is loaded into `datamem` starting at `0x00000000` (mapped at LMA `0x01000000` in the ELF so `IMEM` and `DMEM` VMAs do not collide during linking). A 16-byte zero guard is placed at `0x00000000` so no valid pointer ever evaluates to `NULL`.
2. **In-Memory WAD Filesystem (`sw/wad_data.c` + `sw/libc_stub.c`):**
   Because there is no SD card or host OS filesystem, the shareware `doom1.wad` (~4.2 MB) is converted into a C byte array (`doom1_wad[]`) compiled directly into `.data`. Custom `fopen`, `fread`, `fseek`, `ftell`, and `fclose` stubs in `libc_stub.c` intercept requests for `"doom1.wad"` and serve bytes directly from RAM.
3. **Bump Heap & Doom Zone Allocator (`sw/libc_stub.c`):**
   At boot, `start.S` zeroes `.bss` (`__bss_start` to `__bss_end`) and initializes `sp` to `0x00FFFFFC`. When Doom's `Z_Init()` requests ~6–8 MB for its internal zone memory pool, `malloc()` allocates 8-byte-aligned blocks upward from `__bss_end` (capped at `0x00F00000` to leave ~1 MB of headroom below the stack).
4. **Zero-Copy Framebuffer Blitting (`sw/doomgeneric_riscv.c` + `sim/sim_main.cpp`):**
   Doom renders each 320×200 frame in 32-bit ARGB8888 format into `DG_ScreenBuffer`. `DG_DrawFrame()` copies the 64,000 pixels into `0x20000000–0x2003E7FF` and writes `1` to `0x10000008`. Verilator detects the `frame_ready` signal, reads the `fb` array from `datamem`, updates the SDL2 streaming texture, and polls host keyboard events back into `key_input`.

---

## Memory Map & MMIO Peripherals

### Address Space Overview

| Address Range | Region / Peripheral | Access | Width | Description |
| :--- | :--- | :---: | :---: | :--- |
| `0x00000000 – 0x003FFFFF` | **Instruction Memory (`IMEM`)** | R / X | 32-bit | 4 MB instruction space initialized from `program.hex` |
| `0x00000000 – 0x00FFFFFF` | **Data Memory (`DMEM`)** | R / W | 8/16/32-bit | 16 MB RAM: `.rodata`, `.data` (`doom1.wad`), `.bss`, Heap, and Stack (`_stack_top = 0x00FFFFFC`) |
| `0x10000000` | **UART TX** | W | 8-bit | Writes ASCII characters directly to host `stdout` (`$write`) |
| `0x10000004` | **Cycle Counter** | R | 32-bit | Free-running hardware clock cycle counter used by `DG_GetTicksMs()` |
| `0x10000008` | **Frame Ready Strobe** | W | 32-bit | Writing non-zero asserts `frame_ready` to trigger an SDL2 screen refresh |
| `0x1000000C` | **Keyboard Input** | R | 32-bit | Reads live 9-bit `key_input` bitmask driven by SDL2 keyboard events |
| `0x20000000 – 0x2003E7FF` | **Video Framebuffer** | W | 32-bit | 320 × 200 × 4-byte (`256,000` bytes) ARGB8888 pixel buffer |

### 16 MB Data RAM (`DMEM`) Layout

| Offset Range | Section | Contents |
| :--- | :--- | :--- |
| `0x00000000 – 0x0000000F` | Null Guard | 16-byte reserved padding preventing valid pointers at `0x0` |
| `0x00000010 – 0x00019067` | `.rodata` | Read-only lookup tables (`finetine`, `finesine`, `tantable`), strings, and constants |
| `0x00019068 – 0x004281BF` | `.data` | Initialized globals and embedded `doom1.wad` asset (~4.2 MB) |
| `0x004281C0 – 0x00463A07` | `.bss` | Zero-initialized global arrays (`screens`, `ceilingclip`, `floorclip`, etc.) |
| `0x00463A08 – 0x00EFFFFF` | Heap | Bump-allocated `malloc()` region housing Doom's `Z_Zone` memory pool |
| `0x00F00000 – 0x00FFFFFC` | Stack | Downward-growing bare-metal execution stack (`sp` initialized to `0x00FFFFFC`) |

---

## Repository Structure

```text
riscv_doom1/
├── rtl/                        # Single-cycle RV32IM processor Verilog modules
│   ├── top.v                   # Top-level CPU + memory + MMIO integration
│   ├── PC_module.v             # 32-bit Program Counter register
│   ├── Adder.v                 # 32-bit combinational adder (PC+4 & branch targets)
│   ├── Instructmem.v           # Instruction ROM/RAM initialized via program.hex
│   ├── control_unit.v          # Top-level control & branch decision logic
│   ├── maindecode.v            # Primary RISC-V opcode decoder
│   ├── ALUdecode.v             # RV32I + RV32M funct3/funct7 ALU decoder
│   ├── Register.v              # 32 x 32-bit dual-read, single-write register file
│   ├── sign_ext.v              # I/S/B/U/J-type immediate extractor & sign-extender
│   ├── mux2.v                  # 2-to-1 datapath multiplexer
│   ├── mux4.v                  # 4-to-1 datapath multiplexer
│   ├── Alu.v                   # 32-bit RV32IM execution unit (19 operations)
│   └── datamem.v               # 16 MB byte-addressable RAM, MMIO, & framebuffer
├── sim/                        # Verification & Verilator/SDL2 simulation bridge
│   ├── sim_main.cpp            # Verilator clock driver, SDL2 renderer, & key mapper
│   └── tb_top.v                # Standalone Verilog testbench for VCD waveform dumps
├── sw/                         # Bare-metal RISC-V runtime & DOOM port
│   ├── start.S                 # Assembly reset vector, stack setup, & .bss clear
│   ├── link.ld                 # Harvard IMEM/DMEM linker script
│   ├── doomgeneric_riscv.c     # Hardware abstraction layer (DG_* callbacks)
│   ├── libc_stub.c             # Freestanding malloc, string/math, UART printf, & WAD VFS
│   ├── wad_data.c              # Shareware doom1.wad embedded as a C byte array
│   ├── include/                # Bare-metal C standard headers (stdio, stdlib, string, etc.)
│   └── doomgeneric/            # Upstream id Software DOOM engine sources
├── build/                      # Generated .elf, .hex, & Verilator obj_dir (gitignored)
├── Makefile                    # Unified firmware + Verilator build & run automation
├── .gitignore                  # Excludes build artifacts and waveforms
└── README.md                   # Project documentation
```

---

## Hardware Modules (`rtl/`)

Every Verilog module in `rtl/` is self-contained and synthesizable/Verilator-clean:

| Module | File | Role & Architectural Details |
| :--- | :--- | :--- |
| **`top`** | `rtl/top.v` | Top-level structural wrapper connecting `PC_module`, `Instructmem`, `control_unit`, `Register`, `sign_ext`, `Alu`, `datamem`, `Adder` instances, and datapath multiplexers. Exposes `clk`, `rst`, `key_input[31:0]`, and `frame_ready`. |
| **`PC_module`** | `rtl/PC_module.v` | Synchronous 32-bit Program Counter register. Resets `PC` to `32'h00000000` when `rst` is high and latches `PCNext` on each rising `clk` edge. |
| **`Adder`** | `rtl/Adder.v` | 32-bit unsigned combinational adder instantiated twice in `top.v`: once to compute `PC + 4` and once to compute `PC + imm` for conditional branches and `AUIPC`. |
| **`Instructmem`** | `rtl/Instructmem.v` | Word-aligned instruction memory array (`4 MB` address space) preloaded at time 0 with `$readmemh("program.hex", ...)`. Returns the 32-bit instruction at `PC[31:2]`. |
| **`control_unit`** | `rtl/control_unit.v` | Combines `maindecode`, `ALUdecode`, and branch condition evaluation (`BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU`) to generate `PCSrc`, `ResultSrc`, `MemWrite`, `ALUSrc`, `ImmSrc`, `RegWrite`, and `ALUControl[4:0]`. |
| **`maindecode`** | `rtl/maindecode.v` | Decodes the 7-bit RISC-V opcode (`inst[6:0]`) across R-type (`0110011`), I-type ALU (`0010011`), Loads (`0000011`), Stores (`0100011`), Branches (`1100011`), `JAL` (`1101111`), `JALR` (`1100111`), `LUI` (`0110111`), and `AUIPC` (`0010111`). |
| **`ALUdecode`** | `rtl/ALUdecode.v` | Decodes `funct3` (`inst[14:12]`) and `funct7` (`inst[31:25]`) into a 5-bit `ALU` opcode. Distinguishes `SUB` vs. `ADD`, `SRA` vs. `SRL`, and routes `funct7 == 7'b0000001` instructions to the RV32M multiplier/divider operations. |
| **`Register`** | `rtl/Register.v` | 32-entry × 32-bit RISC-V integer register file (`x0`–`x31`). Provides two asynchronous read ports (`rs1`, `rs2`) and one synchronous write port (`rd`) gated by `RegWrite`. Reads from `x0` always return `32'd0`. |
| **`sign_ext`** | `rtl/sign_ext.v` | Extracts and sign-extends immediate constants for all five RISC-V immediate encodings: **I-type** (loads/ALU/JALR), **S-type** (stores), **B-type** (13-bit branch offsets), **U-type** (20-bit upper immediates for `LUI`/`AUIPC`), and **J-type** (21-bit jump offsets for `JAL`). |
| **`mux2`** | `rtl/mux2.v` | 32-bit 2-to-1 combinational multiplexer used to select `ALUSrc` (`RD2` vs. `ImmExt`) and jump/branch `PCNext` paths. |
| **`mux4`** | `rtl/mux4.v` | 32-bit 4-to-1 combinational multiplexer used for register writeback (`ALUResult`, `ReadData`, `PCPlus4`, `PCTarget`) and next-PC routing. |
| **`Alu`** | `rtl/Alu.v` | 32-bit RV32IM execution unit supporting 19 operations: `ADD`, `SUB`, `AND`, `OR`, `XOR`, `SLL`, `SRL`, `SRA`, `SLT`, `SLTU`, `PASSB` (`LUI`), 64-bit upper/lower products (`MUL`, `MULH`, `MULHSU`, `MULHU`), and RISC-V-compliant division/remainder (`DIV`, `DIVU`, `REM`, `REMU`) including divide-by-zero and `INT_MIN / -1` overflow handling. Uses explicit `wire signed [31:0]` intermediates (`div_s`, `rem_s`, `sra_s`) so signed fixed-point arithmetic in DOOM's renderer never degrades to unsigned division. |
| **`datamem`** | `rtl/datamem.v` | Unified 16 MB byte-addressable RAM (`data.hex`) and MMIO controller. Handles sub-word byte/halfword/word loads and stores (`LB`/`LBU`/`LH`/`LHU`/`LW`/`SB`/`SH`/`SW`), routes `0x10000000–0x1000000C` to UART/cycle counter/frame strobe/keyboard registers, and stores the 320×200 ARGB8888 framebuffer at `0x20000000–0x2003E7FF`. |

---

## Simulation Harness (`sim/`)

| File | Role & Implementation Details |
| :--- | :--- |
| **`sim/sim_main.cpp`** | Verilator C++ top-level driver. Instantiates `Vtop`, pulses `rst`, steps `clk` in tight batches per video frame, polls `SDL_PollEvent` to update the 9-bit `key_input` register (movement, fire, use, strafe, Enter, Escape), and whenever `top->frame_ready` asserts, reads the `fb` framebuffer directly from `datamem` via Verilator internal symbol bindings and updates an `SDL_Texture` (`SDL_PIXELFORMAT_ARGB8888`) scaled to the desktop window. |
| **`sim/tb_top.v`** | Standalone Verilog testbench (`timescale 1ns/1ps`) that instantiates `top`, generates a 100 MHz clock (`#5` half-period), applies reset, and dumps signal waveforms to `cpu_wave.vcd` for GTKWave debugging. |

---

## Bare-Metal Software Stack (`sw/`)

| File / Directory | Role & Implementation Details |
| :--- | :--- |
| **`sw/start.S`** | Bare-metal RISC-V reset handler placed in `.text.start` at `0x00000000`. Initializes `sp` to `_stack_top` (`0x00FFFFFC`), loops over `__bss_start` to `__bss_end` to zero uninitialized globals, calls `main()`, and traps in an infinite `wfi`/jump loop if `main()` ever returns. |
| **`sw/link.ld`** | GNU linker script defining separate `IMEM` (`0x00000000`, 4 MB) and `DMEM` (`0x00000000`, 16 MB) regions, a 16-byte null-pointer guard at the start of `.rodata`, and strict 4-byte alignment across `.rodata`, `.data`, and `.bss`. |
| **`sw/doomgeneric_riscv.c`** | Implements the 5 platform callbacks required by `doomgeneric`:<br>• `DG_Init()` — Initializes display/input state.<br>• `DG_DrawFrame()` — Copies 320×200 pixels from `DG_ScreenBuffer` to `0x20000000` and triggers `0x10000008`.<br>• `DG_GetTicksMs()` — Reads the hardware cycle counter at `0x10000004` and converts cycles to milliseconds.<br>• `DG_SleepMs()` — Busy-waits against `DG_GetTicksMs()`.<br>• `DG_GetKey()` — Edge-detects press/release transitions from the `0x1000000C` keyboard register and translates them into DOOM keycodes (`KEY_UPARROW`, `KEY_FIRE`, `KEY_USE`, etc.). |
| **`sw/libc_stub.c` & `sw/include/`** | Freestanding `-nostdlib` C runtime providing `malloc` / `calloc` / `realloc` / `free`, `memcpy` / `memmove` / `memset` / `memcmp`, string and `ctype` utilities, `vsnprintf` / `printf` routed to UART TX (`0x10000000`), and in-memory file I/O (`fopen`, `fread`, `fseek`, `ftell`, `fclose`) backed by `doom1_wad[]`. |
| **`sw/wad_data.c`** | Binary-to-C dump of shareware `doom1.wad` (~4.2 MB) exported as `unsigned char doom1_wad[]` and `unsigned int doom1_wad_len`. |
| **`sw/doomgeneric/`** | Upstream id Software DOOM engine ported via `doomgeneric`, including the 3D BSP software renderer (`r_*.c`), play simulation & enemy AI (`p_*.c`, `g_game.c`), WAD/zone memory manager (`w_*.c`, `z_zone.c`), menus/HUD (`m_menu.c`, `st_stuff.c`), and palette/video blitters (`v_video.c`). |

---

## Prerequisites, Build & Controls

### Prerequisites (Ubuntu / WSL2)

```bash
sudo apt update
sudo apt install -y gcc-riscv64-unknown-elf verilator libsdl2-dev build-essential
```

### Build & Run

```bash
# Compile firmware (.elf -> program.hex & data.hex), build Verilator C++ model, and launch DOOM
make run

# Remove all generated artifacts in build/
make clean
```

### Keyboard Controls

| Key | DOOM Action |
| :--- | :--- |
| **Up / Down Arrows** | Move Forward / Backward |
| **Left / Right Arrows** | Turn Left / Right |
| **Left Ctrl** | Fire Weapon |
| **Space** | Use / Open Doors / Flip Switches |
| **Enter** | Confirm Menu Selection |
| **Escape** | Open / Close Menu |

---

## Licensing & Attribution

This repository contains both original hardware/software work and third-party components under separate licenses:

- **DOOM Engine (`sw/doomgeneric/`):**
  Based on id Software's DOOM source release and `doomgeneric`, licensed under the **GNU General Public License v2.0 (GPL-2.0)**. All original copyright and license headers are preserved.

- **Shareware WAD (`sw/doom1.wad` & `sw/wad_data.c`):**
  Episode 1 (*Knee-Deep in the Dead*) shareware data is copyright © id Software and is not covered by the author's license.
