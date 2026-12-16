with open("program.bin", "rb") as f:
    data = f.read()

print("raw size:", len(data), "bytes")

data += b"\x00" * (-len(data) % 4)  # must come BEFORE the check

print("padded size:", len(data), "bytes")

if len(data) % 4 != 0:
    raise ValueError("Program size isn't a multiple of 4 bytes")

with open("program.lua", "w") as f:
    f.write("local program = {\n")

    for i in range(0, len(data), 4):
        instruction = int.from_bytes(data[i : i + 4], "little")
        f.write(f"    0x{instruction:08X},\n")

    f.write("}\n\nreturn program\n")

print("Successfully created program.lua!")
