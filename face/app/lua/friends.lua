-- App 6, Friendship Checker: the party walks around and bumps into each other. Hold a finger near one and it comes, faster
-- and with more hearts the more it likes you, or runs away if it does not. Two taps on the empty screen make them all jump.
-- Friendship grows with the steps (world.lua). The movement is the game's, with speeds in pixels per frame.
local ui = require("ui")
local mon = require("mon")
local world = require("world")
local art = require("art")
local app = { no = 6 }
local TIERS, SPEED = { 1, 35, 70, 150, 200, 255 }, { [0] = 1, 1.5, 1.75, 2 }
local EDGES, FULL = { -26, 201, -38, 167 }, require("places")[6].edges -- left, right, top, bottom
local TOUCH, HELD = 16, 12 -- the game holds one from 8 pixels away: wider for a finger
local mons, n = {}, 0
local fx, fy, held, let, tapped -- the finger
local touched, before, sub, count, onmon

for i, p in ipairs(art.party) do mons[i] = { id = p.id } end
local function rest(m) return m.vx == 0 and m.vy == 0 end
local function unit(x, y)
    local d = math.sqrt(x * x + y * y)
    if d == 0 then return 0, 0, 0 end
    return x / d, y / d, d
end
local function wander(m) m.vx, m.vy = unit(math.random(-32, 31), math.random(-32, 31)) end
local function act(m, what)
    m.act, m.up, m.clock = what, 0, 0
end
local function near(m, d) return (fx - m.x) ^ 2 + (fy - m.y) ^ 2 < d * d end
local function go(m, way) -- 1: to the finger, -1: away from it
    local x, y = unit(fx - m.x, fy - m.y)
    m.vx, m.vy = way * x * SPEED[m.much], way * y * SPEED[m.much]
end
local think = {}
function think.wander(m, i)
    if not held then
        local x, y, speed = unit(m.vx, m.vy)
        if speed > 3 then m.vx, m.vy = x * speed * 0.96, y * speed * 0.96 end
    elseif not touched and near(m, 48) then
        act(m, m.hates and "flee" or "come")
        think[m.act](m, i)
    elseif touched == i and near(m, HELD) then act(m, m.hates and "sulk" or "like") end
end
function think.come(m, i)
    if not (held and near(m, 64)) then act(m, "wander")
    elseif not touched or touched == i then
        if near(m, HELD) then act(m, "like") else go(m, 1) end
    end
end
function think.flee(m)
    if held and near(m, 64) then go(m, -1) else act(m, "wander") end
end
function think.like(m)
    if held and near(m, HELD) then m.vx, m.vy = 0, 0
    else act(m, held and near(m, 64) and "come" or "wander") end
end
function think.sulk(m)
    if held and near(m, HELD) then m.vx, m.vy = 0, 0
    elseif held and near(m, 64) then act(m, "flee")
    else
        if not held and rest(m) then wander(m) end
        act(m, "wander")
    end
end
function think.jump(m)
    m.vx, m.vy = 0, 0
    m.clock = math.min(m.clock + 8, 184)
    m.up = 20 * math.sin(math.rad(math.min(m.clock, 180)))
    if m.clock > 180 then wander(m); act(m, "wander") end
end

local function bump(a, b) -- b was hit by a, which stands still under the finger
    if rest(b) or b.bumped then
        local x, y = unit(b.x - a.x, b.y - a.y)
        b.vx, b.vy, b.bumped = x * 1.6, y * 1.6, true
    else b.vx, b.vy = -b.vx, -b.vy end
    b.cool = 20
end
local nextx, nexty = {}, {} -- where each one would end
local function travel() -- one frame, stopping at each collision
    local left = 1
    local L, R, T, B = table.unpack(ui.whole and FULL or EDGES)
    for _ = 1, 12 do -- the game has no limit; enough for all of them at once
        local t, what, a, b = left, nil, nil, nil
        local function first(when, ...)
            if when < t then t, what, a, b = when, ... end
        end
        for i, m in ipairs(mons) do
            local x, y = m.x + m.vx * left, m.y + m.vy * left
            nextx[i], nexty[i] = x, y
            if x < L and m.vx < 0 then first((L - m.x) / m.vx, "side", m) end
            if x > R and m.vx > 0 then first((R - m.x) / m.vx, "side", m) end
            if y < T and m.vy < 0 then first((T - m.y) / m.vy, "end", m) end
            if y > B and m.vy > 0 then first((B - m.y) / m.vy, "end", m) end
        end
        for j = 2, #mons do
            local qx, qy = nextx[j], nexty[j]
            for i = 1, j - 1 do
                local x, y = nextx[i] - qx, nexty[i] - qy
                if x < 33 and x > -33 and y < 33 and y > -33 then -- most are too far to go on
                    local d
                    local p, q = mons[i], mons[j]
                    x, y, d = unit(p.x + p.vx * left - q.x - q.vx * left, p.y + p.vy * left - q.y - q.vy * left)
                    local close = (p.vx - q.vx) * x + (p.vy - q.vy) * y
                    if d < 32 and close < 0 then first(left - (32 - d) / -close, "two", p, q) end
                end
            end
        end
        t = math.max(t, 0)
        for _, m in ipairs(mons) do m.x, m.y = m.x + m.vx * t, m.y + m.vy * t end
        if not what then return end
        if what == "side" then a.vx, a.bumped = -a.vx, false
        elseif what == "end" then a.vy, a.bumped = -a.vy, false
        elseif a.act == "like" then bump(a, b)
        elseif b.act == "like" then bump(b, a)
        else
            local x, y = unit(a.x - b.x, a.y - b.y)
            local close = (a.vx - b.vx) * x + (a.vy - b.vy) * y
            a.vx, a.vy, b.vx, b.vy = a.vx - close * x, a.vy - close * y, b.vx + close * x, b.vy + close * y
            a.cool, b.cool, a.bumped, b.bumped = 20, 20, false, false
        end
        left = left - t
        if left <= 0 then return end
    end
