-- The small pictures of the Pokémon, always in double size, as in the game. images.py says which ones there are.
local ui = require("ui")
local mons = require("art").mons
local mon = {}
mon.EGG = 494
local function find(id, frame, right) -- frame: 0 or 1; right: facing right (only those that need it can)
    local c = mons[id] + (frame or 0) + (right and 24 or 0)
    return "mon" .. c // 12, c % 12
end
function mon.show(sprite, ...) sprite:change(find(...)) end
function mon.sprite(parent, x, y, ...) return ui.sprite(parent, x, y, find(...)) end
return mon
