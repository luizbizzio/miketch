-- App 10, Pokémon History: the last 12 Pokémon obtained, the oldest first. It starts full, in the order of the story and as
-- each one was caught; then comes what hatches in the day care (world.lua).
local ui = require("ui")
local mon = require("mon")
local world = require("world")
local app = { no = 10 }
local icons = {}
function app.build(root)
    ui.back(root, "hist")
    for i = 1, 12 do icons[i] = mon.sprite(root, 0, 0, world.history[i]) end
end
function app.tap(x, y) -- its cry, in the game
    local c, r = (x - 8) // 40, (y - 14) // 48
    if c >= 0 and c < 4 and r >= 0 and r < 3 then ui.vibrate("light") end
end
function app.draw()
    for i, icon in ipairs(icons) do
        mon.show(icon, world.history[i])
        if ui.whole then icon:move(52 * ((i - 1) % 3), 49 * ((i - 1) // 3) + 9) else icon:move(40 * ((i - 1) % 4), 48 * ((i - 1) // 4)) end
    end
end
return app
