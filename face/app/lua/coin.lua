-- App 15, Coin Toss: same physics as the game, once per frame. Heads again when another app is chosen.
local ui = require("ui")
local app = { no = 15 }
local TURN = { 0, 1, 2, 1 }
local heads, spin, y, v = ui.load("tails", 0, 1) == 0, -1, 128, 0
local face
math.randomseed(os.time())

function app.build(root)
    ui.back(root, "coin")
    face = ui.sprite(root, 64, 96, "coin_face")
end
local function land(side) heads = side; ui.save("tails", side and 0 or 1) end
function app.leave() spin, y = -1, 128 end
function app.restart() land(true) end
function app.tap(x, ty)
    if spin >= 0 or (x - 96) ^ 2 + (ty - 128) ^ 2 >= 24 ^ 2 then return end
    land(math.random(0, 1) == 1)
    spin, y, v = 0, 128, -10.5
    ui.vibrate("light")
end
function app.frame()
    if spin < 0 then return false end
    spin = spin + 1
    y = y + v
    v = v + 0.6875
    if v > 0 and y >= 128 then
        ui.vibrate(v > 8 and "medium" or "light")
        v, y = v * -0.56, 128
        if v >= -2 then spin = -1 end
    end
    return true
end
function app.draw()
    face:set(spin < 0 and (heads and 0 or 2) or TURN[spin // 2 % 4 + 1])
    face:move(64, math.floor(y) - 32)
end
return app
