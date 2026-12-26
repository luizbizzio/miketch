-- App 19, Roulette: draw anything on the wheel, start the arrow and stop it. Clean again when another app is chosen.
local ui = require("ui")
local Pad = require("pad")
local Hand = require("hand")
local app = { no = 19 }
local index = Pad.index
local PLACES = { 14, 60, 106 } -- start, stop, clear
local pad, hand, arrow, still
local art = {}
local sub, spin, angle, speed, stop, delay = "draw", nil, ui.load("arrow", 0, 65535), 0, false, 0
local buttons = require("buttons").new({ { 151, 18, 191, 50 }, { 151, 64, 191, 96 }, { 151, 110, 191, 142 } },
    function(i) return sub == (i == 2 and "spin" or "draw") end)

function app.build(root)
    pad = Pad.new("roulette", 19)
    pad:build(root)
    ui.back(root, "roulette") -- the window of this picture is open
    still = ui.group(root)
    hand = Hand.new(still.o, require("hands").spinner, 0, 80, 80)
    arrow = ui.sprite(root, 48, 48, "arrow0") -- 64 x 64, its middle at 80, 80
    for i, y in ipairs(PLACES) do ui.at(19, i + 1); art[i] = ui.sprite(root, 151, y, "roul_btn" .. (i - 1)) end
end
function app.enter()
    pad:open()
    buttons:reset()
    sub, spin = "draw", nil
end
function app.restart()
    if next(pad.words) then pad:clear() end
    angle = 0
    ui.save("arrow", 0)
end
function app.leave()
    pad:close()
    buttons:reset()
    sub, spin = "draw", nil
end
local function turn() angle = (angle + speed) % 65536 end -- 65536 is a full turn
local function step()
    local s = buttons.state
    if sub == "draw" then
        if s == "tap" and buttons.id == 1 then
            buttons.state = nil
            sub, spin, speed, stop = "spin", "up", 336, false
            turn()
            return
        elseif s == "touch" and buttons.id == 3 then
            buttons.state = nil
            sub = "clear"
            return
        end
        local from, c = pad.last, pad:cell()
        if c and (pad.at[1] >= 155 or pad.at[2] >= 149) then c = nil end
        if not from then -- a stroke only starts on a cell not touched yet
            if c then
                local i = index(c[1], c[2])
                if not pad.mark[i] then pad.mark[i] = true; pad:set(i, true); pad.last = c end
            end
            return
        end
        pad.last = c
        if not c or from[1] == c[1] and from[2] == c[2] then return end
        pad:line(from, c, function(x, y, wide)
            local i = index(x, y)
            if pad.mark[i] then return end
            if not wide then pad.mark[i] = true end
            pad:set(i, true)
        end)
        pad:set(index(c[1], c[2]), true)
    elseif sub == "spin" then
        if s == "tap" then
            buttons.state = nil
            if buttons.id == 2 then sub, stop = "stop", true end
        end
    elseif sub == "stop" then
        buttons.state = nil -- a touch meanwhile does nothing
        if not spin then sub = "draw" end
    elseif s == "drag" or s == "tap" then
        if s == "tap" then pad:clear() end
        sub = "draw"
    end
end
function app.frame()
    step()
    if spin == "up" then
        turn()
        speed = speed + 336
        if speed >= 12288 then speed, spin = 12288, "full" end
    elseif spin == "full" then
        turn()
        if stop then delay, speed, spin = math.random(0, 7), 6656, "brake" end
    elseif spin == "brake" then
        turn()
        if delay == 0 then delay = -1 else spin = "slow" end
    elseif spin == "slow" then
        if speed > 80 then speed = speed - 80; turn() else spin = nil; ui.save("arrow", angle); ui.vibrate("medium") end
    end
    return sub ~= "draw" or pad.at ~= nil
end
function app.drag(x, y) return (x - 80) ^ 2 + (y - 80) ^ 2 < 76 ^ 2 end -- the wheel
function app.down(x, y)
    buttons:down(x, y)
    if app.drag(x, y) then pad.at = { x, y } end
    step()
end
function app.move(x, y)
    buttons:move(x, y)
    if pad.at then pad.at = { x, y } end
end
function app.up(ok) buttons:up(ok); step(); pad:close() end
-- While it turns, the nearest of 128 pictures; when it stops, the exact arrow, which takes too long to draw at every frame.
function app.point(a, exact)
    exact = exact and a % 512 ~= 0
    if exact then hand:draw(a)
    else
        local k = (a + 256) // 512 % 128
        arrow:change("arrow" .. k // 4, k % 4)
    end
    still:show(exact)
    arrow:show(not exact)
end
function app.draw()
    pad:draw()
    app.point(angle, not spin)
    local busy = sub ~= "draw"
    art[1]:set((busy and sub ~= "clear" or buttons.held == 1) and 1 or 0)
    art[2]:set((sub ~= "spin" or buttons.held == 2) and 1 or 0)
    art[3]:set(busy and 1 or 0)
end
return app
