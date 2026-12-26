-- App 2, Calculator: screen and keys. The key works when the finger is lifted on it. Starts over when another app is chosen.
local ui = require("ui")
local calc = require("calc")
local app = { no = 2 }
local place = require("places")[2]
local KEYS = { -- x, y, width on the grid, 32 tall
    ["7"] = { 16, 32, 32 }, ["8"] = { 48, 32, 32 }, ["9"] = { 80, 32, 32 }, C = { 112, 32, 64 },
    ["4"] = { 16, 64, 32 }, ["5"] = { 48, 64, 32 }, ["6"] = { 80, 64, 32 }, ["+"] = { 112, 64, 32 }, ["-"] = { 144, 64, 32 },
    ["1"] = { 16, 96, 32 }, ["2"] = { 48, 96, 32 }, ["3"] = { 80, 96, 32 }, ["*"] = { 112, 96, 32 }, ["/"] = { 144, 96, 32 },
    ["0"] = { 16, 128, 64 }, ["."] = { 80, 128, 32 }, ["="] = { 112, 128, 64 }
}
place.grid = KEYS -- for the touches
-- place of each picture in its sheet
local function order(list) local t = {}; for i = 1, #list do t[list:sub(i, i)] = i - 1 end; return t end
local FACES, SIGNS, SMALL, WIDE = order("0123456789.-?"), order("+-*/"), order("123456789.+-*/"), order("C0=")
local display, operator, small, wide = {}, nil, nil, nil
local held, start
local FRESH = calc.text()
calc.restore(ui.load("calc", "")) -- goes on after a restart
local function store()
    local t = calc.text()
    if t == FRESH then t = "" end
    if t ~= ui.load("calc", "") then ui.save("calc", t) end
end

local function keyAt(x, y)
    for k, r in pairs(KEYS) do
        if x >= r[1] and x < r[1] + r[3] and y >= r[2] and y < r[2] + 32 then return k end
    end
end
function app.build(root)
    ui.back(root, "calc")
    operator = ui.sprite(root, 8, 8, "calc_op")
    for i = 1, 10 do display[i] = ui.sprite(root, 8 + 16 * i, 8, "calc_num") end
    ui.at(2, 2)
    small, wide = ui.sprite(root, 16, 32, "key"), ui.sprite(root, 16, 32, "key_wide") -- the key that is down
end
function app.leave() held, start = nil, nil end
function app.restart() calc.reset(); store() end
function app.down(x, y)
    held = keyAt(x, y)
    start = held
    if held then ui.vibrate("light") end
end
function app.move(x, y) if keyAt(x, y) ~= start then held, start = nil, nil end end
function app.up(ok)
    local k = held
    held, start = nil, nil
    if ok and k then calc.key(k); store() end
end
function app.draw()
    local op, text = calc.c.showOp, calc.c.show or ""
    operator:show(op)
    if op then operator:set(SIGNS[op]) end
    for i = 1, 10 do
        local ch = text:sub(i - 10 + #text, i - 10 + #text)
        local on = i > 10 - #text
        display[i]:show(on)
        if on then display[i]:set(FACES[ch]) end
    end
    small:show(held and SMALL[held])
    wide:show(held and WIDE[held])
    if held then
        local s = SMALL[held] and small or wide
        local at = (ui.whole and place.keys or KEYS)[held]
        s:move(at[1], at[2])
        s:set(SMALL[held] or WIDE[held])
    end
end
return app
