-- App 3, Memo Pad: pen and eraser. The finger is read once per frame and the gaps are filled with a line.
local ui = require("ui")
local Pad = require("pad")
local app = { no = 3 }
local index = Pad.index
local pad
local pen = true
local tools = {}

function app.build(root)
    pad = Pad.new("memo", 3)
    pad:build(root)
    ui.back(root, "memo") -- the window of this picture is open
    for i = 1, 2 do ui.at(3, i); tools[i] = ui.sprite(root, 160, 80 * i - 80, "memo_tool") end
end
function app.enter() pen = true; pad:open() end
function app.leave() pad:close() end
local function around(x, y, fn) -- the eraser is 4 x 4 cells
    for j = math.max(y - 2, 0), math.min(y + 1, Pad.H - 1) do
        for i = math.max(x - 2, 0), math.min(x + 1, Pad.W - 1) do fn(index(i, j)) end
    end
end
local function erase(i) pad:set(i, false) end
local function forget(i) pad.mark[i] = nil end
local function dab(x, y) if pen then pad:set(index(x, y), true) else around(x, y, erase) end end
local function step()
    local c, from = pad:cell(), pad.last
    pad.last = c
    if not c then return end
    local x, y = c[1], c[2]
    if not from then
        pad.mark[index(x, y)] = pen or nil
        dab(x, y)
        return
    end
    if from[1] == x and from[2] == y then return end
    pad:line(from, c, function(cx, cy)
        local i = index(cx, cy)
        if pen and pad.mark[i] then return end
        if not pen then around(cx, cy, forget) end
        pad.mark[i] = pen or nil
        dab(cx, cy)
    end)
    if not pen then around(x, y, forget) end
    dab(x, y)
end
function app.drag(x, y) return x < 160 and y >= 0 end -- the paper, not the tools
function app.down(x, y)
    if not app.drag(x, y) then return end
    pad.at = { x, y }
    step()
end
function app.move(x, y) if pad.at then pad.at = { x, y } end end
function app.tap(x, y)
    if x < 164 or x >= 188 then return end
    local before = pen
    if y >= 8 and y < 72 then pen = false elseif y >= 88 and y < 152 then pen = true end
    if pen ~= before then ui.vibrate("light") end
end
function app.up() step(); pad:close() end
function app.frame()
    if not pad.at then return false end
    step()
    return true
end
function app.draw()
    pad:draw()
    tools[1]:set(pen and 0 or 2)
    tools[2]:set(pen and 3 or 1)
end
return app
