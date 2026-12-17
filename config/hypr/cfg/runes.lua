local v = require("cfg.vars")

local TICK = 16
local MAX_TICKS = 375
local JOIN_MS = 700

local dir = os.getenv("XDG_RUNTIME_DIR") or "/tmp"
local path = dir .. "/rosa-rune"
local flag = (os.getenv("HOME") or "") .. "/.config/rosa/runes"

local function enabled()
    local f = io.open(flag)
    if not f then return true end
    local s = f:read("*l") or ""
    f:close()
    return s ~= "0"
end

local function put(text, mode)
    local f = io.open(path, mode or "a")
    if not f then return end
    f:write(text)
    f:close()
end

put("", "w")

local timer = nil
local drawing = false
local ticks = 0
local idle = -1
local lastX, lastY = nil, nil
local seq = 0
local JOIN = math.floor(JOIN_MS / TICK)

local function stop()
    if timer then timer:set_enabled(false) end
end

local function sample()
    if not drawing then
        if idle >= 0 then
            idle = idle + 1
            if idle > JOIN then
                idle = -1
                stop()
            end
        end
        return
    end
    ticks = ticks + 1
    local c = hl.get_cursor_pos()
    if c and (c.x ~= lastX or c.y ~= lastY) then
        lastX, lastY = c.x, c.y
        put(string.format("%d %d\n", math.floor(c.x + 0.5), math.floor(c.y + 0.5)))
    end
    if ticks > MAX_TICKS then
        drawing = false
        idle = 0
        put("e\n")
    end
end

local function press()
    if drawing or not enabled() then return end
    if idle < 0 then
        seq = seq + 1
        put("n " .. seq .. "\n", "w")
    end
    idle = -1
    put("s\n")
    drawing = true
    ticks = 0
    lastX, lastY = nil, nil
    if not timer then
        timer = hl.timer(function() pcall(sample) end, { timeout = TICK, type = "repeat" })
    end
    pcall(sample)
    timer:set_enabled(true)
end

local function release()
    if not drawing then return end
    pcall(sample)
    drawing = false
    idle = 0
    put("e\n")
end

local key = v.mainMod .. " + mouse:274"
hl.bind(key, function() pcall(press) end)
hl.bind(key, function() pcall(release) end, { release = true })
hl.bind("mouse:274", function() pcall(release) end, { release = true, non_consuming = true })

function rosa_rune(name)
    if name == "right" then
        hl.dispatch(hl.dsp.focus({ workspace = "+1" }))
    elseif name == "left" then
        local ws = hl.get_active_workspace(hl.get_monitor_at_cursor())
        if ws and ws.id and ws.id > 1 then
            hl.dispatch(hl.dsp.focus({ workspace = "-1" }))
        end
    elseif name == "square" then
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen" }))
    elseif name == "cross" then
        local ws = hl.get_active_workspace(hl.get_monitor_at_cursor())
        if not ws or not ws.id then return end
        for _, w in ipairs(hl.get_workspace_windows(ws.id)) do
            if w.mapped ~= false then
                hl.dispatch(hl.dsp.window.close({ window = "address:" .. w.address }))
            end
        end
    end
end
