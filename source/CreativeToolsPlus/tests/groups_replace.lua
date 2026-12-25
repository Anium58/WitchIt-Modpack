-- TODO 321: Replace keeps group membership (the new object takes the old one's place in its group through WorldKit's
-- one "is the old one now" event, on_renamed - review 23.11: not a second rename path; undo gives the old ones theirs back), a group whose objects are all deleted leaves the explorer, and opening the explorer logs
-- no blank line (only a new message is logged).
local M = dofile('candidate/runtime-source/WorldKit/math.lua')
FText = function(s) return s end
local game = dofile('review-tests/reflection/game.lua')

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
local deleting, renamedFns = {}, {}
local function delete(list)
    for _, fn in ipairs(deleting) do fn(list) end
    for _, a in ipairs(list) do gone[a.path] = true end   -- (the engine still finds it a while: gone, not dropped)
end
function FindAllOf(cn)
    if cn ~= 'Placeable' then return {} end
    local out = {}
    for _, a in pairs(live) do out[#out + 1] = a end
    table.sort(out, function(x, y) return x.path < y.path end)
    return out
end

-- ------------------------------------------------------------ the mod's surroundings (fake)
local stub
stub = setmetatable({}, {__index = function() return function() return stub, function() end end end})
local frames, logs, entries, undoSnaps = {}, {}, nil, {}
local function flush() while #frames > 0 do table.remove(frames, 1)() end end
local spec, open = nil, false
local window = {shown = function() return open end, refresh = function() end, help = function() end,
    toggle = function() open = not open; if open then spec.head(stub); spec.build(stub) else spec.on_close() end end}
local Kit = setmetatable({
    window = function(s) spec = s; return window end,
    list = function(_, o) return stub, {set = function(list) entries = list end} end,
}, {__index = function() return function() return stub, function() end end end})
local pc = game.stub('/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C', {})
local WK = {M = M, PLACEABLE = '/Script/G.Placeable', PROP = '/Script/G.Prop', WORLD_PROPERTIES = '/Script/G.WorldProperties',
    valid = function(v) return v ~= nil end, addrOf = function(a) return a end, fullName = function(a) return a.path end,
    resolve = function(p) return live[p] end, gone = function(a) return gone[a.path] == true end, isA = function() return false end,
    on_renamed = function(fn) renamedFns[#renamedFns + 1] = fn end, on_deleting = function(fn) deleting[#deleting + 1] = fn end,
    quietSelection = function() end, selectMany = function() end, selection = function() return {} end, pc = function() return pc end,
    newGizmo = function() return {} end,
    -- (WorldKit's Replace, as it tells it: the old ones go, a new one in each place, each told as its old one)
    replace = function(_, list, make)
        local poses = {}
        for _, a in ipairs(list) do poses[#poses + 1] = {path = a.path, loc = M.v3(a.l.X, a.l.Y, a.l.Z), rot = {Pitch = 0, Yaw = 0, Roll = 0}, scale = M.v3(1, 1, 1)} end
        delete(list)
        local made = 0
        for _, p in ipairs(poses) do
            local new = make(p)
            if new then made = made + 1; for _, fn in ipairs(renamedFns) do fn(p.path, new.path) end end
        end
        return made
    end}
local W = {keyHeld = function() return false end, K = function(k) return k end, input = function() return stub, function() end end,
    readFile = function() return nil end, writeFile = function() return true end, levelKey = function() return 'L' end}
local R = {on = function() end, post = function() end, pre = function() end, saved_root = '/tmp/none/', prepare_directory = function() end,
    codes = {LEFT_MOUSE = 1, SHIFT = 2, CTRL = 3}, next_frame = function(fn) frames[#frames + 1] = fn end,
    native = {on_input = function() end, key_down = function() return false end, file_list = function() return {} end},
    packages = {MapMarkers = {marker = function() return nil end}}}
W.copies = dofile('candidate/anium/CreativeToolsPlus/Scripts/copies.lua')(R, {CREATIVE_GS = 'GS', owns = function() return true end})
local GR
GR = dofile('candidate/anium/CreativeToolsPlus/Scripts/groups.lua')({Kit = Kit, W = W, WK = WK, R = R,
    Core = {owns = function() return true end, session = function() return {mode = 'creative'} end},
    log = function(s) logs[#logs + 1] = s end, get = function(k) return k == 'groupSelect' end, busy = function() return false end,
    dir = '/tmp/none/', undoGroups = function(snap) undoSnaps[#undoSnaps + 1] = snap() end})

-- the explorer's rows now: group id -> true, and the loose objects' paths
local function shown()
    flush()
    local groups, loose = {}, {}
    for _, e in ipairs(entries or {}) do
        if e.r.kind == 'g' then groups[e.r.id] = true elseif e.r.depth == 0 then loose[e.r.path] = true end
    end
    return groups, loose
end
local function membersIn(record, gid)
    local out = {}
    for _, o in pairs(record.objs) do if o.parent == gid then out[#out + 1] = o end end
    return out
end

-- ------------------------------------------------------------ the explorer opens without a blank log line
local a, b, c = actor('Crate', 0), actor('Crate', 100), actor('Lamp', 300)
assert(GR.groupActors(pc, {a, b}, 'copies'), 'grouped')
GR.toggleExplorer()
local groups = shown()
assert(groups.g1, 'the group is listed')
for _, s in ipairs(logs) do assert(s ~= '', 'opening the explorer logs no blank line') end
GR.message('hello')
local count = #logs
GR.toggleExplorer(); GR.toggleExplorer(); flush()
assert(#logs == count and logs[#logs] == 'hello', 'opened again: the message shows, it is not logged again')
print('PASS explorer: no blank log line on opening, a message logged once')

-- ------------------------------------------------------------ Replace: the new objects take the old ones' places
local dir = os.tmpname()
os.remove(dir); os.execute('mkdir -p ' .. dir)
local f = io.open(dir .. '/pages.lua', 'w'); f:write('return function() return {} end'); f:close()
local S = {brush = {models = {{cls = '/Game/B_Barrel.B_Barrel_C', cname = 'Barrel', name = 'Barrel'}}}}
local said
local PL = dofile('candidate/anium/CreativeToolsPlus/Scripts/plan.lua')({R = R, W = {links = {around = function() return {} end, restore = function() end}}, WK = setmetatable({
        spawn = function(_, cls, loc) local x = actor('Barrel', loc.X); return x end}, {__index = WK}),
    v3 = M.v3, vadd = M.vadd, vsub = M.vsub, vmul = M.vmul, vmul3 = M.vmul3, vlen = M.vlen, vnorm = M.vnorm,
    scripts = dir .. '/', GR = GR, S = S, get = function(k) return k == 'keepScale' end, set = function() end,
    num = function(v, d) return tonumber(v) or d or 0 end, owns = function() return true end, addrOf = WK.addrOf,
    getLoc = function(x) return M.v3(x.l.X, x.l.Y, x.l.Z) end, getRot = function() return {Pitch = 0, Yaw = 0, Roll = 0} end,
    getScale = function() return M.v3(1, 1, 1) end, fullName = WK.fullName, resolve = WK.resolve,
    status = function(s) said = s end, warn = function(s) said = 'WARN ' .. s end})
os.remove(dir .. '/pages.lua'); os.remove(dir)
undoSnaps = {}
PL.replaceSel(pc, {a, b})
GR.objectsChanged()   -- (WorldKit tells it a frame after objects came and went)
assert(said == 'replaced 2 object(s) with Barrel', said)
local rec = GR.record()
local members = membersIn(rec, 'g1')
assert(rec.groups.g1 and #members == 2, 'the group keeps its two places: ' .. #members)
for _, o in ipairs(members) do assert(o.cls == 'Barrel', 'its members are the new objects') end
local groups, loose = shown()
assert(groups.g1, 'the group is still listed')
for p in pairs(loose) do assert(live[p].cls ~= 'Barrel', 'a new object is in its group, not loose') end
print('PASS Replace: the new objects take the old ones\' places in their group')

-- undo: the new ones go, the old ones come back under new names and take their places again
assert(#undoSnaps == 1, 'the groups are one part of the replace step')
local news = {}
for _, x in pairs(live) do if x.cls == 'Barrel' and not gone[x.path] then news[#news + 1] = x end end
delete(news)
for _, old in ipairs({a, b}) do
    local back = actor('Crate', old.l.X)
    for _, fn in ipairs(renamedFns) do fn(old.path, back.path) end
end
GR.restore(undoSnaps[1])
rec = GR.record()
members = membersIn(rec, 'g1')
assert(#members == 2 and members[1].cls == 'Crate' and members[2].cls == 'Crate', 'undo: the old objects are the group again')
print('PASS Replace undone: the old objects are the group again')

-- ------------------------------------------------------------ a group whose objects are all deleted leaves the list
local d = actor('Lamp', 400)
assert(GR.groupActors(pc, {c, d}, 'lamps'))
assert(shown().g2, 'the second group is listed')
delete({c, d})
GR.objectsChanged()
groups = shown()
assert(not groups.g2, 'a group with all its objects deleted is not listed (was: "lamps 2 (0)")')
assert(groups.g1, 'the other group stays')
print('PASS deleted: a group left empty leaves the explorer')
