-- App 17, Calendar: a tap marks a day. Like the game, only the marks of the current month are kept;
-- unlike it, they do not come back a year later.
local ui = require("ui")
local clock = require("clock")
local app = { no = 17 }
local month, today
local days, marks = {}, {}
local under -- the marks go under the numbers

local function info()
    local y, m, d, w = clock.date()
    return m, d, (w - d + 1) % 7, clock.days(y, m), y -- month, today, weekday of the 1st, days, year
end
-- bits of the marked days, in two numbers
local function marked(m, y)
    if ui.load("calmonth", 0) ~= m then return { 0, 0 } end
    local year = ui.load("calyear", 0)
    if year == 0 then ui.save("calyear", y) -- marked before the year was kept
    elseif year ~= y then return { 0, 0 } end
    return { ui.load("callow", 0), ui.load("calhigh", 0) }
end
local function place(d) return (d - 1) // 16 + 1, 1 << (d - 1) % 16 end
function app.build(root)
    ui.back(root, "cal")
    month = ui.sprite(root, 80, 0, "cal_month")
    under = ui.full(root)
    ui.at(17, 2)
    local _, _, first = info()
    for d = 1, 31 do
        local k = first + d - 1
        days[d] = ui.sprite(root, 16 + 24 * (k % 7), 24 + 24 * (k // 7), "cal_day", (k % 7 == 0 and 31 or 0) + d - 1)
    end
    ui.at(17, 3)
    today = ui.sprite(root, 8, 16, "cal_today")
end
function app.tap(x, y)
    local m, _, first, count, y4 = info()
    local c, r = (x - 12) // 24, (y - 20) // 24
    if c < 0 or c > 6 or r < 0 or r > 5 then return end
    local d = math.floor(r * 7 + c - first + 1)
    if d < 1 or d > count then return end
    local bits = marked(m, y4)
    local i, bit = place(d)
    bits[i] = bits[i] ~ bit
    ui.save("calyear", y4); ui.save("calmonth", m); ui.save("callow", bits[1]); ui.save("calhigh", bits[2])
    ui.vibrate("light")
end
function app.draw()
    local m, now, first, count, y4 = info()
    local bits = marked(m, y4)
    month:set(m - 1)
    for d = 1, 31 do
        local on = d <= count
        local k = first + d - 1
        local x, y = 16 + 24 * (k % 7), 24 + 24 * (k // 7)
        local i, bit = place(d)
        days[d]:show(on)
        if on then days[d]:go(x, y, (k % 7 == 0 and 31 or 0) + d - 1) end
        local mark = on and bits[i] & bit ~= 0
        if mark and not marks[d] then
            ui.page = app.page
            ui.at(17, 2)
            marks[d] = ui.sprite(under, x, y, "cal_mark")
            ui.page = nil
        end
        if marks[d] then
            marks[d]:show(mark)
            if mark then marks[d]:move(x, y) end
        end
        if d == now then today:move(x - 8, y - 8) end
    end
end
return app
