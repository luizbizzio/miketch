-- App 18, Dot Artist: 24 x 20 dots of four colors; each touch gives the next color.
local ui = require("ui")
local Grid = require("grid")
local app = { no = 18 }
local EXTRA = require("places")[18].extra -- rows above and below that only the full screen has: dots before 0 and after 479
local BLANK = ("1"):rep(24 * 7)
local FIRST = BLANK .. "144444111111111111111141" .. "111411111111111111111141" .. "111411111111111111411141" .. "111411444141414441444141"
    .. "111411414141414111414111" .. "111411444144414441414141" .. BLANK
local dots, at, last, grid = {}, nil, nil, nil

function app.build(root)
    local text = ui.load("dots", FIRST)
    if #text ~= 480 or text:find("[^1-4]") then text = FIRST end
    for i = 0, 479 do dots[i] = text:byte(i + 1) - 48 end
    local more = ui.load("dotsmore", "")
    if #more ~= 48 * EXTRA or more:find("[^1-4]") then more = ("1"):rep(48 * EXTRA) end
    for i = 1, 24 * EXTRA do dots[i - 1 - 24 * EXTRA], dots[479 + i] = more:byte(i) - 48, more:byte(24 * EXTRA + i) - 48 end
    grid = Grid.new(root, 24, 20, 8, function(i) return dots[i] > 1 and dots[i] or nil end, EXTRA)
end
function app.enter() last = nil end
function app.leave() at = nil end
local function step(tapped)
    local x, y = at[1] // 8, at[2] // 8
    local extra = ui.whole and EXTRA or 0
    if x < 0 or x >= 24 or y < -extra or y >= 20 + extra then return end
    local i = math.floor(y * 24 + x)
    if i == last and not tapped then return end
    last = i
    dots[i] = dots[i] % 4 + 1
    grid.changed[i // 24] = true
end
function app.drag() return true end
function app.down(x, y) at = { x, y }; step(true) end
function app.move(x, y) at = { x, y } end
function app.up()
    step(false)
    at = nil
    ui.save("dots", table.concat(dots, "", 0, 479))
    if ui.whole then ui.save("dotsmore", table.concat(dots, "", -24 * EXTRA, -1) .. table.concat(dots, "", 480, 479 + 24 * EXTRA)) end
end
function app.frame()
    if not at then return false end
    step(false)
    return true
end
function app.draw() grid:draw() end
return app
