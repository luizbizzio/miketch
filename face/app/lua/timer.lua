-- App 21, Kitchen Timer. Same states as the game: EDIT, RUN, PAUSE, RING (arms drumming) and HUSH (alarm stopped,
-- waiting for START or RESET). It keeps counting behind other apps and in the dark.
local ui = require("ui")
local clock = require("clock")
local alerts = require("alerts")
local app = { no = 21 }
local LATE = 3600 -- a timer that ended longer ago than this, with the band off or another face in use, does not ring any more
local LIMIT = 60 -- seconds ringing before it hushes by itself: the band may be far from its owner
local COLS = { 56, 72, 104, 120 }
local state, digits = "EDIT", { 0, 0, 0, 0 }
local set, start, paused, rang = 0, 0, 0, 0
local beat, n = 0, 0
local shown -- seconds already counted on the screen
local held, arrow
local left, right, buttons, arrows, numbers = nil, nil, {}, {}, {}

local function show(sec) digits = { sec // 600, sec // 60 % 10, sec % 60 // 10, sec % 10 } end
-- 0 nothing to go back to, 1 counting (also while it rings, to ring again if the band restarts), 2 paused
local function store()
    ui.save("tmstate", (state == "RUN" or state == "RING") and 1 or state == "PAUSE" and 2 or 0)
    if state == "RUN" then ui.save("tmset", set); clock.save("tmstart", start)
    elseif state == "PAUSE" then ui.save("tmset", set); ui.save("tmgone", math.max(math.floor(paused - start), 0)) end
end
local function go(new)
    state, app.ringing, shown = new, new == "RING", nil
    store()
    n = 0
    if new == "RING" then rang, beat = clock.now(), 0 end
    alerts.wait(app, new == "RUN" or new == "RING")
end
function app.poll(dark)
    if state == "RUN" then
        local gone = math.max(math.floor(clock.now() - start), 0)
        if gone > set + LATE then show(0); go("HUSH"); alerts.changed(app)
        elseif gone >= set then show(0); go("RING"); alerts.front(app)
        elseif gone ~= shown then shown = gone; show(set - gone); alerts.changed(app) end
    end
    if state == "RING" then
        if clock.now() - rang >= LIMIT then go("HUSH"); ui.silence(); alerts.changed(app)
        elseif dark then beat = beat + 1; ui.vibrate("strong") end
    end
end
do -- goes on after a restart
    local was = ui.load("tmstate", 0)
    set = ui.load("tmset", 0, 5999)
    local from = clock.load("tmstart")
    if set > 0 and was == 1 and from then
        state, start = "RUN", from
        show(set - math.max(math.min(math.floor(clock.now() - start), set), 0))
    elseif set > 0 and was == 2 then
        local gone = ui.load("tmgone", 0, set)
        state, paused = "PAUSE", clock.now()
        start = paused - gone
        show(set - gone)
    end
end
function app.due() return state == "RUN" and set - (clock.now() - start) or 0 end
function app.start() alerts.wait(app, state == "RUN") end
function app.hush() -- a touch anywhere; the game only takes the STOP button
    go("HUSH")
    ui.silence()
    ui.vibrate("light")
end
function app.beat() -- once per frame while it rings, behind any app
    n = n + 1
    if n % 8 == 0 then beat = beat + 1; ui.vibrate("strong") end
end
function app.build(root)
    ui.back(root, "timer")
    right, left = ui.sprite(root, 120, 8, "timer_r"), ui.sprite(root, 0, 8, "timer_l")
    ui.at(21, 3)
    for i = 1, 3 do buttons[i] = ui.sprite(root, 64 * i - 64, 128, "timer_btn") end
    ui.at(21, 2)
    for i, x in ipairs(COLS) do
        arrows[i], arrows[i + 4] = ui.sprite(root, x, 64, "timer_arrow"), ui.sprite(root, x, 112, "timer_arrow", 2)
        numbers[i] = ui.sprite(root, x, 80, "num")
    end
end
function app.leave() held, arrow = nil, nil; ui.silence() end
local function step()
    local i = arrow.i
    digits[i] = (digits[i] + arrow.d) % (i == 3 and 6 or 10)
    ui.vibrate("light")
end
local function press(b)
    if b == 3 then go("EDIT"); show(0); ui.silence()
    elseif b == 1 then
        if state == "EDIT" then
            set = (digits[1] * 10 + digits[2]) * 60 + digits[3] * 10 + digits[4]
            if set > 0 then start = clock.now(); go("RUN") end
        elseif state == "PAUSE" then start = start + clock.now() - paused; go("RUN")
        elseif state == "HUSH" then go("RING") end
    elseif state == "RUN" then paused = clock.now(); go("PAUSE")
    elseif state == "RING" then go("HUSH"); ui.silence() end
end
local function buttonAt(x, y) return y >= 128 and y < 160 and x >= 0 and x < 192 and math.floor(x / 64) + 1 or nil end
local function arrowAt(x, y) -- hit areas are larger than the drawn arrows, to suit a finger on the band
    if state ~= "EDIT" or y < 60 or y >= 128 or x < 36 or x >= 156 then return nil end
    return { i = x < 72 and 1 or x < 96 and 2 or x < 120 and 3 or 4, d = y < 96 and 1 or -1 }
end
function app.down(x, y)
    held, arrow = buttonAt(x, y), arrowAt(x, y)
    if state == "RING" then -- only RESET still has something to do afterwards
        app.hush()
        if held ~= 3 then held = nil end
    end
    if arrow then arrow.wait = 12 end
end
function app.move(x, y)
    if buttonAt(x, y) ~= held then held = nil end
    if arrow then
        local a = arrowAt(x, y)
        if not a or a.i ~= arrow.i or a.d ~= arrow.d then arrow = nil end
    end
end
function app.up(ok)
    if ok and held then
        local before = state
        press(held)
        if held == 3 or state ~= before then ui.vibrate("light") end
    elseif ok and arrow and not arrow.going then step() end
    held, arrow = nil, nil
end
function app.pass() n = n + 1 end
function app.frame()
    if state ~= "RING" then app.pass() end
    if arrow then
        arrow.wait = arrow.wait - 1
        if arrow.wait <= 0 then step(); arrow.wait, arrow.going = 4, true end
    end
    if state == "EDIT" and not arrow and not held then return 10 - n % 10 end
    return state == "EDIT" or state == "RING" -- while it counts, alerts.lua calls poll()
end
function app.draw()
    -- arms: up while editing, resting while counting, one up and one down while ringing
    local l, r = state == "EDIT", state == "EDIT"
    if state == "RING" or state == "HUSH" then l, r = beat == 0 or beat % 2 == 1, beat % 2 == 0 end
    left:set(l and 0 or 1)
    right:set(r and 0 or 1)
    -- START / STOP / RESET stay down while they have nothing to do
    local down = { state == "RUN" or state == "RING", state == "EDIT" or state == "PAUSE" or state == "HUSH", false }
    for i, s in ipairs(buttons) do s:set(2 * i - 2 + ((down[i] or held == i) and 1 or 0)) end
    for i, s in ipairs(arrows) do
        s:show(state == "EDIT")
        s:set((i > 4 and 2 or 0) + n // 10 % 2)
    end
    for i, s in ipairs(numbers) do s:set(digits[i]) end
end
return app
