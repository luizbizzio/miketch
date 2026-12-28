-- What the game keeps in its save: where you are, the party's friendship, the day care and the Poké Radar chain.
-- On the band your real steps are the steps of the game, with its own numbers. The road is what the story of Platinum makes
-- you walk, from home to the Hall of Fame, over the real ground of Sinnoh (journey.lua, made by tools/images.py).
local ui = require("ui")
local art = require("art")
local J = require("journey")
local world = {}
local RATES = { 20, 20, 10, 10, 10, 10, 5, 5, 4, 4, 1, 1 } -- of the 12 Pokémon of the grass, in %
local SCORE = 20 -- % of finding an egg: two different species of the same trainer, also with a Ditto

---- saved as lists of digits, always the same length ----
local function get(name, n, width)
    local text, t = ui.load(name, ""), {}
    if #text == n * width then
        for i = 1, n do t[i] = math.tointeger(tonumber(text:sub(width * i - width + 1, width * i))) end
    end
    return t
end
local function put(name, t, n, width, quiet)
    local s = {}
    for i = 1, n do s[i] = ("%0" .. width .. "d"):format(math.min(t[i] or 0, 10 ^ width // 1 - 1)) end
    ui.save(name, table.concat(s), quiet)
end

local party, path = art.party, J.path
for _, old in ipairs { "world", "berries", "chains" } do ui.save(old, nil, true) end -- of the first version
world.friend = get("liking", #party, 3)
if #world.friend == 0 then -- the party was in another order before, under another name
    local old = get("friend", 6, 3)
    for i, k in ipairs { 2, 5, 1, 3, 4, 6 } do world.friend[i] = old[k] end
end
for i, p in ipairs(party) do world.friend[i] = math.min(world.friend[i] or p.friend, 255) end
world.history = get("obtained", 12, 3) -- the last 12 Pokémon obtained, the oldest first
for i = 1, 12 do
    if not art.mons[world.history[i]] then world.history = { table.unpack(J.history) }; break end
end
world.best = get("records", 3, 4) -- the three longest chains, the longest first
for i = 1, 3 do world.best[i] = math.min(world.best[i] or 0, 999) end
table.sort(world.best, function(a, b) return a > b end)
local ids = {}
for id in pairs(J.growth) do ids[#ids + 1] = id end
table.sort(ids)
local gained = {} -- experience in the day care
for i, v in ipairs(get("gained", #ids, 7)) do gained[ids[i]] = v end
-- counters, in this order in the file; each one with how many values it has
local NAMES = { "leg", "step", "beat", "care", "cycle", "pair", "egg", "left", "charge", "chain", "count" }
local s = get("story", #NAMES, 4)
for i, name in ipairs(NAMES) do s[name] = s[i] or 0 end
s.leg = s.leg % #path -- the rest from 0
s.step, s.beat, s.care, s.cycle, s.charge = s.step % path[s.leg + 1][3], s.beat % 128, s.care % 256, s.cycle % 255, s.charge % 50
s.pair, s.egg = s.pair % #J.care, s.egg % 2
if not art.mons[s.chain] or s.count == 0 then s.chain, s.count = 0, 0 end

function world.store() -- written with the steps of the Pedometer, so that a restart counts the same ones again
    for i, name in ipairs(NAMES) do s[i] = s[name] end
    put("story", s, #NAMES, 4, true)
    put("liking", world.friend, #party, 3, true)
    ui.save("friend", nil, true)
    local t = {}
    for i, id in ipairs(ids) do t[i] = gained[id] end
    put("gained", t, #ids, 7, true)
end

---- where you are ----
function world.at() -- where to put a mark of 16 x 16 on the map: PoketchMap_GetPositionOnMap
    local leg = path[s.leg + 1]
    return 6 * leg[1] + 2, 6 * leg[2] - 30
end

---- day care ----
function world.care() return J.care[s.pair + 1], s.egg == 1 end -- who is there, and if there is an egg
local function points(kind, n) -- experience of level n
    if kind == 0 then return n ^ 3 // 1 end
    if kind == 3 then return 6 * n ^ 3 // 5 - 15 * n * n + 100 * n - 140 end
    return kind == 4 and 4 * n ^ 3 // 5 or 5 * n ^ 3 // 4
end
function world.level(id)
    local kind, n = J.growth[id], J.level
    local have = points(kind, n) + (gained[id] or 0)
    while n < 100 and points(kind, n + 1) <= have do n = n + 1 end
    return n
end
local function hatch()
    local h = world.history
    table.remove(h, 1)
    h[12] = J.care[s.pair + 1].baby
    put("obtained", h, 12, 3)
    s.egg, s.pair = 0, (s.pair + 1) % #J.care
    ui.vibrate("medium")
end

---- Poké Radar: it charges in 50 steps, and each time the chain may break ----
function world.chain() return s.chain, s.count end
local function radar()
    if s.chain ~= 0 then
        if math.random(100) <= 88 then s.count = math.min(s.count + 1, 999); return end -- the best patch, winning the battle
        local best = world.best
        for i = 1, 3 do
            if s.count > best[i] then
                table.insert(best, i, s.count)
                best[4] = nil
                put("records", best, 3, 4, true)
                break
            end
        end
        s.chain, s.count = 0, 0
        return
    end
    local area, roll, k = J.areas[path[s.leg + 1][4]], math.random(100), 1
    if not area then return end -- no tall grass here
    while roll > RATES[k] do roll = roll - RATES[k]; k = k + 1 end
    s.chain, s.count = area[k], 1
end

function world.walk(n)
    n = math.min(n, 100000)
    while n > 0 do -- to the next thing that happens
        local leg, care = path[s.leg + 1], J.care[s.pair + 1]
        local k = math.min(n, leg[3] - s.step, 128 - s.beat, 256 - s.care, 255 - s.cycle, 50 - s.charge)
        n = n - k
        s.step, s.beat, s.care, s.cycle, s.charge = s.step + k, (s.beat + k) % 128, (s.care + k) % 256, (s.cycle + k) % 255, (s.charge + k) % 50
        for _, id in ipairs(care.pair) do gained[id] = math.min((gained[id] or 0) + k, 9999999) end
        if s.step == leg[3] then s.leg, s.step = (s.leg + 1) % #path, 0 end
        if s.beat == 0 then
            for i, v in ipairs(world.friend) do
                if v < 255 and math.random(2) == 1 then world.friend[i] = v + 1 end
            end
        end
        if s.care == 0 and s.egg == 0 and math.random(100) <= SCORE then s.egg, s.left = 1, care.cycles
        elseif s.cycle == 0 and s.egg == 1 then
            if s.left > 0 then s.left = s.left - 1 else hatch() end
        end
        if s.charge == 0 then radar() end
    end
    ui.store(world, true)
end
return world
