-- What must go on working behind any app, and with the screen dark: the Kitchen Timer and the Alarm Clock.
-- LVGL's timers stop with the screen. The accelerometer's messages arrive by another road, about twice a second, so they
-- keep the time while something is waiting. They are only asked for then, and slower while the screen is on, to spare
-- the battery. In the dark they are slow too while everything is far, but only if slow messages were seen to arrive.
local ui = require("ui")
local alerts = { dark = false, front = nil, changed = nil, showing = nil } -- the functions are in miketch.lua
local FAST, SLOW = 5, 1 -- messages asked for per second
local FAR = 180 -- seconds: farther than this there is no hurry
local waiting = {} -- things with poll(dark) and due(), the seconds until they ring; each one with its poll, guarded
local sensor, timer, rate
local heard, good = nil, 0 -- the last slow message, and how many came in time, one after the other

local list = {}
local function poll()
    local n = 0 -- in a list: they may stop waiting on the way
    for _, fn in pairs(waiting) do n = n + 1; list[n] = fn end
    for i = 1, n do list[i](alerts.dark) end
end
local function far()
    for thing in pairs(waiting) do
        if thing.ringing or thing.due() < FAR then return false end
    end
    return true
end
local function pace(to)
    if to == rate then return end
    sensor:frequency(to)
    rate, heard = to, nil
end
local function message()
    if rate == SLOW then
        local t = os.time()
        if heard then good = t - heard <= 20 and t >= heard and good + 1 or 0 end
        heard = t
    end
    if not alerts.dark then return end
    poll()
    pace(good >= 3 and far() and SLOW or FAST)
end
timer = ui.timer(200, function()
    poll()
    if next(waiting) then return end
    timer:pause()
    if sensor then sensor:unsubscribe(); sensor = nil end -- never inside its own callback
end)
function alerts.wait(thing, on)
    if not on then waiting[thing] = nil; return end -- the timer above takes care of the rest
    waiting[thing] = waiting[thing] or ui.guard(thing.poll)
    timer:resume()
    if sensor then return end
    ui.guard(function()
        sensor = require("topic").subscribe("sensor_accel", 0, ui.guard(message))
        rate = nil
        pace(alerts.dark and FAST or SLOW)
    end)()
end
function alerts.dim(on) -- the screen went dark or came back
    alerts.dark = on
    if sensor then ui.guard(pace)(on and FAST or SLOW) end
end
return alerts
