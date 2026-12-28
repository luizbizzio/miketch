-- App 13, Marking Map: six markers to leave anywhere on the map of Sinnoh. A touch within 8 pixels takes one, which
-- doubles in size and stays with the finger. The blinking mark is where you are (world.lua); the secret places and the
-- roaming Pokémon of the game are left out.
local ui = require("ui")
local world = require("world")
local app = { no = 13 }
local place = require("places")[13].place
local at, order, held = {}, { 1, 2, 3, 4, 5, 6 }, nil -- order: the first is on top
do
    local text = ui.load("map", "")
    for i = 1, 6 do at[i] = { 88 + 16 * i, 152 } end
    if #text == 36 then
        for i = 1, 6 do
            local x, y = tonumber(text:sub(6 * i - 5, 6 * i - 3)), tonumber(text:sub(6 * i - 2, 6 * i))
            if x and y and x < 192 and y < 160 then at[i] = { math.tointeger(x), math.tointeger(y) } end
        end
    end
end
local marks, big, here, n = {}, nil, nil, 0

function app.build(root)
    ui.back(root, "map")
    for i = 6, 1, -1 do marks[i] = ui.sprite(root, 0, 0, "map_mark") end
    big = ui.sprite(root, 0, 0, "map_held")
    here = ui.sprite(root, 0, 0, "map_here")
end
function app.enter() order, held, n = { 1, 2, 3, 4, 5, 6 }, nil, 0 end
function app.up()
    if not held then return end
    held = nil
    local t = {}
    for i = 1, 6 do t[i] = ("%03d%03d"):format(at[i][1], at[i][2]) end
    ui.save("map", table.concat(t))
end
app.leave = app.up
function app.drag() return true end
local function find(x, y)
    local best, far
    for k = 1, 6 do
        local p = at[order[k]]
        local d = math.max(math.abs(p[1] - x), math.abs(p[2] - y))
        if d <= 8 then return k end
        if d <= 16 and (not best or d < far) then best, far = k, d end -- wider than the game, for a finger
    end
    return best
end
function app.down(x, y)
    x, y = math.floor(x), math.floor(y)
    local k = find(x, y)
    if not k then return end
    held = table.remove(order, k)
    table.insert(order, 1, held)
    at[held] = { math.max(x, 0), math.max(y, 0) } -- the full screen has some room above the map
    ui.vibrate("light")
end
function app.move(x, y)
    if not held then return end
    x, y = math.floor(x), math.floor(y)
    if x < 0 or y < 0 or x >= 192 or y >= 160 then app.up() else at[held] = { x, y } end
end
function app.pass() n = n + 1 end
function app.frame()
    app.pass()
    return held and true or 15 - n % 15
end
function app.draw()
    for k, mark in ipairs(marks) do
        local i = order[k]
        local it = i == held and big or mark
        it:set(i - 1)
        local x, y = at[i][1], at[i][2]
        if ui.whole then x, y = place(x, y) end
        it:move(x - 16, y - 16)
        mark:show(i ~= held)
    end
    big:show(held)
    here:move(world.at())
    here:show(n % 30 < 15)
end
return app
