-- The little of the PNG format needed to write pictures on the band.
local png = { START = "\137PNG\r\n\26\n" }
local crcs
function png.big(n) return string.char(n >> 24 & 255, n >> 16 & 255, n >> 8 & 255, n & 255) end
function png.crc(crc, text) -- goes on from crc
    if not crcs then
        crcs = {}
        for i = 0, 255 do
            local c = i
            for _ = 1, 8 do c = c & 1 == 1 and c >> 1 ~ 0xEDB88320 or c >> 1 end
            crcs[i] = c
        end
    end
    local byte, t = string.byte, crcs
    local n = #text
    for i = 1, n - 7, 8 do -- eight at a time, there is a lot to go through
        local a, b, c, d, e, f, g, h = byte(text, i, i + 7)
        crc = t[(crc ~ a) & 255] ~ crc >> 8
        crc = t[(crc ~ b) & 255] ~ crc >> 8
        crc = t[(crc ~ c) & 255] ~ crc >> 8
        crc = t[(crc ~ d) & 255] ~ crc >> 8
        crc = t[(crc ~ e) & 255] ~ crc >> 8
        crc = t[(crc ~ f) & 255] ~ crc >> 8
        crc = t[(crc ~ g) & 255] ~ crc >> 8
        crc = t[(crc ~ h) & 255] ~ crc >> 8
    end
    for i = n - n % 8 + 1, n do crc = t[(crc ~ byte(text, i)) & 255] ~ crc >> 8 end
    return crc
end
function png.chunk(kind, body)
    return png.big(#body) .. kind .. body .. png.big(png.crc(0xFFFFFFFF, kind .. body) ~ 0xFFFFFFFF)
end
-- The same, for a body made of blocks { text, its png.crc from 0 } with something short before and after. The CRC of a text is
-- the one of so many zeros, which goes four bits at a time through a small table, mixed with that of the text from 0.
local zeros = {} -- by length: 8 lists of 16
local function skip(n)
    local t = {}
    local none = ("\0"):rep(n)
    for i = 0, 7 do
        local list = { [0] = 0 }
        for bit = 0, 3 do
            local one = png.crc(1 << 4 * i + bit, none)
            for v = 0, (1 << bit) - 1 do list[(1 << bit) + v] = list[v] ~ one end
        end
        t[i + 1] = list
    end
    zeros[n] = t
    return t
end
function png.blocks(kind, before, blocks, after)
    local crc, texts = png.crc(0xFFFFFFFF, kind .. before), {}
    for i, block in ipairs(blocks) do
        local text = block[1]
        local t = zeros[#text] or skip(#text)
        texts[i] = text
        crc = t[1][crc & 15] ~ t[2][crc >> 4 & 15] ~ t[3][crc >> 8 & 15] ~ t[4][crc >> 12 & 15]
            ~ t[5][crc >> 16 & 15] ~ t[6][crc >> 20 & 15] ~ t[7][crc >> 24 & 15] ~ t[8][crc >> 28] ~ block[2]
    end
    local body = before .. table.concat(texts) .. after
    return png.big(#body) .. kind .. body .. png.big(png.crc(crc, after) ~ 0xFFFFFFFF)
end
function png.palette(colors)
    local t = {}
    for i, c in ipairs(colors) do t[i] = string.char(c >> 16 & 255, c >> 8 & 255, c & 255) end
    return png.chunk("PLTE", table.concat(t))
end
-- The same picture with other colors. Those of the game keep the palette right after the header (images.py):
-- nothing, screen, light, dark, ink.
function png.recolor(text, colors)
    local first = #png.START + 25
    assert(text:sub(first + 1, first + 8) == "\0\0\0\15PLTE", "no palette")
    return text:sub(1, first) .. png.palette { 0, table.unpack(colors) } .. text:sub(first + 28)
end
return png
