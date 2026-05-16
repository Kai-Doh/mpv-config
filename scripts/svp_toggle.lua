-- Auto-toggle SVP based on content type, with manual override hotkey

local manual_override = nil

local function should_disable_svp()
    if manual_override == "off" then return true, "manually disabled" end
    if manual_override == "on" then return false, "manually enabled" end

    local path = mp.get_property("path", "")
    local p = path and string.lower(path) or ""

    if string.find(p, "\\anime\\", 1, true) or string.find(p, "/anime/", 1, true) then
        return false, "anime folder"
    end
    if string.find(p, "\\movies\\", 1, true) or string.find(p, "/movies/", 1, true) then
        return true, "movie folder"
    end
    if string.find(p, "\\series\\", 1, true) or string.find(p, "/series/", 1, true) then
        return true, "series folder"
    end

    local primaries = mp.get_property("video-params/primaries", "")
    local gamma = mp.get_property("video-params/gamma", "")
    if primaries == "bt.2020" and (gamma == "pq" or gamma == "hlg") then
        return true, "HDR content"
    end

    local fps = tonumber(mp.get_property("container-fps", "0")) or 0
    if fps >= 47 then
        return true, string.format("already %d fps", fps)
    end

    local width = tonumber(mp.get_property("width", "0")) or 0
    if width >= 3000 and fps > 0 and fps < 30 then
        return true, "4K 24fps (likely film)"
    end

    return false, "smoothing enabled (default)"
end

local disable_for_this_file = false

local function apply_decision()
    local disable, reason = should_disable_svp()
    disable_for_this_file = disable
    if disable then
        mp.command("vf remove @svp")
        mp.osd_message("SVP: off — " .. reason, 2)
    else
        mp.osd_message("SVP: on — " .. reason, 2)
    end
end

mp.register_event("file-loaded", function()
    manual_override = nil
    apply_decision()
end)

mp.observe_property("vf", "native", function(_, filters)
    if not disable_for_this_file or not filters then return end
    for _, filter in ipairs(filters) do
        if filter.label == "svp" then
            mp.command("vf remove @svp")
            return
        end
    end
end)

mp.add_key_binding("S", "toggle_svp", function()
    if manual_override == nil then
        manual_override = "off"
    elseif manual_override == "off" then
        manual_override = "on"
    else
        manual_override = nil
    end
    apply_decision()
end)