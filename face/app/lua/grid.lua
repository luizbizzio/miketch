-- A drawing made of square cells, each line put together from as few boxes as possible.
-- On the full screen there may be more rows above and below: "extra" of each, whose cells go on in both directions.
-- shade(i) says the color of cell i (0 is the first, then line by line), or nil where nothing is drawn.
local ui = require("ui")
local px = ui.px
local Grid = {}
Grid.__index = Grid
function Grid.new(parent, cols, rows, size, shade, extra)
    local self = setmetatable({ cols = cols, rows = rows, size = size, shade = shade, extra = extra or 0, changed = {}, free = { made = 0 } }, Grid)
    for y = -self.extra, rows + self.extra - 1 do self[y] = ui.boxes(parent, self.free) end
    self:all()
    return self
end
function Grid:all() for y = -self.extra, self.rows + self.extra - 1 do self.changed[y] = true end end
function Grid:boxes() return self.free.made - #self.free end
function Grid:draw()
    if self.look ~= ui.look then
        self.look = ui.look
        for y = -self.extra, self.rows + self.extra - 1 do self[y]:paint() end
        self:all()
    end
    local cols, size, shade = self.cols, self.size, self.shade
    local px, down = px, 0
    if ui.whole then px, down = function(v) return math.floor(v * 7 / 4) end, 84 end -- as large as standing up, in the middle
    local list = self.changed
    self.changed = {} -- never empty a table while going through it: see ui.flush
    for y in pairs(list) do
        local line, n, base = self[y], 0, y * cols
        local top, tall = px(y * size), px((y + 1) * size) - px(y * size)
        local from, last
        local out = not ui.whole and (y < 0 or y >= self.rows)
        for x = 0, cols do
            local now
            if x < cols and not out then now = shade(base + x) end
            if now ~= last then
                if last then
                    n = n + 1
                    line:put(n, px(from * size), top + down, px(x * size) - px(from * size), tall, last)
                end
                from, last = x, now
            end
        end
        line:stop(n)
    end
end
return Grid
