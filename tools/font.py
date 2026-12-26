# Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
# https://github.com/luizbizzio/miketch
"""Makes the web font of the page (simulator/miketch.woff) from letters.py. Usage: pip install fonttools, then python tools/font.py"""
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
import pathlib
from letters import FONT
OUT = pathlib.Path(__file__).resolve().parent.parent/'simulator'
S = 100  # one pixel; 8 of them make the size of the font, so 16px, 24px, 32px... fall on whole pixels
def glyph(cols, bold):
    pen = TTGlyphPen(None)
    for x, col in enumerate(cols):
        y = 0
        while y < 8:
            if col >> y & 1:
                n = 1
                while col >> (y + n) & 1: n += 1
                a, b, c, d = x*S, (7 - y - n)*S, (x + 1 + bold)*S, (7 - y)*S; pen.moveTo((a, b)); pen.lineTo((a, d)); pen.lineTo((c, d)); pen.lineTo((c, b)); pen.closePath(); y += n
            else: y += 1
    return pen.glyph(), ((len(cols) + 1 + bold)*S, 0)
names = {c: f'u{ord(c):04X}' for c in FONT}
for bold, file in ((0, 'miketch.woff'), (1, 'miketch-bold.woff')):
    made = {names[c]: glyph(cols, bold) for c, cols in FONT.items()}; made['.notdef'] = glyph(b'\x7f\x41\x41\x41\x7f', bold)
    f = FontBuilder(8*S, isTTF=True); f.setupGlyphOrder(['.notdef', *names.values()]); f.setupCharacterMap({ord(c): n for c, n in names.items()}); f.setupGlyf({n: g for n, (g, _) in made.items()})
    f.setupHorizontalMetrics({n: m for n, (_, m) in made.items()}); f.setupHorizontalHeader(ascent=7*S, descent=-S); f.setupNameTable({'familyName': 'Miketch', 'styleName': 'Bold' if bold else 'Regular'})
    f.setupOS2(sTypoAscender=7*S, sTypoDescender=-S, usWinAscent=7*S, usWinDescent=S, sxHeight=5*S, sCapHeight=7*S, usWeightClass=700 if bold else 400); f.setupPost(); f.font.flavor = 'woff'; f.save(OUT/file)
