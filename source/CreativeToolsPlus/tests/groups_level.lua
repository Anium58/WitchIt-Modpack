-- TODO 323: the groups data is tied to its level as the level begins (and made anew as a map's data loads) - a group
-- or a curve made before the first selection on a fresh level stays (the first selection used to tie it and wiped
-- it), and an undo step of another level is never put back; the Explorer's name field follows the row clicked last:
-- empty once that group is deleted with the game's Delete, or another map's data is loaded.
local M = dofile('candidate/runtime-source/WorldKit/math.lua')
local game = dofile('review-tests/reflection/game.lua')
FText = function(s) return s end

-- ------------------------------------------------------------ the level's objects (fake)
local live, gone, n = {}, {}, 0
local function actor(cls, x)
    n = n + 1
    local a = {path = '/Game/Level.Level:PersistentLevel.' .. cls .. '_' .. n, cls = cls, l = {X = x, Y = 0, Z = 0}}
    function a.GetClass() return game.stub('/Script/CoreUObject.Class', {GetFName = function() return {ToString = function() return cls end} end}) end
    function a.K2_GetActorLocation(self) return self.l end
    live[a.path] = a
    return game.stub('/Script/Engine.Actor', a)
end
local deleting = {}
local function delete(list)   -- (the game's Delete: WorldKit tells the editors first, the objects go)
    for _, fn in ipairs(deleting) do fn(list) end
    for _, a in ipairs(list) do gone[a.path] = true end
end
function FindAllOf(cn)
    if cn ~= 'Placeable' then return {} end
    local out = {}
    for _, a in pairs(live) do if not gone[a.path] then out[#out + 1] = a end end
    table.sort(out, function(x, y) return x.path < y.path end)
    return out
end

-- ------------------------------------------------------------ the mod's surroundings (fake)
local stub
stub = setmetatable({}, {__index = function() return stub end, __call = function() return stub, function() end end})
local frames, undoSnaps, on = {}, {}, {}
local function flush() while #frames > 0 do table.remove(frames, 1)() end end
-- (the Explorer's rows as WindowKit's keyed list builds them; a row's switch: its label and its click)
local rows = {}
local spec, open = nil, false
local window = {shown = function() return open end, refresh = function() end, help = function() end,
    toggle = function() open = not open; if open then spec.head(stub); spec.build(stub) else spec.on_close() end end}
local Kit = setmetatable({
    window = function(s) spec = s; return window end,
    list = function(_, o)
        local built = {}
        return stub, {set = function(list)
            for _, e in ipairs(list) do
                local k = o.key(e)
                if built[k] then built[k].update(e) else built[k] = o.build(stub, e) end
            end
        end}
    end,
    toggle = function(_, o)
        local row = {o = o}
        rows[#rows + 1] = row
        return stub, function(_, label) row.label = label or row.label end   -- (a label: the row's text; none: only its light)
    end,
}, {__index = function() return function() return stub, function() end end end})
local named   -- (what the Explorer's name field shows)
local pc = game.stub('/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C', {})
local WK = {M = M, PLACEABLE = '/Script/G.Placeable', PROP = '/Script/G.Prop', WORLD_PROPERTIES = '/Script/G.WorldProperties',
    valid = function(v) return v ~= nil end, addrOf = function(a) return a end, fullName = function(a) return a.path end,
    resolve = function(p) return live[p] end, gone = function(a) return gone[a.path] == true end, isA = function() return false end,
    on_renamed = function() end, on_deleting = function(fn) deleting[#deleting + 1] = fn end,
    quietSelection = function() end, selectionQuiet = function() return false end, selectMany = function() end, selection = function() return {} end,
    pc = function() return pc end}
local W = {keyHeld = function() return false end, K = function(k) return k end,
    input = function(_, o) if o.hint == 'new name' then named = o.value; return stub, function(v) named = v end end; return stub, function() end end,
    readFile = function() return nil end, writeFile = function() return true end}
local R = {on = function(e, f) on[e] = on[e] or {}; table.insert(on[e], f) end, post = function() end, pre = function() end,
    saved_root = '/tmp/none/', prepare_directory = function() end,
    codes = {LEFT_MOUSE = 1, SHIFT = 2, CTRL = 3}, next_frame = function(fn) frames[#frames + 1] = fn end,
    native = {on_input = function() end, key_down = function() return false end, file_list = function() return {} end},
    packages = {MapMarkers = {marker = function() return nil end}}}
W.copies = dofile('candidate/anium/CreativeToolsPlus/Scripts/copies.lua')(R, {CREATIVE_GS = 'GS', owns = function() return true end})
local GR = dofile('candidate/anium/CreativeToolsPlus/Scripts/groups.lua')({Kit = Kit, W = W, WK = WK, R = R,
    Core = {owns = function() return true end, session = function() return {mode = 'creative'} end},
    log = function() end, get = function(k) return k == 'groupSelect' end, busy = function() return false end,
    dir = '/tmp/none/', undoGroups = function(snap) undoSnaps[#undoSnaps + 1] = snap() end})
local function level() for _, f in ipairs(on.world_end or {}) do f() end; for _, f in ipairs(on.world_begin or {}) do f() end end

-- ------------------------------------------------------------ a fresh level: what is made before any selection stays
level()
local a, b = actor('Crate', 0), actor('Crate', 100)
assert(GR.groupActors(pc, {a, b}, 'copies'), 'grouped (the copies of a curve)')
GR.saveCurves({ci = 1, list = {{pts = {{pos = {X = 1, Y = 2, Z = 3}}}}}})
GR.selected(pc, {a})   -- (the first selection on this level)
local rec = GR.record()
assert(rec and rec.groups.g1, 'the group made before the first selection stays')
assert(GR.loadCurves() and #GR.loadCurves().list == 1, 'the curve saved before the first selection stays')
print('PASS fresh level: a group and a curve made before the first selection stay')

-- ------------------------------------------------------------ an undo step of another level is not put back
local before = undoSnaps[#undoSnaps]
level()
GR.restore(before)
assert(GR.record() == nil, 'the last level\'s groups are not restored into this one')
print('PASS new level: another level\'s undo step changes nothing')

-- ------------------------------------------------------------ the name field follows the row clicked last
local c, d = actor('Lamp', 300), actor('Lamp', 400)
assert(GR.groupActors(pc, {c, d}, 'copies'))
GR.toggleExplorer(); flush()
local function rowOf(prefix) for i = #rows, 1, -1 do if tostring(rows[i].label):find(prefix, 1, true) == 1 then return rows[i] end end end
local row = rowOf('copies 1')
assert(row, 'the group is listed')
row.o.on_change(true); flush()
assert(named == 'copies 1', 'a row clicked: the name field shows its name (' .. tostring(named) .. ')')
delete({c, d}); GR.objectsChanged(); flush()   -- (the game's Delete; WorldKit tells the objects went)
assert(named == '', 'its group deleted with the game\'s Delete: the name field is empty (was: "copies 1"), it shows ' .. tostring(named))
-- another map's data loaded: the row clicked on the last map is not one of this map's (its "g1" is another group)
local e, f = actor('Barrel', 500), actor('Barrel', 600)
assert(GR.groupActors(pc, {e, f}, 'copies'))
flush()
rowOf('copies 2').o.on_change(true); flush()
assert(named == 'copies 2', 'the new group clicked')
GR.load({version = 1, nextG = 3, nextO = 3, groups = {g2 = {name = 'hall 2'}},
    objs = {o1 = {cls = 'Barrel', x = 500, y = 0, z = 0, parent = 'g2'}, o2 = {cls = 'Barrel', x = 600, y = 0, z = 0, parent = 'g2'}}}, 'map2')
flush()
assert(named == '', 'another map loaded: the name field is empty, not that map\'s group of the same id (' .. tostring(named) .. ')')
print('PASS name field: follows the row clicked last - empty after its group is deleted or another map is loaded')

-- ------------------------------------------------------------ a map loaded with the Explorer open: its objects are found
-- (the game puts every object anew and WorldKit tells it a frame later: the loaded groups must not be matched against
-- the Explorer's list of the map before - live VM2 23.11: a map loaded again showed "Group 1 (0)")
local p, q = actor('Melon', 700), actor('Melon', 800)
GR.objectsChanged(); flush()   -- (the Explorer's list is found again: p and q in it)
gone[p.path], gone[q.path] = true, true
local p2, q2 = actor('Melon', 700), actor('Melon', 800)   -- (the loaded map's objects, at the same places)
GR.load({version = 1, nextG = 2, nextO = 3, groups = {g1 = {name = 'melons'}},
    objs = {o1 = {cls = 'Melon', x = 700, y = 0, z = 0, parent = 'g1'}, o2 = {cls = 'Melon', x = 800, y = 0, z = 0, parent = 'g1'}}}, 'map3')
assert(GR.actorFor('o1') == p2 and GR.actorFor('o2') == q2, 'the loaded group holds the loaded map\'s objects')
print('PASS map loaded with the Explorer open: its group finds the map\'s objects')
