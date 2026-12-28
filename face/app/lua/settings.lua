-- Settings, after the last app: not in the game.
local ui = require("ui")
local app = { no = 26 }
-- name in the file, number of values, first line in the sheet of texts, y on the grid
local ROWS = { { "setcase", 2, 0, 76 }, { "setvibration", 2, 2, 116 }, { "setscreen", 3, 4, 36 }, { "setbuttons", 3, 7, 76 } }
local now, rects = {}, {}
-- The lines, from the top. The full screen has no casing: there the second one is about the red buttons.
local LINES, WHOLE = { 3, 1, 2 }, { 3, 4, 2 }
local function row(i) return (ui.whole and WHOLE or LINES)[i] end
for i, r in ipairs(ROWS) do
    now[i] = math.min(ui.load(r[1], 0), r[2] - 1) -- vibration once had three values: the last two are "off" now
end
for _, i in ipairs(LINES) do
    local y = ROWS[i][4]
    rects[#rects + 1] = { 74, y, 98, y + 32 }   -- <
    rects[#rects + 1] = { 162, y, 186, y + 32 } -- >
    rects[#rects + 1] = { 98, y, 162, y + 32 }  -- the box between them
end
local buttons = require("buttons").new(rects)
local texts, arrows = {}, {}

function app.apply()
    ui.vibration = now[2] == 0 and "on" or "off"
    ui.casing:set(now[1] == 0 and "case_pink" or "case_blue")
    ui.bared(now[4] > 0, now[4] == 2)
end
function app.build(root)
    ui.back(root, "settings")
    for i = 1, 3 do
        local r = ROWS[LINES[i]]
        ui.at(26, i)
        texts[i] = ui.sprite(root, 98, r[4] + 8, "set_text", r[3])
        arrows[3 * i - 2] = ui.sprite(root, 74, r[4], "set_btn")
        arrows[3 * i - 1] = ui.sprite(root, 162, r[4], "set_btn", 2)
    end
end
function app.leave() buttons:reset() end
function app.down(x, y) buttons:down(x, y) end
function app.move(x, y) buttons:move(x, y) end
function app.up(ok)
    buttons:up(ok)
    if buttons.state == "tap" then
        local i = row((buttons.id - 1) // 3 + 1)
        now[i] = (now[i] + (buttons.id % 3 == 1 and -1 or 1)) % ROWS[i][2]
        ui.save(ROWS[i][1], now[i])
        app.apply()
        if i == 2 then ui.vibrate("light") end -- only felt when it was turned on
        if i == 3 then ui.hold(now[3]) end
    end
    buttons.state = nil
end
function app.draw()
    for i = 1, 3 do
        local r = row(i)
        texts[i]:set(ROWS[r][3] + now[r])
        for k = 0, 1 do arrows[3 * i - 2 + k]:set(2 * k + (buttons.held == 3 * i - 2 + k and 1 or 0)) end
    end
end
return app
