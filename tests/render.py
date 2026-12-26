"""Draws the screens saved by test.js. Usage: python tests/render.py <folder of the screens> [picture to save them all in]"""
import functools, hashlib, pathlib, re, sys
from PIL import Image, ImageDraw, ImageFont
here = pathlib.Path(__file__).resolve().parent; app, S = here.parent/'face/app/lua', pathlib.Path(sys.argv[1])
@functools.lru_cache(999)
def picture(p): return Image.open(p).convert('RGBA')
def find(src, f):  # from the package, made again in another color, or the drawing of that screen
    n = pathlib.Path(src).name
    if (app/n).exists(): return app/n
    n = n.removeprefix('miketch_'); return S/n if re.match(r'[twf]\d_', n) else S/f'{f.stem}-{n}'
def draw(f):
    im = Image.new('RGB', (336, 480)); d = ImageDraw.Draw(im)
    for line in f.read_text(encoding='utf-8').split('\n'):
        if line == 'wide': return im.transpose(Image.ROTATE_90)  # as seen with the band lying down
        k, x, y, w, h, src, opa, bg, tc, sz, t, *clip = line.split('\t'); x, y, w, h, a, b, c, e = [int(float(v or 0)) for v in (x, y, w, h, *clip)]
        l, m, r, n = max(x, a), max(y, b), min(x + w, c), min(y + h, e)  # the part inside its parent
        if k != 'Label' and (l >= r or m >= n): continue
        if k == 'Image':
            i = picture(find(src, f)); assert i.size == (w, h), (src, i.size, w, h)
            i = i.crop((l - x, m - y, r - x, n - y)); im.paste(i, (l, m), i)
        elif k == 'Object' and float(opa) > 0 and h > 0: d.rectangle([l, m, r - 1, n - 1], fill='#%06x' % int(float(bg)))
        elif k == 'Label' and t: d.text((x, y), t.replace('\\n', '\n'), fill='#%06x' % int(float(tc)), font=ImageFont.truetype('segoeui.ttf', int(float(sz))))
    return im
if __name__ == '__main__':
    shots = {f.stem: draw(f) for f in sorted(S.glob('*.tsv'))}
    for n, im in shots.items(): print(n, hashlib.sha256(im.tobytes()).hexdigest()[:16])
    if len(sys.argv) > 2:
        sheet = Image.new('RGB', (172*12, 242*((len(shots) + 11)//12)), 'white')
        for i, im in enumerate(shots.values()): sheet.paste(im.resize((im.width//2, im.height//2) if im.height > im.width else (170, 119)), (172*(i % 12), 242*(i//12)))
        sheet.save(sys.argv[2])
