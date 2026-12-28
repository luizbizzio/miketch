-- App 25, Alarm Clock. Rings during the whole minute, in any app and in the dark, while this face is the one in use.
-- Unlike the game, a touch on the screen hushes it and leaves it on for the next day.
local ui = require("ui")
local clock = require("clock")
local alerts = require("alerts")
local app = { no = 25 }
local on, at = ui.load("alarm", 0) == 1, { h = ui.load("alarmh", 0) % 24, m = ui.load("alarmm", 0) % 60 }
local n, arrow = 0, nil
local flip -- what the switch will say when the finger is lifted
local hushed = false
local eyes, ears, switch, arrows, digits = {}, {}, nil, {}, {}

local function store()
    ui.save("alarm", on and 1 or 0); ui.save("alarmh", at.h); ui.save("alarmm", at.m)
end
local polled -- one look for each second is enough until it rings
function app.poll(dark)
    local t = os.time()
    if t == polled and not app.ringing then return end
    polled = t
    local r = on and clock.minute() == at.h * 60 + at.m
    if not r then hushed = false elseif hushed then r = false end
    if r ~= (app.ringing or false) then
        app.ringing, n = r, -1
        if r then alerts.front(app) else ui.silence() end
    end
    if r and dark then ui.vibrate("strong") end
end
function app.start() polled = nil; alerts.wait(app, on) end
function app.due() return (at.h * 60 + at.m - clock.minute() - 1) % 1440 * 60 end -- seconds until it rings, or less
function app.hush() -- also from miketch.lua, for a touch in another app
    hushed, app.ringing, n = true, false, 0
    ui.silence()
    ui.vibrate("light")
end
function app.beat()
    n = n + 1
    if n % 15 == 0 then ui.vibrate("strong") end
end
function app.build(root)
    ui.back(root, "alarm")
    eyes = { ui.sprite(root, 8, 32, "alarm_eye_l"), ui.sprite(root, 88, 32, "alarm_eye_r") }
    ears = { ui.sprite(root, 0, 0, "alarm_ear_l"), ui.sprite(root, 96, 0, "alarm_ear_r") }
    switch = ui.sprite(root, 144, 56, "alarm_switch")
    for i, x in ipairs { 24, 72 } do
        arrows[2 * i - 1], arrows[2 * i] = ui.sprite(root, x, 72, "alarm_up"), ui.sprite(root, x, 116, "alarm_down")
    end
    for i, x in ipairs { 40, 56, 88, 104 } do digits[i] = ui.sprite(root, x, 112, "num") end
end
function app.leave() arrow, flip, n = nil, nil, 0; ui.silence() end
local function arrowAt(x, y) -- hit areas are larger than the drawn arrows
    if on or y < 84 or y >= 160 or x < 36 or x >= 132 then return nil end
    return { k = x < 84 and "h" or "m", d = y < 128 and 1 or -1 }
end
local function step()
    at[arrow.k] = (at[arrow.k] + arrow.d) % (arrow.k == "h" and 24 or 60)
    store()
    ui.vibrate("light")
end
function app.down(x, y)
    if app.ringing then app.hush() end
    if x >= 160 then
        if y >= 56 and y < 88 then flip = true elseif y >= 88 and y < 120 then flip = false end
        return
    end
    arrow = arrowAt(x, y)
    if arrow then arrow.wait = 12 end
end
function app.move(x, y)
    if not arrow then return end
    local a = arrowAt(x, y)
    if not a or a.k ~= arrow.k or a.d ~= arrow.d then arrow = nil end
end
function app.up(ok)
    if ok and flip ~= nil and flip ~= on then
        on, n, hushed = flip, 0, false
        store()
        app.start()
        if not on then app.ringing = false; ui.silence() end
        ui.vibrate("light")
    elseif ok and arrow and not arrow.going then step() end
    arrow, flip = nil, nil
end
function app.pass() n = n + 1 end
function app.frame()
    if not app.ringing then app.pass() end
    if arrow then
        arrow.wait = arrow.wait - 1
        if arrow.wait <= 0 then step(); arrow.wait, arrow.going = 4, true end
    end
    if not on and not app.ringing and not arrow then return 15 - math.max(n, 0) % 15 end
    return app.ringing or not on
end
function app.draw()
    local r, k = app.ringing, math.max(n, 0)
    eyes[1]:set(r and 0 or 1)
    eyes[2]:set((r or not on) and 0 or 1) -- awake while ringing, one eye open while editing
    for _, s in ipairs(ears) do s:set(r and k // 2 % 2 or 0) end
    switch:set(on and 1 or 0)
    for _, s in ipairs(arrows) do s:show(not on and k // 15 % 2 == 0) end
    local t = on and clock or at
    for i, v in ipairs { t.h // 10, t.h % 10, t.m // 10, t.m % 10 } do
        digits[i]:show(not (r and k // 15 % 2 == 1)) -- they blink
        digits[i]:set(v)
    end
end
return app
