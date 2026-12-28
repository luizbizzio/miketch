# Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
# https://github.com/luizbizzio/miketch
"""The Lua files as they go to the band: without comments and spaces, which it would read again each time the face opens.
Every line stays in its place, so the errors still say the right one. main.lua, with the license, stays as it is.
Usage: python tools/slim.py <folder to write them to>   (tests/slim.js checks that they are still the same program)"""
import pathlib, re, sys
LUA = pathlib.Path(__file__).resolve().parent.parent/'face/app/lua'
TOKEN = re.compile(r'''--\[(=*)\[.*?\]\1\]|--[^\n]*|\[(=*)\[.*?\]\2\]|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*\'''', re.S)

def slim(text):
    kept = []  # what may not be touched
    def token(m):
        if m[0].startswith('--'): return '\n'*m[0].count('\n') or ' '
        kept.append(m[0]); return f'\0{len(kept) - 1}\0'
    text = TOKEN.sub(token, text)
    text = re.sub(r'[ \t]+', ' ', text)
    text = re.sub(r' ?([,(){}=;+*/<>\n]) ?', r'\1', text)
    return re.sub('\0(\\d+)\0', lambda m: kept[int(m[1])], text).rstrip('\n') + '\n'

def write(folder):
    for f in sorted(LUA.glob('*.lua')):
        text = f.read_text(encoding='utf-8')
        (pathlib.Path(folder)/f.name).write_text(text if f.name == 'main.lua' else slim(text), encoding='utf-8', newline='\n')

if __name__ == '__main__': write(sys.argv[1])
