-- App 1, Digital Watch. The light is on while the finger is on the screen.
local ui = require("ui")
local clock = require("clock")
local app = { no = 1 }
local COLS = { 8, 48, 104, 144 }
local digits, bg = {}, nil
local lit = ""

function app.build(root)
    bg = ui.back(root, "watch")
    for i = 1, 4 do ui.at(1, i); digits[i] = ui.sprite(root, COLS[i], 40, "dig") end
end
function app.light(on) lit = on and "_lit" or "" end
function app.draw()
    bg:look("watch" .. lit)
    for i, n in ipairs { clock.h // 10, clock.h % 10, clock.m // 10, clock.m % 10 } do
        digits[i]:look("dig" .. lit)
        digits[i]:set(n)
        digits[i]:move(COLS[i], ui.whole and ui.bare and 48 or 40) -- between the top and the ground, which is lower then
    end
end
return app
