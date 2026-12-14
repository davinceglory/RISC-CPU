"""把一段 RV32I 小端二进制转成 imem_rom.v 读取的 32 位字。"""
from pathlib import Path
import sys

if len(sys.argv) != 3:
    raise SystemExit("Usage: python bin2mem.py build/main.bin build/program.mem")

src, dst = map(Path, sys.argv[1:])
if src.resolve() == dst.resolve():
    raise SystemExit("Use different input and output paths")
data = src.read_bytes()
if not data or len(data) % 4 or len(data) > 16 * 1024:
    raise SystemExit("Expected 4 to 16384 bytes, in complete 32-bit words")

lines = []
for offset in range(0, len(data), 4):
    word = int.from_bytes(data[offset:offset + 4], byteorder="little")
    lines.append(f"{word:08X}\n")

dst.write_bytes("".join(lines).encode("ascii"))
print(f"{len(data)} bytes -> {len(lines)} words -> {dst}")
