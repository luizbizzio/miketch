-- The arithmetic of the game's calculator (calculator/value.c), limits and oddities included.
-- Values are { s, neg, dp }: 64-bit unsigned digits, sign (0 or 1) and number of decimal places. Lua's integers have 64
-- bits and wrap around like the game's; only dividing, comparing and writing them as unsigned needs care.
local MAX = 10 -- digits on the display
local ult = math.ult

local function udivmod(a, b)
    if b < 0 then if ult(a, b) then return 0, a end return 1, a - b end
    if a >= 0 then return a // b, a % b end
    local q = ((a >> 1) // b) << 1
    local r = a - q * b
    if not ult(r, b) then q, r = q + 1, r - b end
    return q, r
end
local function digitsOf(v) -- unsigned to text
    if v >= 0 then return string.format("%d", v) end
    local q, r = udivmod(v, 10)
    return string.format("%d%d", q, r)
end
local function p10(k)
    local n = 1
    for _ = 1, k do n = n * 10 end
    return n
end
local function val() return { s = 0, neg = 0, dp = 0 } end
local function copy(v) return { s = v.s, neg = v.neg, dp = v.dp } end
local function intLen(v) return math.max(math.min(#digitsOf(v.s), MAX + 1) - v.dp, 1) + v.neg end
local function valLen(v) return intLen(v) + (v.dp > 0 and 1 + v.dp or 0) end

local function simplify(v) -- drop trailing zeros, then cut decimals to fit the display
    while v.dp > 0 do
        local q, r = udivmod(v.s, 10)
        if r ~= 0 then break end
        v.s, v.dp = q, v.dp - 1
    end
    local extra = valLen(v) - MAX
    if v.dp > 0 and extra > 0 and extra <= v.dp then
        v.s = udivmod(v.s, p10(extra))
        v.dp = v.dp - extra
    end
end
local function align(a, b)
    local dp = math.max(a.dp, b.dp)
    return { s = a.s * p10(dp - a.dp), neg = a.neg, dp = dp }, { s = b.s * p10(dp - b.dp), neg = b.neg, dp = dp }
end
local function compute(a, b, op, r) -- writes the result in r; false = it cannot be shown
    if op == "*" then
        r.s, r.dp, r.neg = a.s * b.s, a.dp + b.dp, a.neg ~ b.neg
        simplify(r)
    elseif op == "/" then
        if b.s == 0 then return false end
        local x, y = align(a, b)
        local rest, q
        r.s, rest = udivmod(x.s, y.s)
        r.dp = 0
        local len = intLen(r)
        while rest ~= 0 and len + 1 + r.dp < MAX do
            q, rest = udivmod(rest * 10, y.s)
            r.s, r.dp = r.s * 10 + q, r.dp + 1
        end
        r.neg = a.neg ~ b.neg
    else
        local x, y = align(a, b)
        if op == "-" then y.neg = y.neg ~ 1 end
        if x.neg == y.neg then
            r.s, r.neg, r.dp = x.s + y.s, x.neg, x.dp
            if x.s == 0 and y.s == 0 then r.dp = 0 else simplify(r) end
        elseif x.s == y.s then
            r.s, r.neg, r.dp = 0, 0, 0
        else
            if ult(x.s, y.s) then x, y = y, x end
            r.s, r.neg, r.dp = x.s - y.s, x.neg, x.dp
            simplify(r)
        end
    end
    return valLen(r) <= MAX
end
local function text(v) -- nil = does not fit, the display keeps what it had
    local t = digitsOf(v.s)
    if v.dp > 0 then
        t = ("0"):rep(v.dp + 1 - #t) .. t
        t = t:sub(1, -v.dp - 1) .. "." .. t:sub(-v.dp)
    end
    if v.s == 0 then return t end
    if v.neg == 1 then t = "-" .. t end
    if #t <= MAX then return t end
end

-- Same states as the game: A first number, OP operator, B second number, R result, ERR
local calc = {}
local c
function calc.reset() c = { state = "A", a = val(), b = val(), r = val(), dot = false }; calc.c = c end
calc.reset()

local function display(v) c.show = text(v) or c.show end
local function clear() calc.reset(); c.show = "0" end
local function run()
    c.showOp = nil
    if not compute(c.a, c.b, c.op, c.r) then c.state = "ERR"; c.show = ("?"):rep(MAX); return false end
    c.dot = false
    display(c.r)
    return true
end
function calc.key(k)
    local isOp = k == "+" or k == "-" or k == "*" or k == "/"
    if k == "C" then clear(); return end
    if c.state == "ERR" then -- only a digit, the dot or C leave the error screen
        if isOp or k == "=" then return end
        clear()
        return calc.key(k)
    end
    if isOp then
        if c.state == "B" and not run() then return end
        if c.state == "B" or c.state == "R" then c.a = copy(c.r) end
        c.op, c.showOp, c.dot, c.state = k, k, false, "OP"
    elseif k == "=" then
        if c.state == "A" then c.a = val(); return end -- like the game: the next digit starts over
        if c.state == "OP" then c.b = copy(c.a) end
        if c.state == "R" then c.a = copy(c.r) end -- "=" again repeats the last operation
        if run() then c.state = "R" end
    else
        if c.state == "OP" then
            c.b, c.dot, c.state = val(), false, "B"
            if k == "." then c.show = "0" end
        end
        if c.state == "R" then
            if k == "." then clear(); return calc.key(k) end
            c.a, c.dot, c.state = val(), false, "A"
        end
        if k == "." then c.dot = true; return end
        local v = c.state == "A" and c.a or c.b
        if valLen(v) >= MAX then return end
        if c.dot then v.s, v.dp = v.s * 10 + tonumber(k), v.dp + 1
        elseif v.dp == 0 then v.s = v.s * 10 + tonumber(k) end
        display(v)
    end
end
-- Everything as digits, to go on after a restart, and back. Text that makes no sense changes nothing.
local STATES, OPS, SHOWN = { "A", "OP", "B", "R", "ERR" }, "+-*/", "0123456789.-?"
local function find(list, v)
    for i, one in ipairs(list) do if one == v then return i end end
end
function calc.text()
    local t = { "1", find(STATES, c.state), c.dot and 1 or 0, c.op and OPS:find(c.op, 1, true) or 0, c.showOp and OPS:find(c.showOp, 1, true) or 0 }
    for _, v in ipairs { c.a, c.b, c.r } do
        local s = digitsOf(v.s)
        t[#t + 1] = ("0"):rep(20 - #s) .. s .. ("%d%02d"):format(v.neg, math.min(v.dp, 99))
    end
    for ch in (c.show or ""):gmatch(".") do t[#t + 1] = ("%02d"):format(SHOWN:find(ch, 1, true)) end
    return table.concat(t)
end
function calc.restore(t)
    local state, dot, op, showOp, rest = t:match("^1([1-5])([01])([0-4])([0-4])(%d+)$")
    if not rest or #rest < 69 or #rest > 69 + 2 * MAX or #rest % 2 == 0 then return end
    state, op, showOp = STATES[tonumber(state)], tonumber(op), tonumber(showOp)
    if state ~= "A" and op == 0 then return end
    local list, show = {}, ""
    for i = 0, 2 do
        local s, neg, dp = 0, tonumber(rest:sub(23 * i + 21, 23 * i + 21)), tonumber(rest:sub(23 * i + 22, 23 * i + 23))
        for d in rest:sub(23 * i + 1, 23 * i + 20):gmatch(".") do s = s * 10 + math.tointeger(tonumber(d)) end
        if neg > 1 or dp > 40 then return end
        list[i + 1] = { s = s, neg = neg, dp = dp }
    end
    for k in rest:sub(70):gmatch("..") do
        k = tonumber(k)
        if k < 1 or k > #SHOWN then return end
        show = show .. SHOWN:sub(k, k)
    end
    c = { state = state, a = list[1], b = list[2], r = list[3], dot = dot == "1", show = show ~= "" and show or nil,
        op = op > 0 and OPS:sub(op, op) or nil, showOp = showOp > 0 and OPS:sub(showOp, showOp) or nil }
    calc.c = c
end
return calc
