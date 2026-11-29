-- A playtest comes back to the map it left. The game finds the map by its autosave's NAME alone, in
-- every base level's folder (B_CreativeGameMode:EndPlayTest: the first saved layout named
-- "<name>_AutoSave"): two maps of one name on two base levels sent it to the other one (user 11-20:
-- "test" on Tower came back as "test" on the empty template). While a playtest starts or ends, a layout
-- of another level that this level's folder also has under its name is taken from this level's folder.
return function(R,C)
    local L=R.packages.MapKit.LAYOUT
    local GM='/Game/Blueprints/Gamemodes/CreativeMode/B_CreativeGameMode.B_CreativeGameMode_C:'
    local level   -- the level playtested, while its playtest starts or ends
    for _,fn in ipairs({'BeginPlayTest','EndPlayTest'}) do
        R.pre(GM..fn,function(gm) level=gm:GetWorld():GetFName():ToString() end)
        R.post(GM..fn,function() level=nil end)
    end
    local function exists(path) local f=io.open(path,'rb');if f then f:close() end;return f~=nil end
    -- (a Blueprint function's parameters are read in its call, by path - live 11-20 a parameter handed to
    -- the hook was nil and stopped the mod)
    R.pre(GM..'LoadLayout',function(gm)
        if not level then return end
        local map=R.native.frame(gm,'LayoutData.'..L.map)
        local file=R.native.frame(gm,'LayoutData.'..L.file)
        if type(map)~='string' or type(file)~='string' then
            R.log('CreativeTools','Playtest: the layout\'s map or file is not text here (%s, %s)',tostring(map),tostring(file))
            return
        end
        if map==level then return end
        local name=file:match('([^\\/]+)$'):gsub('%.pl$','')
        local here=R.saved_root:gsub('WitchItRuntime/$','SaveGames/')..level..'/'..name..'.pl'
        if not exists(here) then return end
        R.log('CreativeTools','Playtest: %s of %s taken from %s',name,map,level)
        R.native.frame(gm,'LayoutData.'..L.map,level)
        if file:find('[\\/]') then R.native.frame(gm,'LayoutData.'..L.file,here) end
    end)
end
