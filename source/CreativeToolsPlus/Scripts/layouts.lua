-- A new map's prop layout (user 11-30, TODO 344): the Creative host screen offers the map's layouts - Empty first (the
-- game's Creative: none), then the game's own ones for the map (those of no event, then each event's), or a featured
-- map's own objects - and the host's new map starts with the one chosen. The game keeps a map's layouts as levels of
-- props (MapData.MapLayouts: per event, Layouts and the event's AlwaysLoadLayoutMaps; its picker B_RandomPropLayoutPicker
-- streams one in a match and in Creative destroys every prop instead). Here the chosen layout's levels are loaded on
-- this machine alone, their objects copied with the game's copy - ordinary objects of the map, saved and seen by the
-- guests as placed ones - and the levels let go again. A featured map's objects are part of its level: kept by keeping
-- the picker off (it stays on for Empty).
-- A layout level's plain static meshes (a Christmas tree, lamp holders, lanterns: Anium 04.12 "event layouts place only
-- props") are no blocks the editor saves: each becomes the game's block that shows the same mesh (structures: mesh ->
-- block, from the game's blocks, tooling/layout_structures.py), at its place; a mesh no block shows is left out and said.
return function(R, C, WK, STRUCTURES)
    local U, K = R.packages.UIKit, R.packages.MapKit
    local GS = StaticFindObject('/Script/Engine.Default__GameplayStatics')
    local EVENTS, LAYOUTS = K.MAP.events, K.MAP.list
    local NONE = 1   -- (the game's event of no event: EventClass NewEnumerator4, its default in GetLayoutsForMap)
    local EVENT_CLASS = '/Game/Blueprints/Events/EventClass.EventClass'
    local PICKER = 'B_RandomPropLayoutPicker_C'
    local text = R.text
    local picked = {}   -- the choice per map file, this game: 'own', or event * 100 + layout; none is Empty

    local function featured(map) return map[K.MAP.builtin] == true end
    -- An event's name as the game spells it (the enum's display name: "ChineseNewYear" -> "Chinese New Year").
    local function eventName(key)
        local name = StaticFindObject('/Script/Engine.Default__KismetNodeHelperLibrary')
            :GetEnumeratorUserFriendlyName(StaticFindObject(EVENT_CLASS), key):ToString()
        return (name:gsub('(%l)(%u)', '%1 %2'))
    end
    local function keys(map)
        local list = {}
        map[EVENTS]:ForEach(function(k) list[#list + 1] = k:get() end)
        table.sort(list, function(a, b) if (a == NONE) ~= (b == NONE) then return a == NONE end return a < b end)
        return list
    end
    local function choices(map)
        local list = {{value = 'empty', label = 'Empty'}}
        for _, key in ipairs(keys(map)) do
            local season = key ~= NONE and eventName(key)
            for i = 1, map[EVENTS]:Find(key):get()[LAYOUTS]:GetArrayNum() do
                list[#list + 1] = {value = key * 100 + i, label = (season or 'Layout') .. ' ' .. i}
            end
        end
        if #list == 1 and featured(map) then list[2] = {value = 'own', label = text(map[K.MAP.name])} end
        return list
    end

    -- ---------------------------------------------------------------- the host screen's Layout row
    -- (made again when the screen shows another map; none for a saved map or a map without layouts)
    local rows = {}   -- screen id -> {widget, file}
    R.post('/Game/UserInterface/CreativeMode/WB_CreativeGame.WB_CreativeGame_C:Construct', function(screen)
        local id = tostring(screen:GetAddress())
        local options = C.session().gi.CreativeMatchOptions
        local map = options.MapData
        local file = not options.CustomMapSelected and text(map[K.MAP.file]) or nil
        local row = rows[id]
        if row and row.file == file and R.valid(row.widget) then return end
        if row and R.valid(row.widget) then row.widget:RemoveFromParent() end
        rows[id] = nil
        local list = file and choices(map)
        if not list or #list == 1 then
            C.state('CreativeTools', 'Layout row', file and ('none - %s has no layouts'):format(file) or 'none - a saved map')
            return
        end
        local public = screen.CheckBox_Public
        local widget = U.combo(public:GetParent(), {label = 'Layout', options = list, value = picked[file] or 'empty',
            tooltip = 'What the new map starts with.',
            on_change = function(value) picked[file] = value ~= 'empty' and value or nil end})
        U.parts.move_after(public, nil, widget, true)
        widget.Slot:SetPadding(public.Slot.Padding)
        rows[id] = {widget = widget, file = file}
        C.state('CreativeTools', 'Layout row', ('%s: %d choices'):format(file, #list))
    end)

    -- ---------------------------------------------------------------- the new map
    -- The level holds a streaming level for each of its layouts (the game's own picker streams one in a match; in
    -- Creative, on authority, it destroys the level's props and placeables instead). After it, on the host, the chosen
    -- layout's streaming levels - those whose level is the chosen entry's or its event's always-loaded ones, by the game's
    -- own comparison of the references - are asked to load, their objects copied with the game's copy once in, and the
    -- levels let go again.
    local KSL = StaticFindObject('/Script/Engine.Default__KismetSystemLibrary')
    local function choice(gi)
        local options = gi and gi.UsedMatchOptions
        if not (options and options.IsCreativeMode and not options.CustomMapSelected) then return nil end
        local file = text(options.MapData[K.MAP.file])
        return picked[file], file
    end
    local roles, waiting = {}, nil
    -- Featured: its own objects stay when chosen - the picker kept from running (its BeginPlay acts on authority: the
    -- role lowered for it) and the game mode's layouts off.
    R.on('actor_beginning', function(actor)
        actor = R.valid(actor); if not actor then return end
        local class = actor:GetClass():GetFName():ToString()
        if class ~= PICKER and class ~= 'B_CreativeGameMode_C' then return end
        local value, file = choice(R.valid(GS:GetGameInstance(actor)))
        if not actor:HasAuthority() then return end
        if value == 'own' then
            R.log('CreativeTools', 'Layout: the featured map keeps its own objects (%s)', class)
            if class == PICKER then roles[#roles + 1] = actor.Role; actor.Role = 1 else actor.EnablePropLayouts = false end
        elseif type(value) == 'number' and class == PICKER then
            waiting = {file = file, key = math.floor(value / 100), index = value % 100}
        end
    end)
    -- The chosen layout's levels: its entry's and its event's always-loaded ones, as the world's streaming levels.
    local function levels(s, job)
        local map = s.gi.MapManager.MapDataByFileName:Find(job.file):get()
        local list = map[EVENTS]:Find(job.key):get()
        local wanted = {list[LAYOUTS][job.index].WorldAsset}
        local always = list[K.MAP.always]
        for i = 1, always:GetArrayNum() do wanted[#wanted + 1] = always[i].WorldAsset end
        local found = {}
        s.world.StreamingLevels:ForEach(function(_, v)
            local level = R.valid(v:get())
            if level then for _, w in ipairs(wanted) do
                if KSL:EqualEqual_SoftObjectReference(w, level.WorldAsset) then found[#found + 1] = level; break end
            end end
        end)
        return found, #wanted
    end
    local KINDS = {WK.PROP, WK.PLACEABLE, '/Game/Blueprints/StaticProps/Placeable/Utility/BP_BaseUtilityPlaceable.BP_BaseUtilityPlaceable_C'}
    -- (asked to load and show: they come in over the next frames - waiting for them at once stuck the game's loading,
    -- live VM2 11-30 "Loading is stuck, flush will never finish")
    local streaming   -- {job, levels, count}: the layout's levels asked for
    local function start(s)
        local job = waiting
        waiting = nil
        local found, count = levels(s, job)
        if #found == 0 then R.log('CreativeTools', 'Layout %d of event %d on %s: its level is not in this world', job.index, job.key, job.file); return end
        for _, level in ipairs(found) do level:SetShouldBeLoaded(true); level:SetShouldBeVisible(true) end
        streaming = {job = job, levels = found, count = count, pc = s.pc, world = s.world}
        R.log('CreativeTools', 'Layout %d of event %d on %s: %d of %d level(s) asked to load', job.index, job.key, job.file, #found, count)
    end
    local function copy()
        local st = streaming
        for _, level in ipairs(st.levels) do if not level:IsLevelVisible() then return end end
        streaming = nil
        -- (a level's own list of actors is not the game's to read here: the kinds' actors, those whose outer is one of
        -- the layout's levels)
        local inside = {}
        for _, level in ipairs(st.levels) do
            local loaded = R.valid(level:GetLoadedLevel())
            if loaded then inside[tostring(loaded:GetAddress())] = true end
        end
        local list, seen = {}, {}
        for _, kind in ipairs(KINDS) do
            local found = {}
            GS:GetAllActorsOfClass(st.world, WK.class(kind), found)
            for _, a in ipairs(found) do
                a = R.valid(a)
                local outer = a and a:GetOuter()
                local key = a and tostring(a:GetAddress())
                if key and not seen[key] and outer and inside[tostring(outer:GetAddress())] then seen[key] = true; list[#list + 1] = a end
            end
        end
        local made = WK.copyStart(st.pc, list)
        -- (the levels' plain meshes: the block of the same mesh in their place - taken now, placed once the blocks' classes
        -- are in memory: the game loads them only when asked)
        local wanted, missing, classes = {}, {}, {}
        local meshes = {}
        GS:GetAllActorsOfClass(st.world, WK.class('/Script/Engine.StaticMeshActor'), meshes)
        for _, a in ipairs(meshes) do
            a = R.valid(a)
            local outer = a and a:GetOuter()
            local mesh = outer and inside[tostring(outer:GetAddress())] and R.valid(a.StaticMeshComponent.StaticMesh)
            if mesh then
                local path = mesh:GetFullName():match('^%S+ (.+)$')
                local block = STRUCTURES[path]
                if block then
                    wanted[#wanted + 1] = {block, WK.getLoc(a), WK.getRot(a), WK.getScale(a)}
                    if not classes[block] then classes[block] = true; classes[#classes + 1] = block end
                else local name = path:match('([^.]+)$'); missing[name] = (missing[name] or 0) + 1 end
            end
        end
        local left = {}
        for name, n in pairs(missing) do left[#left + 1] = name .. ' x' .. n end
        table.sort(left)
        for _, level in ipairs(st.levels) do level:SetShouldBeVisible(false); level:SetShouldBeLoaded(false) end
        R.log('CreativeTools', 'Layout on %s: %d objects in its level(s), %d copied, %d meshes to place as blocks%s; the levels let go',
            st.job.file, #list, made, #wanted, #left > 0 and (' (no block for: ' .. table.concat(left, ', ') .. ')') or '')
        local waiting = #classes
        local function place()
            local placed = 0
            for _, w in ipairs(wanted) do if WK.spawn(st.pc, w[1], w[2], w[3], w[4]) then placed = placed + 1 end end
            R.log('CreativeTools', 'Layout on %s: %d of %d meshes placed as blocks', st.job.file, placed, #wanted)
        end
        if waiting == 0 then return end
        for _, block in ipairs(classes) do
            R.on_asset(block, function() waiting = waiting - 1; if waiting == 0 then R.call(place) end end)
        end
    end
    -- (the layout's objects begin as its level comes in; the frame after the last of them, the level is shown)
    local cancel
    local function ours(actor)
        local outer = actor:GetOuter()
        if not outer then return false end
        local address = outer:GetAddress()
        for _, level in ipairs(streaming.levels) do
            local loaded = R.valid(level:GetLoadedLevel())
            if loaded and loaded:GetAddress() == address then return true end
        end
        return false
    end
    -- (after the picker - it destroys the level's own props - with the host's player there: it may come later)
    local begun = false
    local function check()
        local s = C.session()
        if waiting and begun and s.world and s.pc then R.call(start, s) end
    end
    R.on('actor_begin', function(actor)
        actor = R.valid(actor); if not actor then return end
        if streaming and ours(actor) then
            if cancel then cancel() end
            cancel = R.next_frame(function() cancel = nil; if streaming then copy() end end)
            return
        end
        if actor:GetClass():GetFName():ToString() ~= PICKER then return end
        if #roles > 0 then actor.Role = table.remove(roles) end
        begun = true
        check()
    end)
    C.on_session(check)
    R.on('world_end', function() roles, waiting, begun, streaming = {}, nil, false, nil; if cancel then cancel(); cancel = nil end end)
end
