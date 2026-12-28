-- What every app uses: pictures on the game's grid, the light and dark of the screen, vibration and saved values.
local lvgl = require("lvgl")
local art = require("art")
local png = require("png")
local places = require("places")
local ui = {}
local path = SCRIPT_PATH or "/"

---- the three screens ----
-- Standing up, the 192 x 160 screen of the game is 1.75 times larger, from side to side. Lying down (ui.wide), the top of the
-- band is at the left and everything is exactly double. The band itself does not know: apps and casing give places as they
-- are seen, and ui.rect turns them. On the full screen (ui.whole) there is no casing, and each app spreads its things over 336 x 448
-- pixels: places.lua. Whatever stays on the screen is placed again when ui.look changes.
ui.wide, ui.whole, ui.theme = false, false, 0
ui.look = 0 -- one number for the colors and the screen, and another one when their pictures have to be made again
local age = {} -- how many times the pictures of each look were deleted
local fulls = {} -- the boxes as large as the screen
local pack -- wide.lua or whole.lua, only read when needed
local function measure() -- ui.T: how tall what is seen is, for it goes on under the red buttons when they are hidden (ui.bare)
    if ui.whole then ui.X, ui.Y, ui.W, ui.H, ui.FACEW, ui.FACEH, ui.T = 0, 0, 336, 448, 336, 480, ui.bare and 480 or 448 return end
    if ui.wide then ui.X, ui.Y, ui.W, ui.H, ui.FACEW, ui.FACEH = 20, 8, 384, 320, 480, 336
    else ui.X, ui.Y, ui.W, ui.H, ui.FACEW, ui.FACEH = 0, 100, 336, 280, 336, 480 end
    ui.T = ui.H
end
measure()
function ui.px(n) return ui.wide and math.floor(n * 2) or math.floor(n * 7 / 4 + 0.5) end -- grid to band; images.py does the same sum
local px = ui.px
function ui.rect(x, y, w, h, tall) -- tall: the height of the parent, as it is seen
    if ui.wide then return tall - y - h, x, h, w end
    return x, y, w, h
end
function ui.grid(x, y, no) -- from a touch to the grid of the game; no: the app
    if ui.whole then return places[no].touch(x, y, places[no].grid) end
    if ui.wide then return (y - ui.X) / 2, (ui.FACEH - 1 - x - ui.Y) / 2 end
    return x * 4 / 7, (y - ui.Y) * 4 / 7
end
function ui.place(o, x, y, w, h, tall)
    x, y, w, h = ui.rect(x, y, w, h, tall or ui.H)
    o:set { x = x, y = y, w = w, h = h }
end
function ui.dye(theme) -- 0 to 7
    ui.theme = theme
    local look = theme + (ui.wide and 8 or ui.whole and 16 or 0)
    ui.look = look + 24 * (age[look] or 0) + (ui.whole and ui.bare and 0.5 or 0)
end
function ui.turn(to) -- 0 standing up, 1 lying down, 2 the full screen
    ui.wide, ui.whole = to == 1, to == 2
    pack = ui.wide and require("wide") or ui.whole and require("whole") or nil
    ui.fit()
end
function ui.fit() -- after another screen, or after the red buttons were shown or hidden
    ui.dye(ui.theme)
    measure()
    for _, o in ipairs(fulls) do o:set { w = ui.wide and ui.H or ui.W, h = ui.wide and ui.W or ui.T } end
end
-- The area of places.lua for what is made next: the k-th of the app with that number.
function ui.at(no, k) ui.area = places[no][k] end
local ALL = { 2, 0, 0 } -- for the backgrounds, which are as large as the screen

-- Every callback goes through here: a mistake is written on the casing instead of stopping the face.
function ui.guard(fn)
    return function(...)
        local ok, e = pcall(fn, ...)
        if not ok then
            ui.failed = tostring(e):sub(-70) -- miketch.lua writes it if the label does not exist yet, and takes it away later
            if ui.errors then pcall(function() ui.errors:set { text = ui.failed } end) end
        end
    end
end

