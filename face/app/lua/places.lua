-- The full screen (ui.whole): where each app puts its things on the 336 x 448 pixels it has there, and what a touch means on
-- the grid of the game, so that the rules of the apps do not change. The sums are those of the simulator (full.js).
-- An area is { scale, x, y, how far apart things are across, and down }: something at (a, b) on the grid goes to
-- (x + a * across, y + b * down) on the band; without the last two, they are as far apart as they are large. The first area is
-- the one an app starts with; ui.at chooses another.
local floor, min, max = math.floor, math.min, math.max
local OUT = -99 -- nowhere
local function same(area) return function(X, Y) return (X - area[2]) / area[1], (Y - area[3]) / area[1] end end
local function half(X, Y) return X / 2, Y / 2 end
local function pieces(list) -- { x, y, w, h, a, b }: that part of the screen of the game is at (a, b) here
    return function(X, Y)
        local x, y = X / 2, Y / 2
        for _, p in ipairs(list) do
            if x >= p[5] and x < p[5] + p[3] and y >= p[6] and y < p[6] + p[4] then return p[1] + x - p[5], p[2] + y - p[6] end
        end
        return OUT, OUT
    end
end
local places = {}

-- Digital Watch: the minutes under the hours
places[1] = { { 2, 72, -52 }, { 2, 88, -52 }, { 2, -120, 124 }, { 2, -104, 124 }, touch = half }

-- Calculator: four by five
local KEYS = {} -- column, row, and how many it takes of each
for k, v in pairs { C = { 0, 0 }, ["/"] = { 1, 0 }, ["*"] = { 2, 0 }, ["-"] = { 3, 0 }, ["7"] = { 0, 1 }, ["8"] = { 1, 1 }, ["9"] = { 2, 1 }, ["+"] = { 3, 1, 1, 2 },
    ["4"] = { 0, 2 }, ["5"] = { 1, 2 }, ["6"] = { 2, 2 }, ["1"] = { 0, 3 }, ["2"] = { 1, 3 }, ["3"] = { 2, 3 }, ["="] = { 3, 3, 1, 2 }, ["0"] = { 0, 4, 2 }, ["."] = { 2, 4 } } do
    KEYS[k] = { 36 * v[1], 36 * v[2], 36 * (v[3] or 1), 36 * (v[4] or 1) }
end
places[2] = { { 1.5, 24, 18 }, { 2, 24, 74 }, keys = KEYS, touch = function(X, Y, keys)
    local x, y = (X - 24) / 2, (Y - 74) / 2
    for k, r in pairs(KEYS) do
        if x >= r[1] and x < r[1] + r[3] and y >= r[2] and y < r[2] + r[4] then return keys[k][1] + 8, keys[k][2] + 8 end
    end
    return OUT, OUT
end }

-- Memo Pad: the paper, and the tools under it
places[3] = { { 2, -308, 360 }, { 2, -148, 200 }, pad = { 12, 40 }, touch = function(X, Y)
    if Y >= 350 then return 170, X < 168 and 40 or 120 end
    return (X - 12) / 2, (Y - 40) / 2
end }

places[4] = { { 2.5, -72, 24 } } -- Pedometer
places[4].touch = same(places[4][1])

