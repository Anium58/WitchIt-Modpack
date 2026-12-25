-- The Explorer's status line belongs to the level's or map's groups data: cleared as a level begins and as a map's
-- data loads (live VM2 23.11: "grouped 5 item(s) into Group 1" stayed after another map was loaded).
local status, sel = {text = ''}, {}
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
    text = function()   -- (the Explorer's texts: the status line is the one told a text)
        return game.stub('/Script/UMG.TextBlock', {Slot = stub, SetText = function(_, s) status.text = s end,
            SetVisibility = function(_, v) status.shown = v == 0 end, SetColorAndOpacity = function() end})
    end,
    fill = function(w) return w end,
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
    quietSelection = function() end, selectionQuiet = function() return false end, selectMany = function() end, selection = function() return sel end,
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


level()
GR.toggleExplorer(); flush()
sel = {actor('Crate', 0), actor('Crate', 100)}
local ok, msg = GR.group(pc)
assert(ok, msg)
GR.message(msg); flush()
assert(status.text:find('grouped 2', 1, true) and status.shown, 'the message shows (' .. tostring(status.text) .. ')')
GR.load(nil, 'map2'); flush()   -- (a map without groups loaded)
assert(status.text == '' and not status.shown, 'another map loaded: no message (it showed "' .. tostring(status.text) .. '")')
GR.message('renamed'); flush()
assert(status.text == 'renamed', 'a new message shows')
level(); flush()
assert(status.text == '' and not status.shown, 'a new level: no message (it showed "' .. tostring(status.text) .. '")')
print('PASS Explorer status line: cleared as a map loads and as a level begins')
