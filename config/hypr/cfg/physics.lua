local v = require("cfg.vars")

local TICK = 16
local KEEP = 6
local MIN_SPEED = 900
local GLIDE = 0.16
local MAX_GLIDE = 900
local MAGNET = 28
local MARGIN = 8

local flag = (os.getenv("HOME") or "") .. "/.config/rosa/physics"

local function enabled()
    local f = io.open(flag)
    if not f then return true end
    local s = f:read("*l") or ""
    f:close()
    return s ~= "0"
end

local liquid = nil

local function pour()
    local on = enabled()
    if on == liquid then return on end
    liquid = on
    hl.config({ decoration = { wobble = {
        enabled = on, mesh = 16, mass = 1, stiffness = 90, damping = 17, intensity = 0.7,
    } } })
    return on
end

local samples = {}
local tick = 0
local timer = nil
local held = nil

local function sample()
    tick = tick + 1
    if tick > 900 and timer then
        timer:set_enabled(false)
        return
    end
    local c = hl.get_cursor_pos()
    if not c then return end
    samples[#samples + 1] = { t = tick, x = c.x, y = c.y }
    if #samples > KEEP then table.remove(samples, 1) end
end

local function vec(t)
    if type(t) ~= "table" then return nil end
    local x = t.x or t.width or t[1]
    local y = t.y or t.height or t[2]
    if x == nil or y == nil then return nil end
    return x, y
end

local function velocity()
    local n = #samples
    if n < 3 then return 0, 0 end
    local a, b = samples[1], samples[n]
    local dt = (b.t - a.t) * TICK / 1000
    if dt <= 0 then return 0, 0 end
    return (b.x - a.x) / dt, (b.y - a.y) / dt
end

local function area(m)
    local mx, my = vec(m.position)
    local mw, mh = vec(m.size)
    if not mx or not mw then return nil end
    local s = m.scale or 1
    mw, mh = mw / s, mh / s
    local r = type(m.reserved) == "table" and m.reserved or {}
    local top, bottom = r.top or 0, r.bottom or 0
    local left, right = r.left or 0, r.right or 0
    return mx + left + MARGIN, my + top + MARGIN,
           mx + mw - right - MARGIN, my + mh - bottom - MARGIN
end

local function clamp(x, lo, hi)
    if hi < lo then return lo end
    if x < lo then return lo end
    if x > hi then return hi end
    return x
end

local function land()
    local w = hl.get_active_window()
    if not w or not w.floating or w.fullscreen and w.fullscreen ~= 0 then return end
    local m = w.monitor or hl.get_monitor_at_cursor()
    if not m then return end
    local x0, y0, x1, y1 = area(m)
    if not x0 then return end
    local wx, wy = vec(w.at)
    local ww, wh = vec(w.size)
    if not wx or not ww then return end

    local vx, vy = velocity()
    local speed = math.sqrt(vx * vx + vy * vy)
    local tx, ty = wx, wy
    if speed >= MIN_SPEED then
        local k = math.min(GLIDE, MAX_GLIDE / speed)
        tx, ty = wx + vx * k, wy + vy * k
    end

    tx = clamp(tx, x0, x1 - ww)
    ty = clamp(ty, y0, y1 - wh)
    if math.abs(tx - x0) < MAGNET then tx = x0 end
    if math.abs(tx + ww - x1) < MAGNET then tx = x1 - ww end
    if math.abs(ty - y0) < MAGNET then ty = y0 end
    if math.abs(ty + wh - y1) < MAGNET then ty = y1 - wh end

    tx, ty = math.floor(tx + 0.5), math.floor(ty + 0.5)
    if math.abs(tx - wx) < 1 and math.abs(ty - wy) < 1 then return end
    hl.dispatch(hl.dsp.window.move({ x = tx, y = ty }))
end

local function press()
    samples = {}
    tick = 0
    pour()
    local w = hl.get_active_window()
    local x, y
    if w then x, y = vec(w.at) end
    held = w and x and { address = w.address, x = x, y = y } or nil
    if not timer then
        timer = hl.timer(sample, { timeout = TICK, type = "repeat" })
    end
    timer:set_enabled(true)
end

local function dragged()
    local w = hl.get_active_window()
    if not w then return false end
    if not held or held.address ~= w.address then return true end
    local x, y = vec(w.at)
    return x ~= nil and (math.abs(x - held.x) > 1 or math.abs(y - held.y) > 1)
end

local function shelve()
    if not dragged() then return false end
    local c, m = hl.get_cursor_pos(), hl.get_monitor_at_cursor()
    if not c or not m or math.abs(samples[1].x - c.x) < 2 and #samples < KEEP then return false end
    local mx = vec(m.position)
    local mw = vec(m.size)
    if not mx or not mw or c.x < mx + mw / (m.scale or 1) - 3 then return false end
    hl.dispatch(hl.dsp.global("quickshell:shelveDrop"))
    return true
end

local function release()
    if timer then timer:set_enabled(false) end
    if #samples == 0 then return end
    sample()
    local ok, put = pcall(shelve)
    if ok and put then
        samples = {}
        return
    end
    if enabled() then pcall(land) end
    samples = {}
end

local mods = v.mainMod
hl.bind(mods .. " + mouse:272", press, { non_consuming = true })
hl.bind(mods .. " + mouse:272", release, { release = true, non_consuming = true })

pour()
