import base64
import os
import sys

src, outdir = sys.argv[1], sys.argv[2]
chunk_bytes = (
    int(sys.argv[3]) if len(sys.argv) > 3 else 48 * 1024
)  # keep it a multiple of 3

with open(src, "rb") as f:
    data = f.read()

os.makedirs(outdir, exist_ok=True)
count = 0
for i in range(0, len(data), chunk_bytes):
    text = base64.b64encode(data[i : i + chunk_bytes]).decode()
    with open(f"{outdir}/chunk{count:03d}.lua", "w") as out:
        out.write(f'return "{text}"\n')
    count += 1

print(len(data), "bytes in", count, "chunks, byte sum", sum(data) % 2**32)
