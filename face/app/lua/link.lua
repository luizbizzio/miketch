-- App 14, Link Searcher: the screens, times and "don't move" rule of the game. It looked for other consoles; here it says
-- what the band is linked to. A watch face cannot search for devices, only read what the system already knows.
local ui = require("ui")
local alerts = require("alerts")
local app = { no = 14 }
local SCREEN = { intro = 0, search = 1, status = 2, error = 3 }
local KEYS = { "systemStatusBluetooth", "systemStatusBattery", "systemStatusCharge", "systemStatusDisturb" }
local TENS = { 100, 10, 1 }
local sub, n = "intro", 0
local now, shown = {}, {}
local told = 0 -- when it last said that the link was lost
local text, ds, dots, mark, digits = nil, nil, nil, nil, {}

local function to(new)
    sub, n = new, 0
    ui.vibrate(new == "error" and "medium" or "light")
end
local function results()
    for i = 1, 4 do shown[i] = now[i] end
    to("status")
end
function app.listen(o)
    for i, key in ipairs(KEYS) do
        ui.guard(function()
            require("dataman").subscribe(key, o, ui.guard(function(_, value) -- 256 times the number
                if value == 2147483647 then return end
                local before = now[i]
                now[i] = math.max(math.floor(value / 256), 0)
                -- the link was lost; once in a while is enough when it comes and goes
                if i == 1 and now[i] == 0 and (before or 0) > 0 and (now[4] or 0) == 0 and math.abs(os.time() - told) >= 300 then
                    told = os.time()
                    ui.vibrate("medium")
                end
            end))
        end)()
    end
end
function app.walk()
    if not alerts.showing(app) then return end
    if sub == "search" then to("error") elseif sub == "status" then to("intro") end
end
function app.build(root)
    text = ui.back(root, "link")
    ds = ui.sprite(root, 32, 110, "link_ds")
    dots = ui.sprite(root, 32, 110, "link_dots")
    ui.at(14, 2)
    mark = ui.sprite(root, 32, 62, "link_mark")
    ui.at(14, 3)
    for i = 1, 4 do
        for k = 1, 3 do digits[3 * i - 3 + k] = ui.sprite(root, 154 + 6 * (k - 1), 16 + 16 * i, "link_num") end
    end
end
function app.enter() sub, n = "intro", 0 end
function app.leave() sub = "intro" end
function app.tap()
    if sub == "intro" then to("search") elseif sub ~= "search" then to("intro") end
end
function app.frame()
    n = n + 1
    if sub == "search" and n == 61 then results()
    elseif sub == "status" and n % 30 == 0 then
        for i = 1, 4 do
            if shown[i] ~= now[i] then results(); break end
        end
    end
    return sub ~= "intro"
end
function app.draw()
    local status = sub == "status"
    text:set(SCREEN[sub])
    ds:show(not status)
    dots:show(status)
    local t = 2 * n % 60
    if status then dots:set(t < 20 and 0 or (t - 20) // 8 + 1) end
    mark:show((sub == "search" or sub == "error") and n % 16 < 8)
    if mark.on then mark:set(sub == "search" and 0 or 1) end
    for i = 1, 4 do
        local v = shown[i]
        for k = 1, 3 do
            local d = digits[3 * i - 3 + k]
            d:show(status and (k > 1 or v and v > 99))
            if d.on then d:set(v and v // TENS[k] % 10 or 10) end
        end
    end
end
return app
