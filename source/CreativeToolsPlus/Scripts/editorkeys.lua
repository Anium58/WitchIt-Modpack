-- The game's own keys of the Creative editor, in Settings > Key Bindings with the mods' shortcuts:
-- each is a shortcut of Creative Tools whose default is the game's key (keyboard only; Delete stays
-- the game's, user 11-17). While a key is the game's own nothing is changed. Given another key, the
-- game's own key is held back in Creative and the new one does what it did: the game's input event
-- is called, its press and, for a key held down (Shift, Alt, Q, Tab), its release.
-- (pc: the local creative player controller now)
return function(R, pc)
    local CREATIVE = '/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C:'
    local BASE = '/Game/Blueprints/Player/B_PlayerController.B_PlayerController_C:'
    -- The game's action keys as its input settings bind them (Q, Tab, Escape by default).
    local function action_key(action, fallback)
        local settings = StaticFindObject('/Script/Engine.Default__InputSettings')
        for _, m in ipairs(R.values(settings.ActionMappings)) do
            local key = m.Key.KeyName:ToString()
            if m.ActionName:ToString() == action and not key:find('Gamepad') and not key:find('Mouse') then return key end
        end
        return fallback
    end
    -- id, label, the game's key (its engine name), the event pressing it calls (and releasing it). (A held
    -- key's press is the event of the lower node number: user 11-20, T held → the wheel opened only on
    -- letting go when they were swapped; a probe's hook log lists them the other way round.)
    local keys = {
        {id = 'editor.group', label = 'Group / link', key = 'LeftShift', chord = 'Shift',
            press = CREATIVE .. 'InpActEvt_LeftShift_K2Node_InputKeyEvent_20', release = CREATIVE .. 'InpActEvt_LeftShift_K2Node_InputKeyEvent_21'},
        {id = 'editor.mouse', label = 'Free mouse', key = 'LeftAlt', chord = 'Alt',
            press = CREATIVE .. 'InpActEvt_LeftAlt_K2Node_InputKeyEvent_16', release = CREATIVE .. 'InpActEvt_LeftAlt_K2Node_InputKeyEvent_17',
            also = {CREATIVE .. 'InpActEvt_RightAlt_K2Node_InputKeyEvent_14', CREATIVE .. 'InpActEvt_RightAlt_K2Node_InputKeyEvent_15'}},
        {id = 'editor.r', label = 'Reset size', key = 'R', chord = 'R', press = CREATIVE .. 'InpActEvt_R_K2Node_InputKeyEvent_18'},
        {id = 'editor.f2', label = 'F2 mode', key = 'F2', chord = 'F2', press = CREATIVE .. 'InpActEvt_F2_K2Node_InputKeyEvent_3'},
        {id = 'editor.f3', label = 'F3 mode', key = 'F3', chord = 'F3', press = CREATIVE .. 'InpActEvt_F3_K2Node_InputKeyEvent_2'},
        {id = 'editor.f4', label = 'F4 mode', key = 'F4', chord = 'F4', press = CREATIVE .. 'InpActEvt_F4_K2Node_InputKeyEvent_1'},
        {id = 'editor.f5', label = 'F5 play test', key = 'F5', chord = 'F5', press = CREATIVE .. 'InpActEvt_F5_K2Node_InputKeyEvent_0'},
        {id = 'editor.tool', label = 'Move / turn / size', action = 'ActivateUtilitySkill', key = 'Q',
            press = BASE .. 'InpActEvt_ActivateUtilitySkill_K2Node_InputActionEvent_2', release = BASE .. 'InpActEvt_ActivateUtilitySkill_K2Node_InputActionEvent_3'},
        {id = 'editor.mode', label = 'Place / edit', action = 'PlayerList', key = 'Tab',
            press = CREATIVE .. 'InpActEvt_PlayerList_K2Node_InputActionEvent_4', release = CREATIVE .. 'InpActEvt_PlayerList_K2Node_InputActionEvent_5'},
        {id = 'editor.menu', label = 'Menu', action = 'Menu', key = 'Escape', press = CREATIVE .. 'InpActEvt_Menu_K2Node_InputActionEvent_6'},
    }
    local digits = {{'One', 9}, {'Two', 8}, {'Three', 7}, {'Four', 13}, {'Five', 12}, {'Six', 11}, {'Seven', 6}, {'Eight', 5}, {'Nine', 4}, {'Zero', 10}}
    for i, d in ipairs(digits) do
        keys[#keys + 1] = {id = 'editor.saved' .. (i % 10), label = 'Selection ' .. (i % 10), key = d[1], chord = tostring(i % 10),
            press = CREATIVE .. 'InpActEvt_' .. d[1] .. '_K2Node_InputKeyEvent_' .. d[2]}
    end
    -- The game's events run only when the player's own key is the game's, or when called from here.
    local calling = false
    local held_back = {}   -- the game's key name -> whether it is held back now (its action rebound)
    -- The game's key is the player's while either slot has it (the key or the spare: user 11-20 kept
    -- Tab and gave T as the spare; T did nothing).
    local function own(k)
        for _, row in ipairs(R.hotkeys()) do
            if row.id == k.id then return row.current == k.chord or row.spare == k.chord end
        end
    end
    local function call(k, path)
        local player = pc()
        if not player then R.log('CreativeTools', 'Key %s not passed to the game: no Creative player', k.id); return end
        local name = path:match(':(.+)$')
        calling = true
        R.finally(player[name], function() calling = false end, player, {KeyName = FName(k.key)})
    end
    local takers = {}
    for _, k in ipairs(keys) do
        if k.action then k.key = action_key(k.action, k.key); k.chord = k.key == 'Escape' and 'Escape' or k.key end
        -- One decider per key event (audit 11-20: Creative Tools' Esc hook decided beside this one and
        -- ran on the replay of a rebound key): held back when the player gave it another key, else a
        -- tool that takes it (E.take) has it.
        local function hold_back()
            if not calling and not own(k) then R.log('CreativeTools', 'Game key %s held back: the player gave that action another key', k.id); return true end
            for _, take in ipairs(takers[k.id] or {}) do if take() then R.log('CreativeTools', 'Game key %s taken by a tool', k.id); return true end end
        end
        for _, path in ipairs({k.press, k.release, table.unpack(k.also or {})}) do
            if path then R.pre(path, function(player)
                -- (the base controller's events also run in matches: only Creative's are held back)
                if path:find(BASE, 1, true) and not player:IsA(StaticFindObject(CREATIVE:sub(1, -2))) then return end
                return hold_back()
            end) end
        end
        held_back[k.key] = function() return not own(k) end
        if k.key == 'LeftShift' then held_back.RightShift = held_back.LeftShift end
        -- (the game's own key does its action itself; any other key given, in either slot, calls it)
        R.key(k.id, k.chord, function(chord)
            if chord == k.chord or not pc() then return end
            call(k, k.press)
            if not k.release then return end
            -- Held: its release when the player lets go of the key.
            local function wait()
                if R.key_held(k.id) then R.next_frame(wait) else call(k, k.release) end
            end
            R.next_frame(wait)
        end, {label = k.label, context = 'Creative', game = true})
    end
    -- The Creative screen's key hints (bottom right) show the key the player gave each action, not
    -- the game's own (live 11-19: rebound to T, the hint still said Q).
    local HUD = '/Game/UserInterface/CreativeMode/WB_CreativeHUD.WB_CreativeHUD_C'
    -- (every key icon inside the screen, also in its nested widgets: the Tab hint is in one, ProbeHint 11-20)
    local function inside(icon, hud)
        local o = icon:GetOuter()
        for _ = 1, 12 do
            if not R.valid(o) then return false end
            if o:GetAddress() == hud:GetAddress() then return true end
            o = o:GetOuter()
        end
        return false
    end
    local games = {}   -- a hint icon (address) -> the game's own key it shows
    local relabeling = false
    -- Some hints are plain pictures of the game's keys (Tab, Alt, Shift, 1, 0: textures
    -- T_Keyboard_Black_<key>, ProbeKeyArt live VM2 11-20): a picture of a rebound key shows the new
    -- key's picture, the one the game's key icon draws for it.
    local PICTURE = {Tab = 'Tab', Alt = 'LeftAlt', Shift = 'LeftShift'}
    for i, d in ipairs(digits) do PICTURE[tostring(i % 10)] = d[1] end
    local IMAGE = '/Script/UMG.Image'
    local pictures, textures = {}, {}   -- a picture (address) -> {game key, its texture}; key -> texture
    local function drawn(icon)
        local function find(w)
            if not R.valid(w) then return end
            if w:IsA(StaticFindObject(IMAGE)) then return w end
            if w.GetAllChildren then for _, c in ipairs(R.values(w:GetAllChildren())) do local f = find(c); if f then return f end end end
        end
        local image = find(icon.WidgetTree.RootWidget)
        return image and image.Brush.ResourceObject
    end
    local function texture(key, icon)
        if textures[key] == nil and R.valid(icon) then
            local was = icon.BoundKey.KeyName:ToString()
            icon:SetBoundKey({KeyName = FName(key)})
            textures[key] = drawn(icon) or false
            icon:SetBoundKey({KeyName = FName(was)})
        end
        return textures[key] or nil
    end
    local function repaint(hud, now)
        for _, image in ipairs(FindAllOf('Image') or {}) do
            if R.valid(image) and inside(image, hud) then
                local seen = pictures[image:GetAddress()]
                if not seen then
                    local tex = image.Brush.ResourceObject
                    local name = R.valid(tex) and tex:GetFName():ToString():match('^T_Keyboard_Black_(%w+)$')
                    local game = name and (PICTURE[name] or #name == 1 and name)
                    if game and now[game] then seen = {game = game, texture = tex}; pictures[image:GetAddress()] = seen end
                end
                if seen then
                    local want = now[seen.game]
                    local tex = want == seen.game and seen.texture or texture(want, hud.ModifyModeIcon)
                    if tex and image.Brush.ResourceObject ~= tex then image:SetBrushFromTexture(tex, false) end
                end
            end
        end
    end
    local function relabel(hud)
        if not R.valid(hud) then return end
        local now = {}
        for _, k in ipairs(keys) do
            local current
            for _, row in ipairs(R.hotkeys()) do if row.id == k.id then current = row.current end end
            local names = R.chord_keys(current) or {}
            now[k.key] = names[#names] or k.key
        end
        relabeling = true
        for _, icon in ipairs(FindAllOf('WB_ControllerIcon_C') or {}) do
            if R.valid(icon) and inside(icon, hud) then
                local shown = icon.BoundKey.KeyName:ToString()
                local game = games[icon:GetAddress()] or shown
                games[icon:GetAddress()] = game
                local want = now[game] or game
                if shown ~= want then icon:SetBoundKey({KeyName = FName(want)}) end
            end
        end
        repaint(hud, now)
        relabeling = false
    end
    R.post(HUD .. ':Construct', relabel)
    R.on('hotkeys', function() relabel(FindFirstOf('WB_CreativeHUD_C')) end)
    -- (the screen sets its hints again when its mode changes)
    R.post('/Game/UserInterface/ControllerIcons/WB_ControllerIcon.WB_ControllerIcon_C:SetBoundKey', function(icon)
        if relabeling or not games[icon:GetAddress()] then return end
        games[icon:GetAddress()] = icon.BoundKey.KeyName:ToString()
        relabel(FindFirstOf('WB_CreativeHUD_C'))
    end)
    R.on('world_end', function() games, pictures = {}, {} end)
    -- The edit window catches Shift, Tab and Escape itself while it has the keyboard (its
    -- OnPreviewKeyDown): a rebound one passes through it too.
    local inputs = StaticFindObject('/Script/Engine.Default__KismetInputLibrary')
    R.pre('/Game/Blueprints/Gamemodes/CreativeMode/PlacementAndEditUI/WB_PlaceAndEditUI.WB_PlaceAndEditUI_C:OnPreviewKeyDown', function(_, _, event)
        if calling then return end
        local name = inputs:GetKey(event:get()).KeyName:ToString()
        local rebound = held_back[name]
        if rebound and rebound() then return true end
    end)
    -- A tool that takes a key's event (true: it has it, the game does not): Creative Tools' Esc.
    return {take = function(id, fn) takers[id] = takers[id] or {}; table.insert(takers[id], fn) end}
end
