-- Every object is sized with the game's own scale tools (user 19.12: hunter blockers "как у всех остальных
-- объектов, не нужно какой-то индивидуальный инструмент" - it replaced their face handles, TODO 304; then: all but
-- spawn points and World Properties, "временно, потом проверим как оно себя ведёт"). A placeable says whether the
-- game's scale tools may size it (IsScalable); 31 of the game's 742 blocks say no (live VM2 19.12): hunter blockers,
-- switches, switch doors, spring pads, wardrobe, bell, campfire, spawn points, World Properties. Each that begins
-- play says yes here, but the spawn points and World Properties. The size is the map's like any other object's: the
-- map plays the same without the mod (maps of older versions hold stretched hunter blockers, Anium 19.12).
return function(R)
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
    -- does not let be sized keeps its 1 (spawn points, World Properties); below 0 is 0.
    R.post(CR .. ':DetermineClampActorScale', function(_, actor, wanted, out)
        actor = R.valid(actor)
        if not actor or actor.IsScalable == false or type(wanted) ~= 'number' then return end
        out:set(math.max(wanted, 0))
    end)
    R.pre(CR .. ':StopModifyingAndDraggingActor', function(pc)
        for _, actor in ipairs(R.values(pc.SelectedActors)) do actor = even_only(actor); if actor then even(actor) end end
    end)
    R.post(TAB .. ':UpdateScaleBoxContent', function(tab)
        if not even_only(tab.TargetActor) then return end
        tab.NeedsUniformScale = true
        tab.ScaleX:SetVisibility(2); tab.ScaleZ:SetVisibility(2)
        tab.UniformScaleButton:SetVisibility(1)
    end)
end
