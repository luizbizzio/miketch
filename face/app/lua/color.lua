-- App 22, Color Changer: the eight colors of the game.
local ui = require("ui")
local app = { no = 22 }
local at
local sliding = false -- the finger came down on the slider

function app.build(root)
    ui.back(root, "color")
    at = ui.sprite(root, 24, 116, "color_at")
end
function app.drag(_, y) return y >= 112 end -- the slider; above it there is nothing to touch
function app.move(x, y)
    if not sliding or x < 32 or x >= 168 or y < 120 or y >= 144 then return end
    local t = math.min(math.floor((x - 32) / 16), 7)
    if t == ui.theme then return end
    ui.dye(t)
    ui.repaint()
    ui.save("theme", t)
    ui.vibrate("light")
end
function app.down(x, y) sliding = app.drag(x, y); app.move(x, y) end
function app.draw() at:move(24 + 16 * ui.theme, 116) end
return app
