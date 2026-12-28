-- The small pictures of the Pokémon, always in double size, as in the game. images.py says which ones there are.
local ui = require("ui")
local art = require("art")
local mon = {}
mon.EGG = 494
local found = {} -- for each picture: its sheet, its place there, and the part of it that has something
local function find(id, frame, right) -- frame: 0 or 1; right: facing right (only those that need it can)
    local c = art.mons[id] + (frame or 0) + (right and 24 or 0)
    local f = found[c]
    if not f then
        local k, trim = c // 2, { size = 64 } -- the same for both frames
        for i = 1, 4 do trim[i] = tonumber(art.trims:sub(8 * k + 2 * i - 1, 8 * k + 2 * i)) end
        found[2 * k] = { "mon" .. c // 12, 2 * k % 12, trim }
        found[2 * k + 1] = { "mon" .. c // 12, 2 * k % 12 + 1, trim }
        f = found[c]
    end
    return f[1], f[2], f[3]
end
function mon.show(sprite, ...) sprite:change(find(...)) end
function mon.sprite(parent, x, y, ...)
    local name, cell, trim = find(...)
    return ui.sprite(parent, x, y, name, cell, false, trim)
end
return mon
