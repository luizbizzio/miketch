-- Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
-- https://github.com/luizbizzio/miketch
-- The art, the names and the data of the game belong to Nintendo, Creatures and GAME FREAK, and are not under that license.
-- Opens miketch.lua. If it cannot, writes why on the screen, instead of leaving it black.
local ok, why = pcall(require, "miketch")
if not ok then
    local lvgl = require("lvgl")
    local back = lvgl.Object(nil, { x = 0, y = 0, w = 336, h = 480, bg_color = 0, bg_opa = lvgl.OPA(100), border_width = 0, pad_all = 0, radius = 0 })
    back:clear_flag(lvgl.FLAG.CLICKABLE)
    back:add_flag(lvgl.FLAG.EVENT_BUBBLE)
    lvgl.Label(back, {
        x = 20, y = 120, width = 296, text = "Miketch could not open:\n" .. tostring(why):sub(1, 400), pad_all = 0,
        text_font = lvgl.Font("MiSans-Regular", 20), text_color = 0xFF8080
    })
end
