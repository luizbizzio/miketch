-- The little of the PNG format needed to write pictures on the band.
local png = { START = "\137PNG\r\n\26\n" }
local crcs
function png.big(n) return string.char(n >> 24 & 255, n >> 16 & 255, n >> 8 & 255, n & 255) end
function png.chunk(kind, body)
    if not crcs then
        crcs = {}
        for i = 0, 255 do
            local c = i
            for _ = 1, 8 do c = c & 1 == 1 and c >> 1 ~ 0xEDB88320 or c >> 1 end
            crcs[i] = c
        end
    end
    local text, crc, byte, t = kind .. body, 0xFFFFFFFF, string.byte, crcs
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
    return png.big(#body) .. text .. png.big(crc ~ 0xFFFFFFFF)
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
