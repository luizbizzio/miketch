# Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
# https://github.com/luizbizzio/miketch
"""Takes the art of the Pokétch from the Platinum ROM (USA, Rev 1) to simulator/art/, in the colors of the game itself.

Usage: python simulator/rom/extract.py "<ROM: .nds, or a .zip with it>"
The simulator also runs it in the browser, for whoever has a copy. It only reads the ROM. The numbers are the places in graphic/poketch.narc (the order of poketch.order, from pret).
Do not publish the ROM or the files this makes: the art belongs to Nintendo.
"""
import hashlib, json, os, struct, sys, zipfile
from PIL import Image

SHA1 = '0862ec35b24de5c7e2dcb88c9eea0873110d755c'
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'art')
# color numbers in use: 1 = ink, 4 = the LCD, 8 = dark, 15 = mid (0 is transparent in sprites)
u16 = lambda b, o: struct.unpack_from('<H', b, o)[0]
u32 = lambda b, o: struct.unpack_from('<I', b, o)[0]

def load_rom(path):
    if zipfile.is_zipfile(path):
        with zipfile.ZipFile(path) as z:
            d = z.read(next(n for n in z.namelist() if n.lower().endswith('.nds')))
    else:
        with open(path, 'rb') as f: d = f.read()
    if hashlib.sha1(d).hexdigest() != SHA1:
        sys.exit('This is not the expected ROM (Platinum USA Rev 1).')
    return d

def find_file(d, wanted):
    fnt, fat = u32(d, 0x40), u32(d, 0x48)
    def walk(did, path):
        e = fnt + (did & 0xfff) * 8
        p, f = fnt + u32(d, e), u16(d, e + 4)
        while d[p]:
            n = d[p] & 127; name = path + d[p+1:p+1+n].decode('latin1'); is_dir = d[p] & 128; p += 1 + n
            if is_dir:
                r = walk(u16(d, p), name + '/'); p += 2
                if r: return r
            else:
                if name == wanted: return d[u32(d, fat + f*8):u32(d, fat + f*8 + 4)]
                f += 1
    return walk(0xf000, '')

def lz10(b):
    if b[0] != 0x10: return b
    n = int.from_bytes(b[1:4], 'little'); o = bytearray(); p = 4
    while len(o) < n:
        flags = b[p]; p += 1
        for k in range(8):
            if len(o) >= n: break
            if flags & (128 >> k):
                v = b[p] << 8 | b[p+1]; p += 2
                for _ in range((v >> 12) + 3): o.append(o[-(v & 0xfff) - 1])
            else: o.append(b[p]); p += 1
    return bytes(o)

def narc(d):
    p = 16; n = u32(d, p + 8)
    q = p + u32(d, p + 4); base = q + u32(d, q + 4) + 8
    return [d[base + u32(d, p + 12 + 8*i):base + u32(d, p + 16 + 8*i)] for i in range(n)]

