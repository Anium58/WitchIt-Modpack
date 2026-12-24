-- Links of levers and plates kept by the copies Creative Tools makes (Anium 20.12: "it duplicates, but its all
-- disconnected"): Array, Mirror ... (one object at a time) and a group saved to the library and placed again.
local M = dofile('candidate/runtime-source/WorldKit/math.lua')
FText = function(s) return s end
local game = dofile('review-tests/reflection/game.lua')

-- ------------------------------------------------------------ the level's objects (fake)
local live, gone, n = {}, {}, 0
local function list(items)
    local t = {}
    for i, v in ipairs(items) do t[i] = v end
    function t:GetArrayNum() return #self end
    return t
end
local function actor(cls, x)
    n = n + 1
    local a = {path = '/Game/Level.Level:PersistentLevel.' .. cls .. '_' .. n, cls = cls, l = {X = x, Y = 0, Z = 0}}
    function a.GetClass() return game.stub('/Script/CoreUObject.Class', {GetFName = function() return {ToString = function() return cls end} end,
        GetFullName = function() return 'Class /Game/' .. cls .. '.' .. cls end}) end
    function a.K2_GetActorLocation(self) return self.l end
    function a.K2_GetActorRotation() return {Pitch = 0, Yaw = 0, Roll = 0} end
    function a.GetActorScale3D() return {X = 1, Y = 1, Z = 1} end
    if cls == 'Lever' then a.TargetList = list({}) end
    if cls ~= 'Crate' then a.SavedMaterialIndices = list({}) end   -- (blocks have them; a prop has none: Crate)
    live[a.path] = a
    return game.stub(cls == 'Lever' and '/Game/Blueprints/StaticProps/Placeable/Utility/BP_Switch.BP_Switch_C'
        or cls == 'Door' and '/Game/Blueprints/StaticProps/Placeable/BP_PlaceableStaticProp.BP_PlaceableStaticProp_C' or '/Script/Engine.Actor', a)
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
local buttons, files = {}, {}
local spec, open = nil, false
local window = {shown = function() return open end, refresh = function() end, help = function() end,
    toggle = function() open = not open; if open then spec.head(stub); spec.build(stub) else spec.on_close() end end}
local Kit = setmetatable({
    window = function(s) spec = s; return window end,
    list = function(_, o) return stub, {set = function(list) entries = list end} end,
    button = function(_, o) buttons[o.label] = o; return stub end,
    combo = function() return stub end,
}, {__index = function() return function() return stub, function() end end end})
local pc = game.stub('/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C', {
    AddTargetToSwitchServer = function(_, target, sw, before) local t = list(before); t[#t + 1] = target; sw.TargetList = t end})
local WK = {M = M, PLACEABLE = '/Script/G.Placeable', PROP = '/Script/G.Prop', WORLD_PROPERTIES = '/Script/G.WorldProperties',
    valid = function(v) return v ~= nil end, addrOf = function(a) return a end, fullName = function(a) return a.path end,
    resolve = function(p) return p and live[p] end, gone = function(a) return gone[a.path] == true end, isA = function(a, class) return class == '/Script/G.Placeable' and a.cls ~= 'Crate' end,
    on_renamed = function(fn) renamedFns[#renamedFns + 1] = fn end, on_deleting = function(fn) deleting[#deleting + 1] = fn end,
    quietSelection = function() end, selectMany = function() end, selection = function() return {} end, pc = function() return pc end,
    groupBox = function() return M.v3(0, 0, 0), M.v3(0, 0, 0), M.v3(0, 0, 0) end, screenPoint = function() return M.v3(1000, 0, 0) end,
    undo = {begin = function() end, finish = function() end},
    spawn = function(_, cls, at) return actor(cls:match('([^.]+)$'), at.X) end,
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
    readFile = function(p) return files[p] end, writeFile = function(p, s) files[p] = s; return true end, levelKey = function() return 'L' end}
local R = {on = function() end, post = function() end, pre = function() end, saved_root = '/tmp/none/', prepare_directory = function() end,
    codes = {LEFT_MOUSE = 1, SHIFT = 2, CTRL = 3}, next_frame = function(fn) frames[#frames + 1] = fn end,
    native = {on_input = function() end, key_down = function() return false end, file_list = function() local out = {}; for p in pairs(files) do out[#out + 1] = p end; return out end},
    packages = {MapMarkers = {marker = function() return nil end}}}
R.valid = function(v) return v end
R.values = dofile('candidate/runtime-source/WitchItRuntime/Scripts/values.lua').values
R.log = function() end
R.finally = function(fn, after, ...) local r = table.pack(fn(...)); after(); return table.unpack(r, 1, r.n) end
StaticFindObject = function(p) return p end
W.links = dofile('candidate/anium/CreativeToolsPlus/Scripts/switches.lua')(R, {CREATIVE_GS = 'GS', owns = function() return true end,
    session = function() return {pc = pc} end}, WK)
local GR
GR = dofile('candidate/anium/CreativeToolsPlus/Scripts/groups.lua')({Kit = Kit, W = W, WK = WK, R = R,
    Core = {owns = function() return true end, session = function() return {mode = 'creative'} end},
    log = function(s) logs[#logs + 1] = s end, get = function(k) return k == 'groupSelect' end, busy = function() return false end,
    dir = '/tmp/none/', undoGroups = function(snap) undoSnaps[#undoSnaps + 1] = snap() end})


local SWITCH = '/Game/Blueprints/StaticProps/Placeable/Utility/BP_Switch.BP_Switch_C'
local function put(cls, x)
    local a = actor(cls, x)
    a.IsA = function(_, c) return cls == 'Lever' and c == SWITCH end
    a.GetAddress = function() return a.path end
    return a
end
WK.spawn = function(_, cls, at) return put(cls:match('([^.]+)$'), at.X) end
local function link(sw, ...) sw.TargetList = list({...}) end
local first, second, door = put('Lever', 0), put('Lever', 100), put('Door', 200)
link(first, door, second); link(second, door)

-- ------------------------------------------------------------ the tools' copies (made one by one)
local dir = os.tmpname()
os.remove(dir); os.execute('mkdir -p ' .. dir)
local f = io.open(dir .. '/pages.lua', 'w'); f:write('return function() return {} end'); f:close()
local PL = dofile('candidate/anium/CreativeToolsPlus/Scripts/plan.lua')({R = R, W = W, WK = WK, v3 = M.v3, scripts = dir .. '/', GR = GR, S = {},
    get = function() end, set = function() end, num = function(v, d) return tonumber(v) or d or 0 end, owns = function() return true end,
    addrOf = WK.addrOf, placeCopy = function(_, a, at) return put(a.cls, at.X) end, status = function() end, warn = function() end})
os.remove(dir .. '/pages.lua'); os.remove(dir)
local function check(made, say)
    assert(#made[1].TargetList == 2 and made[1].TargetList[1] == made[3] and made[1].TargetList[2] == made[2]
        and #made[2].TargetList == 1 and made[2].TargetList[1] == made[3], say)
end
local function at(x) return M.v3(x, 0, 0) end
local by_step = PL.runPlanGroup(pc, {{first, at(1)}, {second, at(2)}, {door, at(3)}, {first, at(4)}, {second, at(5)}, {door, at(6)}}, 'copies', false)
check({by_step[1], by_step[2], by_step[3]}, 'the first copies linked among themselves'); check({by_step[4], by_step[5], by_step[6]}, 'the second ones too')
local by_object = PL.runPlanGroup(pc, {{first, at(1)}, {first, at(4)}, {second, at(2)}, {second, at(5)}, {door, at(3)}, {door, at(6)}}, 'copies', false)
check({by_object[1], by_object[3], by_object[5]}, 'object after object: the first copy of each is one set'); check({by_object[2], by_object[4], by_object[6]}, 'the second copy of each')
assert(#first.TargetList == 2 and first.TargetList[1] == door, 'the originals keep theirs')
print('PASS switch links: kept between the copies the tools make')

-- ------------------------------------------------------------ a group saved to the library and placed again
WK.selection = function() return {first} end
-- (with a prop: a prop has no material list, and one in the group failed the whole export - live VM2 24.12)
local crate = put('Crate', 300)
assert(GR.groupActors(pc, {first, second, door, crate}, 'Chain'))
GR.toggleExplorer(); flush()
local before = {}
for p in pairs(live) do before[p] = true end
buttons['Export group'].on_click()
GR.toggleExplorer(); GR.toggleExplorer(); flush()   -- (built again: the saved group is listed, picked)
buttons.Place.on_click()
local made = {}
for p, a in pairs(live) do if not before[p] then made[#made + 1] = a end end
table.sort(made, function(a, b) return a.l.X < b.l.X end)
assert(#made == 4, logs[#logs]); check(made, 'a group placed from the library is linked as it was')
print('PASS switch links: kept in a group saved to the library')
