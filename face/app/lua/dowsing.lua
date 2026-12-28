-- App 7, Dowsing Machine. The radar is the game's: 15 x 14 tiles around you, three sizes of item that show from 8, 24 or
-- 48 pixels away, and a wave that repeats while something is close. What is hidden is ours, and it stays in its place:
-- each step brings it one tile closer, turning turns the ground, and walking over an item that already showed picks it up.
-- Like a sonar, the screen only learns of all that when a wave ends, and only of what is inside the wave. Unlike the game,
-- moving does not stop the waves: they stay where the screen was touched, and the ground goes by under them.
local ui = require("ui")
local alerts = require("alerts")
local motion = require("motion")
local app = { no = 7 }
-- the middle of the radar, its edges (left, right, top, bottom), and the tiles ahead and behind where things are hidden
local VIEW, FULL = { 96, 85, 8, 184, 8, 152, 6, 5 }, require("places")[7]
local function view() return not ui.whole and VIEW or ui.bare and FULL.tall or FULL.view end
local WAVE = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 11, 11, 12, 12, 12, 13 }
local REACH = { [0] = 8, 24, 48 }
local WIDE = 48 -- the wave, in pixels
local MOST, LOST = 5, 11 -- items at a time; tiles away where they are forgotten
local AWAKE = 60 -- seconds that a search goes on with the screen dark
local items = {} -- { tiles to the right, tiles ahead, size, known = it already showed, x, y = where the last wave saw it }
local found = ui.load("found", 0, 999)
local n, tx, ty, near, score = -1, 0, 0, false, 0 -- n: frames of the wave, which is at tx, ty; near: the last one saw something it can show
local calm = false -- something was found since the touch: the waves stay slow, whatever turns up or goes away
local asleep -- when the screen went dark in the middle of a search
local own, ownAt = 0, 0 -- steps felt here that the system may still count later
do -- "1000000000" and, for each item, both distances in tenths plus 200, and the size
    local text = ui.load("ground", "100000000017024012401802")
    for x, y, r in text:sub(11):gmatch("(%d%d%d)(%d%d%d)(%d)") do
        x, y, r = (tonumber(x) - 200) / 10, (tonumber(y) - 200) / 10, math.tointeger(tonumber(r))
        if x * x + y * y < LOST * LOST and r < 3 and #items < MOST then items[#items + 1] = { x, y, r } end
    end
end
local wave, blips, number = nil, {}, nil

function app.store()
    local t = { "1000000000" }
    for _, i in ipairs(items) do t[#t + 1] = ("%03d%03d%d"):format(math.floor(i[1] * 10 + 200.5), math.floor(i[2] * 10 + 200.5), i[3]) end
    ui.save("ground", table.concat(t), not alerts.showing(app)) -- behind other apps it waits for something else to write
    ui.save("found", found)
end
local function spot(i) local v = view(); return math.floor(v[1] + 0.5 + 11 * i[1]), math.floor(v[2] + 0.5 - 11 * i[2]) end
local function inside(x, y) local v = view(); return x >= v[3] and x < v[4] and y >= v[5] and y < v[6] end
local function forget()
    n, score = -1, 0
    for _, i in ipairs(items) do i.known, i.x = nil, nil end
end
local function scan() -- the wave ended: false if there is nothing to go on for
    local more, new = false, false
    near = false
    for _, i in ipairs(items) do
        local x, y = spot(i)
        local d = (x - tx) ^ 2 + (y - ty) ^ 2
        i.x, i.y = nil, nil
        if inside(x, y) then
            if d <= (i.known and WIDE or REACH[i[3]]) ^ 2 then
                new = new or not i.known
                i.known, i.x, i.y, near = true, x, y, true
            end
            more = more or d <= WIDE ^ 2
        end
    end
    calm = calm or near
    if new then ui.vibrate("light") end
    return more
end

local function turn(a) -- to the left: everything goes around to the right
    local s, c = math.sin(a), math.cos(a)
    for _, i in ipairs(items) do i[1], i[2] = i[1] * c + i[2] * s, i[2] * c - i[1] * s end
end
local function step(k)
    local got = false
    for _ = 1, k do
        local left = {}
        for _, i in ipairs(items) do
            i[2] = i[2] - 1
            local d = i[1] ^ 2 + i[2] ^ 2
            if i.known and d <= 2.25 then found, got = (found + 1) % 1000, true
            elseif d < LOST ^ 2 then left[#left + 1] = i end
        end
        if #left < MOST and math.random(6) == 1 then
            local x, y = math.random(-6, 6), math.random(-view()[8], view()[7])
            if x * x + y * y >= 9 then left[#left + 1] = { x, y, math.random(0, 2) } end
        end
        items = left
    end
    if got then score = 45; ui.vibrate("medium"); alerts.changed(app) end
    if alerts.showing(app) then app.store() else ui.store(app, true) end
end
function app.walk(k) -- the system's count: for when the app is closed, or the band does not feel the steps by itself
    local mine = os.time() - ownAt < 60 and math.min(own, k) or 0
    own, k = own - mine, k - mine
    if k > 0 and not (alerts.showing(app) and motion.works()) then step(math.min(k, 40)) end
end
local function felt(k)
    own, ownAt = math.min(own + k, 20), os.time()
    step(k)
end

function app.dark(on)
    if on then
        if n >= 0 then asleep = os.time(); motion.stopAt(asleep + AWAKE) else motion.stop() end
        return
    end
    if asleep and os.time() - asleep <= AWAKE and motion.works() then asleep = nil; motion.stopAt(nil); return end -- it goes on where it was
    forget()
    asleep = nil
    motion.start(felt, turn)
end
function app.enter()
    forget()
    asleep = nil
    if not alerts.dark then motion.start(felt, turn) end
end
function app.leave() motion.stop(); forget() end
function app.build(root)
    ui.back(root, "dows")
    for i = 1, MOST do blips[i] = ui.sprite(root, 0, 0, "dows_item") end
    wave = ui.sprite(root, 0, 0, "dows_wave")
    ui.at(7, 2)
    number = ui.number(root, 136, 8, 16, 3, "num")
end
function app.down() motion.tapped() end
function app.up() motion.tapped() end
function app.tap(x, y)
    x, y = math.floor(x), math.floor(y)
    if not inside(x, y) then return end
    tx, ty, n, calm = x, y, 0, false
    motion.turning(true)
    ui.vibrate("light")
end
function app.frame()
    if score > 0 then score = score - 1 end
    if n >= 0 then
        n = n + 1
        if n == 18 and not scan() then n = -1
        elseif n == 18 and not calm or n == 49 then n = 0 end
    end
    if n >= 0 or score > 0 then return true end
    for _, i in ipairs(items) do if i.known then return false end end
    motion.turning(false) -- nothing was found yet: nobody can tell which way the rest is
    return false
end
function app.draw()
    wave:show(n >= 0 and n < 18)
    if wave.on then wave:move(tx - 64, ty - 64); wave:set(WAVE[n + 1]) end
    local blink = n >= 18 and n < 28 or n >= 38 and n < 48
    for k, b in ipairs(blips) do
        local i = items[k]
        b:show(blink and i and i.x)
        if b.on then b:set(i[3]); b:move(i.x - 64, i.y - 64) end
    end
    number:set(score > 0 and found)
end
return app