-- Pokémon List; the second area is for what they hold
local function seat(i) return 10 + 84 * ((i - 1) % 2), 72 * ((i - 1) // 2) - 2 end
places[5] = { { 2, 0, 0 }, { 2, 5, -13, 1.75, 3 }, seat = seat, touch = function(X, Y)
    local x, y = X / 2, Y / 2
    local c, r = x // 84, min(y // 72, 2)
    local a, b = seat(floor(2 * r + c + 1))
    return x - a + 16 + 96 * (c % 2), y - b + 48 * floor((c + 2 * r) / 2) - 12
end }

-- Friendship Checker: the edges of the field
places[6] = { { 2, 0, 0 }, edges = { -26, 177, -38, 231 }, touch = half }

-- Dowsing Machine: the middle of the radar, its edges, and the tiles ahead and behind (tall: with the red buttons hidden); then where the number goes
places[7] = { { 2, 0, 0 }, { 2, -68, 8 }, view = { 84, 112, 4, 164, 6, 218, 9, 8 }, tall = { 84, 120, 4, 164, 6, 234, 9, 8 }, touch = half }

places[8] = { { 1.875, -14, 38 }, touch = function(X, Y) return X, Y end } -- Berry Searcher
-- Day-Care Checker: the two, the egg, their levels and what they are
places[9] = { { 2, 0, 44 }, { 2, -48, 44 }, { 2, -24, 116 }, { 2, -4, 20 }, { 2, -44, 20 }, { 2, -10, 20 }, { 2, -50, 20 }, touch = half }
places[10] = { { 2, 0, 0 }, touch = function(_, Y) if Y >= 60 and Y < 440 then return 20, 20 end return OUT, OUT end } -- Pokémon History
places[11] = { places[4][1], touch = places[4].touch } -- Counter
places[12] = { { 2, -32, 56 }, { 2, -32, 72 }, touch = function(X, Y) return X, Y end } -- Analog Watch; the second one with the red buttons hidden

-- Marking Map: the markers that rest have a row of their own under the map
local ROW = 183
places[13] = { { 1.875, -14, 38 }, place = function(x, y)
    if y >= 146 and x >= 88 then return 97 + (x - 144) * 1.625, ROW + y - 152 end
    return x, y
end, touch = function(X, Y)
    local x, y = (X + 14) / 1.875, (Y - 38) / 1.875
    if y >= 167 then return max(88, min(144 + (x - 97) / 1.625, 191)), max(146, min(152 + (y - ROW) / 4, 158)) end
    return x, min(y, x >= 88 and 145 or 158)
end }

-- Link Searcher: the bar, the signal, the numbers
places[14] = { { 2, -24, 100 }, { 2, -24, 72 }, { 2, -36, 28, 2, 2.75 }, touch = half }
places[15] = { { 2.5, -72, 34 } } -- Coin Toss
places[15].touch = same(places[15][1])
-- Move Tester: the one that hits, the one being hit, how strong
places[16] = { { 2, 0, 128 }, { 2, -56, 20 }, { 2, -24, 148 }, touch = pieces { { 80, 0, 112, 96, 52, 10 }, { 14, 10, 66, 44, 2, 84 }, { 0, 66, 79, 30, 0, 130 }, { 0, 96, 113, 32, 0, 160 } } }

-- Calendar: the month, the days, today
places[17] = { { 2, -24, 28 }, { 2, -24, 30, 2, 2.5 }, { 2, -24, 34, 2, 2.5 }, touch = function(X, Y)
    local r = floor((Y / 2 - 38) / 30)
    if r < 0 or r > 5 then return OUT, OUT end
    return X / 2 + 12, 32 + 24 * r
end }
places[18] = { { 2, 0, 0 }, extra = 6, touch = function(X, Y) return X / 1.75, (Y - 84) / 1.75 end } -- Dot Artist: six more rows above and below

-- Roulette: the wheel, then each button
places[19] = { { 2, 8, 12 }, { 2, -270, 316 }, { 2, -174, 224 }, { 2, -78, 132 }, pad = { 8, 12 }, touch = function(X, Y)
    if Y >= 330 then return 170, ({ 34, 80, 126 })[max(0, min(2, floor((X - 24) / 96))) + 1] end
    if (X - 8) / 2 < 151 then return (X - 8) / 2, (Y - 12) / 2 end
    return OUT, OUT
end }

-- Trainer Counter: the icons (as in chain.lua: now, 1st, 2nd, 3rd), then the numbers of each
local STEP, PODIUM = { { 36, 2 }, { 52, 88 }, { 108, 104 }, { -4, 112 } }, { { 48, -16 }, { 64, 32 }, { 128, 48 }, { 0, 56 } }
places[20] = { { 2, 0, 0 }, { 2, -24, 36 }, { 2, -24, 112 }, { 2, -32, 112 }, { 2, 0, 112 }, step = STEP, touch = function(X, Y)
    local x, y = X / 2, Y / 2
    for i = 2, 4 do
        local a, b = STEP[i][1], STEP[i][2]
        if x >= a + 4 and x < a + 60 and y >= b + 14 and y < b + 50 then return PODIUM[i][1] + 30, PODIUM[i][2] + 30 end
    end
    return OUT, OUT
end }

-- Kitchen Timer: Snorlax, the numbers, the buttons
places[21] = { { 2, -24, 60 }, { 2, -24, 100 }, { 1.75, 0, 168 }, touch = function(X, Y)
    if Y >= 392 then return X / 1.75, 144 end
    local x, y = (X + 24) / 2, (Y - 60) / 2 - 20
    if y >= 60 and y < 128 then return x, y end
    return OUT, OUT
end }
places[22] = { { 2, -24, 96 }, touch = pieces { { 12, 0, 168, 112, 0, 26 }, { 12, 112, 168, 44, 0, 160 } } } -- Color Changer
-- Matchup Checker: the hearts, the Luvdisc, the button, the one at the left, the one at the right
places[23] = { { 2, -24, 36 }, { 2, -24, 48 }, { 2, -24, 88 }, { 2, -8, 88 }, { 2, -40, 88 }, touch = pieces { { 12, 0, 168, 30, 0, 18 }, { 12, 30, 168, 72, 0, 54 },
    { 4, 102, 60, 58, 0, 146 }, { 72, 102, 48, 58, 60, 146 }, { 128, 102, 60, 58, 108, 146 } } }
places[24] = { { 2.5, -72, 34 }, { 1.75, 0, 62 } } -- Stopwatch: Voltorb, the numbers
places[24].touch = same(places[24][1])
-- Alarm Clock: the switch lies under Loudred
places[25] = { { 2, 8, 32 }, touch = pieces { { 0, 0, 160, 160, 4, 16 }, { 160, 56, 32, 32, 52, 184 }, { 160, 88, 32, 32, 84, 184 }, { 164, 36, 24, 20, 20, 190 }, { 164, 120, 24, 20, 124, 190 } } }

-- Settings: one area for each row
local rows = {}
places[26] = {}
for i, y in ipairs { 36, 76, 116 } do
    local to = 16 + 52 * i
    places[26][i], rows[i] = { 2, -92, 2 * (to - y) }, { 74, y, 112, 32, 28, to }
end
places[26].touch = pieces(rows)

-- When the red buttons are hidden, what is seen there goes on with the bottom of each app: a color (1 to 4, see ui.color; 1 if
-- it is not here) and, in some, a column of another one: { color, the other, x, width }.
for no, under in pairs { { 2 }, [3] = { 2 }, [9] = { 2 }, [16] = { 4 }, [18] = { 2 }, [19] = { 2 }, [20] = { 2 }, [21] = { 4 }, [23] = { 2, 1, 120, 96 }, [25] = { 3 } } do
    places[no].under = under
end
return places
