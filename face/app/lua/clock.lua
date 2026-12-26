-- The time. Hours, minutes and the date come from the system; os.time() only has whole seconds, and it may be in another
-- time zone, so both are put together here.
local ui = require("ui")
local clock = { h = 0, m = 0 }
local DAY = 86400
local start = os.time()
local zone = ui.load("zone", DAY, 2 * DAY) - DAY -- seconds to add to os.time(); saved with a day more, never negative
local date = {}

local function calibrate()
    local diff = ((clock.h * 60 + clock.m) * 60 - os.time()) % DAY
    if diff > DAY // 2 then diff = diff - DAY end
    local round = (diff + 450) // 900 * 900 -- time zones go by quarters of an hour
    if math.abs(diff - round) < 120 then diff = round
    elseif math.abs(diff - zone) < 120 then return end -- the clocks do not agree, but the difference is known
    zone = diff
    ui.save("zone", zone + DAY)
end
-- The hour and the minute arrive one after the other, and in between the pair is wrong: wait until they rest.
local heard, settle = 0, nil
settle = ui.timer(1000, function()
    local quiet = os.time() - heard
    if quiet >= 0 and quiet < 2 then return end
    settle:pause()
    if quiet >= 2 and quiet < 5 then calibrate() end -- later than that (the screen was dark) they are old
end)
-- Minutes since midnight, also right when the screen is dark and the system sends nothing.
function clock.minute() return (os.time() + zone) % DAY // 60 end
do
    local t = clock.minute()
    clock.h, clock.m = t // 60, t % 60
end

function clock.day() return ui.load("zone", 0) > 0 and (os.time() + zone) // DAY or nil end -- nil: the time zone is not known yet

-- year, month (1 to 12), day, weekday (0 Sunday)
local function weekday(y, m, d)
    if m < 3 then y = y - 1 end
    return (y + y // 4 - y // 100 + y // 400 + ({ 0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4 })[m] + d) % 7
end
function clock.date()
    local y, m, d = date.dateYear, date.dateMonth, date.dateDay
    if not (y and m and d and y > 2000 and m >= 1 and m <= 12 and d >= 1 and d <= 31) then -- from the seconds since 1970
        local z = (os.time() + zone) // DAY + 719468
        local era = z // 146097
        local doe = z - era * 146097
        local yoe = (doe - doe // 1460 + doe // 36524 - doe // 146096) // 365
        local doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
        local mp = (5 * doy + 2) // 153
        d = doy - (153 * mp + 2) // 5 + 1
        m = mp < 10 and mp + 3 or mp - 9
        y = yoe + era * 400 + (m <= 2 and 1 or 0)
    end
    return y, m, d, weekday(y, m, d)
end
function clock.days(y, m)
    if m == 2 then return (y % 4 == 0 and y % 100 ~= 0 or y % 400 == 0) and 29 or 28 end
    return (m == 4 or m == 6 or m == 9 or m == 11) and 30 or 31
end

function clock.listen(o, changed) -- o: any object, the system wants one
    local function subscribe(key, fn)
        ui.guard(function()
            require("dataman").subscribe(key, o, ui.guard(function(_, value) -- 256 times the number
                if value == 2147483647 then return end
                fn(math.floor(value / 256))
                changed()
            end))
        end)()
    end
    subscribe("timeHour", function(n) clock.h = n; heard = os.time(); settle:resume() end)
    subscribe("timeMinute", function(n) clock.m = n; heard = os.time(); settle:resume() end)
    for _, key in ipairs { "dateYear", "dateMonth", "dateDay" } do subscribe(key, function(n) date[key] = n end) end
end

-- Seconds since the face was opened, with the fraction: the frames are counted between one whole second and the next.
local second, fraction, frames, step = 0, 0, 0, 0.034
local function whole()
    local t = os.time() - start
    if t < second then start, t = start + t - second, second end -- the clock of the band was set back
    if t ~= second then second, fraction, frames = t, 0, 0; return true end
end
function clock.beat() -- once per frame
    local n, before = frames, second
    if whole() then
        if n >= 15 and n <= 40 and second == before + 1 then step = step * 0.5 + 0.5 / (n + 1) end
    else fraction = math.min(fraction + step, 0.999); frames = frames + 1 end
end
function clock.now()
    whole()
    return second + fraction
end
-- A moment of clock.now() kept as the time of day it was, so that it is still right after the band restarts.
local BASE = 1700000000 -- November 2023: what is left has 9 digits
function clock.save(name, t)
    local c = math.floor(t * 100 + 0.5)
    ui.save(name, math.max(start + c // 100 - BASE, 0))
    ui.save(name .. "cs", c % 100)
end
function clock.load(name)
    local v = ui.load(name, 0)
    return v > 0 and v + BASE - start + ui.load(name .. "cs", 0, 99) / 100 or nil
end
return clock
