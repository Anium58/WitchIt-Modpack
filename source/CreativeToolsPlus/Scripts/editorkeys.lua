-- The game's own keys of the Creative editor, in Settings > Key Bindings with the mods' shortcuts:
-- each is a shortcut of Creative Tools whose default is the game's key (keyboard only; Delete stays
-- the game's, user 11-17). While a key is the game's own nothing is changed. Given another key, the
-- game's own key is held back in Creative and the new one does what it did: the game's input event
-- is called, its press and, for a key held down (Shift, Alt, Q, Tab, fly down), its release.
-- (pc: the local creative player controller now; Core: the session's changes. A Playtest plays the match's keys -
-- Q is a skill there: the editor's keys and their hints are the editor's only, live VM2 11-22 a rebound Move /
-- turn / size held the witch's Q back in a Playtest. Where each key is rebound is its shortcut's places - the
-- editor's, and a Playtest's too for a key both share: F5 ends the Playtest, Escape opens the menu - asked of the
-- runtime, R.key_here: the one answer its dispatcher uses.)
return function(R, pc, Core)
    local CREATIVE = '/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C:'
    -- (the editor's flying camera: its own key events, called on it - the controller's pawn while editing)
    local SPECTATOR = '/Game/Blueprints/Gamemodes/CreativeMode/B_CreativeSpectator.B_CreativeSpectator_C:'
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
        {id = 'editor.f5', label = 'F5 play test', key = 'F5', chord = 'F5', playtest = true, press = CREATIVE .. 'InpActEvt_F5_K2Node_InputKeyEvent_0'},
        {id = 'editor.tool', label = 'Move / turn / size', action = 'ActivateUtilitySkill', key = 'Q',
            press = BASE .. 'InpActEvt_ActivateUtilitySkill_K2Node_InputActionEvent_2', release = BASE .. 'InpActEvt_ActivateUtilitySkill_K2Node_InputActionEvent_3'},
        {id = 'editor.mode', label = 'Place / edit', action = 'PlayerList', key = 'Tab',
            press = CREATIVE .. 'InpActEvt_PlayerList_K2Node_InputActionEvent_4', release = CREATIVE .. 'InpActEvt_PlayerList_K2Node_InputActionEvent_5'},
        {id = 'editor.menu', label = 'Menu', action = 'Menu', key = 'Escape', playtest = true, press = CREATIVE .. 'InpActEvt_Menu_K2Node_InputActionEvent_6'},
        -- The flying camera goes down while Ctrl or C is held (B_CreativeSpectator: both keys' events set its
        -- up axis to -1, and back to 0 when let go; its Crouch action does nothing). Both are the game's: Ctrl
        -- the key, C the spare (user 24.11: the default is the game's, Ctrl); a player who wants Creative's Ctrl
        -- chords without the camera going down gives the key away; Disabled in both leaves no down key.
        {id = 'editor.down', label = 'Fly down', key = 'LeftControl', chord = 'Ctrl', pawn = true,
            tip = 'Hold: the flying camera goes down',
            press = SPECTATOR .. 'InpActEvt_LeftControl_K2Node_InputKeyEvent_2', release = SPECTATOR .. 'InpActEvt_LeftControl_K2Node_InputKeyEvent_3',
            second = {key = 'C', chord = 'C',
                press = SPECTATOR .. 'InpActEvt_C_K2Node_InputKeyEvent_0', release = SPECTATOR .. 'InpActEvt_C_K2Node_InputKeyEvent_1'}},
    }
    local digits = {{'One', 9}, {'Two', 8}, {'Three', 7}, {'Four', 13}, {'Five', 12}, {'Six', 11}, {'Seven', 6}, {'Eight', 5}, {'Nine', 4}, {'Zero', 10}}
    for i, d in ipairs(digits) do
        keys[#keys + 1] = {id = 'editor.saved' .. (i % 10), label = 'Selection ' .. (i % 10), key = d[1], chord = tostring(i % 10),
            press = CREATIVE .. 'InpActEvt_' .. d[1] .. '_K2Node_InputKeyEvent_' .. d[2]}
    end
    -- The game's events run only when the player's own key is the game's, or when called from here.
    local calling = false
    -- A key is the player's for an action while either slot has it (the key or the spare: user 11-20
    -- kept Tab and gave T as the spare; T did nothing).
    local function holds(id, chord)
        local row = R.hotkey(id)
        return row.current == chord or row.spare == chord
    end
    local function call(k, path)
        local player = pc()
        if not player then R.log('CreativeTools', 'Key %s not passed to the game: no Creative player', k.id); return end
        -- (the camera's key: only while the player flies it - a Playtest pawn has no such event)
        local target = player
        if k.pawn then
            target = player.Pawn
            if not (R.valid(target) and target:IsA(StaticFindObject(SPECTATOR:sub(1, -2)))) then return end
        end
        local name = path:match(':(.+)$')
        calling = true
        R.finally(target[name], function() calling = false end, target, {KeyName = FName(k.key)})
        return true
    end
    local takers = {}
    -- Playtest (TODO 310): the witch's prop stands up while the game's Stabilize key is held (Shift), as in a
    -- match - its own Stabilize events, called from the Creative controller's event of that key: that
    -- event takes the key in Playtest too, before the prop's input sees it. (A key the controller has
    -- both events of, press and release: one without a release would leave the prop standing.)
    local PROP = '/Game/Blueprints/Player/Pawns/B_PropPawnPhysics.B_PropPawnPhysics_C'
    local STABILIZE = {press = 'InpActEvt_Stabilize_K2Node_InputActionEvent_11', release = 'InpActEvt_Stabilize_K2Node_InputActionEvent_12'}
    local stabilize_key = action_key('Stabilize', 'LeftShift')
    local function stand_up(player, k, which)
        local prop = player.Pawn
        if calling or k.key ~= stabilize_key or not k.release or not (R.valid(prop) and prop:IsA(StaticFindObject(PROP))) then return end
        R.log('CreativeTools', 'Playtest: %s - the prop %s', stabilize_key, which == 'press' and 'stands up' or 'is let go')
        prop[STABILIZE[which]](prop, {KeyName = FName(stabilize_key)})
    end
    for _, k in ipairs(keys) do
        if k.action then k.key = action_key(k.action, k.key); k.chord = k.key == 'Escape' and 'Escape' or k.key end
        -- One decider per key event (audit 11-20: Creative Tools' Esc hook decided beside this one and
        -- ran on the replay of a rebound key): held back when the player's slots do not hold that
        -- event's own key, else a tool that takes it (E.take) has it.
        local function hold_back(chord)
            if not calling and not holds(k.id, chord) then R.log('CreativeTools', 'Game key %s (%s) held back: the player gave that action another key', k.id, chord); return true end
            for _, take in ipairs(takers[k.id] or {}) do if take() then R.log('CreativeTools', 'Game key %s taken by a tool', k.id); return true end end
        end
        local function watch(path, chord, which)
            R.pre(path, function(player)
                -- (the base controller's events also run in matches: only Creative's are held back)
                if path:find(BASE, 1, true) and not player:IsA(StaticFindObject(CREATIVE:sub(1, -2))) then return end
                if which and not k.pawn then stand_up(player, k, which) end
                if not R.key_here(k.id) then return end
                -- (Ctrl held for a chord of a text field - copy, paste, undo - is the field's: the camera went down
                -- while typing, Anium 20.12)
                if k.pawn and which == 'press' and R.typing() then return true end
                return hold_back(chord)
            end)
        end
        watch(k.press, k.chord, 'press')
        if k.release then watch(k.release, k.chord, 'release') end
        for _, path in ipairs(k.also or {}) do watch(path, k.chord) end
        if k.second then watch(k.second.press, k.second.chord, 'press'); watch(k.second.release, k.second.chord) end
        -- (the game's own keys do the action themselves; any other key given, in either slot, calls it)
        R.key(k.id, k.chord, function(chord)
            if chord == k.chord or k.second and chord == k.second.chord then return end
            if not (call(k, k.press) and k.release) then return end
            -- Held: its release when the player lets go of the key.
            local function wait()
                if R.key_held(k.id) then R.next_frame(wait) else call(k, k.release) end
            end
            R.next_frame(wait)
        end, {label = k.label, tip = k.tip, places = k.playtest and {'creative', 'playtest'} or {'creative'}, game = true,
            spare = k.second and k.second.chord})
    end
    -- The Creative screen's key hints (bottom right) show the key the player gave each action, not
    -- the game's own (live 11-19: rebound to T, the hint still said Q).
    local HUD = '/Game/UserInterface/CreativeMode/WB_CreativeHUD.WB_CreativeHUD_C'
    -- The screen's own widgets, also inside its nested widgets (the Tab hint is in one, ProbeHint 11-20): fn(widget)
    -- for each. Its tree only - never every object of a class in the game (live VM2 19.12, TODO 392: FindAllOf over
    -- every key icon and picture the game had made took 3 s at each Playtest and grew all session long).
    local PANEL, USERWIDGET = '/Script/UMG.PanelWidget', '/Script/UMG.UserWidget'
    local function each(w, fn)
        w = R.valid(w)
        if not w then return end
        fn(w)
        if w:IsA(StaticFindObject(PANEL)) then for _, c in ipairs(R.values(w:GetAllChildren())) do each(c, fn) end end
        if w:IsA(StaticFindObject(USERWIDGET)) and R.valid(w.WidgetTree) then each(w.WidgetTree.RootWidget, fn) end
    end
    local ICON = '/Game/UserInterface/ControllerIcons/WB_ControllerIcon.WB_ControllerIcon_C'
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
        each(hud.WidgetTree.RootWidget, function(image)
            if image:IsA(StaticFindObject(IMAGE)) then
                local seen = pictures[image:GetAddress()]
                if not seen then
                    local tex = image.Brush.ResourceObject
                    local name = R.valid(tex) and tex:GetFName():ToString():match('^T_Keyboard_Black_(%w+)$')
                    local game = name and (PICTURE[name] or #name == 1 and name)
                    if game and now[game] then seen = {game = game, texture = tex} end
                    pictures[image:GetAddress()] = seen
                end
                if seen then
                    local want = now[seen.game] or seen.game
                    local tex = want == seen.game and seen.texture or texture(want, hud.ModifyModeIcon)
                    if tex and image.Brush.ResourceObject ~= tex then image:SetBrushFromTexture(tex, false) end
                end
            end
        end)
    end
    -- (the player's key now for each of the game's keys shown here)
    local function current()
        local now = {}
        for _, k in ipairs(keys) do
            if R.key_here(k.id) then
                local names = R.chord_keys(R.hotkey(k.id).current) or {}
                now[k.key] = names[#names] or k.key
                if k.second then now[k.second.key] = now[k.key] end
            end
        end
        return now
    end
    -- One icon shows the player's key for the game's key it was given.
    local function label(icon, now)
        local shown = icon.BoundKey.KeyName:ToString()
        local game = games[icon:GetAddress()] or shown
        games[icon:GetAddress()] = game
        local want = now[game] or game
        if shown ~= want then relabeling = true; R.finally(icon.SetBoundKey, function() relabeling = false end, icon, {KeyName = FName(want)}) end
    end
    local function relabel(hud)
        if not R.valid(hud) then return end
        local now = current()
        each(hud.WidgetTree.RootWidget, function(icon) if icon:IsA(StaticFindObject(ICON)) then label(icon, now) end end)
        repaint(hud, now)
    end
    -- The records are of one screen: a screen made again (after a Playtest) has new icons and pictures at old
    -- addresses (live VM2 23.11: the '1' of Alt + 1 took the Q picture an old picture there had shown), so its
    -- making starts them anew.
    R.post(HUD .. ':Construct', function(hud) games, pictures = {}, {}; relabel(hud) end)
    R.on('hotkeys', function() relabel(FindFirstOf('WB_CreativeHUD_C')) end)
    -- (the screen sets its hints again when its mode changes: that icon alone gets the player's key)
    R.post(ICON .. ':SetBoundKey', function(icon)
        if relabeling or not games[icon:GetAddress()] then return end
        games[icon:GetAddress()] = icon.BoundKey.KeyName:ToString()
        label(icon, current())
    end)
    Core.on_session(function() relabel(FindFirstOf('WB_CreativeHUD_C')) end)   -- (into and out of a Playtest)
    R.on('world_end', function() games, pictures = {}, {} end)
    -- Two Creative windows read keys themselves while they have the keyboard, before the player's
    -- input sees them (their OnPreviewKeyDown, by the key's name, not by the action): the edit window
    -- Shift (its "Shift is down", written on every key), Tab and Escape; the item collection Tab. A key
    -- whose action the player gave another key passes them on to the game, where it is held back as
    -- above (TODO 237). While the group action is not on Shift, every key passes the edit window
    -- unless it does that window's Tab or Escape: the window would write "Shift is down" from Shift alone.
    local caught = {LeftShift = {'editor.group', 'Shift'}, RightShift = {'editor.group', 'Shift'},
        Tab = {'editor.mode', 'Tab'}, Escape = {'editor.menu', 'Escape'}}
    local function passes(key)
        local c = caught[key]
        if c and not holds(c[1], c[2]) then R.log('CreativeTools', 'Window key %s passed on: the player gave %s another key', key, c[1]); return true end
        return false
    end
    local WINDOWS = '/Game/Blueprints/Gamemodes/CreativeMode/'
    R.native.on_key(WINDOWS .. 'PlacementAndEditUI/WB_PlaceAndEditUI.WB_PlaceAndEditUI_C:OnPreviewKeyDown', function(_, key)
        if passes(key) then return true end
        return caught[key] == nil and not holds('editor.group', 'Shift')
    end)
    R.native.on_key(WINDOWS .. 'WB_PropCollectionWidgetCreative.WB_PropCollectionWidgetCreative_C:OnPreviewKeyDown', function(_, key)
        return key == 'Tab' and passes(key)
    end)
    -- A tool that takes a key's event (true: it has it, the game does not): Creative Tools' Esc.
    return {take = function(id, fn) takers[id] = takers[id] or {}; table.insert(takers[id], fn) end}
end
