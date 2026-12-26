-- What must go on working behind any app, and with the screen dark: the Kitchen Timer and the Alarm Clock.
-- LVGL's timers stop with the screen. The accelerometer's messages arrive by another road, about twice a second, so they
-- keep the time while something is waiting. They are only asked for then, and slower while the screen is on, to spare
-- the battery.
local ui = require("ui")
local alerts = { dark = false, front = nil, changed = nil, showing = nil } -- the functions are in miketch.lua
local waiting = {} -- things with poll(dark)
local sensor, timer

local function poll()
    local list = {} -- a copy: they may stop waiting on the way
    for thing in pairs(waiting) do list[#list + 1] = thing end
    for _, thing in ipairs(list) do ui.guard(thing.poll)(alerts.dark) end
end
local function pace() sensor:frequency(alerts.dark and 5 or 1) end
timer = ui.timer(200, function()
    poll()
    if next(waiting) then return end
    timer:pause()
    if sensor then sensor:unsubscribe(); sensor = nil end -- never inside its own callback
end)
function alerts.wait(thing, on)
    if not on then waiting[thing] = nil; return end -- the timer above takes care of the rest
    waiting[thing] = true
    timer:resume()
    if sensor then return end
    ui.guard(function()
        sensor = require("topic").subscribe("sensor_accel", 0, ui.guard(function() if alerts.dark then poll() end end))
        pace()
    end)()
end
function alerts.dim(on) -- the screen went dark or came back
    alerts.dark = on
    if sensor then ui.guard(pace)() end
end
return alerts
