-- The world tools of TODO 318 (an-world): hitboxes read from the meshes' body setups (308), a hunter blocker's face
-- handles (304), a playtest's physics pause and props kept into the map (307, 311), and Drop finding the floor an
-- object stands on (292(3)).
local M = dofile('candidate/runtime-source/WorldKit/math.lua')
local function near(a, b, what) assert(math.abs(a - b) < 1e-3, what .. ': ' .. tostring(a) .. ' ~= ' .. tostring(b)) end
local function values(t) return t or {} end
FName = function(s) return s end
local game = dofile('review-tests/reflection/game.lua')
local ACTOR, MESHCOMP, MESH = '/Script/Engine.Actor', '/Script/Engine.StaticMeshComponent', '/Script/Engine.StaticMesh'

-- ------------------------------------------------------------ hitboxes (WorldKit shapes.lua)
do
    local R = {values = values, valid = function(v) return v end}
    local K = {M = M, valid = function(v) return v ~= nil end, class = function(p) return p end}
    dofile('candidate/runtime-source/WorldKit/shapes.lua')(R, {}, K, M)
    local function comp(setup, collides)
        return game.stub(MESHCOMP, {StaticMesh = game.stub(MESH, {BodySetup = game.stub('/Script/Engine.BodySetup', setup)}),
            GetCollisionEnabled = function() return collides == false and 0 or 3 end,
            K2_GetComponentLocation = function() return {X = 100, Y = 0, Z = 0} end,
            K2_GetComponentRotation = function() return {Pitch = 0, Yaw = 0, Roll = 0} end,
            K2_GetComponentScale = function() return {X = 2, Y = 2, Z = 2} end})
    end
    local zero = {Pitch = 0, Yaw = 0, Roll = 0}
    local boxed = comp({CollisionTraceFlag = 0, AggGeom = {BoxElems = {{Center = {X = 0, Y = 0, Z = 10}, Rotation = zero, X = 20, Y = 40, Z = 60}}}})
    local hull = comp({CollisionTraceFlag = 0, AggGeom = {ConvexElems = {{
        Transform = {Rotation = {X = 0, Y = 0, Z = 0, W = 1}, Translation = {X = 0, Y = 0, Z = 0}, Scale3D = {X = 1, Y = 1, Z = 1}},
        VertexData = {{X = 0, Y = 0, Z = 0}, {X = 10, Y = 0, Z = 0}, {X = 0, Y = 10, Z = 0}, {X = 0, Y = 0, Z = 10}},
        IndexData = {0, 1, 2, 0, 1, 3, 0, 2, 3, 1, 2, 3}}}}})
    local meshy = comp({CollisionTraceFlag = 3, AggGeom = {BoxElems = {{Center = {X = 0, Y = 0, Z = 0}, Rotation = zero, X = 1, Y = 1, Z = 1}}}})
    local none = comp({CollisionTraceFlag = 0, AggGeom = {}})
    local off = comp({CollisionTraceFlag = 0, AggGeom = {BoxElems = {{Center = {X = 0, Y = 0, Z = 0}, Rotation = zero, X = 1, Y = 1, Z = 1}}}}, false)
    local actor = game.stub(ACTOR, {K2_GetComponentsByClass = function() return {boxed, hull, meshy, none, off} end})
    local parts = K.hitboxes(actor)
    assert(#parts == 4, 'every mesh with collision, none without: ' .. #parts)
    assert(#parts[1].edges == 12 and not parts[1].complex, 'a box: 12 edges')
    local top = 0
    for _, e in ipairs(parts[1].edges) do
        for _, p in ipairs(e) do assert(math.abs(p.X) == 10 and math.abs(p.Y) == 20 and (p.Z == 40 or p.Z == -20), 'box corners at its centre and half sizes') end
        if e[1].Z == 40 and e[2].Z == 40 then top = top + 1 end
    end
    assert(top == 4, 'four edges round the top')
    assert(#parts[2].edges == 6, 'a tetrahedron hull: its 6 edges once each, got ' .. #parts[2].edges)
    assert(parts[3].complex and #parts[3].edges == 0, 'complex as simple: the mesh is the hitbox')
    assert(parts[4].complex, 'no simple shape: the mesh is the hitbox')
    local w = K.placeOf(boxed)(M.v3(10, 20, 40))
    near(w.X, 120, 'component place and size'); near(w.Z, 80, 'component size')
    print('PASS hitboxes: boxes, hulls (each edge once), meshes that are their own hitbox, in the world')
end

-- ------------------------------------------------------------ the hitbox view's three views (308, 319)
-- Hitboxes: lines, a mesh that is its own hitbox as its see-through copy; Meshes: a see-through copy of every visible
-- mesh (the engine's wireframe material is not in the game: WorldKit's mesh marks); then none.
do
    local function mesh(n, collides, visible, complex)
        local c = {StaticMesh = game.stub(MESH, {name = n}), n = n, complex = complex, collides = collides,
            IsVisible = function() return visible ~= false end, GetAddress = function() return n end,
            K2_GetComponentLocation = function() return {X = 10, Y = 20, Z = 30} end,
            K2_GetComponentRotation = function() return {Pitch = 0, Yaw = 30, Roll = 0} end,
            K2_GetComponentScale = function() return {X = 1, Y = 2, Z = 1} end}
        return game.stub(MESHCOMP, c)
    end
    local box, own, deco, hidden = mesh('box', true), mesh('own', true, true, true), mesh('deco', false), mesh('hidden', false, false)
    local actor = game.stub(ACTOR, {GetAddress = function() return 'a1' end, K2_GetComponentsByClass = function() return {box, own, deco, hidden} end})
    local drawn, cleared, said = nil, 0, {}
    local waiting = false   -- (the marks' answer: a drawing waits for its shape)
    local marks = {set = function(_, l) drawn = l end, update = function() return waiting end, clear = function() cleared = cleared + 1; drawn = {} end}
    local step, frame, changed
    local searches = 0
    local R = {values = values, valid = function(v) return v end, log = function() end, find_all = function() searches = searches + 1; return {} end,
        on = function() end, key = function(_, _, fn) step = fn end}
    local WK = {M = M, PROP = 'PROP', PLACEABLE = 'PLACEABLE', pc = function() return {} end, level = function() return 'L' end, playtest = function() return false end,
        selection = function() return {actor} end, valid = function(v) return v ~= nil end, gone = function() return false end,
        class = function(p) return p end, newMarks = function() return marks end,
        hitboxes = function(a)
            local out = {}
            for _, c in ipairs(a:K2_GetComponentsByClass()) do
                if c.collides then out[#out + 1] = {comp = c, edges = c.complex and {} or {{M.v3(0, 0, 0), M.v3(1, 0, 0)}}, complex = c.complex} end
            end
            return out
        end,
        placeOf = function() return function(p) return p end end,
        during = function(fn) frame = fn; return function() end end,
        on_changed = function(fn) changed = fn end, on_selection = function() end}
    dofile('candidate/anium/CreativeToolsPlus/Scripts/hitboxes.lua'){R = R, WK = WK, W = {showError = function(m) said[#said + 1] = m end}, log = function() end}
    local function kinds() local t = {}; for _, m in ipairs(drawn) do t[#t + 1] = m.kind .. ':' .. tostring(m.mesh and m.mesh.name or m.key) end; return table.concat(t, ' ') end
    step()
    assert(frame() == false, 'drawn once: no step each frame after (review 23.11: lines placed again every frame of a flight)')
    assert(said[#said] == 'View: hitboxes' and kinds() == 'line:box:1 mesh:own', 'hitboxes: lines, a mesh that is its own hitbox as its copy - ' .. kinds())
    assert(drawn[1].on == box and drawn[1].width > 0 and not drawn[1].size and drawn[2].on == own,
        'the lines and copies are fastened to their parts, of their size in the level (the engine moves them)')
    assert(drawn[2].wire and not drawn[1].wire, 'a mesh that is its own hitbox: its triangles\' edges (Anium 12-09: "some outlines")')
    waiting = true
    assert(frame() == true, 'a drawing waiting for its shape: the step runs again next frame')
    waiting = false
    step(); frame()
    assert(said[#said] == 'View: meshes' and kinds() == 'mesh:box mesh:own mesh:deco', 'meshes: a copy of every visible mesh - ' .. kinds())
    local m = drawn[1]
    assert(m.opacity < 1 and m.on == box and m.mesh == box.StaticMesh, 'see-through, a copy of the mesh on it')
    -- nothing selected: the objects nearest the camera, searched when the view is drawn, never each frame
    local sel = {actor}
    WK.selection = function() return sel end
    sel = {}
    WK.getLoc = function() return M.v3(0, 0, 0) end
    local pc = {PlayerCameraManager = {GetCameraLocation = function() return {X = 0, Y = 0, Z = 0} end}}
    WK.pc = function() return pc end
    searches = 0
    frame()
    assert(searches == 2, 'drawn: the props and the placeables searched once')
    changed({}, false)
    assert(searches == 2, 'objects only moved: their marks go with them, nothing searched')
    changed({}, true)
    frame()
    assert(searches == 4, 'objects came or went: searched again')
    -- (Anium 12-09: in a playtest they were "completely random" - the nearest where the view was switched on)
    local cam = {X = 0, Y = 0, Z = 0}
    pc.PlayerCameraManager.GetCameraLocation = function() return cam end
    assert(frame() == true and searches == 4, 'the nearest ones shown: the step runs each frame, nothing searched while the camera stays')
    cam = {X = 150, Y = 0, Z = 0}; frame()
    assert(searches == 4, 'a small move: the same ones')
    cam = {X = 300, Y = 0, Z = 0}; frame()
    assert(searches == 6, 'the camera went 3 m: the nearest found again where it is')
    step(); frame()
    assert(said[#said] == 'View: normal' and cleared == 1 and #drawn == 0, 'then none')
    print('PASS hitbox view: hitboxes, then every mesh see-through, then none')
end

-- ------------------------------------------------------------ every object sized with the game's scale tools
do
    local on
    local pre, post = {}, {}
    dofile('candidate/anium/CreativeToolsPlus/Scripts/scaling.lua')({on = function(event, fn) assert(event == 'actor_beginning'); on = fn end,
        valid = function(a) return a end, values = function(t) return t end,
        pre = function(path, fn) pre[path:match(':(.+)$')] = fn end, post = function(path, fn) post[path:match(':(.+)$')] = fn end}, function(a, b) return a.group ~= nil and a.group == b.group end)
    local function actor(class, flag) return {IsScalable = flag, GetClass = function() return {GetFName = function() return {ToString = function() return class end} end} end} end
    local door, lever, start, sphere, barrel, pad = actor('BP_HunterBlockingPhysicalDoor02_C', false), actor('BP_LeverSwitch_C', false),
        actor('BP_WitchPlayerStart_C', false), actor('BP_WorldProperties_C', false), actor('B_Barrel_C', {}), actor('BP_SpringPadMushroom_C', false)
    for _, a in ipairs({door, lever, start, sphere, barrel, pad}) do on(a) end
    assert(pad.IsScalable == true, 'spring pads scale: the game plays them at their size')
    assert(door.IsScalable == true and lever.IsScalable == true, 'blockers and switches scale')
    assert(start.IsScalable == false and sphere.IsScalable == false, 'spawn points and World Properties stay as the game has them')
    assert(type(barrel.IsScalable) == 'table', 'an actor without the flag is left alone')
    -- spring pads: made even when the gizmo lets go, by the axis it moved; one size box as for props
    local function sized(class, x, y, z)
        local a = actor(class, true); a.scale = {X = x, Y = y, Z = z}
        a.GetActorScale3D = function(self) return self.scale end
        a.SetActorScale3D = function(self, v) self.scale = v end
        return a
    end
    local wide, odd, block, lamp = sized('BP_SpringPad_C', 3, 1, 1), sized('BP_SpringPadMushroom_C', 2, 1.5, 1), sized('BP_HunterBlockingPhysicalDoor02_C', 3, 1, 1), sized('BP_PlaceableLight_C', 1, 1, 2.5)
    pre.StopModifyingAndDraggingActor({SelectedActors = {wide, odd, block, lamp}})
    assert(wide.scale.X == 3 and wide.scale.Y == 3 and wide.scale.Z == 3, 'a pad stretched one way: all ways')
    assert(odd.scale.X == 2 and odd.scale.Z == 2, 'three unlike: the largest')
    assert(block.scale.Y == 1, 'other blocks keep their own sizes')
    assert(lamp.scale.X == 2.5 and lamp.scale.Y == 2.5, 'lights too')
    local shown = {}
    local function box(n) return {SetVisibility = function(_, v) shown[n] = v end} end
    local tab = {TargetActor = wide, ScaleX = box('X'), ScaleZ = box('Z'), UniformScaleButton = box('lock')}
    post.UpdateScaleBoxContent(tab)
    assert(tab.NeedsUniformScale and shown.X == 2 and shown.Z == 2 and shown.lock == 1, 'one size box, no lock')
    local function clamp(a, wanted) local v; post.DetermineClampActorScale(nil, a, wanted, {set = function(_, x) v = x end}); return v end
    assert(clamp(block, 400) == 400 and clamp(lamp, 0.004) == 0.004, 'any size')
    assert(clamp(block, 0) == 0.001 and clamp(block, -2) == 0.001, 'never nothing at all (Anium 26.12)')
    assert(clamp(start, 7) == nil, 'a block the game does not size keeps its own')
    -- a number typed for a group: what of it is selected changes by as much as the first did (Anium 20.12: 1 and 0.5,
    -- 0.5 typed -> 0.5 and 0.25), the others take the number
    StaticFindObject = StaticFindObject or function(p) return p end
    local function member(class, group, x, y, z)
        local a = sized(class, x, y, z); a.group = group
        a.GetAddress = function() return a end
        a.IsA = function(_, c) return class == 'B_Barrel_C' and tostring(c):find('B_StaticMeshProp') ~= nil end
        return a
    end
    local function type_size(list, set)   -- (set: what the game does with the number)
        local tab = {TargetActor = list[1], OwningCreativePlayerController = {SelectedActors = list}}
        pre.UpdateScaleOfAllActors(tab)
        for _, a in ipairs(list) do local s = a.scale; a.scale = {X = s.X, Y = s.Y, Z = s.Z}; set(a.scale) end
        post.UpdateScaleOfAllActors(tab)
    end
    local big, small, plank, prop, outside, pad2 = member('BP_Block_C', 1, 1, 1, 1), member('BP_Block_C', 1, .5, .5, .5), member('BP_Block_C', 1, 1, 1, 3),
        member('B_Barrel_C', 1, 2, 2, 2), member('BP_Block_C', nil, .5, .5, .5), member('BP_SpringPad_C', nil, 1, 1, 1)
    type_size({big, small, plank, prop, outside, pad2}, function(s) s.X, s.Y, s.Z = .5, .5, .5 end)
    assert(big.scale.X == .5 and small.scale.X == .25 and small.scale.Z == .25, 'the smaller one stays half of the bigger')
    assert(plank.scale.X == .5 and plank.scale.Z == 1.5 and prop.scale.Y == 1, 'each keeps its own shape')
    assert(outside.scale.X == .5 and pad2.scale.X == .5, 'not of the group: the number')
    type_size({big, small, prop, pad2}, function(s) s.Y = 2 end)
    assert(big.scale.Y == 2 and small.scale.Y == 1 and small.scale.X == .25, 'one side typed: that side alone')
    assert(prop.scale.Y == 1 and pad2.scale.X == 2 and pad2.scale.Y == 2, 'a prop keeps one size on every side, a pad too')
    -- the size boxes: two digits as the game's, a small size as many as it needs - as shown, and as a typed one is taken
    do
        FText = FText or function(s) return s end
        local function field(n) return {GetAddress = function() return n end, SetText = function(self, t) self.text = t end} end
        local tab = {TargetActor = sized('BP_Block_C', 1.234, .004, 12), ScaleX = field(1), ScaleY = field(2), ScaleZ = field(3), LocationX = field(4)}
        function tab:UpdateScaleTextFields() post.UpdateScaleTextFields(self) end
        tab:UpdateScaleTextFields()
        assert(tostring(tab.ScaleX.text) == '1.23' and tostring(tab.ScaleY.text) == '0.004' and tostring(tab.ScaleZ.text) == '12.00', 'shown: ' .. tostring(tab.ScaleY.text))
        local function digits(value) local text; post.Get2DigitsTextForParameterValue(tab, value, {set = function(_, t) text = t end}); return text end
        pre.UpdateTransformByTextField(tab, tab.ScaleX)
        assert(tostring(digits(0.004)) == '0.004' and tostring(digits(0.05)) == '0.05' and tostring(digits(0.000123)) == '0.00012' and tostring(digits(3)) == '3.00', 'a typed size keeps its digits')
        tab.TargetActor.scale.X = .001
        post.UpdateTransformByTextField(tab)
        assert(tostring(tab.ScaleX.text) == '0.001', 'the box shows what the object got')
        assert(digits(0.004) == nil, 'nothing typed: the game writes its own')
        pre.UpdateTransformByTextField(tab, tab.LocationX)
        assert(digits(0.004) == nil, 'a place or a turn: the game\'s two digits')
        post.UpdateTransformByTextField(tab)
    end
    print('PASS scaling: every object but spawn points and World Properties, at any size; spring pads and lights only alike on every axis')
end

-- ------------------------------------------------------------ the bell reaches the guests (Anium 26.12)
do
    local made
    dofile('candidate/anium/CreativeToolsPlus/Scripts/bells.lua')({valid = function(a) return a end, post = function(path, fn) assert(path:find(':HandleSpawnedRealActor$')); made = fn end})
    local function real()
        local root = {SetIsReplicated = function(self, on) self.replicated = on end}
        return {root = root, SetReplicates = function(self, on) self.replicated = on end, K2_GetRootComponent = function() return root end}
    end
    local bell, door = real(), real()
    made({IsA = function(_, c) return c:find('BP_Bell_C') ~= nil end}, bell)
    made({IsA = function() return false end}, door)
    made({IsA = function() return true end}, nil)
    assert(bell.replicated and bell.bAlwaysRelevant, 'the host sends its bell')
    assert(bell.root.replicated, 'and its size, whatever it is')
    assert(door.replicated == nil, 'the other kinds are the game\'s')
    print('PASS bells: the host sends the real bell of a bell block')
end

-- ------------------------------------------------------------ a playtest: physics pause, props kept into the map
do
    local posts, keys, frames, said, logs = {}, {}, {}, {}, {}
    local function obj(t) t.GetAddress = function() return t end; return t end
    local function prop(name, simulating)
        local mesh = {move = {X = 100, Y = 0, Z = -50}, turn = {X = 0, Y = 0, Z = 90}, IsSimulatingPhysics = function() return simulating end}
        function mesh:GetPhysicsLinearVelocity() return self.move end
        function mesh:GetPhysicsAngularVelocityInDegrees() return self.turn end
        function mesh:SetPhysicsLinearVelocity(v, add) assert(add == false); self.move = v end
        function mesh:SetPhysicsAngularVelocityInDegrees(v, add) assert(add == false); self.turn = v end
        local p = obj({name = name, frozen = false, Mesh = game.stub(MESHCOMP, mesh)})
        p.UpdateFromFrozenState = function(self) self.frozen = true; self.Mesh.move = {X = 0, Y = 0, Z = 0}; self.Mesh.turn = {X = 0, Y = 0, Z = 0} end
        p.UpdateFreezeStatus = function(self, ignore) assert(ignore == false); self.frozen = false end
        p.GetClass = function() return game.stub('/Script/CoreUObject.Class', {GetFullName = function() return 'BlueprintGeneratedClass /Game/Props/B_' .. name .. '.B_' .. name .. '_C' end}) end
        return game.stub('/Game/Blueprints/Props/Bases/B_StaticMeshProp.B_StaticMeshProp_C', p)
    end
    local mine, crate, barrel, still = prop('Mine', true), prop('Crate', true), prop('Barrel', true), prop('Asleep', false)
    local PAWN = '/Script/PropWitchHuntModule.PropPawnPhysics'
    local pawn = game.stub('/Game/Blueprints/Player/Pawns/B_PropPawnPhysics.B_PropPawnPhysics_C', obj({ControllingProp = mine, IsA = function(_, c) return c == PAWN end}))
    local playtest, host = true, true
    local placed, selected = {}, nil
    local pc = game.stub('/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C', obj({K2_GetPawn = function() return pawn end}))
    local row
    local R = {valid = function(v) return v end, log = function() end,
        find_all = function(path) if path == PAWN then return {pawn} end return {mine, crate, barrel, still} end,
        post = function(path, fn) posts[path:match(':(.+)$')] = fn end, on = function() end,
        next_frame = function(fn) frames[#frames + 1] = fn end,
        finally = function(fn, after) fn(); after() end,
        key = function(id, chord, fn) keys[id] = {chord = chord, fn = fn} end,
        packages = {UIKit = {menu_entry = function(screen, anchor, text, click, _, when, caption)
            row = {screen = screen, anchor = anchor, text = text, click = click, when = when, caption = caption} end}}}
    local WK = {PROP = 'PROP', pc = function() return pc end, playtest = function() return playtest end, class = function(p) return p end,
        nameOf = function(a) return a.name end, getLoc = function() return M.v3(1, 2, 3) end, getRot = function() return {Pitch = 0, Yaw = 45, Roll = 10} end,
        getScale = function() return M.v3(1.5, 1.5, 1.5) end,
        spawn = function(_, cls, loc, rot, scale) placed[#placed + 1] = {cls = cls, loc = loc, rot = rot, scale = scale}; return game.stub(ACTOR, obj({})) end,
        selectMany = function(_, list) selected = list end,
        undo = {begin = function(l) logs[#logs + 1] = 'begin ' .. l end, finish = function() logs[#logs + 1] = 'finish' end}}
    local W = {showError = function(msg) said[#said + 1] = msg end}
    local session = {is_playtest = true}
    local Core = {owns = function() return host end, session = function() return session end}
    local T = dofile('candidate/anium/CreativeToolsPlus/Scripts/playtools.lua'){R = R, Core = Core, WK = WK, W = W, log = function() end}
    assert(keys['anium.physics'].chord == 'P' and keys['anium.pose'].chord == 'K', 'free keys of the game and the mods')
    assert(row.text == 'Pause physics' and row.screen:find('WB_CreativeIngameMenu') and row.when() and row.caption() == 'Pause physics',
        'a row of the game\'s menu in a playtest (user 24.11: "a button in the menu")')
    session.is_playtest = false; assert(not row.when(), 'no row outside a playtest'); session.is_playtest = true
    row.click()
    assert(row.caption() == 'Resume physics', 'paused: the row says it lets them go')
    assert(crate.frozen and barrel.frozen and not mine.frozen and not still.frozen, 'every moving prop stops but the controlled one')
    posts.SetUncontrolledByWitch(mine)   -- (a prop the witch leaves - the pawn still says it, as in the frame it is left)
    assert(not mine.frozen, 'a prop still controlled goes on')
    pawn.ControllingProp = nil
    posts.SetUncontrolledByWitch(mine)
    assert(mine.frozen, 'a prop a witch leaves stops too')
    keys['anium.physics'].fn()
    assert(not crate.frozen and not barrel.frozen and not mine.frozen, 'again: they go on as the playtest sets them')
    assert(crate.Mesh.move.X == 100 and crate.Mesh.move.Z == -50 and crate.Mesh.turn.Z == 90,
        'each goes on as it moved when stopped (Anium 12-09: "props do not keep their velocity")')
    host = false
    keys['anium.physics'].fn()
    assert(not crate.frozen and said[#said]:find('host'), 'a guest is told, nothing changes')
    host = true
    keys['anium.pose'].fn()
    assert(said[#said] == 'Become a prop first', 'as a witch: nothing kept')
    pawn.ControllingProp = barrel
    keys['anium.pose'].fn(); keys['anium.pose'].fn()
    assert(#T.poses() == 2 and #placed == 0, 'kept, not placed during the playtest (its end loads the map again)')
    playtest = false
    posts.EndPlayTest()
    assert(#placed == 0, 'placed after the map is loaded again')
    for _, fn in ipairs(frames) do fn() end
    assert(#placed == 2 and placed[1].cls == '/Game/Props/B_Barrel.B_Barrel_C' and placed[1].rot.Yaw == 45 and placed[1].scale.X == 1.5, 'the prop at its exact pose')
    assert(#selected == 2 and logs[1] == 'begin props from playtest' and logs[2] == 'finish', 'selected, one undo step')
    assert(#T.poses() == 0, 'kept once')
    keys['anium.pose'].fn()
    assert(said[#said]:find('playtest'), 'outside a playtest it says where it works')
    print('PASS playtest tools: physics pause but the controlled props, props kept into the map when it ends')
end

-- ------------------------------------------------------------ Drop finds the floor an object stands on (292(3))
do
    local dir = os.tmpname()
    os.remove(dir); os.execute('mkdir -p ' .. dir)
    local f = io.open(dir .. '/pages.lua', 'w'); f:write('return function() return {} end'); f:close()
    local traces, floor = {}, 0
    local cube = game.stub(ACTOR, {})
    local WK = {M = M, newGizmo = function() return {} end,
        -- (the floor's surface at z = 0: a trace finds it only from above it)
        trace = function(_, a, b) traces[#traces + 1] = {a, b}; if a.Z >= floor and b.Z < floor then return {x = a.X, y = a.Y, z = floor, nx = 0, ny = 0, nz = 1} end end}
    local settings = {snapDir = 'Contact point side (object)', snapDist = 100, copyMode = 'example'}
    local X = {R = {}, W = {}, WK = WK, scripts = dir .. '/', get = function(k) return settings[k] end, set = function() end,
        num = function(v, d) return tonumber(v) or d or 0 end, valid = function() return true end,
        v3 = M.v3, vadd = M.vadd, vsub = M.vsub, vmul = M.vmul, vmul3 = M.vmul3, vlen = M.vlen, vnorm = M.vnorm, mFromRot = M.mFromRot, mApply = M.mApply,
        getRot = function() return {Pitch = 0, Yaw = 0, Roll = 0} end,
        anchorFrac = function() return M.v3(0, 0, -1) end,
        -- (a cube of 1 m standing on the floor, sunk 1 cm into it: its bottom just under the surface)
        anchorLocal = function() return M.v3(0, 0, -50), M.v3(0, 0, 0) end,
        toWorld = function(_, p) return M.vadd(M.v3(0, 0, 49), p) end}
    local PL = dofile('candidate/anium/CreativeToolsPlus/Scripts/plan.lua')(X)
    local cw, hit = PL.snapTarget({}, cube)
    os.remove(dir .. '/pages.lua'); os.remove(dir)
    assert(cw.Z == -1 and hit and hit.z == 0, 'an object on the floor finds the floor (was: no surface found)')
    assert(traces[1][1].Z == 49, 'the trace starts at the middle of the object')
    print('PASS Drop: an object standing on the floor finds it')
end
