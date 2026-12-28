# Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
# https://github.com/luizbizzio/miketch
"""Makes the pictures of the README (docs/), and the ones that show the site elsewhere (share.png, icon.png), from the screens saved by shots.js.
Usage: python tools/pictures.py <folder of the screens>"""
import pathlib, re, sys
from PIL import Image, ImageDraw
from letters import FONT, wide
root = pathlib.Path(__file__).resolve().parent.parent; DOCS = root/'docs'; DOCS.mkdir(exist_ok=True)
sys.path.insert(0, str(root/'tests')); from render import S, draw
screen = lambda n: draw(S/f'{n}.tsv')

PINK, BLUE, INK, CARD = '#ff7e98', '#60a0ec', '#2c1a1e', '#fff6e8'
PALE = {PINK: '#ffd3da', BLUE: '#cfe3fc'}
BIG = 4  # corners are drawn this much larger, and then made smaller, to be smooth

def rounded(size, r):
    m = Image.new('L', (size[0]*BIG, size[1]*BIG)); ImageDraw.Draw(m).rounded_rectangle((0, 0, m.width - 1, m.height - 1), r*BIG, fill=255); return m.resize(size, Image.LANCZOS)
def write(im, t, x, y, s=2, c=INK, bold=0, center=False):
    d = ImageDraw.Draw(im)
    if center: x -= s*wide(t, bold)//2
    for ch in t:
        for i, col in enumerate(FONT[ch]):
            for r in range(8):
                if col >> r & 1: d.rectangle((x + s*i, y + s*r, x + s*(i + 1 + bold) - 1, y + s*(r + 1) - 1), fill=c)
        x += s*(len(FONT[ch]) + 1 + bold)
def band(im, face, x, y, strap, before, after, scale=1):  # the face on its band; before and after: how much of the strap is seen
    if scale != 1: face = face.resize((int(face.width*scale), int(face.height*scale)), Image.LANCZOS)
    w, h = face.size; e = int(16*scale); flat = w > h; d = ImageDraw.Draw(im); n = int(34*scale)
    if flat: d.rectangle((x - before, y + n, x + w + after, y + h - n), fill=strap)
    else: d.rectangle((x + n, y - before, x + w - n, y + h + after), fill=strap)
    body = (w + 2*e, h + 2*e); im.paste(INK, (x - e, y - e), rounded(body, int(66*scale))); im.paste(face, (x, y), rounded((w, h), int(50*scale)))
def cut(im, r=36): im.putalpha(rounded(im.size, r)); return im
def save(im, name): im.save(DOCS/name, optimize=True); print(name, im.size, (DOCS/name).stat().st_size//1024, 'KB')

def hero():
    im = Image.new('RGB', (1280, 640), PINK); d = ImageDraw.Draw(im); d.polygon((800, 0, 1280, 0, 1280, 640, 620, 640), fill=BLUE)
    write(im, 'Miketch', 60, 220, 9, bold=1); write(im, 'The Pokétch, on a real watch', 62, 330, 2); write(im, '25 apps. Band 9 Pro and 10 Pro.', 62, 360, 2)
    band(im, screen('vertical_pink_watch'), 520, 80, '#c9405f', 90, 90); band(im, screen('horizontal_blue_party'), 906, 202, '#2f6db8', 0, 99, .7)
    im.save(root/'simulator/share.png', optimize=True) # what a link to the site shows
    save(cut(im), 'hero.png')
def icon():  # icon.svg, for who does not take that format
    im = Image.new('RGB', (180, 180), CARD); d = ImageDraw.Draw(im)
    for color, path in re.findall(r'fill="(#\w+)" d="([^"]+)', (root/'simulator/icon.svg').read_text()):
        for box in re.findall(r'M(\d+) (\d+)h(\d+)v(\d+)', path):
            x, y, w, h = (int(v)*10 for v in box); d.rectangle((x + 10, y + 10, x + w + 9, y + h + 9), fill=color)
    im.save(root/'simulator/icon.png', optimize=True)
def panels(name, shots, height, labels):
    n = len(shots); w, g = (1280 - 20*(n - 1))//n, 20; im = Image.new('RGBA', (1280, height), (0, 0, 0, 0))
    for i, (shot, color, label) in enumerate(zip(shots, *labels)):
        p = Image.new('RGB', (w, height), PALE[color]); face = screen(shot); s = min(1, (w - 60)/face.width); fw, fh = int(face.width*s), int(face.height*s); y = (height - 60 - fh)//2
        band(p, face, (w - fw)//2, y, color, 999, height - 72 - y - fh if fw < fh else 999, s); d = ImageDraw.Draw(p); d.rectangle((0, height - 72, w, height), fill=CARD); write(p, label, w//2, height - 48, 3, bold=1, center=True)
        im.paste(p, (i*(w + g), 0), rounded(p.size, 32))
    save(im, name)
NAMES = dict(watch='Digital Watch', calc='Calculator', memo='Memo Pad', pedo='Pedometer', party='Pokémon List', friends='Friendship Checker', dowsing='Dowsing Machine', berries='Berry Searcher', care='Day Care', history='Pokémon History', counter='Counter', analog='Analog Watch', map='Marking Map',
    link='Link Searcher', coin='Coin Toss', move='Move Tester', calendar='Calendar', dots='Dot Artist', roulette='Roulette', podium='Trainer Counter', timer='Kitchen Timer', color='Color Changer', matchup='Matchup Checker', stopwatch='Stopwatch', alarm='Alarm Clock')
def grid(name, cells, cols, bg, scale=.5):  # whole bands
    w, h = (int(v*scale) for v in screen(cells[0][0]).size); W, H, top = max(248, w + 28), h + (70 if cells[0][1] else 40), 26; rows = -(-len(cells)//cols); im = Image.new('RGB', (20 + W*cols, 10 + H*rows), bg)
    for i, (shot, label) in enumerate(cells):
        x, y = 10 + i % cols*W + (W - w)//2, top + i//cols*H; band(im, screen(shot), x, y, bg, 0, 0, scale)
        if label: write(im, label, x + w//2, y + h + 18, 2, center=True)
    save(cut(im), name)
hero(); icon()
panels('screens.png', ['vertical_pink_watch', 'horizontal_pink_analog', 'full_pink_watch'], 660, ([PINK]*3, ['Vertical', 'Horizontal', 'Full']))
panels('buttons.png', ['shown_timer', 'bare_timer'], 660, ([PINK]*2, ['Buttons: Show', 'Buttons: Hide']))
panels('cases.png', ['vertical_pink_counter', 'vertical_blue_counter'], 660, ([PINK, BLUE], ['Pink', 'Blue']))
panels('cases_wide.png', ['horizontal_pink_matchup', 'horizontal_blue_matchup'], 480, ([PINK, BLUE], ['Pink', 'Blue']))
for name, mode in (('apps.png', 'vertical'), ('apps_horizontal.png', 'horizontal'), ('apps_full.png', 'full')): grid(name, [(f'{mode}_pink_{n}', t) for n, t in NAMES.items()], 5, CARD)
grid('colors.png', [(f'theme_{i}', '') for i in range(8)], 4, CARD)
