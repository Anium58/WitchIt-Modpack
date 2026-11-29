-- What Creative Tools' scripts (main.lua, groups.lua, pages.lua) share besides its windows
-- (WindowKit) and the level (WorldKit): small files and its keys as Witch It+ shortcuts.
return function(R)
    local WK, UI = R.packages.WorldKit, R.packages.UIKit
    local W = {valid = WK.valid, addrOf = WK.addrOf}
    -- ---------------------------------------------------------------- small files
    function W.readFile(path)
        local f = io.open(path, "rb")
        if not f then return nil end
        local d = f:read("a")
        f:close()
        return d
    end
    function W.writeFile(path, text)
        local f = io.open(path, "wb")
        if not f then return false end
        f:write(text)
        f:close()
        return true
    end
    -- ---------------------------------------------------------------- keys
    -- Each action is a Witch It+ shortcut (the game's Key Bindings list: a key and a spare). O the Tools
    -- window, X the Explorer (TODO 295: 9 and 7 were the game's Selection 9 / 7 in Creative - the whole
    -- number row is the game's there; O and X are no key of the game's, in Creative or a match). G group,
    -- U ungroup, hold E single pieces, hold Shift a frame selection (Shift too: added), Z undo, F go to (F4 / F5 belong to Creative, F11 is full
    -- screen, F12 Steam's screenshot key); hold M measures with left clicks, mouse button 4 sets a measure point. action -> default key, its line in the list (the frame
    -- and its add key share Shift: by default a frame adds).
    -- (its line: a few words; what it does in full on hover)
    local KEYS = {
        tools_panel = { "O", "Tools window" }, explorer = { "X", "Explorer window", "The Object Explorer window" },
        group = { "G", "Group selection" }, ungroup = { "U", "Ungroup" },
        single_pick = { "E", "Pick single pieces", "Hold: a click picks single pieces of a group" },
        undo = { "Z", "Undo", "Undo the last change" }, go_to = { "F", "Go to selection" },
        frame_select = { "Shift", "Frame select", "Hold: a drag in the level selects a frame" },
        frame_add = { "Shift", "Frame adds", "Hold with the frame: it adds to the selection" },
        -- (the Explorer list's modifiers, bound like every other key - user 11-21: Shift and Ctrl there worked but
        -- were not in the Key Bindings)
        list_range = { "Shift", "List range", "Hold with a click in the Explorer list: selects the rows from the last clicked one" },
        list_add = { "Ctrl", "List add", "Hold with a click in the Explorer list: adds the row or takes it away" },
        measure_hold = { "M", "Hold to measure", "Hold: left clicks in the level set the two measure points" },
        measure_point = { "ThumbMouseButton", "Measure point", "Starts a measurement at the point under the mouse, or ends it there" },
    }
    local function id(action) return "anium." .. action end
    function W.K(action) return R.key_label(id(action)) end
    function W.keyHeld(action) return R.key_held(id(action)) end
    local handlers = {}
    -- h = { action = function() end }: each action becomes a shortcut once; its key runs them all.
    function W.bindKeys(h)
        for action, fn in pairs(h) do
            if not handlers[action] then
                handlers[action] = {}
                local k = KEYS[action]
                R.key(id(action), k[1], function() for _, f in ipairs(handlers[action]) do f() end end,
                    {label = k[2], tip = k[3], places = {"creative"}})
            end
            table.insert(handlers[action], fn)
        end
    end
    -- ---------------------------------------------------------------- the game being played, failures
    W.showError, W.input = UI.error_line, UI.input
    function W.setText(tb, s) if tb then tb:SetText(FText(s)) end end
    return W
end
