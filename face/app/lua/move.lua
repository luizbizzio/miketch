-- App 16, Move Tester: how well a type of move works against one or two types. Starts over when another app is chosen.
local ui = require("ui")
local app = { no = 16 }
-- the game's chart: + 2x, - half, 0 no effect; lines attack, columns defend, in the game's order of types
local CHART = {}
for line in ([[.....-.0-......... +.--.+-0+.....-+.+ .+...-+.-...+-.... ...---.-0...+..... ..0+.+-.+.+.-+.... .-+.-.+.-.+....+..
    .---...--.-.+.+..+ 0......+-.....+..- .....+..-.--.-.+.. .................. .....-+.+.--+..+-. ....++....+--...-. ..--++-.-.-+-...-.
    ..+.0......+--..-. .+.+....-.....-..0 ..+.+...-.--+..-+. ........-.......+. .-.....+-.....+..-]]):gmatch("%S+") do CHART[#CHART + 1] = line end
local ORDER, NONE = { 0, 10, 11, 13, 12, 15, 1, 3, 4, 2, 14, 6, 5, 7, 16, 17, 8 }, 18 -- order in this app
local KEYS = { "moveatk", "movedef", "moveduo" }
local FIRST = { 0, 0, NONE }
local now = { ui.load(KEYS[1], 0, 17), ui.load(KEYS[2], 0, 17), ui.load(KEYS[3], NONE, NONE) }
local RECTS = { { 0, 96, 24, 128 }, { 88, 96, 112, 128 }, { 80, 8, 104, 40 }, { 168, 8, 192, 40 }, { 80, 40, 104, 72 }, { 168, 40, 192, 72 } }
local buttons = require("buttons").new(RECTS)
local arrows, types, hits, text = {}, {}, {}, nil

local function power() -- number of "!"
    local function value(t) return ({ ["+"] = 1, ["-"] = -1, ["0"] = -10 })[CHART[now[1] + 1]:sub(t + 1, t + 1)] or 0 end
    local a, b = value(now[2]), now[3] == NONE and 0 or value(now[3])
    if a == -10 or b == -10 then return 0 end
    return 3 + a + (now[3] == now[2] and 0 or b)
end
local function next(t, d, none)
    local n, i = #ORDER, nil
    for k, v in ipairs(ORDER) do if v == t then i = k - 1 end end
    if not i then return ORDER[d > 0 and 1 or n] end
    if none and (i + d < 0 or i + d >= n) then return NONE end
    return ORDER[(i + d) % n + 1]
end
function app.build(root)
    ui.back(root, "move")
    text = ui.sprite(root, 8, 136, "move_text")
    types[1] = ui.sprite(root, 32, 104, "move_type")
    ui.at(16, 2)
    types[2], types[3] = ui.sprite(root, 112, 16, "move_type"), ui.sprite(root, 112, 48, "move_type")
    for i, r in ipairs(RECTS) do ui.at(16, i < 3 and 1 or 2); arrows[i] = ui.sprite(root, r[1], r[2], "move_btn", i % 2 == 0 and 2 or 0) end
    ui.at(16, 3)
    for i = 1, 5 do hits[i] = ui.sprite(root, 8 + 8 * i, 16, "move_hit") end
end
function app.leave() buttons:reset() end
function app.restart()
    for i, v in ipairs(FIRST) do now[i] = v; ui.save(KEYS[i], v) end
end
function app.down(x, y) buttons:down(x, y) end
function app.move(x, y) buttons:move(x, y) end
function app.up(ok)
    buttons:up(ok)
    if buttons.state == "tap" then
        local k = (buttons.id + 1) // 2
        now[k] = next(now[k], buttons.id % 2 == 0 and 1 or -1, k == 3)
        ui.save(KEYS[k], now[k])
    end
    buttons.state = nil
end
function app.draw()
    local n = power()
    for i = 1, 3 do types[i]:set(now[i]) end
    text:set(n)
    for i, s in ipairs(arrows) do s:set((i % 2 == 0 and 2 or 0) + (buttons.held == i and 1 or 0)) end
    for i, s in ipairs(hits) do s:show(i <= n) end
end
return app
