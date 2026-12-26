-- App 12, Analog Watch. The angles of the hands come from the game file.
local ui = require("ui")
local clock = require("clock")
local Hand = require("hand")
local HANDS = require("hands")
local app = { no = 12 }
local bg, base
local hands = {} -- without and with the light: changing the color of so many boxes at each touch would be slow
local lit = false

function app.build(root)
    bg = ui.back(root, "analog")
    base = root
end
function app.light(on) lit = on end
function app.draw()
    bg:look(lit and "analog_lit" or "analog")
    if not hands[lit] then
        local group = ui.group(base)
        hands[lit] = { group = group, minute = Hand.new(group.o, HANDS.minute, -24, 100, 84), hour = Hand.new(group.o, HANDS.hour, -16, 100, 84) }
    end
    if hands[not lit] then hands[not lit].group:show(false) end
    ui.at(12, ui.bare and 2 or 1) -- always in the middle of what is seen
    hands[lit].minute.area, hands[lit].hour.area = ui.area, ui.area
    hands[lit].minute:draw(HANDS.minuteAngle[clock.m + 1], lit)
    hands[lit].hour:draw(HANDS.hourAngle[clock.h % 12 * 30 + clock.m // 2 + 1], lit)
    hands[lit].group:show(true)
end
return app
