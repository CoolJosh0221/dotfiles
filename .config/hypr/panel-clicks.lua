-- Observe clicks without swallowing them or tying dismissal to keyboard focus.
local panel_classes = {
    ["wifi-panel"] = true,
    ["volume-panel"] = true,
    ["bluetooth-panel"] = true,
    ["desktop-tools"] = true,
    ["sharing-panel"] = true,
}
local menu_namespaces = { ["power-menu"] = true, ["language-picker"] = true }

local function contains(point, x, y, width, height)
    return point.x >= x and point.x < x + width and point.y >= y and point.y < y + height
end

local function dismiss_outside_click()
    local cursor = hl.get_cursor_pos()
    if not cursor then return end
    local windows = hl.get_windows()
    local panels = {}
    local classes = {}
    local layers = hl.get_layers()
    local on_bar = false
    for _, layer in ipairs(layers) do
        if layer.mapped and layer.namespace == "waybar" and contains(cursor, layer.x, layer.y, layer.w, layer.h) then
            on_bar = true
        end
    end
    for _, window in ipairs(windows) do
        if window.mapped and window.visible and panel_classes[window.class] then
            panels[window.pid] = true
            classes[window.pid] = window.class
        end
    end
    -- Include every window belonging to the panel, notably its pairing/password dialog.
    for _, window in ipairs(windows) do
        if panels[window.pid] and window.mapped and window.visible then
            local at, size = window.at, window.size
            if contains(cursor, at.x, at.y, size.x, size.y) then
                panels[window.pid] = false
            end
        end
    end
    for pid, outside in pairs(panels) do
        if outside and pid > 1 then
            -- Record before signaling: the bar may launch the same panel concurrently.
            -- Its launcher consumes this click so closing cannot immediately reopen it.
            local class = classes[pid]
            if on_bar and (class == "wifi-panel" or class == "bluetooth-panel" or class == "volume-panel") then
                local uptime = io.open("/proc/uptime", "r")
                local runtime = os.getenv("XDG_RUNTIME_DIR")
                if uptime and runtime then
                    local stamp = uptime:read("*n")
                    uptime:close()
                    local marker = io.open(runtime .. "/hypr-dismiss-" .. class, "w")
                    if marker then marker:write(stamp, " ", cursor.x, " ", cursor.y, "\n"); marker:close() end
                elseif uptime then uptime:close() end
            end
            hl.exec_cmd("kill -USR1 " .. tostring(pid))
        end
    end
    for _, layer in ipairs(layers) do
        if layer.mapped and menu_namespaces[layer.namespace] and layer.pid > 1
            and not contains(cursor, layer.x, layer.y, layer.w, layer.h) then
            hl.exec_cmd("kill -TERM " .. tostring(layer.pid))
        end
    end
end

for _, button in ipairs({ "mouse:272", "mouse:273", "mouse:274" }) do
    hl.bind(button, dismiss_outside_click, {
        non_consuming = true,
        transparent = true,
        description = "Dismiss utility panels on an outside click",
    })
end

return dismiss_outside_click
