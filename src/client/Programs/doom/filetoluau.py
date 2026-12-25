import base64
import os
import sys

src, outdir = sys.argv[1], sys.argv[2]
chunk_bytes = int(sys.argv[3]) if len(sys.argv) > 3 else 48 * 1024

with open(src, "rb") as f:
    data = f.read()

offsets = range(0, len(data), chunk_bytes)
count = len(offsets)

os.makedirs(outdir, exist_ok=True)
for n, i in enumerate(offsets):
    text = base64.b64encode(data[i : i + chunk_bytes]).decode()
    with open(f"{outdir}/chunk{n:03d}.lua", "w") as out:
        out.write(f'return "{text}"\n')

# Remove leftover chunks from a previous, larger build
for name in os.listdir(outdir):
    if name.startswith("chunk") and name.endswith(".lua") and int(name[5:8]) >= count:
        os.remove(os.path.join(outdir, name))

print(len(data), "bytes in", count, "chunks, byte sum", sum(data) % 2**32)