function ui.box(parent, x, y, w, h, color, tall)
    x, y, w, h = ui.rect(x, y, w, h, tall or ui.H)
    local o = lvgl.Object(parent, {
        x = x, y = y, w = w, h = h, bg_color = color or 0, bg_opa = color and lvgl.OPA(100) or 0,
        border_width = 0, outline_width = 0, pad_all = 0, radius = 0
    })
    o:clear_flag(lvgl.FLAG.SCROLLABLE)
    o:clear_flag(lvgl.FLAG.CLICKABLE)
    o:add_flag(lvgl.FLAG.EVENT_BUBBLE)
    return o
end

function ui.full(parent, color) -- as large as the screen of the game, in both ways
    local o = ui.box(parent, 0, 0, ui.W, ui.T, color)
    fulls[#fulls + 1] = o
    return o
end

-- Keeps the finger for this face: holding does not open the face list and dragging does not scroll the system's
-- pages (an LVGL tileview, reached through scroll chaining). The casing above the screen is left to the system.
function ui.capture(o)
    o:add_flag(lvgl.FLAG.CLICKABLE)
    o:clear_flag(lvgl.FLAG.EVENT_BUBBLE)
    ui.swipe(o, false)
end
function ui.swipe(o, free) -- free: dragging goes to the system after all; holding stays here
    for _, flag in ipairs { lvgl.FLAG.GESTURE_BUBBLE, lvgl.FLAG.SCROLL_CHAIN } do
        if free then o:add_flag(flag) else o:clear_flag(flag) end
    end
end

---- files ----
local function open(name, mode) -- a system may refuse a folder with an error, instead of saying no
    local ok, f, why = pcall(io.open, name, mode)
    if ok then return f, why end
    return nil, f
end
function ui.write(name, text)
    local f, why = open(name, "wb")
    if not f then error(why) end
    local ok, e = f:write(text)
    local closed, late = f:close()
    if not (ok and closed) then error("not written: " .. tostring(e or late)) end -- a full disk only tells it here
end
function ui.replace(name, text) -- half a file must never stay: it only gets its name when complete
    local ok, why = pcall(ui.write, name .. ".tmp", text)
    if not ok then
        if os.remove then pcall(os.remove, name .. ".tmp") end -- the disk is full: half a file would only take more of it
        error(why, 0)
    end
    if not (os.rename and os.rename(name .. ".tmp", name)) then ui.write(name, text) end -- HyperOS 4 has no os.rename
end
function ui.read(name)
    local f = open(name, "rb")
    if not f then return nil end
    local text = f:read("a")
    f:close()
    return text
end

---- colors ----
-- The game has eight. Every picture and box made while ui.page is a list goes into that list, so that ui.paint can put
-- it in the color of the moment, and in its place when the band is held the other way.
function ui.color(shade, lit) return art.themes[ui.theme + 1][lit and 2 or 1][shade] end -- 1 screen, 2 light, 3 dark, 4 ink
function ui.paint(page)
    if page.look == ui.look then return end
    page.look = ui.look
    for _, item in ipairs(page) do item:paint() end
end
-- The package only brings the green pictures, and those for the other two screens all in one file each, wide.bin and whole.bin
-- (a package has less than 256). The others are made here the first time they are needed and kept beside them, or in /data if that folder
-- cannot be written, or in memory if the disk is full.
-- What stays on the disk is written down, so that another version of the face can delete it: Lua cannot list a folder.
local FOLDERS = { path, "/data/miketch_", "/tmp/miketch_" }
local ready = {}
local LIST = "/data/miketch_colors.txt" -- art.version, then one name in each line
local MOST = 4 -- looks to keep: each one has some 200 files
local kept, warming -- names from the oldest to the newest, and has[name] for each; fresh: not written down yet
local trash = {} -- names to delete, and has[name] while nobody wants them back
local function keep(name)
    if not kept then
        kept, trash.has = { has = {} }, {}
        function kept.store() ui.replace(LIST, table.concat({ art.version, table.concat(kept, "\n"), table.concat(trash, "\n") }, "\n") .. "\n") end
        for old in (ui.read(LIST) or ""):gmatch("[^\n]+") do
            local version = old:match("^[twf]%d_(%x+)_[%w_]+%.png$") -- only what this file makes, whatever the list says
            local to = version == art.version and kept or version and trash
            if to and not to.has[old] then to[#to + 1] = old; to.has[old] = true end
        end
    end
    if not name or kept.has[name] then return end
    trash.has[name] = nil
    kept[#kept + 1], kept.has[name], kept.fresh = name, true, true
    ui.store(kept, warming) -- while warming, only once at the end
end
local function source(name)
    if not pack then return assert(ui.read(path .. name .. ".png"), name) end
    local at, bin = assert(pack.files[name], name), path .. (ui.wide and "wide.bin" or "whole.bin")
    local f = assert(io.open(bin, "rb"))
    local ok, text = pcall(function()
        assert(f:seek("set", at[1]) == at[1])
        return f:read(at[2])
    end)
    f:close()
    if not (ok and text and #text == at[2]) then text = ui.read(bin):sub(at[1] + 1, at[1] + at[2]) end
    assert(#text == at[2], bin)
    return text
end
local function file(name, casing) -- the casing does not change with the colors
    local theme = casing and 0 or ui.theme
    if theme == 0 and not pack then return path .. name .. ".png" end
    local key = (ui.wide and "w" or ui.whole and "f" or "t") .. theme .. "_" .. art.version .. "_" .. name .. ".png"
    if ready[key] then return ready[key] end
    local ok, made = pcall(function()
        for _, folder in ipairs(FOLDERS) do
            local f = open(folder .. key, "rb")
            if f then
                f:close()
                if folder ~= FOLDERS[3] then keep(key) end
                return folder .. key
            end
        end
        local text = source(name)
        if theme > 0 then text = png.recolor(text, art.themes[theme + 1][name:find("_lit$") and 2 or 1]) end
        for i, folder in ipairs(FOLDERS) do
            if i == 3 and warming then return nil end -- memory is only for what is on the screen
            if pcall(ui.replace, folder .. key, text) then
                if folder ~= FOLDERS[3] then keep(key) end
                return folder .. key
            end
        end
        error("cannot write " .. key)
    end)
    if not ok then ui.guard(error)(made, 0); made = path .. (art.at[name] and name or "watch") .. ".png" end -- better green than nothing
    ready[key] = made
    return made
end
-- The oldest looks go to the trash when there are too many, but never the one in use, nor the casing, which has no theme.
local LETTER = { t = 0, w = 8, f = 16 }
local function dress(name) return not name:find("^.._%x+_case_") and not name:find("^.._%x+_btn_[lr]%d") and name:sub(1, 2) end
local function spare()
    local mine = (ui.wide and "w" or ui.whole and "f" or "t") .. ui.theme
    local seen, order = { [mine] = true }, {}
    for _, name in ipairs(kept) do
        local look = dress(name)
        if look and not seen[look] then seen[look] = true; order[#order + 1] = look end
    end
    if #order < MOST then return end
    local gone = {}
    for i = 1, #order + 1 - MOST do
        local look = LETTER[order[i]:sub(1, 1)] + math.tointeger(tonumber(order[i]:sub(2)))
        gone[order[i]], age[look] = true, (age[look] or 0) + 1
    end
    local rest = { has = {}, store = kept.store, fresh = true }
    for _, name in ipairs(kept) do
        local to = gone[dress(name)] and trash or rest
        to[#to + 1], to.has[name] = name, true
        if to == trash then ready[name] = nil end
    end
    kept = rest
end
local function sweep() -- a few at a time
    for _ = 1, math.min(#trash, 8) do
        local name = table.remove(trash)
        if trash.has[name] and os.remove then
            for i = 1, 2 do pcall(os.remove, FOLDERS[i] .. name) end
        end
        trash.has[name] = nil
    end
    kept.fresh = true
end
-- Taking a picture out of those files the first time is slow. While nothing moves they are taken one by one, before they are
-- needed, and what is too much is deleted. warm() is called now and then, and says if there is more to do.
local todo, warmed
function ui.warm()
    if #trash > 0 then sweep(); return true end
    if warmed ~= ui.look then
        warmed, todo = ui.look, {}
        for name in pairs(pack and pack.files or todo) do todo[#todo + 1] = name end
        spare()
        return true
    end
    local name = table.remove(todo)
    if name then
        warming = true
        if not file(name, not not (name:find("^case_") or name:find("^btn_"))) then todo = {} end -- the disk is full
        warming = false
    elseif kept.fresh then kept.fresh = nil; ui.store(kept) end
    return name ~= nil
end
local function own(item)
    if ui.page then ui.page[#ui.page + 1] = item end
    return item
end

-- Something that is only told to LVGL when it changes.
local Shown = {}
Shown.__index = Shown
function Shown:show(on)
    on = on and true or false
    if on == self.on then return end
    self.on = on
    if on then self.o:clear_flag(lvgl.FLAG.HIDDEN) else self.o:add_flag(lvgl.FLAG.HIDDEN) end
end
function ui.group(parent) -- a whole screen of the game, hidden
    local g = setmetatable({ o = ui.full(parent), on = true }, Shown)
    g:show(false)
    return g
end

-- The whole screen in one of the four colors.
local Tile = setmetatable({}, { __index = Shown })
Tile.__index = Tile
function Tile:paint() self.o:set { bg_color = ui.color(self.shade, self.lit) } end
function ui.tile(parent, shade)
    return own(setmetatable({ o = ui.full(parent, ui.color(shade)), shade = shade, on = true }, Tile))
end

function ui.image(parent, x, y, w, h, src, tall) -- in band pixels
    x, y, w, h = ui.rect(x, y, w, h, tall or ui.H)
    local o = lvgl.Image(parent, { x = x, y = y, w = w, h = h, src = src })
    o:clear_flag(lvgl.FLAG.CLICKABLE)
    o:add_flag(lvgl.FLAG.EVENT_BUBBLE)
    return o
end
-- A picture of the casing, always the same color, in band pixels.
local Raw = {}
Raw.__index = Raw
function Raw:set(name)
    if name == self.name then return end
    self.name = name
    if not self.away then self.o:set { src = file(name, true) } end
end
function Raw:hide(away) -- the full screen has no casing
    self.away = away
    if away then self.o:add_flag(lvgl.FLAG.HIDDEN) else self.o:clear_flag(lvgl.FLAG.HIDDEN) end
end
function Raw:place(x, y, w, h)
    ui.place(self.o, x, y, w, h, ui.FACEH)
    self.o:set { src = file(self.name, true) }
end
function ui.raw(parent, x, y, w, h, name)
    local have = not ui.whole or pack.files[name]
    return setmetatable({ o = ui.image(parent, x, y, w, h, file(have and name or "btn_l0", true), ui.FACEH), name = name }, Raw)
end

-- A picture of the game, placed on the grid. Its frames (from 0) come in one sheet, seen through a box of the size of
-- one frame, or in one file each when they are large. See art.lua, wide.lua and whole.lua.
local SCALES = { [2] = "", [2.5] = "_l", [1.75] = "_s", [1.875] = "_m", [1.5] = "_t" } -- part of the names in whole.lua
local Sprite = setmetatable({}, { __index = Shown })
Sprite.__index = Sprite
function Sprite:paint() self.seen = nil; self:put() end
function Sprite:put() -- tells LVGL as little as possible: this runs many times per frame
    local name, frame, x, y = self.name, self.frame, self.x, self.y
    if ui.whole then
        local a = self.area
        name = name .. SCALES[a[1]]
        if self.back and ui.bare and pack.at["tall_" .. name] then name = "tall_" .. name end -- it has a taller one
        x, y = math.floor(a[2] + x * (a[4] or a[1]) + 0.5), math.floor(a[3] + y * (a[5] or a[1]) + 0.5)
    else x, y = px(x), px(y) end
    local at = (pack or art).at[name]
    if self.split then
        at = at[frame + 1]
        name = name .. frame
    elseif pack then
        if at[7] then name, frame = name .. "_" .. frame // at[7], frame % at[7] end
    elseif at[7] then
        frame = frame + at[7] * (at[8] == "xy" and self.x % 4 + self.y % 4 * 4 or (at[8] == "x" and self.x or self.y) % 4)
    end
    x, y = x + at[1], y + at[2]
    local dyed = self.seen ~= ui.look -- the first time, or everything changed
    local was, trim = self.at, self.trim
    local dx, dy, wide, tall = 0, 0, at[3], at[4]
    if trim then -- the part of the frame that has something, on the grid: the rest would be drawn again for nothing
        if trim.of ~= wide then
            local s, floor = wide / trim.size, math.floor
            trim.of, trim.x, trim.y = wide, floor(trim[1] * s), floor(trim[2] * s)
            trim.w, trim.h = -floor(-trim[3] * s) - trim.x, -floor(-trim[4] * s) - trim.y
        end
        dx, dy, wide, tall = trim.x, trim.y, trim.w, trim.h
        x, y = x + dx, y + dy
    end
    local new = dyed or trim ~= self.cut or at ~= was and (at[1] ~= was[1] or at[2] ~= was[2] or at[3] ~= was[3] or at[4] ~= was[4] or at[5] ~= was[5] or at[6] ~= was[6])
    if new then ui.place(self.o, x, y, wide, tall)
    elseif x ~= self.px or y ~= self.py then
        if ui.wide then self.o:set { x = ui.H - y - tall, y = x } else self.o:set { x = x, y = y } end
    end
    if self.o ~= self.img and (new or frame ~= self.cell) then
        local left, top = -(frame % at[5]) * at[3] - dx, -(frame // at[5]) * at[4] - dy
        local w, h = at[3] * at[5], at[4] * -(-at[6] // at[5])
        if new then ui.place(self.img, left, top, w, h, tall)
        elseif ui.wide then self.img:set { x = tall - top - h, y = left }
        else self.img:set { x = left, y = top } end
    end
    self.seen, self.at, self.cut, self.px, self.py, self.cell = ui.look, at, trim, x, y, frame
    if dyed or name ~= self.src then self.src = name; self.img:set { src = file(name) } end
end
function Sprite:set(frame)
    if frame ~= self.frame then self.frame = frame; self:put() end
end
function Sprite:move(x, y)
    if x ~= self.x or y ~= self.y then self.x, self.y = x, y; self:put() end
end
function Sprite:go(x, y, frame) -- both at once
    if x ~= self.x or y ~= self.y or frame ~= self.frame then self.x, self.y, self.frame = x, y, frame; self:put() end
end
function Sprite:change(name, frame, trim) -- another picture, made in the same way; trim: see put
    if name ~= self.name or frame ~= self.frame then self.name, self.frame, self.trim = name, frame, trim; self:put() end
end
function Sprite:look(name) self:change(name, self.frame, self.trim) end
function ui.sprite(parent, x, y, name, frame, back, trim)
    local at = assert(art.at[name], name) -- how it is made does not depend on the way to hold it
    local s = setmetatable({ name = name, split = type(at[1]) == "table", x = x, y = y, frame = frame or 0, on = true, area = ui.area, back = back, trim = trim }, Sprite)
    if s.split or at[6] == 1 then
        s.o = ui.image(parent, 0, 0, 0, 0)
        s.img = s.o
    else
        s.o = ui.box(parent, 0, 0, 0, 0)
        s.img = ui.image(s.o, 0, 0, 0, 0)
    end
    s:put()
    return own(s)
end

function ui.back(parent, name) -- the background of an app
    local area = ui.area
    ui.area = ALL
    local s = ui.sprite(parent, 0, 0, name, 0, true)
    ui.area = area
    return s
end

-- A number: one sprite for each digit, step pixels apart. At least "least" digits show, all of them if it is not given.
local TENS = { [0] = 1, 10, 100, 1000, 10000 }
local Number = {}
Number.__index = Number
function Number:set(value) -- nil or false: nothing shows
    local count = #self
    for i, digit in ipairs(self) do
        local ten = TENS[count - i]
        digit:show(value and (i > count - self.least or value >= ten))
        if digit.on then digit:set(value // ten % 10) end
    end
end
function ui.number(parent, x, y, step, count, name, least)
    local t = setmetatable({ least = least or count }, Number)
    for i = 1, count do t[i] = ui.sprite(parent, x + step * (i - 1), y, name) end
    return t
end

-- Boxes in the four colors, made when needed and used again: what is drawn by hand on the band.
local Boxes = {}
Boxes.__index = Boxes
function Boxes:paint() for _, b in ipairs(self) do if b.on then b.shade = nil end end end -- the owner puts them again
function Boxes:put(i, x, y, w, h, shade)
    local b = self[i]
    if not b then
        b = table.remove(self.free)
        if not b then b = setmetatable({ o = ui.box(self.parent, 0, 0, 0, 0, 0), on = true }, Shown); self.free.made = (self.free.made or 0) + 1 end
        self[i] = b
    end
    if b.x ~= x or b.y ~= y or b.w ~= w or b.h ~= h or b.shade ~= shade then
        b.x, b.y, b.w, b.h, b.shade = x, y, w, h, shade
        x, y, w, h = ui.rect(x, y, w, h, ui.H)
        b.o:set { x = x, y = y, w = w, h = h, bg_color = ui.color(shade, self.lit) }
    end
    b:show(true)
end
function Boxes:stop(n) -- the ones after n are not needed now
    for i = #self, n + 1, -1 do
        self[i]:show(false)
        self[i].shade = nil
        self.free[#self.free + 1] = table.remove(self)
    end
end
function ui.boxes(parent, free) return setmetatable({ parent = parent, free = free or {} }, Boxes) end

function ui.timer(period, fn) -- paused, and never deleted
    local t = lvgl.Timer { period = period, paused = true, repeat_count = -1, cb = ui.guard(fn) }
    t:pause()
    return t
end

---- vibration ----
-- Firmware 2.1.59 takes a table and gives back a number: negative when it refuses, otherwise what cancel needs.
-- The 9 Pro also feels CLOCK_ALARM, but the 10 Pro stays still with it.
local KIND = { light = "KEY_BOARD", medium = "SUCCESS", strong = "INCOMING_CALL" }
local vibrator, buzzing -- always inside ui.guard: without vibration everything else goes on, and a button must still change apps
ui.vibration = "on" -- or "off": then only the alarm and the timer vibrate
function ui.silence()
    local id = buzzing
    buzzing = nil
    if id then ui.guard(function() vibrator.cancel(id) end)() end
end
function ui.vibrate(force)
    if ui.vibration == "off" and force ~= "strong" then return end
    ui.silence()
    ui.guard(function()
        vibrator = vibrator or require("vibrator")
        local id = vibrator.start { type = vibrator.type[KIND[force]], is_repeat = false }
        if math.type(id) == "integer" and id >= 0 then buzzing = id end
    end)()
end

---- saved values: one "name=value" per line ----
-- Memory is lost when the band restarts, and maybe when another face is chosen. Written 2 s after the last change,
-- not at every tap, to spare the flash.
local FILE = "/data/miketch.txt"
local saved
local dirty, wait, later = false, 0, {}
local writer
local late -- something could not be written
local function soon(seconds)
    wait = seconds or 2
    writer = writer or ui.timer(1000, function()
        wait = wait - 1
        if wait <= 0 then ui.flush() end
    end)
    writer:resume()
end
function ui.flush()
    if writer then writer:pause() end
    local list = later
    later = {} -- never empty a table while going through it: this Lua may stop with "invalid key to 'next'"
    local failed = false
    local function try(fn, ...)
        local done = false
        ui.guard(function(...) fn(...); done = true end)(...)
        failed = failed or not done
        return done
    end
    for thing in pairs(list) do
        if not try(thing.store, thing) then later[thing] = true end
    end
    if dirty then
        local lines = {}
        for k, v in pairs(saved) do lines[#lines + 1] = k .. "=" .. v end
        table.sort(lines)
        dirty = not try(ui.replace, FILE, table.concat(lines, "\n") .. "\n")
    end
    if failed then soon(30) -- the disk may be full for now
    elseif late and ui.errors then ui.failed = nil; ui.errors:set { text = "" } end
    late = failed
end
ui.guard(keep)() -- when the face opens
function ui.store(thing, quiet) -- thing:store() will be called when it is time to write; quiet: together with something else
    later[thing] = true
    if not quiet then soon() end
end
function ui.load(name, default, most) -- most: the largest value that makes sense
    if not saved then
        saved = {}
        for k, v in (ui.read(FILE) or ""):gmatch("(%w+)=(%d+)") do
            saved[k] = #v < 10 and math.tointeger(tonumber(v)) or v -- long ones are lists of digits
        end
    end
    local v = saved[name]
    if type(v) ~= type(default) or most and v > most then return default end -- a damaged file must not break an app
    return v
end
function ui.save(name, value, quiet) -- quiet: write it together with something else
    ui.load(name, 0)
    if saved[name] == value then return end
    saved[name] = value
    if not quiet then dirty = true; soon() end
end

ui.bare = ui.load("setbuttons", 0) > 0
ui.turn(ui.load("setscreen", 0, 2))
return ui
