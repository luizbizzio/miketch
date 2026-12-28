-- App 24, Stopwatch. look is the Voltorb: 0 idle, 1 pressed, 2 running, 3 held (blinks), 4 about to blow (blinks
-- faster), 5 exploding, 6 after the reset.
local ui = require("ui")
local clock = require("clock")
local app = { no = 24 }
local BLINK = { 3, 4, 2 }
local since = ui.load("swrun", 0) == 1 and clock.load("swsince") or nil -- goes on after a restart
local running, total = since ~= nil, ui.load("swtotal", 0) / 100
local look, n = 0, 0
local touch, was, held = false, nil, 0 -- was: total and since, if it was running
local button, volt, digits = nil, nil, {}

local function time() return running and total + math.max(clock.now() - since, 0) or total end
local function hundredths() return math.floor(time() * 100 + 0.0001) end -- 0.29 * 100 is a little less than 29
local function store()
    ui.save("swrun", running and 1 or 0)
    ui.save("swtotal", math.floor(total * 100 + 0.5))
    if running then clock.save("swsince", since) end
end
local function pause() total = hundredths() / 100; running = false; store() end
local function to(q) look, n = q, 0 end
local function hit(x, y) return (x - 96) ^ 2 + (y - 96) ^ 2 < 39 ^ 2 end

function app.build(root)
    ui.back(root, "stop")
    button = ui.sprite(root, 56, 56, "stop_btn")
    volt = ui.sprite(root, 16, 0, "volt")
    ui.at(24, 2)
    for i = 1, 4 do
        digits[2 * i - 1] = ui.sprite(root, 48 * i - 40, 8, "num")
        digits[2 * i] = ui.sprite(root, 48 * i - 24, 8, "num")
    end
end
function app.enter() to(running and 2 or 0) end
function app.leave() touch = false; to(0); ui.silence() end
function app.down(x, y)
    if look > 3 or not hit(x, y) then return end
    touch, held, was = true, 0, running and { total, since } or nil
    if running then pause() end
    to(1)
    ui.vibrate("light")
end
function app.up(ok)
    if not touch then return end
    touch = false
    if ok == (was ~= nil) then to(0) return end -- stopped, or not started after all
    if ok then since = clock.now() else total, since = was[1], was[2] end -- a swipe does not stop it
    running = true
    store()
    to(2)
end
function app.move(x, y) if touch and not hit(x, y) then app.up(false) end end
function app.pass() n = n + 1 end
function app.frame()
    app.pass()
    if touch then
        held = held + 1
        if held == 15 then to(3) elseif held == 75 then touch = false; to(4) end
    elseif look == 4 and n >= 90 then to(5); ui.vibrate("medium")
    elseif look == 5 and n >= 60 then running, total = false, 0; store(); to(6)
    elseif look == 6 and n >= 80 then to(0) end
    return look > 0 or running or 30 -- the frames are what gives the hundredths: see clock.lua
end
function app.draw()
    local q = look
    button:set(q == 1 and 1 or q == 3 and BLINK[n // 7 % 3 + 1] or q == 4 and BLINK[n // 4 % 3 + 1]
        or q == 5 and 5 + (n + 1) // 3 % 2 or q == 6 and 6 or 0)
    local k = q == 1 and 1 or q == 2 and 2 + n // 2 % 2 or q == 3 and 4 or q == 4 and 5 + n // 4 % 3
        or q == 5 and 10 + n // 3 % 4 or q == 6 and 8 + n // 10 % 2 or nil
    volt:show(k)
    if k then volt:set(k) end
    local t = hundredths()
    for i, v in ipairs { t // 360000 % 24, t // 6000 % 60, t // 100 % 60, t % 100 } do
        digits[2 * i - 1]:set(v // 10)
        digits[2 * i]:set(v % 10)
    end
end
return app
