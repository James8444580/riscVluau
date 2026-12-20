@echo off
setlocal EnableExtensions EnableDelayedExpansion

rem Build paths relative to this batch file, not the terminal's current folder.
set "DOOM_DIR=%~dp0.."
for %%I in ("%DOOM_DIR%") do set "DOOM_DIR=%%~fI"
set "CONVERTER_DIR=%DOOM_DIR%\..\tests\Converter"
set "OUTPUT_DIR=%DOOM_DIR%\programchunks"

echo.
echo ========================================
echo        Building DOOM for RV32IM
echo ========================================
echo.

if not exist "%CONVERTER_DIR%\linker.ld" (
    echo ERROR: Could not find the Converter linker files.
    echo Expected: "%CONVERTER_DIR%"
    goto :error
)

if not exist "%DOOM_DIR%\doomgeneric\doomgeneric.c" (
    echo ERROR: Could not find the DOOM source directory.
    goto :error
)

rem Collect the generic DOOM sources, excluding platform-specific backends.
set "SOURCES="
for %%F in ("%DOOM_DIR%\doomgeneric\*.c") do (
    set "SKIP="
    set "BASE=%%~nF"

    if /I "!BASE!"=="doomgeneric_allegro" set "SKIP=1"
    if /I "!BASE!"=="doomgeneric_emscripten" set "SKIP=1"
    if /I "!BASE!"=="doomgeneric_linuxvt" set "SKIP=1"
    if /I "!BASE!"=="doomgeneric_sdl" set "SKIP=1"
    if /I "!BASE!"=="doomgeneric_soso" set "SKIP=1"
    if /I "!BASE!"=="doomgeneric_sosox" set "SKIP=1"
    if /I "!BASE!"=="doomgeneric_win" set "SKIP=1"
    if /I "!BASE!"=="doomgeneric_xlib" set "SKIP=1"
    if /I "!BASE!"=="i_allegromusic" set "SKIP=1"
    if /I "!BASE!"=="i_allegrosound" set "SKIP=1"
    if /I "!BASE!"=="i_sdlmusic" set "SKIP=1"
    if /I "!BASE!"=="i_sdlsound" set "SKIP=1"

    if not defined SKIP set "SOURCES=!SOURCES! "%%~fF""
)

if not defined SOURCES (
    echo ERROR: No DOOM C source files were found.
    goto :error
)

pushd "%CONVERTER_DIR%" || goto :error

echo [1/3] Compiling...
riscv32-unknown-elf-gcc ^
    -march=rv32im -mabi=ilp32 ^
    -O2 -ffreestanding -DCMAP256 -fno-builtin -nostartfiles ^
    -I"%DOOM_DIR%\doomgeneric" ^
    -I"%DOOM_DIR%\platform" ^
    -Wl,-T,linker.ld ^
    -Wl,--build-id=none ^
    -Wl,-Map=doom.map ^
    startup.S ^
    !SOURCES! ^
    "%DOOM_DIR%\platform\doomgeneric_roblox.c" ^
    "%DOOM_DIR%\platform\dma.c" ^
    "%DOOM_DIR%\platform\doom_main.c" ^
    "%DOOM_DIR%\platform\mkdir_stub.c" ^
    syscalls.c ^
    -lc -lnosys -lm -lgcc ^
    -o doom.elf

if errorlevel 1 goto :build_error

echo.
echo [2/3] Converting ELF to raw binary...
riscv32-unknown-elf-objcopy -O binary doom.elf doom.bin
if errorlevel 1 goto :build_error

echo.
echo [3/3] Splitting binary into Luau ModuleScript chunks...

rem Clear old chunks first so a smaller rebuild cannot leave stale modules.
if exist "%OUTPUT_DIR%" rmdir /s /q "%OUTPUT_DIR%"
python "%DOOM_DIR%\filetoluau.py" doom.bin "%OUTPUT_DIR%" 49152
if errorlevel 1 goto :build_error

popd

echo.
echo BUILD SUCCESSFUL
echo ELF:    "%CONVERTER_DIR%\doom.elf"
echo Binary: "%CONVERTER_DIR%\doom.bin"
echo Luau chunks: "%OUTPUT_DIR%"
echo.
pause
exit /b 0

:build_error
popd
echo.
echo BUILD FAILED. Check the compiler output above.
pause
exit /b 1

:error
echo.
echo BUILD FAILED. Check the paths and required tools.
pause
exit /b 1
