-- App 5, Pokémon List: the party, how healthy it is and who holds an item. Touching one makes it jump; a touch elsewhere
-- reads the party again. Nobody battles on the band, so the bars are always full.
local ui = require("ui")
local mon = require("mon")
local party = require("art").party
local app = { no = 5 }
local seat = require("places")[5].seat
local icons = {}
local jump -- { slot, off, n, done }
local function place(i) return 16 + 96 * ((i - 1) % 2), 48 * ((i - 1) // 2) - 12 end
local function find(x, y)
    for i = 1, #party do
        local a, b = place(i)
        if x >= a + 8 and x < a + 56 and y >= b + 24 and y < b + 56 then return i end -- the game's, wider for a finger
    end
end
function app.build(root)
    ui.back(root, "list")
    for i, p in ipairs(party) do
        local x, y = place(i)
        ui.at(5, 1)
        icons[i] = mon.sprite(root, x, y, p.id)
        ui.at(5, 2)
        if p.item then ui.sprite(root, x + 52, y + 45, "list_item") end
    end
end
function app.enter() jump = nil end
function app.tap(x, y)
    local i = find(x, y)
    if i and not jump then jump = { slot = i, off = 2, n = 0, done = 0 } end
    ui.vibrate("light")
end
function app.frame()
    if not jump then return false end
    if jump.done == 8 then jump = nil; return false end
    if jump.n == 0 then
        jump.shown, jump.off, jump.n = jump.off, -jump.off, 1
        jump.done = math.min(jump.done + 1, 8)
    else jump.n = jump.n - 1 end
    return true
end
function app.draw()
    for i, icon in ipairs(icons) do
        local x, y = (ui.whole and seat or place)(i)
        icon:move(x, y + (jump and jump.slot == i and jump.shown or 0))
    end
end
return app
