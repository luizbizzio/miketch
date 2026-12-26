"""Compares the screens of the band with those of the simulator. Usage: python tests/render.py <screens> | python tests/compare.py [horizontal|full]
vertical.txt, horizontal.txt and full.txt have the code (SHA-256 of the pixels) of each screen, read in the simulator with browser.js."""
import pathlib, sys
SIM = dict(l.split() for l in (pathlib.Path(__file__).parent/('horizontal.txt' if 'horizontal' in sys.argv else 'full.txt' if 'full' in sys.argv else 'vertical.txt')).read_text().splitlines())
got = dict(l.split() for l in sys.stdin if l.strip())
bad = [k for k, v in SIM.items() if got.get(k) != v]
print(f'{len(SIM) - len(bad)} of {len(SIM)} screens equal to the simulator', bad or '', '| not compared:', [k for k in got if k not in SIM])
sys.exit(bool(bad))