end

function app.build(root)
    for _, m in ipairs(mons) do m.shadow = ui.sprite(root, 0, 0, "shadow") end
    for _, m in ipairs(mons) do m.icon = mon.sprite(root, 0, 0, m.id) end
    for _, m in ipairs(mons) do m.heart = ui.sprite(root, 0, 0, "hearts") end
end
function app.enter()
    for i, m in ipairs(mons) do
        local tier = 0
        while tier < 6 and world.friend[i] >= TIERS[tier + 1] do tier = tier + 1 end
        m.hates, m.likes, m.much = tier < 3, tier > 3, math.abs(tier - 3)
        m.x, m.y = 32 + 128 * ((i - 1) % 2), 28 + 48 * ((i - 1) // 2)
        if ui.whole then m.x, m.y = m.x < 96 and 40 or 128, m.y * 1.4 + 5 end
        m.cool, m.bumped, m.right = 0, false, false
        act(m, "wander")
        wander(m)
        m.right = m.vx > 0
    end
    n, held, let, tapped, touched, before, sub, count = 0, false, false, false, nil, nil, "idle", 0
end
function app.leave() held, let = false, false end
function app.drag() return true end
function app.down(x, y)
    fx, fy, held, let, tapped = math.floor(x), math.floor(y), true, false, true
end
function app.move(x, y) if held then fx, fy = math.floor(x), math.floor(y) end end
function app.up() let = true end -- a quick tap still counts for one frame
function app.dark() let = true end

local function taps() -- the two taps
    count = count + 1
    if sub == "idle" then
        if tapped then onmon, sub, count = touched, "first", 0 end
    elseif sub == "first" then
        if held then
            if count > 6 then sub = "long" end
        else sub, count = onmon and "idle" or "between", 0 end
    elseif sub == "long" then
        if not held then sub = "idle" end
    elseif sub == "between" then
        if not tapped then
            if count > 8 then sub = "idle" end -- 6 in the game
        elseif touched then onmon, sub, count = touched, "first", 0
        else
            sub = "jump"
            for _, m in ipairs(mons) do act(m, "jump"); m.cool = 0 end
            ui.vibrate("medium")
        end
    else
        sub = "idle"
        for _, m in ipairs(mons) do if m.act == "jump" then sub = "jump" end end
    end
end
function app.frame()
    n = n + 1
    touched = nil
    if held then
        for i, m in ipairs(mons) do
            if near(m, TOUCH) then touched = i; break end
        end
        if touched and touched ~= before then ui.vibrate("light") end -- its cry, in the game
    end
    before = touched
    taps()
    for i, m in ipairs(mons) do
        if m.cool > 0 then m.cool = m.cool - 1 else think[m.act](m, i) end
        if m.act ~= "jump" then m.clock = m.clock + 1 end
    end
    if sub ~= "jump" then
        travel()
        for _, m in ipairs(mons) do
            if m.act ~= "like" and m.act ~= "sulk" then m.right = m.vx > 0 end
        end
    end
    tapped = false
    if let then held, let = false, false end
    return true
end
function app.draw()
    for _, m in ipairs(mons) do
        local x, y = math.floor(m.x), math.floor(m.y)
        local look = n // 10 % 2 + (m.right and 2 or 0)
        if look ~= m.look then m.look = look; mon.show(m.icon, m.id, look % 2, m.right) end
        m.icon:move(x - 32, math.floor(m.y - m.up) - 32)
        m.shadow:show(m.act == "jump" and m.clock <= 140)
        if m.shadow.on then m.shadow:move(x - 16, y + 10) end
        local k = m.clock // 15 % (m.much + 1) -- 15 frames each picture, then nothing for as long
        m.heart:show(m.act == "like" and m.likes and k < m.much)
        if m.heart.on then m.heart:set(k); m.heart:move(x - 36, y - 32) end
    end
end
app.mons = mons -- for the tests
return app
