-- App 23, Matchup Checker: how well two Pokémon of the party get along, with the rules of the day care.
-- On the band the party is fixed (art.lua). Back to the first pair when another app is chosen.
local ui = require("ui")
local mon = require("mon")
local party = require("art").party
local app = { no = 23 }
local NONE, DITTO = 15, 13 -- egg groups
local HEARTS = { { { 0, 64 } }, { { 0, 32 }, { 1, 32 } }, { { 0, 32 }, { 1, 32 }, { 2, 32 } }, { { 0, 32 }, { 1, 32 }, { 2, 32 }, { 3, 32 } }, {} } -- frame, ticks
for _, c in ipairs { 1, 4, 5, 4, 1, 4, 5, 4, 1, 4 } do table.insert(HEARTS[5], { c, 8 }) end
for _, c in ipairs { 3, 0, 3, 0 } do table.insert(HEARTS[5], { c, 16 }) end -- this one repeats: a perfect match
local SWIM = { -6, -11, -14, -16, -14, -11, -6, 0, 6, 11, 14, 16, 14, 11, 6, 0 }
local SCRIPT = { { "go", "wait", "flip", "back" }, { "go" }, { "go", "go" }, { "go", "go", "go", "wait", "happy", "wait" } }
local sub, left, right = "pick", ui.load("matchl", 1, #party), ui.load("matchr", 2, #party)
if left == right or left < 1 or right < 1 then left, right = 1, 2 end
local function store() ui.save("matchl", left); ui.save("matchr", right) end
local script, at, cmd, timer
local off, meter, n, look = 0, 0, 0, "face"
local buttons = require("buttons").new({ { 76, 112, 116, 152 }, { 8, 114, 56, 148 }, { 136, 114, 184, 148 } }, function() return sub == "pick" end)
local heart, fish, button, icons = nil, nil, nil, {}

local function match(a, b) -- 0 to 3 hearts; "traded" Pokémon come from another trainer, which helps (none in this party)
    local x, y, other = a.eggs, b.eggs, a.traded or b.traded
    if x[1] == NONE or y[1] == NONE or x[1] == DITTO and y[1] == DITTO then return 0 end
    if x[1] == DITTO or y[1] == DITTO then return other and 2 or 1 end
    if a.sex == b.sex or a.sex == "n" or b.sex == "n" then return 0 end
    if x[1] ~= y[1] and x[1] ~= y[2] and x[2] ~= y[1] and x[2] ~= y[2] then return 0 end
    return (a.id == b.id and 2 or 1) + (other and 1 or 0)
end
local function calm() off, meter, n, look = 0, 0, 0, "face" end -- the Luvdisc go back to their places
function app.build(root)
    ui.back(root, "match")
    heart = ui.sprite(root, 48, -16, "heart")
    ui.at(23, 2)
    fish = { ui.sprite(root, -16, 40, "fish"), ui.sprite(root, 112, 40, "fish", 1) }
    ui.at(23, 3)
    button = ui.sprite(root, 48, 100, "match_btn")
    ui.at(23, 4)
    icons[1] = mon.sprite(root, 0, 92, party[left].id, 0, true)
    ui.at(23, 5)
    icons[2] = mon.sprite(root, 128, 92, party[right].id)
end
function app.enter()
    sub, script = "pick", nil
    buttons:reset()
    calm()
end
function app.leave()
    script = nil
    buttons:reset()
end
function app.restart()
    left, right = 1, 2
    if ui.load("matchl", 0) > 0 then store() end
end
local function next()
    if cmd == "go" then ui.vibrate("medium") end -- one beat per heart, where the game plays its sound
    while true do
        cmd = script[at]
        at, timer = at + 1, 16
        if cmd == "flip" then look = "away"; ui.vibrate("light")
        elseif cmd == "happy" then look, meter, n = "happy", 4, 0; ui.vibrate("medium")
        else
            if not cmd then script = nil end
            return
        end
    end
end
local function step()
    local s = buttons.state
    if sub == "pick" and buttons.id == 1 and s == "touch" then
        buttons.state = nil
        sub = "press"
    elseif sub == "pick" and buttons.id > 1 and s == "tap" then
        buttons.state = nil
        local me, it = left, right
        if buttons.id == 3 then me, it = right, left end
        repeat me = me % #party + 1 until me ~= it
        if buttons.id == 3 then right = me else left = me end
        store()
        calm()
    elseif sub == "press" then
        if s == "drag" then sub = "pick"
        elseif s == "tap" then
            calm()
            meter = match(party[left], party[right])
            script, at, cmd, sub = SCRIPT[meter + 1], 1, nil, "show"
            next()
        end
    elseif sub == "show" then
        buttons:reset() -- a touch meanwhile does nothing
        if not script then sub = "pick" end
    end
end
function app.frame()
    n = n + 1
    if look == "happy" and n == 4 then ui.vibrate("medium") end -- second beat of a perfect match
    step()
    if script then
        if cmd == "wait" then
            if timer > 0 then timer = timer - 1 else next() end
        else
            off = off + (cmd == "go" and 1 or -1)
            timer = timer - 1
            if timer == 0 then next() end
        end
    end
    return sub ~= "pick" or meter == 4 or n < 70 -- the hearts take 64 frames
end
function app.down(x, y) buttons:down(x, y); step() end
function app.move(x, y) buttons:move(x, y) end
function app.up(ok) buttons:up(ok); step() end
function app.draw()
    local t, list, k = 2 * (n + 1), HEARTS[meter + 1], 1
    if meter == 4 then t = t % 144 end
    while k < #list and t >= list[k][2] do t = t - list[k][2]; k = k + 1 end
    heart:set(list[k][1])
    local wave = look == "happy" and SWIM[(n + 1) // 4 % 16 + 1] or 0
    local away = look == "away" and 1 or 0
    fish[1]:set(away); fish[1]:move(off + wave - 16, 40)
    fish[2]:set(1 - away); fish[2]:move(112 - off + wave, 40)
    button:set(sub == "press" and 1 or 0)
    mon.show(icons[1], party[left].id, 0, true)
    mon.show(icons[2], party[right].id)
end
return app
