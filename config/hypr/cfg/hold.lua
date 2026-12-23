local dsp = hl.dsp

local TICK = 16
local SEEN_TICKS = 12
local MAX_TICKS = 7500
local SUBMAP = "rosa-hold"

local codes = {}
local rows = {
    { 24, "QWERTYUIOP" }, { 38, "ASDFGHJKL" }, { 52, "ZXCVBNM" }, { 10, "1234567890" },
}
for _, r in ipairs(rows) do
    for i = 1, #r[2] do codes[r[2]:sub(i, i)] = r[1] + i - 1 end
end
codes.GRAVE = 49
codes.F24 = 202
codes.SPACE = 65

local M = {}
local timer = nil
local cur = nil

local function fire(name)
    if name then hl.dispatch(dsp.global("quickshell:" .. name)) end
end
M.fire = fire

local function down(code)
    local ok, v = pcall(hl.is_key_down, code)
    return ok and v == true
end

local function engage(c)
    c.live = true
    hl.dispatch(dsp.submap(SUBMAP))
    fire(c.on)
end

local function finish(name)
    local c = cur
    cur = nil
    if timer then timer:set_enabled(false) end
    if not c then return end
    if c.live then
        hl.dispatch(dsp.submap("reset"))
        fire(name or c.off)
    elseif not name then
        fire(c.tap)
    end
end

local function step()
    local c = cur
    if not c then
        if timer then timer:set_enabled(false) end
        return
    end
    c.ticks = c.ticks + 1
    local held = down(c.code)
    if held then c.seen = true end
    if not held and (c.seen or c.ticks > SEEN_TICKS) then
        finish()
    elseif c.ticks > MAX_TICKS then
        finish(c.cancel)
    elseif not c.live and c.ticks * TICK >= c.delay then
        engage(c)
    end
end

function M.bind(k, o)
    local letter = k:match("([^%s+]+)%s*$") or k
    local code = codes[letter:upper()]
    return function()
        if cur then return end
        if not code then
            fire(o.tap or o.on)
            return
        end
        cur = { on = o.on, off = o.off, cancel = o.cancel, tap = o.tap, delay = o.delay or 0, code = code, ticks = 0, seen = false, live = false }
        if cur.delay == 0 then engage(cur) end
        if timer then
            timer:set_enabled(true)
        else
            timer = hl.timer(function()
                if not pcall(step) then
                    cur = nil
                    timer:set_enabled(false)
                    hl.dispatch(dsp.submap("reset"))
                end
            end, { timeout = TICK, type = "repeat" })
        end
    end
end

hl.define_submap(SUBMAP, function()
    local function esc() if cur then finish(cur.cancel) else hl.dispatch(dsp.submap("reset")) end end
    hl.bind("Escape", esc)
    hl.bind("SUPER + Escape", esc)
end)

return M
