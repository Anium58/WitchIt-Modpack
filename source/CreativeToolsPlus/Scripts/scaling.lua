-- Every object is sized with the game's own scale tools (user 19.12: hunter blockers "как у всех остальных
-- объектов, не нужно какой-то индивидуальный инструмент" - it replaced their face handles, TODO 304; then: all but
-- spawn points and World Properties, "временно, потом проверим как оно себя ведёт"). A placeable says whether the
-- game's scale tools may size it (IsScalable); 31 of the game's 742 blocks say no (live VM2 19.12): hunter blockers,
-- switches, switch doors, spring pads, wardrobe, bell, campfire, spawn points, World Properties. Each that begins
-- play says yes here, but the spawn points and World Properties. The size is the map's like any other object's: the
-- map plays the same without the mod (maps of older versions hold stretched hunter blockers, Anium 19.12).
return function(R, together)
    -- (spring pads too: the pad that throws is another actor the placed one spawns in play, at the placed one's size,
    -- its trigger with it - live VM2 19.12: 1.5x, launched from its edge; only the throw's strength stays. Here,
    -- not World edits: it needs no mod on anyone else, user 20.12 «Всё что … не требует клиента идёт в аниумный мод»)
    local function kept(name) return name:find('PlayerStart', 1, true) or name:find('^BP_WorldProperties') end
    R.on('actor_beginning', function(actor)
        actor = R.valid(actor)
        -- (only placeables have the flag: any other actor's member reads as something else than false)
        if actor and actor.IsScalable == false and not kept(actor:GetClass():GetFName():ToString()) then actor.IsScalable = true end
    end)

    -- Spring pads and lights only alike on every axis, the way the game sizes props: one size box, and the gizmo's size,
    -- when let go, made even by the axis it moved; the game then sends the size like any other. (User 20.12. A pad
    -- stretched one way grew in look only - Anium: its trigger is a sphere, and the engine sizes a sphere by its
    -- smallest axis. A light's reach is its first axis x 500, the game's script; the others stretched its look only.)
    local CR = '/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C'
    local TAB = '/Game/Blueprints/Gamemodes/CreativeMode/PlacementAndEditUI/Tabs/WB_WorldSettingsTab.WB_WorldSettingsTab_C'
    local PROP = '/Game/Blueprints/Props/Bases/B_StaticMeshProp.B_StaticMeshProp_C'
    local function even_only(actor)
        actor = R.valid(actor)
        local name = actor and actor:GetClass():GetFName():ToString()
        return name and (name:find('^BP_SpringPad') or name:find('^BP_PlaceableLight')) and actor
    end
    local function even(actor)
        local s = actor:GetActorScale3D()
        local x, y, z = s.X, s.Y, s.Z
        if x == y and y == z then return end
        -- (the axis moved is the one unlike the other two; three unlike: the largest)
        local v = (y == z and x) or (x == z and y) or (x == y and z) or math.max(x, y, z)
        actor:SetActorScale3D({X = v, Y = v, Z = v})
    end
    -- No size limits (user 20.12: "чтобы лимиты просто полностью игнорировались. Чтобы можно было ввести любое parsable
    -- nonegative число в каждое из полей"). The game clamps every size in one place, the controller's
    -- DetermineClampActorScale (blocks 0.1-25, lights 0.4-3, props by their mesh), behind the size boxes and the gizmo
    -- alike - in the editor only: a map loads any size, and the host takes any size a player sends. A block the game
    -- does not let be sized keeps its 1 (spawn points, World Properties). Never nothing at all (Anium 26.12: "thing
    -- shouldnt scale to 0 / always bigger / but possible smaller than 0.01"): an object of size 0 cannot be seen or
    -- clicked any more, and below 0.0001 the engine takes a size for 0.
    local SMALLEST = .001
    R.post(CR .. ':DetermineClampActorScale', function(_, actor, wanted, out)
        actor = R.valid(actor)
        if not actor or actor.IsScalable == false or type(wanted) ~= 'number' then return end
        out:set(math.max(wanted, SMALLEST))
    end)
    -- What a size box shows: two digits, as the game's panel; a small size as many as it needs. (The panel rounds a typed
    -- number to two digits before it takes it: 0.004 became 0.)
    local function shown(size)
        if size >= .1 or size <= 0 then return string.format('%.2f', size) end
        return (string.format('%.' .. math.ceil(1 - math.log(size, 10)) .. 'f', size):gsub('0+$', ''))
    end
    -- The panel shows a prop's size divided by its default size but takes what is typed as the size itself (a cutlass of
    -- default 1.2 typed 2 shows 1.67): it shows the size itself, as it takes it and as these tools show it.
    R.post(TAB .. ':UpdateScaleTextFields', function(tab)
        local actor = R.valid(tab.TargetActor)
        if not actor then return end
        local s = actor:GetActorScale3D()
        for axis, field in pairs({X = tab.ScaleX, Y = tab.ScaleY, Z = tab.ScaleZ}) do
            if R.valid(field) then field:SetText(FText(shown(s[axis]))) end
        end
    end)
    local taking = false   -- (a number typed in a size box is being taken)
    R.pre(TAB .. ':UpdateTransformByTextField', function(tab, field)
        local box = field:GetAddress()
        taking = box == tab.ScaleX:GetAddress() or box == tab.ScaleY:GetAddress() or box == tab.ScaleZ:GetAddress()
    end)
    R.post(TAB .. ':Get2DigitsTextForParameterValue', function(_, value, out)
        if taking then out:set(FText(shown(value))) end
    end)
    R.post(TAB .. ':UpdateTransformByTextField', function(tab)
        if taking then taking = false; tab:UpdateScaleTextFields() end   -- (what was typed may not be what it got: 0)
    end)
    R.pre(CR .. ':StopModifyingAndDraggingActor', function(pc)
        for _, actor in ipairs(R.values(pc.SelectedActors)) do actor = even_only(actor); if actor then even(actor) end end
    end)
    -- A size typed for a group sizes all of it alike, as its gizmo does (Anium 20.12: 1 and 0.5 grouped, 0.5 typed ->
    -- "the smaller should have 0.25. but rn it also gets 0.5"): the game gives every selected object the number itself.
    -- The panel shows the first selected; what of its group is selected with it changes by as much as it did, the
    -- others of the selection take the number as before. (Where they stand the game has done: they hang on the first.)
    local sizes
    local function size(actor) local s = actor:GetActorScale3D(); return {X = s.X, Y = s.Y, Z = s.Z} end
    local function typing(tab)
        sizes = {}
        for _, actor in ipairs(R.values(tab.OwningCreativePlayerController.SelectedActors)) do
            if R.valid(actor) then sizes[#sizes + 1] = {actor, size(actor)} end
        end
    end
    local function typed(tab)
        local first, was = R.valid(tab.TargetActor), nil
        for _, e in ipairs(sizes) do if first and e[1]:GetAddress() == first:GetAddress() then was = e[2] end end
        local now = first and size(first)
        local prop = R.valid(StaticFindObject(PROP))
        for _, e in ipairs(sizes) do
            local actor, own = e[1], e[2]
            if was and actor:GetAddress() ~= first:GetAddress() and together(first, actor) then
                local v = {}
                for _, axis in ipairs({'X', 'Y', 'Z'}) do v[axis] = was[axis] ~= 0 and own[axis] * now[axis] / was[axis] or now[axis] end
                -- (one size for all of it: the X box's, the one the game's props take)
                if even_only(actor) or (prop and actor:IsA(prop)) then v.Y, v.Z = v.X, v.X end
                actor:SetActorScale3D(v)
            elseif even_only(actor) then even(actor) end
        end
        sizes = nil
    end
    for _, name in ipairs({'UpdateScaleOfAllActors', 'UpdateUniformScaleOfAllActors'}) do   -- (a number; the lock button)
        R.pre(TAB .. ':' .. name, typing)
        R.post(TAB .. ':' .. name, typed)
    end
    R.post(TAB .. ':UpdateScaleBoxContent', function(tab)
        if not even_only(tab.TargetActor) then return end
        tab.NeedsUniformScale = true
        tab.ScaleX:SetVisibility(2); tab.ScaleZ:SetVisibility(2)
        tab.UniformScaleButton:SetVisibility(1)
    end)
end
