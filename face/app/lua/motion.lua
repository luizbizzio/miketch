-- Steps and turns, felt by the band itself while an app needs them: the system's own count ignores short walks.
-- The sensors call back with (topic, error, list of { timestamp in microseconds, x, y, z }), in m/s2 and in radians per second.
local ui = require("ui")
local motion = {}
local RATE = 25 -- readings per second
local PEAK = 0.06 -- how much stronger than gravity a step must be, after smoothing
local topics = {}
local up, slow, fast, armed, run, last, quiet, heard
local turned -- what to call with each turn
local limit, resting -- when to rest by itself; the gyroscope is off and the other slow

local function clean()
    up, slow, fast, armed, run, last, quiet, heard = nil, nil, nil, false, 0, -10, 0, 0
end
clean()
local function listen(name, fn) -- fn(reading, seconds since the one before)
    local before
    ui.guard(function()
        topics[name] = require("topic").subscribe(name, 0, ui.guard(function(_, e, list)
            if e ~= 0 or not list or not topics[name] then return end
            for _, s in ipairs(list) do
                local dt = before and (s.timestamp - before) / 1000000 or 0
                before = s.timestamp
                if dt <= 0 or dt > 0.5 then dt = 1 / RATE end
                fn(s, dt)
            end
        end))
        topics[name]:frequency(RATE)
    end)()
end

local now = 0 -- seconds of readings
-- step(n): n steps were taken. turn(a): the body turned a radians to the left, seen from above, whatever way the band is held.
function motion.start(step, turn)
    turned = turn
    motion.stop()
    clean()
    limit, resting = nil, false
    listen("sensor_accel", function(s, dt)
        now, heard = now + dt, os.time()
        if resting then return end
        if limit and heard > limit then motion.rest(); return end
        local m = (s.x ^ 2 + s.y ^ 2 + s.z ^ 2) ^ 0.5
        if m < 1 then return end -- falling, or nonsense
        if not up then up, slow, fast = { s.x, s.y, s.z }, m, m end
        up[1], up[2], up[3] = up[1] + (s.x - up[1]) * 0.05, up[2] + (s.y - up[2]) * 0.05, up[3] + (s.z - up[3]) * 0.05
        slow, fast = slow + (m - slow) * 0.05, fast + (m - fast) * 0.4
        local h = fast / slow - 1
        if h < 0 then armed = true
        elseif armed and h > PEAK then
            armed = false
            local gap = now - last
            if gap < 0.3 or now < quiet then return end
            last, run = now, gap <= 1.3 and run + 1 or 1
            if run == 3 then step(3) elseif run > 3 then step(1) end -- three in a row: a flick of the wrist is not a walk
        end
    end)
end
function motion.turning(on) -- the gyroscope spends more: only while someone is looking for something. Not inside its callback
    local t = topics.sensor_gyro
    if not on then
        topics.sensor_gyro = nil
        if t then ui.guard(function() t:unsubscribe() end)() end
        return
    end
    if t or resting or not topics.sensor_accel then return end
    listen("sensor_gyro", function(s, dt)
        local x, y, z = 0, 0, 1
        if up then
            local l = (up[1] ^ 2 + up[2] ^ 2 + up[3] ^ 2) ^ 0.5
            if l > 1 then x, y, z = up[1] / l, up[2] / l, up[3] / l end
        end
        local w = s.x * x + s.y * y + s.z * z -- only what goes around the vertical
        if math.abs(w) > 0.06 then turned(w * dt) end
    end)
end
function motion.stop() -- never inside the sensors' own callbacks
    local list = topics
    topics, heard = {}, 0
    for _, t in pairs(list) do t:unsubscribe() end
end
-- With the screen dark nothing else runs, so it has to rest from inside a callback of the accelerometer, which therefore
-- stays, slowly, until the screen comes back.
function motion.rest()
    if resting then return end
    resting = true
    if topics.sensor_gyro then topics.sensor_gyro:unsubscribe(); topics.sensor_gyro = nil end
    if topics.sensor_accel then topics.sensor_accel:frequency(1) end
end
function motion.tidy() if resting and next(topics) then motion.stop() end end -- from any other callback, in the dark
function motion.stopAt(t) limit = t end -- nil: no limit
function motion.tapped() quiet, run = now + 0.4, 0 end -- a finger shakes the band too
function motion.works() return not resting and heard > 0 and os.time() - heard < 3 end
return motion
