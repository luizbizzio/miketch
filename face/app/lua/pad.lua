-- The drawing pad of Memo Pad and Roulette: 78 x 75 cells of 2 x 2 pixels, at the corner of the screen.
-- "ink" is what shows; "mark" is the game's own list of touched cells, which starts empty in every visit.
-- The screen is cut in 25 tiles of 16 x 16 cells (56 x 56 band pixels, or 64 x 64 on the other two screens). A tile that changes is written again as a small
-- PNG in /tmp, which is memory, so a long stroke costs the same as a short one. What is kept is one bit per cell in /data.
local lvgl = require("lvgl")
local ui = require("ui")
local png = require("png")
local places = require("places")
local px = ui.px
local W, H = 78, 75
local WORDS = 5 -- numbers of 16 cells in each line
local Pad = { W = W, H = H }
Pad.__index = Pad

function Pad.index(x, y) return x + y * W end

---- tiles ----
local wide = {} -- 8 cells, 28 pixels: they are 4 and 3 pixels wide in turns
local function widen(byte)
    local v = wide[byte]
    if not v then
        v = 0
        for i = 7, 0, -1 do
            local n = i % 2 == 1 and 4 or 3
            v = v << n | (byte >> i & 1 == 1 and (1 << n) - 1 or 0)
        end
        wide[byte] = v
    end
    return v
