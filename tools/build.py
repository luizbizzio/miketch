# Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
# https://github.com/luizbizzio/miketch
"""Compiles the watch face into dist/ and writes its ID. Usage: python tools/build.py <folder of Compiler.exe> [10pro]
It makes the one for the Smart Band 9 Pro; with 10pro, the one for the Smart Band 10 Pro: the same files, for another device."""
import pathlib, shutil, struct, subprocess, sys, tempfile
ID, SHARED = b'167210170', b'167210065'  # the compiler ignores the ID it is given and always writes the second one
root = pathlib.Path(__file__).resolve().parent.parent
here, comp = root/'face', pathlib.Path(sys.argv[1]).resolve()
TEN = sys.argv[2:] == ['10pro']
if sys.argv[2:] and not TEN: sys.exit('the only other band is 10pro')
made = comp/'output/Miketch.face'
n = len(list((here/'app').rglob('*.*')))
if n > 250: sys.exit(f'{n} files: the compiler numbers them with one byte, and past 256 the band opens the wrong one (black screen)')
made.unlink(missing_ok=True); (here/'output').mkdir(exist_ok=True)
temp = tempfile.TemporaryDirectory()
if TEN:  # a copy with the same name: the compiler numbers the files by the name of the project, and with others some numbers repeat
    here = pathlib.Path(shutil.copytree(here, pathlib.Path(temp.name)/'face')); project = here/'Miketch.fprj'
    text = project.read_text(encoding='utf-8'); assert text.count('DeviceType="367"') == 1
    project.write_text(text.replace('DeviceType="367"', 'DeviceType="567"'), encoding='utf-8')
r = subprocess.run([comp/'Compiler.exe', '-b', here/'Miketch.fprj', 'output', made.name, ID.decode()], cwd=comp, capture_output=True, text=True, timeout=60)
temp.cleanup()
if not made.exists(): sys.exit(r.stdout)
d = made.read_bytes(); assert d[0x28:0x31] == SHARED and d.count(SHARED) == 1
count = struct.unpack_from('<I', d, 0xd8)[0]  # the table of files starts at 0x110: number, 0, place, size
items = [struct.unpack_from('<IIII', d, 0x110 + 16*i) for i in range(count)]
first = struct.unpack_from('<I', d, 0x110 + 16*count)[0]  # the file the face opens
opened = [d[o:o + n] for i, _, o, n in items if i == first]
assert len(opened) == 1 and b'lua/main.lua' in opened[0][:60] and len({i[0] for i in items}) == count, 'the band would open the wrong file'
to = root/'dist'/('Miketch-10-Pro.face' if TEN else 'Miketch-9-Pro.face'); to.parent.mkdir(exist_ok=True)
to.write_bytes(d[:0x28] + ID + d[0x31:]); made.unlink()
print(n, 'files;', to, len(d), 'bytes, ID', to.read_bytes()[0x28:0x31].decode())
