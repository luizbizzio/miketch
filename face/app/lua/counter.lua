-- App 11, Counter: 0000 to 9999. Counts when the finger is lifted inside the button; back to 0 when another app is chosen.
local ui = require("ui")
local app = { no = 11 }
local value = ui.load("counter", 0, 9999)
local held = false
local button, number

local function hit(x, y) return x >= 66 and x < 130 and y >= 84 and y < 140 end

function app.build(root)
    ui.back(root, "counter")
    button = ui.sprite(root, 66, 80, "count_btn")
    number = ui.number(root, 64, 32, 16, 4, "num")
end
function app.leave() held = false end
function app.restart() value = 0; ui.save("counter", value) end
function app.down(x, y)
    held = hit(x, y)
    if held then ui.vibrate("light") end
end
function app.move(x, y) if not hit(x, y) then held = false end end
function app.up(ok)
    if ok and held then value = (value + 1) % 10000; ui.save("counter", value) end
    held = false
end
function app.draw()
    button:set(held and 1 or 0)
    number:set(value)
end
return app
