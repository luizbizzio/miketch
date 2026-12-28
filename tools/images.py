# Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
# https://github.com/luizbizzio/miketch
"""Makes the pictures of the face from the art and the tables of the simulator (simulator/art).

Usage: python tools/images.py

The screen of the game is 192x160 and on the band it is 1.75 times larger, not smoothed. As 1.75 is not a whole number, a
drawing changes a little with its place: that is why each picture is made for the place where it is shown (x, y on the grid
of the game). The frames of one drawing go together in a sheet; art.lua says where each one is.
Only green is stored: the package takes at most 256 files (the compiler numbers them with one byte). The band itself makes the
other seven colors from it, by changing the palette (ui.lua and png.lua); so the pictures of the game always have the same
palette of 5 colors: transparent, screen, light, dark, ink.

With the screen lying down each pixel of the game is 2x2, wherever it is, and the top of the band is on the left. Those
pictures are stored already turned, all inside wide.bin; wide.lua says where each one is and its measures, as art.lua does.
The band takes from there the ones it needs (ui.lua).

The full screen has its own too, in whole.bin and whole.lua: each app enlarges the drawing by a single scale (almost always 2)
and spreads it over the standing screen, with no casing; the backgrounds are put together here, from the same pieces as in the
simulator (full.js), and places.lua says where the rest goes."""
import hashlib, json, math, pathlib, re, struct, sys, zlib
from PIL import Image
root = pathlib.Path(__file__).resolve().parent.parent
mk, out = root/'simulator', root/'face/app/lua'; ART = mk/'art'
src, data, hands = [f.read_text(encoding='utf-8') for f in (mk/'app.js', ART/'data.js', ART/'hands.js')]
hexa = lambda s: tuple(bytes.fromhex(s.lstrip('#')))
px = lambda n: math.floor(n*7/4 + 0.5)  # as ui.px does, in ui.lua
THEMES = [[[hexa(c) for c in pal] for pal in t] for t in json.loads(re.search(r'const THEMES=(\[.*?\]\]\]);', data, re.S).group(1))]
dex = json.loads(re.sub(r',\s*\]', ']', re.search(r'const DEX=(\[.*\])', data, re.S).group(1)))
NORMAL, LIT = THEMES[0]
world = (ART/'world.js').read_text(encoding='utf-8'); WORLD = json.loads(world[world.index('{'):world.rindex('}') + 1])
HANDS = json.loads(re.sub(r',\s*([}\]])', r'\1', hands[hands.index('{'):hands.rindex('}') + 1]))
LCD, MID, DARK, INK = NORMAL
MAXW, MAXH = 336, 480  # no picture is larger than the screen
made, table, trims = set(), {}, []
wide, wide_files, wide_table = b'', {}, {}  # the screen lying down
whole, whole_files, whole_table = b'', {}, {}  # the full screen

def art(n): return Image.open(ART/f'{n}.png').convert('RGBA')
def save(im, name):
    if im.getextrema()[3][0] == 255: im = im.convert('RGB')
    im.save(out/f'{name}.png', optimize=True); made.add(f'{name}.png')
def save_art(im, name): (out/f'{name}.png').write_bytes(encode(im, name)); made.add(f'{name}.png')
def encode(im, name):
    pal = LIT if name.endswith('_lit') else NORMAL
    index = {c + (255,): i + 1 for i, c in enumerate(pal)} | {(0, 0, 0, 0): 0}
    data = bytes(index[p if p[3] else (0, 0, 0, 0)] for p in im.get_flattened_data())
    raw = b''.join(b'\0' + data[y*im.width:(y + 1)*im.width] for y in range(im.height))
    chunk = lambda k, b: struct.pack('>I', len(b)) + k + b + struct.pack('>I', zlib.crc32(k + b))
    return b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', im.width, im.height, 8, 3, 0, 0, 0)) \
        + chunk(b'PLTE', b'\0\0\0' + b''.join(map(bytes, pal))) + (chunk(b'tRNS', b'\0') if 0 in data else b'') + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b'')
def pack(png, name):
    global wide
    assert name not in wide_files; wide_files[name] = (len(wide), len(png)); wide += png
