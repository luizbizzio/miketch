-- App 8, Berry Searcher: where you are (world.lua) and the places of Sinnoh that have berries, which are part of the picture
-- and always ripe on the band. A touch looks again.
local ui = require("ui")
local world = require("world")
local app = { no = 8 }
local map, here, n, look -- look: frames since the touch
function app.build(root)
    map = ui.back(root, "berry")
    here = ui.sprite(root, 0, 0, "map_here")
end
function app.enter() n, look = 0, nil end
function app.tap()
    if look then return end
    look = 0
    ui.vibrate("light")
end
function app.pass() n = n + 1 end
function app.frame()
    app.pass()
    if look then look = look < 18 and look + 1 or nil end
    return look and true or 15 - n % 15
end
function app.draw()
    local size = look and (look < 2 and 6 or 6 - (look - 1) // 3) or 0 -- the game's mosaic; your mark waits until it is small
    map:look("berry" .. (size > 0 and size or ""))
    here:move(world.at())
    here:show(size < 3 and n % 30 < 15)
end
return app