class Poketch:
    def __init__(self, rom):
        self.files = narc(find_file(rom, 'graphic/poketch.narc'))
        f = self.files[0]; p = f.index(b'TTLP') + 24  # 8 themes x (normal, lit) x 16 RGB555 colors
        ch = lambda v: v << 3 | v >> 2
        rgb = lambda c: tuple(ch(c >> s & 31) for s in (0, 5, 10))
        self.palettes = [[rgb(u16(f, p + 32*k + 2*i)) for i in range(16)] for k in range(16)]
        self.use(0)
    def use(self, k): self.pal = self.palettes[k]  # 2*theme, +1 = screen lit
    def tiles(self, i):
        f = lz10(self.files[i]); p = f.index(b'RAHC'); b = f[p+32:p+32+u32(f, p+24)]
        return [[q for x in b[k:k+32] for q in (x & 15, x >> 4)] for k in range(0, len(b) - 31, 32)]
    def screen(self, nscr, ncgr, holes=False):
        """A 192x160 background; what is transparent gets the color of the LCD (or stays a hole, with holes=True)."""
        f, T = lz10(self.files[nscr]), self.tiles(ncgr); w, h = u16(f, 24)//8, u16(f, 26)//8
        im = Image.new('RGBA', (w*8, h*8)) if holes else Image.new('RGB', (w*8, h*8), self.pal[4])
        for k in range(w*h):
            e = u16(f, 36 + 2*k); t = T[e & 1023] if (e & 1023) < len(T) else [0]*64
            for j, c in enumerate(t):
                x, y = j % 8, j // 8
                if c: im.putpixel((k % w*8 + (7-x if e & 1024 else x), k//w*8 + (7-y if e & 2048 else y)), self.pal[c])
        return im.crop((16, 16, 208, 176))
    def sprite(self, T, first, w, h):
        im = Image.new('RGBA', (w, h))
        for k in range(w*h//64):
            for j, c in enumerate(T[first + k]):
                if c: im.putpixel((k % (w//8)*8 + j % 8, k//(w//8)*8 + j//8), self.pal[c] + (255,))
        return im

    def cells(self, i):
        """NCER -> list of cells; each OAM = (x, y, w, h, hflip, vflip, tile)."""
        f = lz10(self.files[i]); p = f.index(b'KBEC') + 8
        n, ext, off = u16(f, p), u16(f, p + 2), u32(f, p + 4); size = 16 if ext else 8; out = []
        for k in range(n):
            c = p + off + k*size; o = p + off + n*size + u32(f, c + 4); cell = []
            for j in range(u16(f, c)):
                a, b, t = (u16(f, o + 6*j + 2*q) for q in range(3))
                w, h = OAM_SIZE[a >> 14][b >> 14]; y, x = a & 255, b & 511; rot = a >> 8 & 1
                cell.append((x - 512*(x > 255), y - 256*(y > 127), w, h, not rot and b >> 12 & 1, not rot and b >> 13 & 1, t & 1023))
            out.append(cell)
        return out
    def angles(self, i):
        """NANR -> angle (65536 = full turn) of the first frame of each sequence."""
        f = lz10(self.files[i]); p = f.index(b'KNBA') + 8; seq, frm, res = (p + u32(f, p + 4 + 4*k) for k in range(3)); out = []
        for k in range(u16(f, p)):
            q = seq + 16*k; r = res + u32(f, frm + u32(f, q + 12))
            out.append(u16(f, r + 2) if u16(f, q + 4) == 1 else 0)
        return out
    def strip(self, T, cells, w, h, ox, oy):
        """A strip with one cell in each w x h frame; the origin of the cell is at (ox, oy)."""
        im = Image.new('RGBA', (w*len(cells), h))
        for k, cell in enumerate(cells):
            for x, y, cw, ch, hf, vf, t in reversed(cell):  # the first OAM is on top
                sp = self.sprite(T, t, cw, ch)
                if hf: sp = sp.transpose(Image.FLIP_LEFT_RIGHT)
                if vf: sp = sp.transpose(Image.FLIP_TOP_BOTTOM)
                assert 0 <= ox+x and ox+x+cw <= w and 0 <= oy+y and oy+y+ch <= h, (k, x, y)
                im.alpha_composite(sp, (k*w + ox + x, oy + y))
        return im
    def scaled(self, T, tile, w, s, ink=1):
        """A square sprite made s times larger as the DS does it (nearest point, 8.8), in a box of side 2w. ink: color number used instead of the ink."""
        im, step = Image.new('RGBA', (2*w, 2*w)), 4096*4096//round(s*4096) >> 4
        for y in range(2*w):
            for x in range(2*w):
                u, v = (step*(x - w) >> 8) + w//2, (step*(y - w) >> 8) + w//2
                if 0 <= u < w and 0 <= v < w:
                    c = T[tile + v//8*(w//8) + u//8][v%8*8 + u%8]
                    if c: im.putpixel((x, y), self.pal[ink if c == 1 else c] + (255,))
        return im
    def tile_block(self, T, first, w, h, stride):
        """A block of w x h tiles from a sheet with `stride` tiles in each row."""
        im = Image.new('RGBA', (w*8, h*8))
        for y in range(h):
            for x in range(w): im.paste(self.sprite(T, first + y*stride + x, 8, 8), (x*8, y*8))
        return im

# letters of the game -> text (tools/msgenc/charmap.txt, from pret)
CHARS = {0x121 + i: c for i, c in enumerate('0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz')}
CHARS.update({0x1AC: '?', 0x1AE: '.', 0x1B3: '’', 0x1BB: '♂', 0x1BC: '♀', 0x1BE: '-', 0x1DE: ' '})

def messages(bank):
    """A bank of texts of the game -> list of texts, each one a list of letter codes."""
    out = []
    for i in range(u16(bank, 0)):
        k = u16(bank, 2)*765*(i + 1) & 0xffff; k |= k << 16
        off, n = u32(bank, 4 + 8*i) ^ k, u32(bank, 8 + 8*i) ^ k
        cs = [u16(bank, off + 2*j) ^ (i + 1)*596947 + 18749*j & 0xffff for j in range(n)]
        out.append(cs[:cs.index(0xffff)])
    return out
text = lambda cs: ''.join(CHARS[c] for c in cs)

class Font:
    """The system font of the game: 16x16 letters with 2 bits per dot (1 = ink, 2 = shadow)."""
    def __init__(self, f):
        self.f, self.head, self.widths = f, u32(f, 0), f[u32(f, 4):]
    def width(self, cs): return sum(self.widths[c - 1] for c in cs)
    def draw(self, im, cs, x, y, pal):
        for c in cs:
            for t in range(4):
                for r in range(8):
                    row = u16(self.f, self.head + 64*(c - 1) + 16*t + 2*r)
                    for k in range(8):
                        px, v = t % 2*8 + k, row >> (14 - 2*k) & 3
                        if v and px < self.widths[c - 1]: im.putpixel((x + px, y + t//2*8 + r), pal[(0, 1, 8, 4)[v]])
            x += self.widths[c - 1]

OAM_SIZE = [[(8,8),(16,16),(32,32),(64,64)], [(16,8),(32,8),(32,16),(64,32)], [(8,16),(8,32),(16,32),(32,64)]]

def small(file):
    """The same picture with a palette: there are never more than some colors, and it takes much less."""
    im = Image.open(file).convert('RGBA'); colors = sorted({c if c[3] else (0, 0, 0, 0) for _, c in im.getcolors(1 << 20)}, key=lambda c: c[3])
    if len(colors) > 256 or any(c[3] not in (0, 255) for c in colors): return
    at, raw, n = {bytes(c): i for i, c in enumerate(colors)}, im.tobytes(), len(colors)
    new = Image.frombytes('P', im.size, bytes(at[raw[k:k+4]] if raw[k + 3] else 0 for k in range(0, len(raw), 4))); new.putpalette([v for c in colors for v in c[:3]])
    new.save(file, optimize=True, bits=1 if n <= 2 else 2 if n <= 4 else 4 if n <= 16 else 8, **({} if colors[0][3] else {'transparency': 0}))

def bundle(folder):
    """pictures.js: every picture again, as text. A browser does not let a page opened as a file, without a server, read the
    pixels of other files, and the simulator needs that to change the colors."""
    import base64, glob
    names = sorted(os.path.basename(f) for f in glob.glob(folder + '/*.png'))
    for n in names: small(folder + '/' + n)
    with open(folder + '/pictures.js', 'w', encoding='utf-8', newline='\n') as f:
        f.write('// generated by extract.py: the pictures of this folder, for when the page is opened as a file\nconst PICTURES={\n')
        for n in names: f.write("'%s':'data:image/png;base64,%s',\n" % (n, base64.b64encode(open(folder + '/' + n, 'rb').read()).decode()))
        f.write('};\n')

def main():
    rom = load_rom(sys.argv[1]); P = Poketch(rom); os.makedirs(OUT, exist_ok=True)
    FX, FY = Image.FLIP_LEFT_RIGHT, Image.FLIP_TOP_BOTTOM
    for name, k in (('normal', 0), ('lit', 1)):
        print(name, {n: '#%02x%02x%02x' % P.palettes[k][i] for n, i in (('lcd', 4), ('mid', 15), ('dark', 8), ('ink', 1))})
    # casing, standing up (168x240, shown at 2x), and buttons, with the pieces of the frame of the game
    f = lz10(P.files[13]); p = f.index(b'TTLP') + 24; ch = lambda v: v << 3 | v >> 2
    pink, blue = ([tuple(ch(u16(f, p + 32*k + 2*i) >> s & 31) for s in (0, 5, 10)) for i in range(16)] for k in (0, 1))
    case = pink  # only the border changes; the buttons are the same in both
    T = P.tiles(14); f = lz10(P.files[15])
    def border(x, y):  # color number in the 256x192 frame; its tiles start at 64
        e = u16(f, 36 + 2*(y//8*32 + x//8)); x, y = x % 8, y % 8
        return T[(e & 1023) - 64][(7 - y if e & 2048 else y)*8 + (7 - x if e & 1024 else x)]
    # Below the screen: the right side (x 212-255) lying down, 12 columns less on each side to fit the width.
    # Row 0 touches the screen: black outline, shadow and shine. The buttons go on top.
    cols = [*range(20), *range(32, 160), *range(172, 192)]
    plate = [[c]*168 for c in (1, 1, 5, 3)]
    for r in range(4, 50):
        line = [4 if r < 6 or 28 <= y < 164 else border(206 + r, y) for y in cols]
        line[:4] = line[-4:] = [8]*4; plate.append(line)
    # Above the screen: the same, upside down, with the dark strap touching the screen as in the game
    top = [list(line) for line in plate[::-1]]
    for r in range(50):
        for d in range(58):  # 116 wide, the same proportion as in the game; r 46-49 is the joint
            c = (3, 6, 1, 1, 10, 10, 10, 10, 2)[min(d, 8)]
            if r > 45: c = (5, 6, 1, 1)[r - 46] if d < 2 else 1 if d < 4 else 2 if r == 49 and d > 4 else 10
            top[r][26 + d] = top[r][141 - d] = c
    for name, colors in (('pink', pink), ('blue', blue)):
        im = Image.new('RGBA', (168, 240))
        for r in range(50):
            for x in range(168): im.putpixel((x, r), colors[top[r][x]] + (255,)); im.putpixel((x, 190 + r), colors[plate[r][x]] + (255,))
        im.save(OUT + '/casing_%s.png' % name)
    # Casing, lying down (240x168, shown at 2x): the frame of the game around the doubled screen, which is at (10, 4). The smooth
    # middle of the border goes away (keep) to fit the height; the left repeats the corners of the right. The buttons go on top.
    keep = [*range(18), *range(30, 162), *range(174, 192)]
    def wide(x, y):
        r = keep[y]; blank = 28 <= r < 164  # only buttons here, and they are left out
        if x < 6: return 4 if blank else border(255 - x, r)
        d = min(y, 167 - y)  # 0 at the edge
        if x >= 202: # outline of the screen, 4 smooth columns (12 in the game) and the place of the buttons
            x += 6 if x < 206 else 14; return border(x, 60) if x < 212 and d > 1 else 4 if blank and x >= 212 else border(x, r)
        if d > 3 or d > 1 and x < 8: return border(x + 6, 60)
        x += 6; return 1 if d > 1 or x in (46, 47, 176, 177) else 2 if x in (48, 49, 174, 175) else 10 if 48 <= x < 176 else 8
    for name, colors in (('pink', pink), ('blue', blue)):
        im = Image.new('RGBA', (240, 168)); im.putdata([colors[c] + (255,) if (c := wide(x, y)) else (0, 0, 0, 0) for y in range(168) for x in range(240)])
        im.save(OUT + '/casing_wide_%s.png' % name)
    # Buttons lying down: the upper one is the left one. Rows: up, half down (refused touch), down
    im = Image.new('RGB', (32*3, 128))
    for k in range(3):
        for first, y0, rows in ((8, 0, (0, 1, 2, 3, 4, 4, 4, 5)), (20, 64, (0, 1, 2, 2, 2, 3, 4, 5))):  # rows of tiles
            for r, row in enumerate(rows):
                for x in range(4):
                    for j, c in enumerate(T[first + 4*k + 32*row + x]): im.putpixel((32*k + 8*x + j%8, y0 + 8*r + j//8), case[c])
    im.transpose(Image.TRANSPOSE).save(OUT + '/buttons.png'); im.save(OUT + '/buttons_wide.png')
    # digital watch (normal and lit) and calculator
    P.screen(24, 23).save(OUT + '/watch_bg.png')
    P.use(1); P.screen(24, 23).save(OUT + '/watch_bg_lit.png'); P.use(0)
    P.screen(17, 16).save(OUT + '/calc_bg.png')
    T = P.tiles(16); im = Image.new('RGB', (208, 32), P.pal[4])  # 0-9 . - ? on the display, and under them - + * /
    for t, w, y in ((165, 26, 0), (240, 8, 16)): b = P.tile_block(T, t, w, 2, 40); im.paste(b, (0, y), b)
    im.save(OUT + '/calc_num.png')
    # 16x32 digits that several apps use
    T = P.tiles(2); im = Image.new('RGBA', (160, 32))
    for n in range(10): im.paste(P.sprite(T, 8*n, 16, 32), (16*n, 0))
    im.save(OUT + '/digits.png')
    # the same digits in swapped colors: number of the app over the curtain, when the app changes
    normal = P.pal; P.pal = list(normal); P.pal[1], P.pal[4], P.pal[8], P.pal[15] = (normal[i] for i in (4, 1, 15, 8))
    im = Image.new('RGBA', (160, 32))
    for n in range(10): im.paste(P.sprite(T, 8*n, 16, 32), (16*n, 0))
    im.save(OUT + '/digits_inv.png'); P.use(0)
    # kitchen timer: background + sheet of sprites
    P.screen(90, 91).save(OUT + '/timer_bg.png')
    T = P.tiles(94); im = Image.new('RGBA', (256, 128))
    up, down = P.sprite(T, 0, 64, 64), P.sprite(T, 64, 64, 64)
    for i, s in enumerate((up, down, up.transpose(FX), down.transpose(FX))): im.paste(s, (64*i, 0))
    for i in range(6): im.paste(P.sprite(T, 136 + 32*i, 64, 32), (i % 4*64, 64 + i//4*32))
    for i in range(2):
        a = P.sprite(T, 128 + 4*i, 16, 16); im.paste(a, (128 + 16*i, 96)); im.paste(a.transpose(FY), (128 + 16*i, 112))
    im.save(OUT + '/timer_sprites.png')

    # counter and coin toss
    P.screen(43, 44).save(OUT + '/counter_bg.png')
    P.strip(P.tiles(47), P.cells(45), 64, 64, 32, 32).save(OUT + '/counter_sprites.png')
    P.screen(53, 54).save(OUT + '/coin_bg.png')
    P.strip(P.tiles(57), P.cells(55), 64, 64, 32, 32).save(OUT + '/coin_sprites.png')

    # stopwatch: the sprites use the tiles after the 80 of the digits
    P.screen(20, 21).save(OUT + '/stopwatch_bg.png')
    T = P.tiles(2) + P.tiles(22)
    P.strip(T, P.cells(18)[10:], 160, 160, 80, 80).save(OUT + '/stopwatch_sprites.png')
    T = P.tiles(21); im = Image.new('RGBA', (80*7, 88))  # button: 7 looks, one half mirrored
    for g in range(7):
        half = P.tile_block(T, 2 + 5*g, 5, 11, 37)
        im.paste(half, (80*g, 0)); im.paste(half.transpose(FX), (80*g + 40, 0))
    im.save(OUT + '/stopwatch_button.png')

    # alarm clock
    P.screen(75, 76).save(OUT + '/alarm_bg.png')
    P.strip(P.tiles(79), P.cells(77), 64, 64, 32, 32).save(OUT + '/alarm_sprites.png')

    # analog watch: background (normal and lit) and hands as color maps, which the app turns
    P.screen(26, 23).save(OUT + '/analog_bg.png')
    P.use(1); P.screen(26, 23).save(OUT + '/analog_bg_lit.png'); P.use(0)
    T = P.tiles(29); rows = {}
    for name, (_, _, w, h, _, _, t) in zip(('minute', 'hour'), (c[0] for c in P.cells(27))):
        rows[name] = [''.join('.@??L???#??????o'[T[t + y//8*(w//8) + x//8][y%8*8 + x%8]] for x in range(w)) for y in range(h)]
    T = P.tiles(89)  # arrow of the roulette, turned in the same way as the hands
    rows['spinner'] = [''.join('.@??L???#??????o'[T[y//8*4 + x//8][y%8*8 + x%8]] for x in range(32)) for y in range(32)]
    angles = P.angles(28)  # 0-59 minute hand, 60-419 hour hand (a step every 2 minutes)
    rows['minuteAngle'], rows['hourAngle'] = angles[:60], angles[60:]
    with open(OUT + '/hands.js', 'w') as f:
        f.write('// generated by extract.py: @ ink, # dark, o mid, L lcd, . transparent\nconst HANDS=' + json.dumps(rows, indent=1) + ';\n')

    # calendar: sheet with months (32x16), digits (8x16, row 2 = Sunday), plain/marked cell and the frame of today
    P.screen(110, 111).save(OUT + '/calendar_bg.png')
    T = P.tiles(111); im = Image.new('RGBA', (32*12, 80))
    for m, t in enumerate((0, 4, 8, 24, 28, 32, 48, 52, 56, 72, 76, 80)): im.paste(P.tile_block(T, t, 4, 2, 12), (32*m, 0))
    for r, t in enumerate((96, 120)):
        for n in range(10): im.paste(P.tile_block(T, t + n, 1, 2, 12), (8*n, 16 + 16*r))
    for k, t in enumerate((131, 143)):
        for j in range(4): im.paste(P.sprite(T, t, 8, 8), (96 + 16*k + j%2*8, 16 + j//2*8))
    im.paste(P.strip(P.tiles(114), P.cells(112), 32, 32, 16, 16), (128, 16))
    im.save(OUT + '/calendar_sprites.png')

    # memo pad and roulette: background with holes, because the drawing is behind it
    P.screen(31, 30, True).save(OUT + '/memo_bg.png')
    P.strip(P.tiles(32), P.cells(33), 32, 80, 16, 40).save(OUT + '/memo_sprites.png')
    P.screen(85, 86, True).save(OUT + '/roulette_bg.png')
    P.strip(P.tiles(89), P.cells(87)[1:], 40, 40, 20, 20).save(OUT + '/roulette_sprites.png')
    # pedometer and color changer
    P.screen(48, 49).save(OUT + '/pedometer_bg.png')
    P.strip(P.tiles(52), P.cells(50), 64, 64, 32, 32).save(OUT + '/pedometer_sprites.png')
    P.screen(65, 66).save(OUT + '/color_bg.png')
    P.strip(P.tiles(69), P.cells(67), 32, 32, 16, 16).save(OUT + '/color_sprites.png')

    # move tester: background, sprites and the texts already written in the font of the game
    P.screen(60, 61).save(OUT + '/move_bg.png')
    P.strip(P.tiles(64), P.cells(62)[:5], 24, 32, 12, 16).save(OUT + '/move_sprites.png')
    msg = narc(find_file(rom, 'msgdata/pl_msg.narc')); font = Font(narc(find_file(rom, 'graphic/pl_font.narc'))[0])
    result = messages(msg[456]); types = messages(msg[624]) + [result[6]]  # 18 types + "None"
    im = Image.new('RGB', (176, 16*(len(types) + 6)), P.pal[4])
    for k, cs in enumerate(types): font.draw(im, cs, (48 - font.width(cs))//2, 16*k, P.pal)
    for k, cs in enumerate(result[:6]): font.draw(im, cs, 0, 16*(len(types) + k), P.pal)
    im.save(OUT + '/move_text.png')

    # settings (not in the game): title, names and boxes that look like the move tester; the options go in another sheet
    code = {v: k for k, v in CHARS.items()}; word = lambda t: [code[c] for c in t]
    im = Image.new('RGB', (192, 160), P.pal[4])
    fill = lambda x, y, w, h, c: im.paste(P.pal[c], (x, y, x + w, y + h))
    fill(0, 0, 192, 4, 15); fill(0, 28, 192, 2, 15); fill(0, 156, 192, 4, 15)
    title = word('SETTINGS'); font.draw(im, title, (192 - font.width(title))//2, 9, P.pal)
    for y, label in ((36, 'SCREEN'), (76, 'CASE'), (116, 'VIBRATION')):
        fill(96, y, 68, 32, 15); fill(98, y + 2, 64, 28, 4)
        font.draw(im, word(label), 8, y + 8, P.pal)
    im.save(OUT + '/settings_bg.png')
    options = ('PINK', 'BLUE', 'ON', 'OFF', 'VERTICAL', 'HORIZONTAL', 'FULL', 'SHOW', 'ON TOUCH', 'HIDE', 'BUTTONS')
    im = Image.new('RGB', (64, 16*len(options)), P.pal[4])
    for k, t in enumerate(options): font.draw(im, word(t), (64 - font.width(word(t)))//2, 16*k, P.pal)
    im.save(OUT + '/settings_text.png')

    # marking map: background and the 6 markers, small and doubled (the one being held)
    centered = lambda ims, w: (lambda im: [im.alpha_composite(i, (w*k + (w - i.width)//2, (w - i.height)//2)) for k, i in enumerate(ims)] and im)(Image.new('RGBA', (w*len(ims), w)))
    P.screen(115, 117).save(OUT + '/map_bg.png')
    T = P.tiles(120); centered([P.scaled(T, 4*k, 16, s) for s in (1, 2) for k in range(1, 7)], 32).save(OUT + '/map_sprites.png')

    # dowsing machine: background, the 14 different frames of the wave seen at 30 a second and the 3 sizes of item
    P.screen(38, 39).save(OUT + '/dowsing_bg.png')
    T = P.tiles(42); f = lz10(P.files[41]); p = f.index(b'KNBA') + 8; frm, res = (p + u32(f, p + 8 + 4*k) for k in range(2))
    cells, wave, ticks = P.cells(40), [], []
    for j in range(u16(f, p + u32(f, p + 4))):
        k = res + u32(f, frm + 8*j); wave.append((u16(f, k), u32(f, k + 4)/4096)); ticks += [j]*u16(f, frm + 8*j + 4)
    shown = [wave[j] for j in ticks[::2]]; look = list(dict.fromkeys(shown))
    print('dowsing wave:', [look.index(w) for w in shown])
    ims = [P.scaled(T, cells[c][0][6], cells[c][0][2], s, {6: 8, 7: 15}.get(c, 1)) for c, s in look]
    ims += [P.sprite(T, cells[c][0][6], 16, 16) for c in (5, 9, 10)]
    centered(ims, 128).save(OUT + '/dowsing_sprites.png')

    # link searcher: 4 screens of text (the lines of the result are ours), numbers and sprites
    link = messages(msg[461]); lines = lambda cs: ''.join(map(chr, cs)).split(chr(0xE000)); im = Image.new('RGB', (192, 640), P.pal[4])
    def say(k, cs, y):  # centered by the widest line, as in the game
        ls = [[ord(c) for c in l] for l in lines(cs)]; x = (192 - max(map(font.width, ls)))//2
        for i, l in enumerate(ls): font.draw(im, l, x, 160*k + y + 16*i, P.pal)
    say(0, link[0], 8); say(0, link[10], 56); say(1, link[1], 16); say(2, link[5], 8); say(3, link[2], 8); say(3, link[4], 24)
    for i, t in enumerate(('Phone or PC', 'Band battery', 'Band charging', 'Band do not disturb')): font.draw(im, word(t), 8, 320 + 32 + 16*i, P.pal)
    im.save(OUT + '/link_text.png')
    im = Image.new('RGB', (88, 16), P.pal[4])
    for k, c in enumerate('0123456789-'): font.draw(im, word(c), 8*k, 0, P.pal)
    im.save(OUT + '/link_num.png')
    cells = P.cells(97); P.strip(P.tiles(99), cells[:6] + [cells[7], cells[8], cells[10]], 128, 48, 64, 24).save(OUT + '/link_sprites.png')

    # matchup checker: background, sprites and the 493 icons in the 4 colors of the LCD (by luminance, as in the game)
    P.screen(70, 71).save(OUT + '/matchup_bg.png')
    P.strip(P.tiles(74), P.cells(72), 96, 64, 48, 32).save(OUT + '/matchup_sprites.png')
    icons = narc(find_file(rom, 'poketool/icongra/pl_poke_icon.narc'))
    raw = icons[0][icons[0].index(b'TTLP') + 24:]
    lum = lambda c: min(((c & 31)*299 + (c >> 5 & 31)*587 + (c >> 10 & 31)*114)//1000 >> 3, 3)
    shades = [[(1, 8, 15, 4)[lum(u16(raw, 32*p + 2*i))] for i in range(16)] for p in range(4)]
    for frame, name in enumerate(('friends', 'friends2')):  # the two frames of the swing; the egg comes after the 493
        im = Image.new('RGBA', (32*32, 32*16))
        for n in range(1, 495):
            f = icons[7 + n]; q = f.index(b'RAHC') + 32 + 512*frame
            T = [[c for b in f[k:k+32] for c in (b & 15, b >> 4)] for k in range(q, q + 512, 32)]
            sh = shades[rom[0xf4780 + n]]; at = Image.new('RGBA', (32, 32))  # table sPokemonIconPaletteIndex
            for y in range(32):
                for x in range(32):
                    c = T[y//8*4 + x//8][y%8*8 + x%8]
                    if c: at.putpixel((x, y), P.pal[sh[c]] + (255,))
            im.paste(at, (n % 32*32, n//32*32))
        im.save(OUT + '/%s.png' % name)
    # party list (full bars), friendship checker, day-care checker, history, berry searcher and trainer counter
    im = P.screen(105, 106)
    for x in (16, 112):
        for y in (48, 96, 144): im.paste(P.pal[15], (x, y, x + 64, y + 8))
    im.save(OUT + '/party_bg.png'); P.strip(P.tiles(109), P.cells(107)[:1], 16, 16, 8, 8).save(OUT + '/party_item.png')
    cells = P.cells(36); P.strip(P.tiles(35), cells[1:4], 72, 40, 36, 40).save(OUT + '/friend_hearts.png'); P.strip(P.tiles(35), cells[4:], 32, 16, 16, -2).save(OUT + '/friend_shadow.png')
    P.screen(80, 81).save(OUT + '/daycare_bg.png'); P.strip(P.tiles(84), P.cells(82)[:12], 16, 16, 8, 8).save(OUT + '/daycare_num.png')
    title = messages(msg[458])[0]; im = Image.new('RGB', (192, 160), P.pal[4]); font.draw(im, title, (192 - font.width(title))//2, 0, P.pal); im.save(OUT + '/history_bg.png')
    im = P.screen(116, 117); im.paste(P.pal[4], (128, 144, 192, 160)); font.draw(im, messages(msg[459])[0], 128, 144, P.pal); im.save(OUT + '/berry_bg.png')
    T, cells = P.tiles(120), P.cells(118); P.strip(T, [cells[0], cells[8]], 16, 16, 8, 8).save(OUT + '/map_marks.png')  # where you are, berry
    P.screen(121, 122).save(OUT + '/trainer_bg.png'); P.strip(P.tiles(125), P.cells(123), 8, 16, 4, 8).save(OUT + '/trainer_num.png')
    names = messages(msg[412]); base = narc(find_file(rom, 'poketool/personal/pl_personal.narc'))
    dex = [[text(names[n]), base[n][16], base[n][20], base[n][21], base[n][25] >> 7] for n in range(1, 494)]
    hexa = lambda k: ['#%02x%02x%02x' % P.palettes[k][i] for i in (4, 15, 8, 1)]
    with open(OUT + '/data.js', 'w', encoding='utf-8') as f:
        f.write('// generated by extract.py\n// color themes: [normal, lit], each one [lcd, mid, dark, ink]\nconst THEMES='
                + json.dumps([[hexa(2*t), hexa(2*t + 1)] for t in range(8)])
                + ';\n// name, gender ratio (0 male, 254 female, 255 none), egg groups, 1 = icon is not mirrored\nconst DEX=[\n'
                + ',\n'.join(json.dumps(d, ensure_ascii=False) for d in dex) + '];\n')
    bundle(OUT)

if __name__ == '__main__': main()