end
local lines = {} -- by number of 16 cells: the bytes of the line repeated, their CRC, their sum and the sum of their sums (for Adler-32)
local function line(word, times, cells) -- cells: how many, when each is 4 pixels wide
    local key = word + ((cells or 0) * 8 + times) * 65536
    local l = lines[key]
    if l then return l end
    local bytes
    if cells then
        bytes = { 0 }
        for i = 1, (cells + 1) // 2 do -- 4 pixels each, two in a byte
            local two = word >> 16 - 2 * i & 3
            bytes[i + 1] = (two >> 1) * 240 + (two & 1) * 15
        end
    else
        local a, b = widen(word >> 8), widen(word & 255)
        bytes = { 0, a >> 20, a >> 12 & 255, a >> 4 & 255, (a & 15) << 4 | b >> 24, b >> 16 & 255, b >> 8 & 255, b & 255 }
    end
    local text, a, b = string.char(table.unpack(bytes)):rep(times), 0, 0
    for _, v in ipairs(bytes) do a = a + v; b = b + a end
    l = { text, png.crc(0, text), a * times, b * times + #bytes * a * (times * (times - 1) // 2) }
    lines[key] = l
    lines.count = (lines.count or 0) + 1
    if lines.count > 600 then lines = {} end
    return l
end
local heads, tail = {}, nil
local function tilePicture(pad, tx, ty) -- and where it goes, on the band
    local cols, tall = math.min(16, W - 16 * tx), math.min(16, H - 16 * ty)
    local x, y, w, h
    if ui.whole then x, y, w, h = pad.place[1] + 64 * tx, pad.place[2] + 64 * ty, 4 * cols, 4 * tall
    else
        local left, top = px(32 * tx), px(32 * ty)
        x, y, w, h = ui.rect(left, top, px(32 * tx + 2 * cols) - left, px(32 * ty + 2 * tall) - top, ui.H)
    end
    local key = ui.theme * 65536 + w * 256 + h
    if not heads[key] then
        heads[key] = png.START .. png.chunk("IHDR", png.big(w) .. png.big(h) .. "\1\3\0\0\0") .. png.palette { ui.color(1), ui.color(4) }
        tail = png.chunk("IEND", "")
    end
    local rows, a, b, n = {}, 1, 0, 0
    local function add(l)
        rows[#rows + 1] = l
        b = b + #l[1] * a + l[4]
        a = a + l[3]
        n = n + #l[1]
    end
    if ui.wide then -- each line of the picture is a column of the drawing, from the bottom up
        local columns = {}
        for c = 1, cols do columns[c] = 0 end
        for r = 0, tall - 1 do
            local word, bit = pad.words[(16 * ty + r) * WORDS + tx] or 0, 0x8000 >> tall - 1 - r
            local c = 1
            while word ~= 0 do
                if word & 0x8000 ~= 0 then columns[c] = columns[c] | bit end
                word, c = word << 1 & 0xFFFF, c + 1
            end
        end
        for c = 1, cols do add(line(columns[c], 4, tall)) end
    elseif ui.whole then
        for r = 0, tall - 1 do add(line(pad.words[(16 * ty + r) * WORDS + tx] or 0, 4, cols)) end
    else
        for r = 0, tall - 1 do add(line(pad.words[(16 * ty + r) * WORDS + tx] or 0, r % 2 == 0 and 4 or 3)) end
    end
    return heads[key] .. png.blocks("IDAT", "\x78\1\1" .. string.char(n & 255, n >> 8 & 255, ~n & 255, ~n >> 8 & 255), rows,
        png.big(b % 65521 << 16 | a % 65521)) .. tail, x, y, w, h
end

---- the pad ----
local LIST = "/tmp/miketch_files.txt" -- what is there now, for the next time the face opens to clean it
local folder, serial = "/tmp/miketch_" .. os.time() .. "_", 0
local alive = {}
local function remove(name)
    alive[name] = nil
    if os.remove then pcall(os.remove, name) end
end
local cleaned
local function clean()
    if cleaned then return end
    cleaned = true
    for name in (ui.read(LIST) or ""):gmatch("%S+") do -- only what this file makes, whatever the list says
        if name:find("^/tmp/miketch_%d+_%d+%.png$") or name:find("^/data/miketch_tmp%d+_%d+%.png$") then remove(name) end
    end
end
local function temporary(text) -- another name each time, because LVGL remembers pictures by their names
    serial = serial + 1
    if serial == 1 and not pcall(ui.write, folder .. "1.png", text) then folder = "/data/miketch_tmp" .. os.time() .. "_" end
    local name = folder .. serial .. ".png"
    ui.write(name, text)
    alive[name] = true
    return name
end
local function list()
    local t = {}
    for name in pairs(alive) do t[#t + 1] = name end
    if #t > 0 then pcall(ui.write, LIST, table.concat(t, "\n")) end
end
function Pad.new(name, no) -- no: the app
    local self = setmetatable({ name = name, place = places[no].pad, words = {}, mark = {}, tiles = {}, changed = {} }, Pad)
    local text = ui.read("/data/miketch_" .. name .. ".bin")
    if text and #text == 2 * WORDS * H then
        for i = 0, WORDS * H - 1 do
            local a, b = text:byte(2 * i + 1, 2 * i + 2)
            if a + b > 0 then self.words[i] = a << 8 | b end
        end
    end
    clean()
    return self
end
function Pad:build(root) self.root = ui.full(root) end
function Pad:store()
    if self.at then ui.store(self) return end -- not in the middle of a stroke
    if not self.dirty then return end
    local t = {}
    for i = 0, WORDS * H - 1 do
        local w = self.words[i] or 0
        t[i + 1] = string.char(w >> 8, w & 255)
    end
    ui.replace("/data/miketch_" .. self.name .. ".bin", table.concat(t))
    self.dirty = false
end
function Pad:has(x, y) return (self.words[y * WORDS + x // 16] or 0) & 0x8000 >> x % 16 ~= 0 end
function Pad:set(i, on)
    local x, y = i % W, i // W
    local w, bit = y * WORDS + x // 16, 0x8000 >> x % 16
    local old = self.words[w] or 0
    local new = on and old | bit or old & ~bit
    if new == old then return end
    self.words[w] = new
    self.changed[y // 16 * WORDS + x // 16] = true
    self.dirty = true
end
function Pad:open() self.mark, self.at, self.last = {}, nil, nil end
function Pad:close()
    self.at, self.last = nil, nil
    if self.dirty then ui.store(self) end
    list()
end
function Pad:clear()
    self.words, self.mark, self.dirty = {}, {}, true
    for t in pairs(self.tiles) do self.changed[t] = true end
    ui.store(self)
end
function Pad:cell() -- edges as in the game
    if not self.at then return nil end
    local x, y = math.floor(self.at[1]), math.floor(self.at[2])
    if x >= 0 and y >= 0 and x < 2 * W and y < 2 * H then return { x // 2, y // 2 } end
end
function Pad:line(from, to, plot) -- cells between two points, both ends left out (12-bit fixed point, like the game)
    local x, y, ex, ey = from[1], from[2], to[1], to[2]
    local dx, dy = math.abs(ex - x), math.abs(ey - y)
    local flat = dx > dy
    local n, d, e = flat and dx or dy, flat and ex - x or ey - y, flat and ey - y or ex - x
    local dir = d > 0 and 1 or -1
    local step = 0
    if n > 0 then step = math.abs(e) * 4096 // n; if e < 0 then step = -step end end
    local v = (flat and y or x) * 4096
    for i = 1, n - 1 do
        v = v + step
        local a, b = (flat and x or y) + dir * i, v // 4096
        local cx, cy = flat and a or b, flat and b or a
        if cx >= 0 and cx < W and cy >= 0 and cy < H then plot(cx, cy, flat) end
    end
end
function Pad:draw()
    if self.look ~= ui.look then
        self.look = ui.look
        for i, w in pairs(self.words) do
            if w ~= 0 then self.changed[i // WORDS // 16 * WORDS + i % WORDS] = true end
        end
        for t in pairs(self.tiles) do self.changed[t] = true end
    end
    if not next(self.changed) then return end
    local list = self.changed
    self.changed = {}
    for t in pairs(list) do
        local tx, ty, tile = t % WORDS, t // WORDS, self.tiles[t]
        local picture, x, y, w, h = tilePicture(self, tx, ty)
        local name = temporary(picture)
        if tile then
            tile.o:set { x = x, y = y, w = w, h = h, src = name }
            remove(tile.name)
            tile.name = name
        else
            local o = lvgl.Image(self.root, { x = x, y = y, w = w, h = h, src = name })
            o:clear_flag(lvgl.FLAG.CLICKABLE)
            o:add_flag(lvgl.FLAG.EVENT_BUBBLE)
            self.tiles[t] = { o = o, name = name }
        end
    end
end
return Pad
