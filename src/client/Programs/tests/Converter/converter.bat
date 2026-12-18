
@echo off
echo Compiling C program...

riscv32-unknown-elf-gcc -march=rv32im -mabi=ilp32 -O2 -ffreestanding -fno-builtin -nostartfiles -Wl,-T,linker.ld -Wl,--build-id=none -Wl,-Map=test.map startup.S program.c syscalls.c dma.c -lc -lnosys -lgcc -o program.elf
if errorlevel 1 goto error

echo Converting ELF to binary...

riscv32-unknown-elf-objcopy -O binary program.elf program.bin

if errorlevel 1 goto error

echo Converting binary to Luau...

python bin_to_lua.py

if errorlevel 1 goto error

echo.
echo BUILD SUCCESSFUL!
pause
exit /b 0

:error
echo.
echo BUILD FAILED!
pause
exit /b 1
