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

-- ------------------------------------------------------------ a hunter blocker's face handles
do
    local moved, steps = {}, {}
    local blocker = {name = 'HunterBlockingDoor', loc = M.v3(0, 0, 0), rot = {Pitch = 0, Yaw = 90, Roll = 0}, scale = M.v3(2, 1, 1)}
    game.stub(ACTOR, blocker)
    local WK = {M = M,
        nameOf = function(a) return a.name end,
        localBounds = function() return M.v3(-50, -10, 0), M.v3(50, 10, 200) end,
        getLoc = function(a) return a.loc end, getRot = function(a) return a.rot end, getScale = function(a) return a.scale end,
        toWorld = function(a, p) return M.vadd(a.loc, M.mApply(M.mFromRot(a.rot), M.vmul3(p, a.scale))) end,
        limitScale = function(_, s) return s end,
        move = function(_, a, loc, _, scale) moved[#moved + 1] = {loc = loc, scale = scale} end,
        undo = {begin = function(l) steps[#steps + 1] = 'begin ' .. l end, finish = function() steps[#steps + 1] = 'finish' end}}
    local B = dofile('candidate/anium/CreativeToolsPlus/Scripts/blockers.lua'){WK = WK}
    local list = {}
    B.handles(function(h) list[#list + 1] = h end, {}, {blocker})
    assert(#list == 6, 'six faces')
    local none = {}
    B.handles(function(h) none[#none + 1] = h end, {}, {game.stub(ACTOR, {name = 'Barrel', loc = M.v3(0, 0, 0), rot = blocker.rot, scale = M.v3(1, 1, 1)})})
    assert(#none == 0, 'only hunter blockers')
    local plusX
    for _, h in ipairs(list) do if h.id == 'X1' then plusX = h end end
    -- (+X of the blocker faces world +Y at yaw 90; its face at 50*2 = 100, the dot 25 cm out)
    near(plusX.pos.Y, 125, 'the +X dot stands outside its face')
    local function world(loc, scale, x) return M.vadd(loc, M.mApply(M.mFromRot(blocker.rot), M.v3(x * scale.X, 0, 0))) end
    plusX.move(M.vadd(plusX.pos, M.v3(0, 30, 0)))
    plusX.move(M.vadd(plusX.pos, M.v3(0, 60, 0)))
    plusX.done()
    local last = moved[#moved]
    near(last.scale.X, 260 / 100, 'the side grows by the drag')
    near(world(last.loc, last.scale, -50).Y, -100, 'the opposite face stays')
    near(world(last.loc, last.scale, 50).Y, 160, 'the dragged face follows the mouse')
    assert(#steps == 2 and steps[1] == 'begin size' and steps[2] == 'finish', 'one undo step per drag')
    print('PASS hunter blocker handles: a face moves, the opposite one stays, one undo step')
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
