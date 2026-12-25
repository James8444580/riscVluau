# RISC-V Emulator
A RISC-V RV32IM emulator written in Roblox Luau capable of running **Doom:** ([doomgeneric](https://github.com/ozkl/doomgeneric) with the [Freedoom](https://freedoom.github.io/) Phase 2 WAD) inside Roblox.

![Doom running in Roblox Studio](docs/doom.png)

## Status

- Runs doomgeneric with Freedoom Phase 2 game data
- The emulator runs at around 5 million instructions per second (5 to 20 FPS on my machine.)

## Requirements

- Roblox Studio
- [Rojo](https://rojo.space/) (versions pinned in `rokit.toml`)
- `freedoom2.wad` from <https://freedoom.github.io/>
- Python 3
- riscv32-unknown-elf-gcc  
## Running doom


1. Compile the Doom program (Windows):
   ```
   cd src/client/Programs/doom/platform
   ./doom.bat
   ```
2. Convert the WAD chunks to Luau:
    1. Download the freedoom2.wad from https://freedoom.github.io/
    2. Place the file under src/client/Programs/doom
    3. Run `python filetoluau.py freedoom2.wad wadchunks` 
3. Start Rojo: `rojo serve`, then connect from the Rojo plugin in Studio
4. Press play

## Controls

| Key | Action |
|---|---|
| Arrow keys | Move and turn |
| Ctrl | Fire |
| Space | Use / open doors |
| Alt | Strafe modifier |
| F5 | Toggle detail level |

## How it works

- **CPU:** RV32IM CPU, with memory held in a Luau `buffer`.
- **Devices:** UART, keyboard, clock, DMA, and a software "GPU" on a memory-mapped bus.
- **Doom** The game logic runs unmodified on the emulated CPU.
The column and span drawing loops are offloaded to the Luau GPU device for speed, so a few engine files are modified.  

| Device | Address |  
|---|---|  
| RAM (64 MB) | `0x80000000` |  
| UART | `0x1001xxxx` |  
| Keyboard | `0x10020000` |  
| Clock | `0x10080000` |  
| GPU | `0x100A0000` |  
| DMA | `0x100C0000` |  

## What doesn't work

- Persistent game saves
- Sound

## Licence and credits

- Emulator code: MIT (see `LICENSE`).
- Doom, via [doomgeneric](https://github.com/ozkl/doomgeneric): GNU GPL v2
  (see `src/client/Programs/doom/COPYING.txt`). Original game by id Software.
- [Freedoom](https://freedoom.github.io/) game data: BSD 3-clause.