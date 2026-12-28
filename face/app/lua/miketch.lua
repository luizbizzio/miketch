-- Loaded by main.lua.
-- Miketch for the Smart Band 9 Pro and 10 Pro (336 x 480): casing, red buttons, touch and the change of apps.
-- Each app is a file that gives back { no, build(root), draw(), enter(), leave(), restart(), down(x, y), move(x, y), up(ok),
-- tap(x, y), drag(x, y), light(on), dark(on), frame() }; only no, build and draw are required. frame() moves one step and
-- says if there is more to come. restart() is for those that start over, as in the game, when another app is chosen: not
-- when an alert comes to the front, nor with a dark screen or a restart of the band.
-- drag(x, y) says where the finger may slide over the screen. A swipe that starts anywhere else belongs to the system, so
-- nothing that lasts may happen there before the finger is lifted: up(false) says that it was a swipe, and tap, with the
-- place where the finger came down, that it was not.
-- Positions are on the game's 192 x 160 grid.
local lvgl = require("lvgl")
local ui = require("ui")
local clock = require("clock")
local alerts = require("alerts")
local motion = require("motion")
local world = require("world")
local places = require("places")
local NAMES = { -- the game's order: the place of each one is its number
    "watch", "calculator", "memo", "pedometer", "list", "friends", "dowsing", "berry", "care", "history", "counter", "analog", "map",
    "link", "coin", "move", "calendar", "dots", "roulette", "chain", "timer", "color", "matchup", "stopwatch", "alarm", "settings"
}
-- An app is only read from the disk when it is first needed: it opens behind the curtain, and the memory of the others is spared.
local apps = setmetatable({}, { __index = function(list, i)
    local name = NAMES[i]
    if not name then return nil end
    local app = require(name)
    list[i] = app
    return app
end })
local timer, alarm, pedometer, dowsing, link = require("timer"), require("alarm"), require("pedometer"), require("dowsing"), require("link") -- never sleep
math.randomseed(os.time())
local CURTAIN = 0x313131
local FRAME = 33 -- ms; the game moves once every 33.4

local base = lvgl.Object(nil, { x = 0, y = 0, w = 336, h = 480, bg_color = 0, bg_opa = lvgl.OPA(100), border_width = 0, outline_width = 0, pad_all = 0, radius = 0 })
base:clear_flag(lvgl.FLAG.SCROLLABLE)
base:clear_flag(lvgl.FLAG.CLICKABLE)
base:add_flag(lvgl.FLAG.EVENT_BUBBLE)
-- The casing goes first: under the screen, where it has a hole anyway, it does not have to be drawn at every frame.
ui.casing = ui.raw(base, 0, 0, ui.FACEW, ui.FACEH, "case_pink")
ui.casing:hide(ui.whole)
-- Lying down, the finger may start on the thin casing around the screen, and in the apps where it slides the system would take
-- the swipe from there.
local around = ui.box(base, 0, 0, 0, 0)
ui.capture(around)
local function surround() around:set { x = 0, y = ui.wide and ui.X or 0, w = ui.wide and 336 or 0, h = ui.wide and ui.W or 0 } end
surround()
local screen = ui.box(base, ui.X, ui.Y, ui.W, ui.T, 0, ui.FACEH)
local always = {} -- pictures that do not belong to any app
ui.dye(ui.load("theme", 0) % 8)
ui.page = always
local stage = ui.tile(screen, 1).o -- the apps, always behind the curtain
-- What is seen under the red buttons of the full screen when they are hidden: behind the apps, so whoever goes there is seen.
local under, column = ui.box(stage, 0, 0, 0, 0, 0), ui.box(stage, 0, 0, 0, 0, 0)
local current

