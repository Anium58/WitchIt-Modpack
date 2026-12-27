-- The night Grunewald of Fill a Pot as a base for new maps (user 12-26, TODO 415). The game has nine Fill a Pot maps and
-- lets eight of them be the base of a Creative map; this one, /Game/Maps/GameMaps/Library/LibraryHalloween, it keeps for
-- Fill a Pot alone (its map table: UsableAsCreativeTemplate off). The level ships with the game, so a map made on it is
-- hosted and joined without mods. Its cauldrons are not in the level: they are the game's Fill a Pot layout, a level of
-- its own that a match loads only in Fill a Pot and never for a saved map (B_RandomPropLayoutPicker).
-- The game calls this map "Grunewald Library", as the day one: here it is told apart, in the Creative list alone.
return function(R, C, K)
    local LEVEL = '/Game/Maps/GameMaps/Library/LibraryHalloween'
    local TEMPLATE = 'UsableAsCreativeTemplate_22_36A180374A5577A6907EC3AD049D918D'
    local function offer(manager)
        local maps = manager.MapDataByFileName
        if not maps:Contains(LEVEL) then R.log('CreativeTools', 'Base maps: the game has no %s', LEVEL); return end
        maps:Find(LEVEL):get()[TEMPLATE] = true
    end
    -- (the game's map manager is often made before the mods load: then now, else as it is made)
    R.post('/Game/Blueprints/Match/B_MapManager.B_MapManager_C:Initialize', offer)
    local gi = R.valid(C.session().gi)
    local manager = gi and R.valid(gi.MapManager)
    if manager then offer(manager) end
    R.post('/Game/UserInterface/Maps/WB_MapList.WB_MapList_C:GetIndividualItemDataAndFocus', function(w, _, _, out)
        if not K.creative(w) then return end
        for _, item in ipairs(R.values(out:get())) do
            if R.text(item.MapData[K.MAP.file]) == LEVEL then item.MapData[K.MAP.name] = FText('Grunewald Halloween') end
        end
    end)
end
