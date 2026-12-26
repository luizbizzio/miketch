-- Buttons with the game's rules: "touch" on press, "tap" on release inside, "drag" as soon as the finger slides off
-- (it must press again). Each is { x1, y1, x2, y2 } on the grid; works(i) says if it does something now.
local ui = require("ui")
local Buttons = {}
Buttons.__index = Buttons
function Buttons.new(rects, works) return setmetatable({ rects = rects, works = works, id = 0 }, Buttons) end
function Buttons:hit(x, y)
    for i, r in ipairs(self.rects) do
        if x >= r[1] and x < r[3] and y >= r[2] and y < r[4] then return i end
    end
end
function Buttons:reset() self.held, self.state = nil, nil end
function Buttons:down(x, y)
    self.held = self:hit(x, y)
    if not self.held then return end
    self.id, self.state = self.held, "touch"
    if not self.works or self.works(self.id) then ui.vibrate("light") end
end
function Buttons:move(x, y)
    if self.held and self:hit(x, y) ~= self.held then self.held, self.state = nil, "drag" end
end
function Buttons:up(ok)
    if self.held then self.held, self.state = nil, ok and "tap" or "drag" end
end
return Buttons
