-- Turns a hand (or the arrow of the Roulette) as the DS does, nearest pixel and 8.8 fixed point, so that the pixels are
-- the game's. Each stretch of a line becomes one box in the main color, with others above it for the rest.
local ui = require("ui")
local px = ui.px
local floor = math.floor
local SHADE = { ["@"] = 4, ["#"] = 3, o = 2, L = 1 }
local Hand = {}
Hand.__index = Hand
local function round(v) return math.floor(v + 0.5) end

local read = {} -- each drawing is only gone through once: the Analog Watch has two of each hand
local function shape(rows)
    local s = read[rows]
    if s then return s end
    local w, h = #rows[1], #rows
    s = { w = w, h = h, rows = {} }
    local ink, dark = 0, 0
    local left, right, top, bottom = w, 0, h, 0 -- where the drawing is
    for v, row in ipairs(rows) do
        local colors = {}
        s.rows[v] = colors
        local first = row:find("[^.]")
        if first then
            local last = #row:match("^(.-)%.*$")
            for u = first, last do colors[u] = SHADE[row:sub(u, u)] end
            left, right = math.min(left, first - 1), math.max(right, last)
            top, bottom = math.min(top, v - 1), v
            ink = ink + select(2, row:gsub("@", ""))
            dark = dark + select(2, row:gsub("#", ""))
        end
    end
    s.far = math.ceil((math.max(w // 2 - left, right - w // 2) ^ 2 + math.max(h // 2 - top, bottom - h // 2) ^ 2) ^ 0.5) + 1
    s.main = ink > dark and 4 or 3
    s.left, s.right = (left - w // 2) * 256, (right - w // 2) * 256 -- as 256ths from the middle
    s.top, s.bottom = (top - h // 2) * 256, (bottom - h // 2) * 256
    read[rows] = s
    return s
end
function Hand.new(parent, rows, cy, x, y)
    local self = setmetatable({ cy = cy, x = x, y = y, area = ui.area }, Hand)
    for k, v in pairs(shape(rows)) do self[k] = v end
    self.under = ui.boxes(ui.full(parent))
    self.over = ui.boxes(ui.full(parent))
    return self
end
-- x between which k * x + c stays from a to b, within what was there before
local function between(k, c, a, b, first, last)
    if k == 0 then
        if c < a or c >= b then return 1, 0 end
        return first, last
    end
    local p, q = (a - c) // k, (b - c) // k
    if p > q then p, q = q, p end
    return math.max(first, p - 1), math.min(last, q + 2)
end
function Hand:draw(angle, lit) -- 65536 is a full turn
    local look = ui.look
    if angle == self.angle and lit == self.lit and look == self.look then return end
    if lit ~= self.lit or look ~= self.look then
        self.under.lit, self.over.lit = lit, lit
        self.under:paint(); self.over:paint()
    end
    self.angle, self.lit, self.look = angle, lit, look
    local w, h, cy, rows, far, main = self.w, self.h, self.cy, self.rows, self.far, self.main
    local a = (angle // 16) * 2 * math.pi / 4096
    local s, c = round(math.sin(a) * 4096), round(math.cos(a) * 4096)
    local ps, ns, pc = s // 16, -s // 16, c // 16
    local X, Y = self.x + round(-s * cy / 4096) - w, self.y + round(c * cy / 4096) - h
    local under, over, n, k = self.under, self.over, 0, 0
    local px, py = px, px
    if ui.whole then -- twice as large
        local left, top = self.area[2], self.area[3]
        px, py = function(v) return floor(left + 2 * v) end, function(v) return floor(top + 2 * v) end
    end
    local halfw, halfh = w // 2 + 1, h // 2 + 1
    for y = math.max(h - far, 0), math.min(h + far, 2 * h - 1) do
        local dy = y - h
        local a1, a2 = between(pc, ps * dy, self.left, self.right, -w, w)
        a1, a2 = between(ns, pc * dy, self.top, self.bottom, a1, a2)
        local top, tall = py(Y + y), py(Y + y + 1) - py(Y + y)
        local first, from, shade
        local u, v = pc * a1 + ps * dy, ns * a1 + pc * dy
        for x = w + a1, w + a2 + 1 do -- only where the hand passes; the last one is always empty
            local row = x >= 0 and x < 2 * w and rows[v // 256 + halfh]
            local now = row and row[u // 256 + halfw] or nil
            u, v = u + pc, v + ns
            if now then first = first or x
            elseif first then
                n = n + 1
                under:put(n, px(X + first), top, px(X + x) - px(X + first), tall, main)
                first = nil
            end
            if now ~= shade then
                if shade and shade ~= main then
                    k = k + 1
                    over:put(k, px(X + from), top, px(X + x) - px(X + from), tall, shade)
                end
                from, shade = x, now
            end
        end
    end
    under:stop(n)
    over:stop(k)
end
return Hand
