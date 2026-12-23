local function find(address)
    return hl.get_window("address:" .. address)
end

local function go(what)
    return pcall(hl.dispatch, what)
end

function rosa_cut(first, second, side, share)
    local a = find(first)
    if not a or not a.workspace then return end
    local ws = a.workspace.id
    if a.floating then go(hl.dsp.window.float({ action = "disable", window = "address:" .. first })) end
    if not second then
        go(hl.dsp.focus({ window = "address:" .. first }))
        go(hl.dsp.layout("preselect " .. side))
        go(hl.dsp.exec_cmd("kitty"))
        return
    end
    local b = find(second)
    if not b then return end
    go(hl.dsp.window.move({ workspace = "special:cut", follow = false, window = "address:" .. second }))
    if b.floating then go(hl.dsp.window.float({ action = "disable", window = "address:" .. second })) end
    go(hl.dsp.focus({ window = "address:" .. first }))
    go(hl.dsp.layout("preselect " .. side))
    go(hl.dsp.window.move({ workspace = tostring(ws), follow = false, window = "address:" .. second }))
    go(hl.dsp.focus({ window = "address:" .. first }))
    go(hl.dsp.layout("splitratio " .. string.format("%.3f", share) .. " exact"))
    go(hl.dsp.focus({ window = "address:" .. second }))
end
