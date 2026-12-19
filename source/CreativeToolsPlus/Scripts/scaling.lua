-- Every object is sized with the game's own scale tools (user 19.12: hunter blockers "как у всех остальных
-- объектов, не нужно какой-то индивидуальный инструмент" - it replaced their face handles, TODO 304; then: all but
-- spawn points and World Properties, "временно, потом проверим как оно себя ведёт"). A placeable says whether the
-- game's scale tools may size it (IsScalable); 31 of the game's 742 blocks say no (live VM2 19.12): hunter blockers,
-- switches, switch doors, spring pads, wardrobe, bell, campfire, spawn points, World Properties. Each that begins
-- play says yes here, but the spawn points and World Properties. The size is the map's like any other object's: the
-- map plays the same without the mod (maps of older versions hold stretched hunter blockers, Anium 19.12).
return function(R)
    local function kept(name) return name:find('PlayerStart', 1, true) or name:find('^BP_WorldProperties') end
    R.on('actor_beginning', function(actor)
        actor = R.valid(actor)
        -- (only placeables have the flag: any other actor's member reads as something else than false)
        if actor and actor.IsScalable == false and not kept(actor:GetClass():GetFName():ToString()) then actor.IsScalable = true end
    end)
end
