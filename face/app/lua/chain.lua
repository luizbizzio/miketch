-- App 20, Trainer Counter: despite the name, the Poké Radar chain that is going on and the three longest ones.
-- The radar works by itself while you walk through grass (world.lua). On the podium are the first three of the party, not
-- the species of each chain as in the game (our choice). A touch makes one of them jump.
local ui = require("ui")
local mon = require("mon")
local world = require("world")
local party = require("art").party
local app = { no = 20 }
local STEP = require("places")[20].step
local PLACES = { { 48, -16, 124, 16 }, { 64, 32, 80, 120 }, { 128, 48, 144, 136 }, { 0, 56, 16, 144 } } -- icon, number: now, 1st, 2nd, 3rd
local icons, numbers, jump, n = {}, {}, nil, 0
function app.build(root)
    ui.back(root, "podium")
    for i, p in ipairs(PLACES) do ui.at(20, i + 1); numbers[i] = ui.number(root, p[3], p[4], 8, 3, "chain_num", 1) end
    ui.at(20, 1)
    for i = 4, 1, -1 do icons[i] = mon.sprite(root, PLACES[i][1], PLACES[i][2], party[math.max(i - 1, 1)].id) end
end
function app.enter() jump = nil end
function app.tap(x, y)
    if jump then return end
    for i = 2, 4 do
        local a, b = PLACES[i][1], PLACES[i][2]
        if x >= a + 8 and x < a + 56 and y >= b + 14 and y < b + 50 then
            jump, n = i, 0
            ui.vibrate("light")
            return
        end
    end
end
function app.frame()
    if not jump then return false end
    n = n + 1
    if n > 16 then jump = nil end
    return jump ~= nil
end
function app.draw()
    for i, p in ipairs(PLACES) do
        local id, count
        if i == 1 then id, count = world.chain() else id, count = party[i - 1].id, world.best[i - 1] end
        local on = id ~= 0
        icons[i]:show(on)
        numbers[i]:set(on and count)
        if on then
            local up = jump == i and math.floor(24 * math.sin(math.rad(11.25 * n))) or 0
            mon.show(icons[i], id, up > 0 and n // 10 or 0)
            local at = ui.whole and STEP[i] or p
            icons[i]:move(at[1], at[2] - up)
        end
    end
end
return app
