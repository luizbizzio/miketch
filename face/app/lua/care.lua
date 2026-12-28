-- App 9, Day-Care Checker: the pair in the day care, their levels, and the egg. A touch looks again.
-- What happens there is in world.lua: each step is one point of experience, and the egg hatches by itself.
local ui = require("ui")
local mon = require("mon")
local world = require("world")
local app = { no = 9 }
local back, icons, egg, levels, sexes = nil, {}, nil, {}, {}
local n, look, seen = 0, nil, {}
local function read()
    local care, egg = world.care()
    seen = { ids = care.pair, sexes = care.sexes, levels = { world.level(care.pair[1]), world.level(care.pair[2]) }, egg = egg }
end
function app.build(root)
    back = ui.back(root, "care")
    local pair = world.care().pair
    icons[1] = mon.sprite(root, 8, 80, pair[1], 0, true)
    ui.at(9, 2)
    icons[2] = mon.sprite(root, 120, 80, pair[2])
    ui.at(9, 3)
    egg = mon.sprite(root, 64, 88, mon.EGG)
    for side = 0, 1 do
        ui.at(9, side + 4)
        levels[side + 1] = ui.number(root, 104 * side + 24, 16, 16, 3, "care_num", 1)
        ui.at(9, side + 6)
        sexes[side + 1] = ui.sprite(root, 104 * side + 72, 16, "care_num")
    end
end
function app.enter() n, look = 0, nil; read() end
function app.tap()
    if look then return end
    look = 0
    ui.vibrate("light")
end
function app.pass() n = n + 1 end
function app.frame()
    app.pass()
    if look then
        look = look + 1
        if look == 1 then read() elseif look == 41 then look = nil end
    end
    return look and true or 10 - n % 10
end
function app.draw()
    local size = look and (look < 2 and 10 or 10 - (look - 1) // 4) or 0 -- the game's mosaic; the rest waits until it is small
    back:look("care" .. (size > 0 and size or ""))
    local on = size < 4
    egg:show(on and seen.egg)
    for i = 1, 2 do
        icons[i]:show(on)
        mon.show(icons[i], seen.ids[i], n // 10 % 2, i == 1)
        levels[i]:set(on and seen.levels[i])
        local s = seen.sexes[i]
        sexes[i]:show(on and (s == "m" or s == "f"))
        sexes[i]:set(s == "f" and 11 or 10)
    end
end
return app