local function show(i, alert) -- an app is only built when it is first opened
    local old, app = apps[current], apps[i]
    current = i
    if old then -- a mistake in one app must not lock the others
        if old.leave then ui.guard(old.leave)() end
        if old.restart and not alert then ui.guard(old.restart)() end
        if old.root then old.root:show(false) end
    end
    ui.page = nil
    if not app.root then
        app.root, app.page = ui.group(stage), { look = ui.look }
        ui.page = app.page
        ui.at(app.no, 1)
        app.build(app.root.o)
        ui.page = nil
    end
    ui.paint(app.page)
    if app.enter then app.enter() end
    app.draw()
    app.root:show(true)
    ui.swipe(around, not app.drag)
end
ui.guard(function() -- saved by its number in the game: the list may grow
    show(ui.load("app", 1, #NAMES))
end)()
if not current then show(1) end
ui.page = always

---- finger on the screen ----
local touching, lit = false, false
local startx, starty = 0, 0 -- where it came down, on the band
local SWIPE = 16 -- band pixels: from there on it is not a tap
local wake, redraw
local function light(on)
    if lit == on then return end
    lit = on
    if apps[current].light then apps[current].light(on) end
    ui.under()
end
local function release(ok)
    if not touching then return end
    touching = false
    light(false)
    if apps[current].up then apps[current].up(ok) end
    if ok and apps[current].tap then apps[current].tap(ui.grid(startx, starty, apps[current].no)) end
    redraw()
end

---- changing apps: the game's curtain, one step per frame ----
-- It closes from the top and the bottom, the app changes behind it and it opens from the middle. Pressing again before it
-- opens shows the number of the app, and from then on each press skips one more.
local change = { phase = "idle", n = 0, to = 1, dir = 0, more = false, alert = nil }
local curtain = { ui.box(screen, 0, 0, ui.W, 0, CURTAIN), ui.box(screen, 0, ui.H, ui.W, 0, CURTAIN), ui.box(screen, 0, ui.H, ui.W, 0, CURTAIN) }
ui.area = { 2, -48, 0 } -- see places.lua
local number = { ui.sprite(screen, 152, 8, "inv"), ui.sprite(screen, 168, 8, "inv") }
for _, s in ipairs(number) do s:show(false) end
ui.page = nil

function change.skip(dir) change.to = (change.to - 1 + dir) % #NAMES + 1 end
function change.begin(to, dir)
    release(false)
    change.phase, change.n, change.to, change.more, change.dir, change.alerted = "close", 0, to, false, dir, false
end
function change.press(dir)
    local phase = change.phase
    if phase ~= "load" and phase ~= "open" then ui.vibrate("light") end
    if phase == "idle" then change.begin(current, dir)
    elseif phase == "close" then change.more, change.dir = true, dir
    elseif phase == "wait" then change.phase, change.n = "pick", 30
    elseif phase == "pick" then change.skip(dir); change.n = 30 end
end
function change.frame()
    if change.phase == "idle" then
        local to = change.alert
        change.alert = nil
        if not to or to == current then return end
        change.begin(to, 0)
        change.alerted = true
    end
    local phase = change.phase
    change.n = change.n + ((phase == "close" or phase == "open") and 1 or -1)
    local n = change.n
    if phase == "close" and n == 7 then
        change.skip(change.dir)
        change.phase, change.n = change.more and "pick" or "wait", change.more and 30 or 4
    elseif phase == "wait" and n == 0 or phase == "pick" and n < 0 then change.phase, change.n = "load", 6
    elseif phase == "load" and n == 3 then
        if ui.failed then ui.failed = nil; ui.errors:set { text = "" } end -- an old message only confuses
        show(change.to, change.alerted)
        ui.save("app", apps[current].no)
    elseif phase == "load" and n == 0 then change.phase, change.n = "open", 1
    elseif phase == "open" and n == 6 then change.phase = "idle" end
end
local curtainAt = 0
function change.draw()
    local phase, c = change.phase, 80
    if phase == "idle" then c = 0
    elseif phase == "close" then c = math.min(16 * change.n, 80)
    elseif phase == "open" then c = math.max(80 - 24 * change.n, 0) end
    if c ~= curtainAt then
        curtainAt = c
        local tall = ui.whole and math.floor(c * 1.4 + 0.5) * 2 or ui.px(c)
        ui.place(curtain[1], 0, 0, ui.W, tall)
        ui.place(curtain[2], 0, ui.whole and ui.H - tall or ui.px(160 - c), ui.W, tall)
        ui.place(curtain[3], 0, ui.H, ui.W, c > 0 and ui.T - ui.H or 0) -- where the red buttons were
    end
    local no = change.to
    for i, s in ipairs(number) do
        s:show(phase == "pick")
        if s.on then s:set(i == 1 and no // 10 or no % 10) end
    end
    ui.under()
end

---- red buttons and errors ----
ui.errors = lvgl.Label(base, {
    x = 72, y = 24, width = 192, text = ui.failed or "", pad_all = 0, text_font = lvgl.Font("MiSans-Regular", 14), text_color = 0xFF8080
})
ui.errors:clear_flag(lvgl.FLAG.CLICKABLE)
ui.errors:add_flag(lvgl.FLAG.EVENT_BUBBLE)
local PLAIN = { 1 }
local seenA, seenB, seenW -- what is shown now; W is false when nothing is
function ui.under() -- at every frame: nothing is made here unless it changes
    local a, b, x, w = 0, 0, 0, 0
    local on = ui.whole and ui.bare
    if not on then
        if seenW == false then return end
        w = false
    else
        local p = places[apps[current].no].under or PLAIN
        local glow = lit and apps[current].light
        a = ui.color(p[1], glow)
        if p[2] then b, x, w = ui.color(p[2], glow), p[3], p[4] end
    end
    if a == seenA and b == seenB and w == seenW then return end
    seenA, seenB, seenW = a, b, w
    w = w or 0
    under:set { x = 0, y = 448, w = on and 336 or 0, h = on and 32 or 0, bg_color = a }
    column:set { x = x, y = 448, w = w, h = w > 0 and 32 or 0, bg_color = b }
end
-- look: 0 up, 1 half down (refused, an app is opening), 2 down; seen: frames that the hidden ones still show after a touch
local nav = { look = 0, n = 0, seen = 0, art = {} }
function nav.place(i) -- side by side below the screen, or one above the other at its right
    if ui.whole then return 168 * i - 168, 448, 168, 32 end
    if ui.wide then return 420, 128 * i - 88, 64, 128 end
    return 128 * i - 88, 416, 128, 64
end
for i, side in ipairs { "l", "r" } do
    local x, y, w, h = nav.place(i)
    nav.art[i] = ui.raw(base, x, y, w, h, "btn_" .. side .. "0")
end
function nav.top() return ui.whole and 440 or ui.wide and 416 or 396 end -- where the strip of the buttons starts: at the bottom of the band in all of them
function nav.at(x, y) -- lying down, "previous" is the one above, at the right of the band
    if x < 0 or x >= 336 or y < nav.top() or y >= 480 then return nil end
    return (x < 168) ~= ui.wide and 1 or 2
end
function nav.up(ok) -- sliding off also counts, like in the game
    local i = nav.held
    if not i then return end
    local go = ok and nav.look == 2 and nav.n < 7
    nav.held, nav.look = nil, 0
    if go then change.press(i == 1 and -1 or 1) end
end
function nav.frame() -- "previous" does not wait for the release
    if not nav.held and nav.seen > 0 then nav.seen = nav.seen - 1 end
    if nav.held == 1 and nav.look == 2 and nav.n < 7 then
        nav.n = nav.n + 1
        if nav.n == 7 then change.press(-1) end
    end
end
function nav.draw()
    for i, side in ipairs { "l", "r" } do nav.art[i]:set("btn_" .. side .. (nav.held == i and nav.look or 0)) end
    local away = ui.whole and ui.bare and (ui.never or not nav.held and nav.seen == 0)
    if away == nav.away then return end
    nav.away = away
    for _, a in ipairs(nav.art) do if away then a.o:add_flag(lvgl.FLAG.HIDDEN) else a.o:clear_flag(lvgl.FLAG.HIDDEN) end end
end

---- one step of the game; stops when nothing is moving ----
-- frame() of an app gives back false when nothing moves, true when the next frame may be another, or in how many frames
-- the next change comes: until then only pass() is called, which counts them.
local ticker
local moving = false
local ringers = { timer, alarm }
local more
local still, chrome = 0, true -- frames in which nothing will change; the buttons or the curtain were busy
local step = ui.guard(function() -- apart from the rest: a mistake in an app must not stop the red buttons
    for _, app in ipairs(ringers) do
        if app.ringing then app.beat(); more = true end
    end
    local app = apps[current]
    if app.frame then
        more = app.frame() or more
        app.draw()
    end
end)
ticker = ui.timer(FRAME, function()
    clock.beat()
    if still > 0 then still = still - 1; apps[current].pass(); return end
    more = false
    step()
    local busy = change.phase ~= "idle" or change.alert or nav.held or nav.seen > 0
    if busy or chrome then
        nav.frame()
        change.frame()
        nav.draw()
        change.draw()
    end
    chrome = busy
    if busy or change.phase ~= "idle" or touching then return end
    if not more then moving = false; ticker:pause()
    elseif more ~= true then still = more - 1 end
end)
function wake() moving, still = true, 0; ticker:resume() end
function redraw()
    apps[current].draw()
    if apps[current].frame then wake() end
end
if apps[current].frame then wake() end
local warmer
warmer = ui.timer(400, function() -- see ui.warm
    if touching or moving and still < 3 then return end -- what only blinks now and then leaves time for it
    if not ui.warm() then warmer:pause() end
end)
warmer:resume()
function alerts.showing(app) return apps[current] == app end
function alerts.front(app) -- unlike the game, the timer and the alarm come to the front when they go off
    change.alert = app.no
    wake()
end
function alerts.changed(app) if app == apps[current] and not alerts.dark then redraw() end end
local function walked()
    if alerts.dark then motion.tidy() else redraw() end
end
clock.listen(screen, redraw)
ui.guard(pedometer.listen)(base, walked, { dowsing, link, world })
ui.guard(link.listen)(base)
function ui.bared(on, never) -- are the red buttons hidden? never: also while they are touched
    ui.never = never
    if on ~= ui.bare then
        ui.bare = on
        ui.fit()
        ui.place(screen, ui.X, ui.Y, ui.W, ui.T, ui.FACEH)
        ui.repaint()
    end
    nav.draw()
    ui.under()
end
ui.guard(require("settings").apply)()
for _, app in ipairs(ringers) do ui.guard(app.start)() end

function ui.repaint() -- after another color or another screen
    ui.paint(always)
    ui.paint(apps[current].page)
    ui.under()
    warmer:resume()
end

---- touch ----
local function on(o, event, fn)
    o:onevent(event, ui.guard(function()
        local indev = lvgl.indev.get_act()
        if not indev then return end
        fn(indev:get_point())
    end))
end
local E = lvgl.EVENT
local function grid(x, y) return ui.grid(x, y, apps[current].no) end
local function out(x, y) -- the finger left the screen of the game
    if ui.whole then return x < 0 or x >= ui.W or y < 0 or y >= ui.H end
    x, y = grid(x, y)
    return x < 0 or x >= 192 or y < 0 or y >= 160
end
ui.capture(screen)
ui.swipe(screen, true)
-- The full screen reaches the top of the band, from where the system's panel is pulled: there the touches are taken by
-- another box, a little lower, and those that start above it are left to the system.
local OPEN = 20
local glass = ui.box(base, 0, 0, 0, 0)
ui.capture(glass)
ui.swipe(glass, true)
local function cover()
    glass:set { x = 0, y = OPEN, w = ui.whole and ui.W or 0, h = ui.whole and ui.H - OPEN or 0 }
    if ui.whole then screen:clear_flag(lvgl.FLAG.CLICKABLE) else screen:add_flag(lvgl.FLAG.CLICKABLE) end
end
cover()
local mine = false -- the finger may slide here; decided when it comes down, before LVGL sees any movement
local function claim(yes)
    if yes == mine then return end
    mine = yes
    for _, o in ipairs { screen, glass } do ui.swipe(o, not mine) end
end
local function swiped(x, y)
    return not mine and math.max(math.abs(x - startx), math.abs(y - starty)) > SWIPE
end
local function touch(event, fn) on(screen, event, fn); on(glass, event, fn) end
touch(E.PRESSED, function(x, y)
    local drag = apps[current].drag
    claim(drag and drag(grid(x, y)) or false)
    if change.phase ~= "idle" or nav.held then return end
    if not apps[current].ringing then -- ringing behind another app: this touch only hushes it
        local rang = false
        for _, app in ipairs(ringers) do
            if app.ringing then app.hush(); rang = true end
        end
        if rang then return end
    end
    touching, startx, starty = true, x, y
    light(true)
    if apps[current].down then apps[current].down(grid(x, y)) end
    redraw()
end)
touch(E.PRESSING, function(x, y)
    if not touching then return end
    if swiped(x, y) then release(false) return end
    if out(x, y) then light(false) end -- goes out when the finger leaves the screen
    local app = apps[current]
    if app.move then app.move(grid(x, y)) end
    if not app.frame then app.draw() end -- the others are drawn once per frame
end)
touch(E.RELEASED, function(x, y) release(not swiped(x, y)) end) -- a quick swipe may not say anything on the way
touch(E.PRESS_LOST, function() release(false) end)

local strip = ui.box(base, 0, 0, 0, 0)
strip:set { x = 0, y = nav.top(), w = 336, h = 480 - nav.top() }
-- Holding and swiping sideways stay here, but swiping up from the bottom is the system's way to its list of apps,
-- and the only way out to the band's settings: that one goes through and does not count as a tap.
strip:add_flag(lvgl.FLAG.CLICKABLE)
strip:clear_flag(lvgl.FLAG.EVENT_BUBBLE)
strip:clear_flag(lvgl.FLAG.SCROLL_CHAIN_HOR)
on(strip, E.PRESSED, function(x, y)
    if touching or nav.held then return end
    nav.held, nav.n, nav.y, nav.seen = nav.at(x, y), 0, y, 12
    nav.look = (change.phase == "load" or change.phase == "open") and 1 or 2
    nav.draw()
    wake()
end)
on(strip, E.PRESSING, function(x, y)
    if not nav.held then return end
    if y < nav.y - SWIPE then nav.up(false) elseif nav.at(x, y) ~= nav.held then nav.up(true) end
    nav.draw()
end)
on(strip, E.RELEASED, function(_, y) nav.up(nav.held and y >= nav.y - SWIPE); nav.draw() end)
on(strip, E.PRESS_LOST, function() nav.up(false); nav.draw() end)

---- standing up, lying down or the full screen (0, 1, 2), chosen in the Settings ----
function ui.hold(to)
    if to == (ui.whole and 2 or ui.wide and 1 or 0) then return end
    ui.turn(to)
    ui.place(screen, ui.X, ui.Y, ui.W, ui.T, ui.FACEH)
    ui.casing:hide(ui.whole)
    if not ui.whole then ui.casing:place(0, 0, ui.FACEW, ui.FACEH) end
    for i, button in ipairs(nav.art) do button:place(nav.place(i)) end
    strip:set { y = nav.top(), h = 480 - nav.top() }
    surround()
    cover()
    curtainAt = nil
    change.draw()
    nav.draw()
    ui.repaint()
    apps[current].draw()
end

function ScreenStateChangedCB(_, now) -- called by the system
    alerts.dim(now ~= "ON")
    ui.guard(function()
        if apps[current].dark then apps[current].dark(alerts.dark) end
        if not alerts.dark then redraw(); wake(); return end -- the steps and the seconds of the dark were not drawn
        release(false); nav.up(false); nav.draw(); ui.silence(); ui.flush()
    end)()
end
