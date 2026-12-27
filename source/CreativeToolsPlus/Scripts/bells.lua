-- Bells for the guests (Anium 26.12: "bells are invisible for clients for some reason in creative"). A utility block stands
-- for a real object: the host's machine makes it (BP_BaseUtilityPlaceable.SpawnActor), every machine hides the block's own
-- look, and the engine sends the guests the real one - of every kind but the bell, whose class the game left unreplicated
-- (the game's files, 26.12, every kind looked at; the saloon doors' two wings replicate themselves). So a guest saw none,
-- in Creative and in a match. The host sends it here; the guests need nothing.
return function(R)
    local BELL = '/Game/Blueprints/StaticProps/Placeable/Utility/BP_Bell.BP_Bell_C'
    R.post('/Game/Blueprints/StaticProps/Placeable/Utility/BP_BaseUtilityPlaceable.BP_BaseUtilityPlaceable_C:HandleSpawnedRealActor', function(block, bell)
        bell = R.valid(bell)
        if not bell or not block:IsA(BELL) then return end
        bell.bAlwaysRelevant = true   -- (as its block, which a guest keeps however far away)
        bell:SetReplicates(true)
        -- (the engine leaves a size of exactly 1 unsaid, and the bell's own file says 0.8: a guest's bell stood smaller, its
        -- works jammed; with the root sent too the size comes as it is - two players, 27.12)
        bell:K2_GetRootComponent():SetIsReplicated(true)
    end)
end
