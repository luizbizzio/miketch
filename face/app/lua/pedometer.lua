-- App 4, Pedometer: steps since the last reset, 00000 to 99999. The band counts the steps of the day; what it adds
-- between two readings is added here, also over midnight, when it goes back to 0.
local ui = require("ui")
local clock = require("clock")
local app = { no = 4 }
local buttons = require("buttons").new { { 66, 84, 130, 140 } }
local steps, last = ui.load("steps", 0, 99999), ui.load("steplast", -1)
local written = steps
local button, number

function app.listen(o, changed, walkers) -- walkers: apps with walk(n), told of n new steps
    require("dataman").subscribe("healthStepCount", o, ui.guard(function(_, value)
        if value == 2147483647 then return end
        local today = math.floor(value / 256)
        if today == last then return end
        local day, before = clock.day(), ui.load("stepday", 0)
        -- Another day also when it is already past yesterday's count, but not in the first minutes: it may not be back to 0 yet.
        local again = today < last or day and before > 0 and day > before and clock.minute() >= 15
        local new, first = again and today or today - math.max(last, 0), last < 0
        steps = (steps + new) % 100000
        last = today
        -- after a restart the difference brings the rest back: no need to write at every step
        local quiet = not again and math.abs(steps - written) < 500
        if not quiet then written = steps end
        ui.save("steps", steps, quiet)
        ui.save("steplast", last, quiet)
        if day then ui.save("stepday", day, quiet) end
        if not first then for _, w in ipairs(walkers) do ui.guard(w.walk)(new) end end
        changed()
    end))
end
function app.build(root)
    ui.back(root, "pedo")
    button = ui.sprite(root, 66, 80, "pedo_btn")
    number = ui.number(root, 56, 32, 16, 5, "num")
end
function app.leave() buttons:reset() end
function app.down(x, y) buttons:down(x, y) end
function app.move(x, y) buttons:move(x, y) end
function app.up(ok)
    buttons:up(ok)
    if buttons.state == "tap" then
        steps, written = 0, 0
        ui.save("steps", 0)
        ui.vibrate("medium")
    end
    buttons.state = nil
end
function app.draw()
    button:set(buttons.held and 1 or 0)
    number:set(steps)
end
return app
