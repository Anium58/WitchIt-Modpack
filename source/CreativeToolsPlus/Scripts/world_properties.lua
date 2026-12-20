-- World Properties (the blue sphere: fog, sun, sky, music) on every Creative map (TODO 48, user 11-20; moved here
-- from World edits, user 19.12: Creative Tools is each player's own and needs no mod on anyone else).
-- A map made with it plays the same without the mods: the sphere behaves as the game's own (user 11-20:
-- only changes that need no mod to open and play the map). From the game's scripts:
-- - the palette offers it on the empty map template only (WB_PropButton:GetIsButtonEnabled asks the
--   creative game state's IsEmptyMapTemplate): here it is offered on any map (one per map stays the
--   palette's own rule; its tooltip no longer says "only on custom template maps");
-- - as it begins play it takes the level's fog, sun and sky as its defaults; its fog step then sets
--   the fog colour again, which also paints the volumetric fog (the haze) in that colour (a byte of
--   colour x 255): with the level's own fog colour the haze of most maps goes dark or changes tint
--   (TODO 391, seen at high graphics settings: low ones draw no volumetric fog). A sphere the player
--   places now takes the fog colour measured closest to the map without it (below) - through the
--   sphere's own colour, so the map keeps it and looks the same without the mods;
-- - its music number 0 is "no seek music"; a negative number leaves the music alone: a sphere the
--   player places now starts at -1.
return function(R,C)
    local WP='/Game/Blueprints/StaticProps/Placeable/Utility/BP_WorldProperties.BP_WorldProperties_C'
    local CR='/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C'
    local function creative() return C.session().mode=='creative' end
    local function isWP(class) return R.valid(class) and class:GetFullName():find('BP_WorldProperties_C',1,true)~=nil end

    R.post('/Game/UserInterface/PropCollection/WB_PropButton.WB_PropButton_C:GetIsButtonEnabled',function(button,out)
        local data=creative() and R.valid(button.ItemData)
        if data and isWP(data.StructureClass) then C.state('CreativeTools','World Properties block','offered on every Creative map');out:set(true) end
    end)
    -- Its tooltip said "Only on custom template maps. Only use one.": the first part is no longer so.
    R.post('/Game/UserInterface/PropCollection/WB_PropButton.WB_PropButton_C:GetTooltip',function(button,out)
        local data,tooltip=creative() and R.valid(button.ItemData),R.valid(out:get())
        if data and tooltip and isWP(data.StructureClass) then tooltip.Description:SetText(FText('Only use one.')) end
    end)

    -- A sphere placed from the palette now (not one a layout brings: its music is the author's).
    local placing=false
    R.pre(CR..':PlaceActorServer',function(_,class) placing=creative() and isWP(class) end)
    R.post(CR..':PlaceActorServer',function() placing=false end)
    R.pre(WP..':InitMusic',function(wp) if placing then wp.MusicIndex=-1 end end)

    -- Per map, per colour channel: how far the sphere's fog colour goes from the level's fog colour to its
    -- haze colour (TODO 391, 20.12, on the user's PC: each map swept, then checked with a placed sphere
    -- against no sphere). A map not here looked closest with the level's own colour (the game's step).
    local FOG={SpringTown={1,1,1},Stoneage={1,1,1},GraveCanyon={1,1,1},WinterDream={.4,.4,.4},IslandsDawn={.9,.9,.9},
        Graveyard={.9,.9,.9},PirateCave={.9,1,1},PirateIsland={.7,.7,.8},TowerIsland={.9,.9,.9},WitchForest={.7,.7,.7},
        WitchHouse={1,1,1},DesertTown={.9,.55,.55},Tower={1,1,1},CustomSpring={1,1,1},CustomStoneAge={1,1,1},
        CustomDesertTown={.9,.55,.55},CustomGraveyard={.9,.9,.9},CustomWitchForest={1,1,1}}
    R.post(WP..':InitFog',function(wp)
        local t=placing and FOG[C.level(C.session().world) or '']
        if not t then return end
        -- (the haze colour as InitFog keeps it: bytes, blue first)
        local I,A=wp.DefaultFogColor,wp.DefaultFogAlbedo
        local haze={A.Z/255,A.Y/255,A.X/255}
        wp:SetFogColor({X=I.X+t[1]*(haze[1]-I.X),Y=I.Y+t[2]*(haze[2]-I.Y),Z=I.Z+t[3]*(haze[3]-I.Z)})
        C.state('CreativeTools','World Properties fog','map colour kept')
    end)
end
