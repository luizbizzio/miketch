# Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
# https://github.com/luizbizzio/miketch
"""Compiles the watch face into dist/ and writes its ID. Usage: python tools/build.py <folder of Compiler.exe>
The same file is for the Smart Band 9 Pro and for the 10 Pro. The Lua files go without comments (slim.py).
It comes as a .mwz, for AstroBox and for the Mi Fitness by m0tral: a ZIP with the face, which is resource.bin."""
import pathlib, shutil, struct, subprocess, sys, tempfile, zipfile
import slim
ID, SHARED = b'167210170', b'167210065'  # the compiler ignores the ID it is given and always writes the second one
root = pathlib.Path(__file__).resolve().parent.parent
here, comp = root/'face', pathlib.Path(sys.argv[1]).resolve()
made = comp/'output/Miketch.face'
n = len(list((here/'app').rglob('*.*')))
if n > 250: sys.exit(f'{n} files: the compiler numbers them with one byte, and past 256 the band opens the wrong one (black screen)')
made.unlink(missing_ok=True); (here/'output').mkdir(exist_ok=True)
temp = tempfile.TemporaryDirectory()
# a copy with the same name: the compiler numbers the files by the name of the project, and with others some numbers repeat
here = pathlib.Path(shutil.copytree(here, pathlib.Path(temp.name)/'face')); slim.write(here/'app/lua')
r = subprocess.run([comp/'Compiler.exe', '-b', here/'Miketch.fprj', 'output', made.name, ID.decode()], cwd=comp, capture_output=True, text=True, timeout=60)
temp.cleanup()
if not made.exists(): sys.exit(r.stdout)
d = made.read_bytes(); assert d[0x28:0x31] == SHARED and d.count(SHARED) == 1
count = struct.unpack_from('<I', d, 0xd8)[0]  # the table of files starts at 0x110: number, 0, place, size
items = [struct.unpack_from('<IIII', d, 0x110 + 16*i) for i in range(count)]
first = struct.unpack_from('<I', d, 0x110 + 16*count)[0]  # the file the face opens
opened = [d[o:o + n] for i, _, o, n in items if i == first]
assert len(opened) == 1 and b'lua/main.lua' in opened[0][:60] and len({i[0] for i in items}) == count, 'the band would open the wrong file'
to = root/'dist/Miketch.mwz'; to.parent.mkdir(exist_ok=True)
d = d[:0x28] + ID + d[0x31:]; made.unlink()
# What Mi Fitness wants to see before it installs a file of the phone: these names, whatever is inside most of them.
xml = '<?xml version="1.0" encoding="utf-8"?>\n'
with zipfile.ZipFile(to, 'w', zipfile.ZIP_DEFLATED) as z:
    z.writestr('description.xml', f'{xml}<watch><name>Miketch</name><author>Luiz Bizzio</author><pkgName>{ID.decode()}</pkgName></watch>\n')
    z.writestr('resource.bin', d)
    z.writestr('uidmap.map', '{}\n')
    z.writestr('capability.json', '[]\n')  # what the face asks of the band: nothing, because what these bands answer is not known
    z.write(root/'simulator/icon.png', 'preview/preview.png')
    z.writestr('resources/manifest.xml', f'{xml}<Watchface name="Miketch" id="{ID.decode()}" width="336" height="480"></Watchface>\n')
print(n, 'files;', to, to.stat().st_size, 'bytes, the face', len(d), 'ID', d[0x28:0x31].decode())