turn = lambda im: im.transpose(Image.ROTATE_270)  # lying down -> as the band keeps it
double = lambda im: im.resize((im.width*2, im.height*2), Image.NEAREST)
def put_wide(name, frames, split=False, box=None):
    """The same frames for the screen lying down. What does not fit in a picture as large as the screen goes in several: name_0, name_1..."""
    if split:
        wide_table[name] = []
        for i, f in enumerate(frames):
            q = f.getbbox(); pack(encode(turn(double(f.crop(q))), name), f'{name}{i}'); wide_table[name].append([2*q[0], 2*q[1], 2*(q[2] - q[0]), 2*(q[3] - q[1])])
        return
    l, t, r, b = box or union([f.getbbox() for f in frames]); w, h, n = 2*(r - l), 2*(b - t), len(frames)
    cols = min(MAXH//w, n); per = min(cols*(MAXW//h), n); wide_table[name] = [2*l, 2*t, w, h, cols, per]
    for k in range(0, n, per):
        sheet = Image.new('RGBA', (w*cols, h*-(-per//cols)))
        for i, f in enumerate(frames[k:k + per]): sheet.paste(double(f.crop((l, t, r, b))), (i % cols*w, i//cols*h))
        pack(encode(turn(sheet), name), name if per == n else f'{name}_{k//per}')
    if per < n: wide_table[name].append(per)
# ---- the full screen ----
FW, FH = 336, 448
SUFFIX = {2: '', 2.5: '_l', 1.75: '_s', 1.875: '_m', 1.5: '_t'}  # the scale is part of the name, because some drawings have more than one
SCALES = {'num': (2, 2.5, 1.75), 'calc_num': (1.5,), 'calc_op': (1.5,), 'timer_btn': (1.75,)} | {n: (2.5,) for n in ('pedo_btn', 'count_btn', 'coin_face', 'stop_btn', 'volt')} \
    | {n: (1.875,) for n in ('map_here', 'map_mark', 'map_held')}
OWN = set('key key_wide memo_tool alarm_ear_l alarm_ear_r alarm_switch link'.split())  # made in wholes(), like the backgrounds
def scaled(im, s):  # the nearest pixel, as the browser does
    w, h = math.ceil(im.width*s), math.ceil(im.height*s); at = lambda i, n: min(int((i + .5)/s), n - 1); p = im.load(); big = Image.new('RGBA', (w, h))
    big.putdata([p[at(x, im.width), at(y, im.height)] for y in range(h) for x in range(w)]); return big
def pack_whole(png, name):
    global whole
    assert name not in whole_files; whole_files[name] = (len(whole), len(png)); whole += png
def store_whole(name, big, at=(0, 0), split=False, box=None):
    """big: the frames in their final size; at: where their corner falls, from the place of the piece."""
    if split:
        whole_table[name] = []
        for i, f in enumerate(big):
            q = f.getbbox(); pack_whole(encode(f.crop(q), name), f'{name}{i}'); whole_table[name].append([q[0] + at[0], q[1] + at[1], q[2] - q[0], q[3] - q[1]])
        return
    l, t, r, b = box or union([f.getbbox() for f in big]); w, h, n = r - l, b - t, len(big)
    cols = min(FW//w, n); per = min(cols*max(FH//h, 1), n); whole_table[name] = [l + at[0], t + at[1], w, h, cols, per]
    for k in range(0, n, per):
        sheet = Image.new('RGBA', (w*cols, h*-(-per//cols)))
        for i, f in enumerate(big[k:k + per]): sheet.paste(f.crop((l, t, r, b)), (i % cols*w, i//cols*h))
        pack_whole(encode(sheet, name), name if per == n else f'{name}_{k//per}')
    if per < n: whole_table[name].append(per)
def put_whole(name, frames, box=None, split=False):
    if name in OWN or frames[0].size == (192, 160): return
    if name == 'move_text': frames = [f.crop((0, 0, 152, 16)) for f in frames]  # the box is narrower
    for s in SCALES.get(name, (2,)):
        big = [scaled(f, s) for f in frames]
        if name == 'volt': store_whole(name + SUFFIX[s], [f.crop((32, 0, 32 + FW, f.height)) for f in big], (32, 0), split)  # only what fits on the screen
        else: store_whole(name + SUFFIX[s], big, split=split, box=box and tuple(int(v*s) for v in box))
class Page:
    """A whole screen, in band pixels; zoom() says how many of them make one of the game and where the game starts."""
    def __init__(self, color=None, h=FH): self.im = Image.new('RGBA', (FW, h), (color or LCD) + (255,)); self.zoom(2)
    def zoom(self, s, x=0, y=0): self.s, self.x, self.y = s, x, y; return self
    def place(self, x, y): return [int(v) for v in (self.x + self.s*x, self.y + self.s*y)]
    def cut(self, im, x, y, w, h, a, b, W=None, H=None):
        part = im.crop((x, y, x + w, y + h)); part = part.resize((W or w, H or h), Image.NEAREST); part = scaled(part, self.s)
        self.im.paste(part, tuple(self.place(a, b)), part); return self
    def box(self, color, x, y, w, h):
        a, b = self.place(x, y); c, d = self.place(x + w, y + h); self.im.paste(color + (255,) if color else (0, 0, 0, 0), (a, b, c, d)); return self
    def key(self, x, y, w, h, down=False):
        if down: return self.box(INK, x, y + 4, w, h - 4).box(LCD, x + 2, y + 6, w - 4, h - 8)
        return self.box(INK, x, y, w, h).box(LCD, x + 2, y + 2, w - 4, h - 4).box(DARK, x + 2, y + h - 6, w - 4, 2).box(MID, x + 2, y + h - 4, w - 4, 2)
    def save(self, name): store_whole(name, [self.im])

def wholes(berry, berries, care):
    """The backgrounds and what changes shape on the full screen. The numbers are those of full.js."""
    for suf, pal in (('', NORMAL), ('_lit', LIT)):
        bg = art('watch_bg' + suf); Page(pal[0]).cut(bg, 0, 0, 168, 4, 0, 0).cut(bg, 0, 119, 168, 41, 0, 183).save('watch' + suf)
        Page(pal[0], MAXH).cut(bg, 0, 0, 168, 4, 0, 0).cut(bg, 0, 119, 168, 41, 0, 199).save('tall_watch' + suf)  # tall_: with the red buttons hidden
        Page(pal[0]).zoom(2, -32, 56).cut(art('analog_bg' + suf), 24, 8, 152, 152, 24, 8).save('analog' + suf)
        Page(pal[0], MAXH).zoom(2, -32, 72).cut(art('analog_bg' + suf), 24, 8, 152, 152, 24, 8).save('tall_analog' + suf)

    bg = art('calc_bg'); p = Page().zoom(1.5, 24, 18).cut(bg, 2, 4, 188, 24, 2, 4).zoom(2, 24, 74)
    keys = {a or b: (int(x), int(y)) for a, b, x, y, w in re.findall(r"(?:'(.)'|\b([0-9C])):\[(\d+),(\d+),(\d+)\]", re.search(r'const KEYS=\{(.*?)\};', src, re.S).group(1))}
    spots = {k: (i % 4, i//4) for i, k in enumerate('C/*-789+456 123=0 .') if k != ' '}; size = {'+': (1, 2), '=': (1, 2), '0': (2, 1)}
    def button(p, k, x, y, down):
        w, h = [36*v for v in size.get(k, (1, 1))]; p.key(x + 1, y + 1, w - 2, h - 2, down)
        p.cut(bg, keys[k][0] + 10, keys[k][1] + 7, 11, 12, x + w//2 - 6, y + h//2 - 8 + (4 if down else 0))
    for k, (c, r) in spots.items(): button(p, k, 36*c, 36*r, False)
    p.save('calc')
    def pressed(k):
        q = Page(); q.im = cell(144, 144); w, h = size.get(k, (1, 1)); q.box(LCD, 0, 0, 36*w, 36*h); button(q, k, 0, 0, True); return q.im
    store_whole('key', [pressed(k).crop((0, 0, 72, 144)) for k in '123456789.+-*/'], box=(0, 0, 72, 144)); store_whole('key_wide', [pressed(k) for k in 'C0='], box=(0, 0, 144, 144))

    Page(MID).zoom(2, 12, 40).box(DARK, -2, -2, 160, 154).box(None, 0, 0, 156, 150).save('memo'); im, tools = art('memo_sprites'), []
    for k in range(4):  # the buttons are ours, lying down; their drawing is the one of the game
        down = k > 1; q = Page(); q.im = cell(152, 64); q.box(MID, 0, 0, 76, 32).box(INK, 0, 4 if down else 0, 76, 28 if down else 32).box(LCD if down else MID, 2, 6 if down else 2, 72, 24 if down else 22)
        if not down: q.box(INK, 2, 24, 72, 2).box(DARK, 2, 26, 72, 4)
        y = 18 if down else 16; q.cut(im.crop((32*k + 5, y, 32*k + 25, y + 50)).transpose(Image.ROTATE_90), 0, 0, 50, 20, 13, (18 if down else 13) - 10); tools.append(q.im)
    store_whole('memo_tool', tools)

    Page().zoom(2.5, -72, 24).cut(art('pedometer_bg'), 40, 20, 112, 56, 40, 20).save('pedo'); Page().zoom(2.5, -72, 24).cut(art('counter_bg'), 48, 16, 96, 64, 48, 16).save('counter')
    Page().zoom(2.5, -72, 34).cut(art('coin_bg'), 0, 0, 192, 160, 0, 0).save('coin')

    def pieces(name, im, parts, first=None, then=None):
        p = Page(); first and first(p)
        for q in parts: p.cut(im, *q)
        then and then(p)
        p.save(name)
    pieces('color', art('color_bg'), [(12, 0, 168, 112, 0, 26), (12, 112, 168, 44, 0, 160)])
    pieces('move', art('move_bg'), [(80, 0, 112, 96, 52, 10), (14, 10, 66, 44, 2, 84), (0, 66, 79, 30, 0, 130), (0, 96, 113, 32, 0, 160), (0, 128, 130, 32, 0, 192), (154, 128, 38, 32, 130, 192)])
    pieces('match', art('matchup_bg'), [(12, 0, 168, 30, 0, 18), (12, 30, 168, 72, 0, 54), (4, 102, 60, 58, 0, 146), (72, 102, 48, 58, 60, 146), (128, 102, 60, 58, 108, 146), (12, 0, 168, 1, 0, 0, 168, 18),
        (12, 30, 168, 1, 0, 48, 168, 6), (4, 159, 60, 1, 0, 204, 60, 20), (128, 159, 60, 1, 108, 204, 60, 20)], lambda p: p.box(MID, 0, 126, 168, 20))
    pieces('settings', art('settings_bg'), [(12, 4, 168, 28, 0, 18)] + [q for i, (y, w) in enumerate(((36, 36), (76, 24), (116, 54))) for q in ((74, y, 112, 32, 28, 68 + 52*i), (7, y + 8, w + 2, 16, 83 - w//2, 50 + 52*i))],
        lambda p: p.box(MID, 0, 0, 168, 4), lambda p: p.box(LCD, 52, 102, 64, 16).cut(art('settings_text'), 0, 160, 64, 16, 52, 102))  # BUTTONS, instead of CASE
    pieces('alarm', art('alarm_bg'), [(0, 54, 1, 106, 0, 70, 4, 106), (159, 54, 1, 106, 164, 70, 4, 106), (0, 0, 160, 160, 4, 16), (164, 36, 24, 20, 20, 190), (164, 120, 24, 20, 124, 190)], lambda p: p.box(DARK, 0, 176, 168, 48))
    im = art('alarm_sprites')
    for side, x in (('l', 0), ('r', 96)):  # the game cuts the ears at its border: here the circle goes on, mirrored around the middle
        ears = []
        for k in range(2):
            ear, p = im.crop((64*k, 0, 64*k + 64, 64)), Image.new('RGBA', (FW, FH)); put_ear = lambda e, a, b: p.paste(e, (2*a, 2*b), e)
            for fx in (False, True):
                for fy in (False, True):
                    e = ear.transpose(Image.FLIP_LEFT_RIGHT) if fx else ear; e = e.transpose(Image.FLIP_TOP_BOTTOM) if fy else e
                    a, b = 12 - (56 if fx else 8), 24 - (56 if fy else 8); put_ear(double(e), a, b)
            p.paste((0, 0, 0, 0), (8, 32, 328, 352)); put_ear(double(ear), 4, 16); ears.append(flip(p) if side == 'r' else p)
        store_whole('alarm_ear_' + side, ears, (-8 - 2*x, -32))
    switch = []
    for k in (2, 3):
        p = Page(); p.im = Image.new('RGBA', (FW, FH)); f = im.crop((64*k, 0, 64*k + 64, 64)); switch.append(p.cut(f, 16, 0, 32, 32, 52, 184).cut(f, 16, 32, 32, 32, 84, 184).im)
    store_whole('alarm_switch', switch, (-8 - 2*144, -32 - 2*56))

    Page().zoom(2, -24, 0).box(MID, 12, 0, 168, 32).cut(art('calendar_bg'), 0, 0, 192, 18, 0, 14).save('cal')

    bg = art('roulette_bg'); p = Page(MID).zoom(2, 8, 12).box(None, 0, 0, 160, 160)  # the right of the wheel is its left mirrored, without the line
    p.cut(bg, 0, 0, 140, 160, 0, 0).cut(flip(bg.crop((0, 0, 20, 160))), 0, 0, 20, 160, 140, 0).save('roulette')

    bg = art('timer_bg'); p = Page().zoom(2, -24, 60).cut(bg, 0, 0, 192, 110, 0, 0).cut(bg, 0, 110, 192, 1, 0, 110, 192, 38).cut(bg, 0, 110, 192, 18, 0, 148)
    p.box(LCD, 90, 84, 12, 20).cut(bg, 90, 84, 12, 20, 90, 104).save('timer')

    p = Page(); bg = art('party_bg')
    for i in range(6): p.cut(bg, 14, 46, 68, 12, 8 + 84*(i % 2), 56 + 72*(i//2))
    p.save('list'); Page().cut(art('history_bg'), 44, 0, 104, 16, 32, 10).save('hist')

    for n in range(care + 1):
        bg = art('daycare_bg'); p = Page().box(DARK, 0, 0, 168, 62)
        for i in (0, 1): p.cut(bg, 4 + 104*i, 8, 20, 32, 7 + 84*i, 18)
        p.cut(bg, 12, 98, 168, 30, 0, 116).box(MID, 0, 146, 168, 78)
        if n: q = p.im.load(); at = lambda v: max((v + 32)//(2*n + 2)*(2*n + 2) - 32, 0); im = Image.new('RGBA', (FW, FH)); im.putdata([q[at(x), at(y)] for y in range(FH) for x in range(FW)]); p.im = im
        p.save(f'care{n or ""}')
    for n in range(berries + 1):  # the map, with its legend below
        im = mosaic_of(berry, n) if n else berry; p = Page().zoom(1.875, 100, 366).cut(im, 104, 144, 72, 16, 0, 0); im = im.copy(); im.paste(LCD + (255,), (100, 142, 192, 160))
        p.zoom(1.875, -14, 38).cut(im, 0, 0, 192, 160, 0, 0).save(f'berry{n or ""}')
    Page().zoom(1.875, -14, 38).cut(art('map_bg'), 0, 0, 192, 158, 0, 0).save('map')

    p = Page().box(MID, 0, 0, 168, 68); bg = art('trainer_bg')
    for x, w, to in ((4, 56, 0), (62, 22, 56), (90, 12, 78), (108, 22, 90), (132, 56, 112)): p.cut(bg, x, 78, w, 82, to, 134)
    p.box(MID, 0, 216, 168, 8).save('podium')

    for name, tall in (('dows', FH), ('tall_dows', MAXH)):
        p = Page(h=tall); bg = art('dowsing_bg')
        for y in range(tall//2):
            k = y - tall//4; far = abs(k); p.cut(bg, 12, 85 + (k if far < 6 else (1 if k > 0 else -1)*(17 + (far - 6) % 11)), 168, 1, 0, y)
        p.save(name)
    Page().zoom(1.75, 0, 62).cut(art('stopwatch_bg'), 0, 8, 192, 32, 0, 8).save('stop')

    links = []
    for i, im in enumerate(rows(art('link_text'), range(4), 192, 160)):
        p = Page()
        if i == 2:
            p.cut(im, 40, 0, 112, 26, 28, 20)
            for k in range(4): p.cut(im, 4, 32 + 16*k, 120, 16, 8, 58 + 22*k)
        elif i == 0: p.cut(im, 40, 0, 112, 26, 28, 30).cut(im, 12, 54, 168, 24, 0, 84)
        else: p.cut(im, 12, 4, 168, 106, 0, 40)
        links.append(p.im)
    store_whole('link', links, split=True)

    for i, side in enumerate('lr'):  # the red buttons
        for look in range(3):
            im = Image.new('RGB', (168, 32), (8, 8, 8)); t = 7 if look else 4; box = lambda c, x, y, w, h: im.paste(hexa(c), (x, y, min(x + w, 168), 32 if h is None else y + h))
            box('ff738c' if look == 2 else 'ff424a', 2 if i else 0, t, 166, None); box('ce314a', 164 if i else 162, t, 4, None)
            if look < 2 and not i:
                for r in range(t, 32, 2): box('ff5a6b', 0, r, 46 - r//2, 2)
            import io; b = io.BytesIO(); im.save(b, 'PNG', optimize=True); pack_whole(b.getvalue(), f'btn_{side}{look}')

def enlarge(im, x, y):
    """im, drawn at (x, y) of the grid, as the band shows it: each pixel of the game becomes 1 or 2."""
    cols = [i for i in range(im.width) for _ in range(px(x+i+1) - px(x+i))]
    rows = [j for j in range(im.height) for _ in range(px(y+j+1) - px(y+j))]
    p, big = im.load(), Image.new('RGBA', (len(cols), len(rows)))
    big.putdata([p[i, j] for j in rows for i in cols]); return big
def union(boxes):
    b = [v for v in boxes if v]; return (min(v[0] for v in b), min(v[1] for v in b), max(v[2] for v in b), max(v[3] for v in b))

def put(name, frames, x, y, moves=None, each=None):
    """Saves the frames (for the place x, y of the grid). moves: 'x' or 'y' when the piece moves pixel by pixel on that axis;
    then there are 4 versions of each frame, because the scaling repeats every 4 ('xy': 16, only for small pieces). each: frames in each file (name0, name1...)."""
    steps = [(0, 0)] if not moves else [(p % 4 if 'x' in moves else 0, (p//4 if moves == 'xy' else p) if 'y' in moves else 0) for p in range(16 if moves == 'xy' else 4)]
    big = [enlarge(f, x + a, y + b) for a, b in steps for f in frames]
    l, t, r, b = union([f.getbbox() for f in big]); w, h, n = r - l, b - t, len(big)
    if each:
        for k in range(0, n, each):
            sheet = Image.new('RGBA', (w*each, h))
            for i, f in enumerate(big[k:k + each]): sheet.paste(f.crop((l, t, r, b)), (i*w, 0))
            save_art(sheet, f'{name}{k//each}'); table[f'{name}{k//each}'] = [l, t, w, h, each, each]
            q = union([f.getbbox() for f in frames]); put_wide(f'{name}{k//each}', frames[k:k + each], box=q); put_whole(f'{name}{k//each}', frames[k:k + each], q)
        return
    cols = min(MAXW//w, n); rows = -(-n//cols)
    if h*rows <= MAXH:
        sheet = Image.new('RGBA', (w*cols, h*rows))
        for i, f in enumerate(big): sheet.paste(f.crop((l, t, r, b)), (i % cols*w, i//cols*h))
        save_art(sheet, name); table[name] = [l, t, w, h, cols, n, *([len(frames), f'"{moves}"'] if moves else [])]
        put_wide(name, frames)
        put_whole(name, frames)
    else:  # they do not fit together: one file for each frame
        assert not moves; table[name] = []; put_wide(name, frames, True); put_whole(name, frames, split=True)
        for i, f in enumerate(big):
            q = f.getbbox(); save_art(f.crop(q), f'{name}{i}'); table[name].append([q[0], q[1], q[2] - q[0], q[3] - q[1]])

def cuts(im, ks, w, h, y=0): return [im.crop((k*w, y, k*w + w, y + h)) for k in ks]
def rows(im, js, w, h): return [im.crop((0, j*h, w, j*h + h)) for j in js]
def cell(w, h, color=None): return Image.new('RGBA', (w, h), color + (255,) if color else (0, 0, 0, 0))
def over(size, *parts):
    im = cell(*size)
    for p, at in parts: im.alpha_composite(p, at)
    return im
def dots(im, x, y, s, lines, colors):
    for r, row in enumerate(lines):
        for c, ch in enumerate(row):
            if ch in colors: im.paste(colors[ch] + (255,), (x + c*s, y + r*s, x + c*s + s, y + r*s + s))
def turned(lines, angle):
    """lines turned as the DS turns them (same as drawHand in the simulator), in a frame of side 2w with the center in the middle."""
    w, h, a = len(lines[0]), len(lines), (angle >> 4)*2*math.pi/4096; r = lambda v: math.floor(v + .5)
    s, c = r(math.sin(a)*4096), r(math.cos(a)*4096); ps, ns, pc = s//16, -s//16, c//16
    im, color = cell(2*w, 2*h), {'@': INK, '#': DARK, 'o': MID, 'L': LCD}
    for y in range(2*h):
        for x in range(2*w):
            v, u = ((ns*(x - w) + pc*(y - h)) >> 8) + h//2, ((pc*(x - w) + ps*(y - h)) >> 8) + w//2
            if 0 <= v < h and 0 <= u < w and lines[v][u] in color: im.putpixel((x, y), color[lines[v][u]] + (255,))
    return im
def mosaic_of(im, n):
    p = im.load(); at = lambda v: max((v + 16)//(n + 1)*(n + 1) - 16, 0); one = Image.new('RGBA', im.size)
    one.putdata([p[at(x), at(y)] for y in range(160) for x in range(192)]); return one
def flip(im, x=True): return im.transpose(Image.FLIP_LEFT_RIGHT if x else Image.FLIP_TOP_BOTTOM)

# casing and buttons do not change color: 2 band pixels for each one of the DS
def save_wide(im, name):
    import io
    im = turn(double(im)); b = io.BytesIO(); (im.convert('RGB') if im.getextrema()[3][0] == 255 else im).save(b, 'PNG', optimize=True); pack(b.getvalue(), name)
for c in ('pink', 'blue'): save(double(art(f'casing_{c}')), f'case_{c}'); save_wide(art(f'casing_wide_{c}'), f'case_{c}')
for i, side in enumerate('lr'):
    for look in range(3):
        save(double(art('buttons').crop((64*i, 32*look, 64*i + 64, 32*look + 32))), f'btn_{side}{look}')
        save_wide(art('buttons_wide').crop((32*look, 64*i, 32*look + 32, 64*i + 64)), f'btn_{side}{look}')

def everything():
    full = lambda name, file: put(name, [art(file)], 0, 0)
    put('num', cuts(art('digits'), range(10), 16, 32), 0, 0); put('inv', cuts(art('digits_inv'), range(10), 16, 32), 0, 0)

    # Digital Watch
    bits = {k: int(v, 2) for k, v in re.findall(r'(\w)=0b([01]+)', src)}
    digits = eval(re.search(r'const DIG=(\[.*?\]);', src, re.S).group(1), bits)
    for suf, bg, pal in (('', 'watch_bg', NORMAL), ('_lit', 'watch_bg_lit', LIT)):
        full('watch' + suf, bg); ims = []
        for lines in digits: ims.append(cell(32, 72)); dots(ims[-1], 0, 0, 8, [f'{b:04b}' for b in lines], {'1': pal[2]})
        put('dig' + suf, ims, 8, 40)

    # Calculator: the display in cells of 16x16 with background, and each key held down
    full('calc', 'calc_bg'); bg, im, keys = art('calc_bg'), art('calc_num'), {}
    put('calc_num', cuts(im, range(13), 16, 16), 24, 8); put('calc_op', cuts(im, (1, 0, 2, 3), 16, 16, 16), 8, 8)
    for a, b, x, y, w in re.findall(r"(?:'(.)'|\b([0-9C])):\[(\d+),(\d+),(\d+)\]", re.search(r'const KEYS=\{(.*?)\};', src, re.S).group(1)):
        x, y, w = int(x), int(y), int(w); im = keys[a or b] = cell(w, 32, LCD)
        im.paste(bg.crop((x, y, x + w, y + 24)), (0, 4)); im.paste(INK + (255,), (0, 28, w - 2, 30))
    put('key', [keys[k] for k in '123456789.+-*/'], 16, 32); put('key_wide', [keys[k] for k in 'C0='], 16, 32)

    full('memo', 'memo_bg'); put('memo_tool', cuts(art('memo_sprites'), range(4), 32, 80), 160, 0)
    full('pedo', 'pedometer_bg'); put('pedo_btn', cuts(art('pedometer_sprites'), range(2), 64, 64), 66, 80)
    full('counter', 'counter_bg'); put('count_btn', cuts(art('counter_sprites'), range(2), 64, 64), 66, 80)
    full('analog', 'analog_bg'); full('analog_lit', 'analog_bg_lit')
    full('coin', 'coin_bg'); put('coin_face', cuts(art('coin_sprites'), range(3), 64, 64), 64, 0, 'y')

    full('move', 'move_bg'); im, text = art('move_sprites'), art('move_text')
    put('move_btn', cuts(im, range(4), 24, 32), 0, 8); put('move_hit', cuts(im, [4], 24, 32), 16, 16)
    put('move_type', rows(text, range(19), 48, 16), 32, 104); put('move_text', rows(text, range(19, 25), 176, 16), 8, 136)

    full('cal', 'calendar_bg'); im = art('calendar_sprites')
    put('cal_month', cuts(im, range(12), 32, 16), 80, 0); days = []
    part = lambda n, sunday: im.crop((8*n, 32 if sunday else 16, 8*n + 8, 48 if sunday else 32))
    for sunday in (False, True):
        for d in range(1, 32): days.append(over((16, 16), *([(part(d//10, sunday), (0, 0))] if d > 9 else []), (part(d % 10, sunday), (8, 0))))
    put('cal_day', days, 16, 24); put('cal_mark', [im.crop((112, 16, 128, 32))], 16, 24); put('cal_today', [im.crop((128, 16, 160, 48))], 8, 16)

    full('roulette', 'roulette_bg')
    for i, y in enumerate((14, 60, 106)): put(f'roul_btn{i}', cuts(art('roulette_sprites'), (2*i, 2*i + 1), 40, 40), 151, y)
    w = len(HANDS['spinner'][0]); put('arrow', [turned(HANDS['spinner'], 512*k) for k in range(128)], 80 - w, 80 - w, each=4)

    full('timer', 'timer_bg'); im = art('timer_sprites'); arm = lambda x: im.crop((x, 0, x + 64, 64))  # frames: up, down
    put('timer_l', [over((72, 72), (arm(128), (0, 0))), over((72, 72), (arm(192), (8, 8)))], 0, 8)
    put('timer_r', [over((72, 72), (arm(0), (8, 0))), over((72, 72), (arm(64), (0, 8)))], 120, 8)
    put('timer_btn', [im.crop((k % 4*64, 64 + k//4*32, k % 4*64 + 64, 96 + k//4*32)) for k in range(6)], 0, 128)
    put('timer_arrow', [im.crop((128 + 16*f, y, 144 + 16*f, y + 16)) for y in (96, 112) for f in (0, 1)], 56, 64)

    full('color', 'color_bg'); put('color_at', [art('color_sprites')], 24, 116)

    full('match', 'matchup_bg'); f = cuts(art('matchup_sprites'), range(10), 96, 64)
    put('heart', f[:6], 48, -16); put('match_btn', f[6:8], 48, 100); put('fish', f[8:], -16, 40, 'x')
    # the creatures, doubled as in the game, two frames of each: 6 in a sheet. First the 12 that may turn, then those facing right
    # (the DS leaves a mirrored drawing one pixel to the right; dex says which ones never turn), then the others
    icons = [art('friends'), art('friends2')]; cells, plain = [], []
    def mon(n, mirror=False):
        for im in icons:
            i = double(im.crop((n % 32*32, n//32*32, n % 32*32 + 32, n//32*32 + 32)))
            plain.append(over((64, 64), (flip(i).crop((0, 0, 63, 64)), (1, 0))) if mirror and not dex[n-1][4] else i)
            cells.append(enlarge(plain[-1], 0, 0))
    for n in ORDER[:12]: mon(n)
    for n in ORDER[:12]: mon(n, n != EGG)
    for n in ORDER[12:]: mon(n)
    # the part of the 64 x 64 that has something in either frame: left, top, right, bottom
    for k in range(0, len(plain), 2):
        q = union([f.getbbox() for f in plain[k:k + 2]]); trims.append(q)
        for c in cells[k:k + 2]: # also after the scaling, which is not even
            b = c.getbbox(); assert b[0] >= math.floor(q[0]*1.75) and b[1] >= math.floor(q[1]*1.75) and b[2] <= math.ceil(q[2]*1.75) and b[3] <= math.ceil(q[3]*1.75), (k, b, q)
    for k in range(0, len(cells), 12):
        sheet = Image.new('RGBA', (336, 448))
        for i, c in enumerate(cells[k:k + 12]): sheet.paste(c, (i % 3*112, i//3*112))
        save_art(sheet, f'mon{k//12}'); table[f'mon{k//12}'] = [0, 0, 112, 112, 3, 12]
        put_wide(f'mon{k//12}', plain[k:k + 12] + [cell(64, 64)]*(12 - len(plain[k:k + 12])), box=(0, 0, 64, 64))
        put_whole(f'mon{k//12}', plain[k:k + 12] + [cell(64, 64)]*(12 - len(plain[k:k + 12])), (0, 0, 64, 64))

    # the mosaic of the DS (the screen in smaller and smaller squares), only of the background
    def mosaic(name, im, sizes):
        for n in range(1, sizes + 1): put(f'{name}{n}', [mosaic_of(im, n)], 0, 0)
    full('list', 'party_bg'); put('list_item', [art('party_item')], 68, 33)
    put('hearts', cuts(art('friend_hearts'), range(3), 72, 40), 0, 0); put('shadow', [art('friend_shadow')], 0, 0)
    full('care', 'daycare_bg'); mosaic('care', art('daycare_bg'), 10); put('care_num', cuts(art('daycare_num'), range(12), 16, 16), 24, 16)
    full('hist', 'history_bg');
    mark = art('map_marks'); im = over((192, 160), (art('berry_bg'), (0, 0)), *[(mark.crop((16, 0, 32, 16)), (6*x + 2, 6*y - 30)) for x, y in WORLD['berries']])
    put('berry', [im], 0, 0); mosaic('berry', im, 6); wholes(im, 6, 10)
    put('map_here', cuts(mark, [0], 16, 16), 0, 0, 'xy')
    full('podium', 'trainer_bg'); put('chain_num', cuts(art('trainer_num'), range(10), 8, 16), 124, 16)

    full('stop', 'stopwatch_bg'); put('stop_btn', cuts(art('stopwatch_button'), range(7), 80, 88), 56, 56)
    put('volt', cuts(art('stopwatch_sprites'), range(14), 160, 160), 16, 0)

    full('alarm', 'alarm_bg'); f = cuts(art('alarm_sprites'), range(7), 64, 64)
    put('alarm_eye_l', f[4:6], 8, 32); put('alarm_eye_r', [flip(i) for i in f[4:6]], 88, 32)
    put('alarm_ear_l', f[:2], 0, 0); put('alarm_ear_r', [flip(i) for i in f[:2]], 96, 0); put('alarm_switch', f[2:4], 144, 56)
    put('alarm_up', [f[6]], 24, 72); put('alarm_down', [flip(f[6], False)], 24, 116)

    full('map', 'map_bg'); f = cuts(art('map_sprites'), range(12), 32, 32)
    put('map_mark', f[:6], -16, -16, 'xy'); put('map_held', f[6:], -16, -16)

    full('dows', 'dowsing_bg'); f = cuts(art('dowsing_sprites'), range(17), 128, 128)
    put('dows_wave', f[:14], -64, -64); put('dows_item', f[14:], -64, -64, 'xy')

    put('link', rows(art('link_text'), range(4), 192, 160), 0, 0); put('link_num', cuts(art('link_num'), range(11), 8, 16), 0, 32, 'x')
    f = cuts(art('link_sprites'), range(9), 128, 48)
    put('link_dots', f[:6], 32, 110); put('link_mark', f[6:8], 32, 62); put('link_ds', f[8:], 32, 110)

    full('settings', 'settings_bg'); put('set_text', rows(art('settings_text'), range(10), 64, 16), 98, 44)
    put('set_btn', cuts(art('move_sprites'), range(4), 24, 32), 74, 36)

EGG = 494; TURN = [m['id'] for m in WORLD['team']] + [c['pair'][0] for c in WORLD['care']]  # those that may be seen facing right
assert len(set(TURN)) <= 12
ORDER = list(dict.fromkeys(TURN + [EGG] + [i for c in WORLD['care'] for i in (*c['pair'], c['baby'])] + WORLD['history'] + [i for a in WORLD['areas'] for i in a]))
everything()
version = hashlib.sha256(b''.join((out/f).read_bytes() for f in sorted(made)) + wide + whole).hexdigest()[:4]  # changes when the art changes

# ---- tables in Lua ----
lua = lambda v: '{ ' + ', '.join(lua(i) if isinstance(i, list) else str(i) for i in v) + ' }'
color = lambda pal: '{ ' + ', '.join('0x%02X%02X%02X' % c for c in pal) + ' }'
mons = ', '.join(f'[{n}] = {2*i + (24 if i > 11 else 0)}' for i, n in enumerate(ORDER))
team = ',\n'.join(f'    {{ id = {m["id"]}, sex = "{m["sex"]}", eggs = {lua(m["eggs"])}, friend = {m["friend"]}, item = {str(bool(m["item"])).lower()} }}' for m in WORLD['team'])
(out/'art.lua').write_text('''-- Made by images.py, do not edit.
local art = {}
-- colors: [theme][1 normal, 2 light on][1 screen, 2 light, 3 dark, 4 ink]
art.themes = {
%s
}
-- pictures, in band pixels: x and y from the place on the grid, width, height, columns of the sheet, frames;
-- then, for those that move one pixel at a time, frames of each of the 4 steps (16 with both axes) and the axis.
-- A list of lists has one file per frame.
art.at = {
%s
}
-- where each Pokemon is (6 in each picture mon0, mon1...; the next one is its second frame); the first 12
-- also come facing right, 24 further
art.mons = { %s }
art.trims = "%s" -- for every two of those, the part of the 64 x 64 that has something: left, top, right, bottom
art.party = { -- friend: how much they liked you at the start
%s
}
art.version = "%s"
return art
''' % (',\n'.join(f'    {{ {color(n)}, {color(l)} }}' for n, l in THEMES), ',\n'.join(f'    {k} = {lua(v)}' for k, v in table.items()), mons, ''.join('%02d%02d%02d%02d' % q for q in trims), team, version), encoding='utf-8', newline='\n')
assert set(wide_table) == set(table)
assert {n for n in table if not any(n + e in whole_table for e in SUFFIX.values())} == set(), 'missing from the full screen'
for name, about, data, places, files in (('wide', 'the screen lying down', wide, wide_table, wide_files), ('whole', 'the full screen; _l, _m, _s and _t are the ones that are\n-- not twice as large as in the game (see ui.lua)', whole, whole_table, whole_files)):
    (out/f'{name}.bin').write_bytes(data)
    (out/f'{name}.lua').write_text('''-- Made by images.py, do not edit: the pictures for %s.
return {
    -- as in art.lua, but no picture changes with the place; a seventh number is how many frames each file has, when there
    -- are several (name_0, name_1...)
    at = {
%s
    },
    files = { -- where each picture is in %s.bin, and its size
%s
    }
}
''' % (about, ',\n'.join(f'        {k} = {lua(v)}' for k, v in places.items()), name, ',\n'.join(f'        {k} = {{ {a}, {n} }}' for k, (a, n) in files.items())), encoding='utf-8', newline='\n')
fold = lambda v: ',\n'.join('        ' + ', '.join(str(i) for i in v[k:k+20]) for k in range(0, len(v), 20))
(out/'hands.lua').write_text('-- Made by images.py, do not edit: @ ink, # dark, o light, L screen, . transparent\nreturn {\n' + ',\n'.join(
    f'    {k} = {{\n' + (',\n'.join(f'        "{r}"' for r in v) if isinstance(v[0], str) else fold(v)) + '\n    }' for k, v in HANDS.items()) + '\n}\n', encoding='utf-8', newline='\n')

lines = lambda v, k=6: ',\n'.join('        ' + ', '.join(lua(i) for i in v[j:j+k]) for j in range(0, len(v), k))
(out/'journey.lua').write_text('''-- Made by images.py from world.js, do not edit.
return {
    history = %s, -- the last 12 Pokemon obtained, the oldest first
    care = { -- who is there, what hatches and its egg cycles
%s
    },
    growth = { %s }, level = %d, -- how each one gains levels, and the level it came with
    path = { -- the story of the game over the map of Sinnoh: x, y, steps, area (0: no grass)
%s
    },
    areas = { -- the 12 Pokemon of the grass, from the most common to the rarest
%s
    }
}
''' % (lua(WORLD['history']), ',\n'.join('        { pair = %s, sexes = { "%s", "%s" }, baby = %d, cycles = %d }' % (lua(c['pair']), *c['sexes'], c['baby'], c['cycles']) for c in WORLD['care']), ', '.join(f'[{k}] = {v}' for k, v in WORLD['growth'].items()), WORLD['level'], lines(WORLD['path']), lines(WORLD['areas'], 1)), encoding='utf-8', newline='\n')

for f in out.glob('*.png'):
    if f.name not in made: f.unlink()
print(len(whole_files), 'for the full screen,', len(whole)//1024, 'KB'); print(len(wide_files), 'lying down,', len(wide)//1024, 'KB;', [k for k, v in wide_table.items() if len(v) == 7], 'in several')
print(len(made), 'pictures,', sum((out/f).stat().st_size for f in made)//1024, 'KB;', len(table), 'drawings in each color')

# ---- what the band shows in its list of faces: the first app, standing up, at 21:18 ----
preview = art('casing_pink').resize((336, 480), Image.NEAREST); piece = lambda n: Image.open(out/f'{n}.png').convert('RGBA')
l, t, w, h = table['watch'][:4]; preview.paste(piece('watch'), (l, 100 + t)); digits = piece('dig'); l, t, w, h, cols, n = table['dig']
for x, d in zip((8, 48, 104, 144), (2, 1, 1, 8)): d = digits.crop((d % cols*w, d//cols*h, d % cols*w + w, d//cols*h + h)); preview.paste(d, (px(x) + l, 100 + px(40) + t), d)
for i, side in enumerate('lr'): preview.paste(piece(f'btn_{side}0'), (40 + 128*i, 416))
(root/'face/images').mkdir(exist_ok=True); preview.save(root/'face/images/preview_rgba.png')
