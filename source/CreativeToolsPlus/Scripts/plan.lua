-- Creative Tools: planning, shared by the previews and the actions: copies (rows, circles, spirals,
-- mirrors), dropping onto surfaces, aligning, the brush, replacing, measuring; the extra pages (pages.lua)
-- and the gizmo are made here too. X: what main.lua lends (its helpers, settings, actions); dirty() marks
-- the view to be computed again.
return function(X)
local PG, GZ, ALIGN   -- (made below; main.lua takes them back)
local R, Kit, scripts, W, WK, log, valid, addrOf, rnd, nameOf, num, get = X.R, X.Kit, X.scripts, X.W, X.WK, X.log, X.valid, X.addrOf, X.rnd, X.nameOf, X.num, X.get
local set, v3, vcopy, vadd, vsub, vmul, vmul3, vcross, vlen, vnorm, mFromRot, mToRot = X.set, X.v3, X.vcopy, X.vadd, X.vsub, X.vmul, X.vmul3, X.vcross, X.vlen, X.vnorm, X.mFromRot, X.mToRot
local mApply, mMul, mT, mBetween, mirrorRot, creativePC, owns, cls, selection, getLoc, getRot, getScale = X.mApply, X.mMul, X.mT, X.mBetween, X.mirrorRot, X.creativePC, X.owns, X.cls, X.selection, X.getLoc, X.getRot, X.getScale
local bounds, groupBox, limitScale, anchorFrac, anchorLocal, toWorld, moveMany, moveActor, fullName, resolve, placeCopy = X.bounds, X.groupBox, X.limitScale, X.anchorFrac, X.anchorLocal, X.toWorld, X.moveMany, X.moveActor, X.fullName, X.resolve, X.placeCopy
local undoBegin, undoEnd, GR, S, status, warn, K, act, rebuild = X.undoBegin, X.undoEnd, X.GR, X.S, X.status, X.warn, X.K, X.act, X.rebuild
local function copyCount(maxEntries)
    return math.min(math.max(0, math.floor(num(get("copies")))), 2000, maxEntries or 2000)
end
-- Repeat: the first selected is the original, the second its copy as the player placed it; the step
-- between them (move, turn and size, in the original's own axes) is made again from the copy.
-- copies: list of { model, loc, rot, scale }. A plan never tells anything itself: the previews compute it
-- again and again (TODO 313: "pick the centre point first" 6 times in 1.5 s); an empty plan keeps what is
-- missing (why), and the action that runs it (runPlan) tells it once.
local arrayPlan1, copiesPivot
local function arrayPlan(sel, maxEntries)
    if #sel > 1 and not get("whole") then   -- each object on its own: its own row / circle around its own middle
        local out = {}
        for _, a in ipairs(sel) do
            for _, e in ipairs(arrayPlan1({ a }, maxEntries and math.ceil(maxEntries / #sel) or nil)) do out[#out + 1] = e end
        end
        return out
    end
    return arrayPlan1(sel, maxEntries)
end
-- the point the copies turn around / start from (Copies page point; default = middle of the box)
copiesPivot = function(sel)
    if #sel == 1 then return toWorld(sel[1], (anchorLocal(sel[1]))) end
    local c, mn, mx = groupBox(sel)
    return vadd(c, vmul3(vmul(vsub(mx, mn), 0.5), anchorFrac()))
end
arrayPlan1 = function(sel, maxEntries)
    local out = {}
    if #sel == 0 then return out end
    local n = math.max(0, math.floor(num(get("copies"))))
    if n > 2000 then n = 2000 end
    if maxEntries then n = math.min(n, math.ceil(maxEntries / #sel)) end
    local off = v3(num(get("offX")) * 100, num(get("offY")) * 100, num(get("offZ")) * 100)
    local stepRot = { Pitch = num(get("tiltY")), Yaw = num(get("turn")), Roll = num(get("tiltX")) }
    local c = copiesPivot(sel)
    if get("chain") then
        -- turtle: frame_i = frame_(i-1) * (offset, turn) in the previous copy's own axes
        local R0 = mFromRot(getRot(sel[1]))
        local Q = mFromRot(stepRot)
        local locals = {}
        for _, a in ipairs(sel) do
            locals[#locals + 1] = { a = a, p = mApply(mT(R0), vsub(getLoc(a), c)), r = mMul(mT(R0), mFromRot(getRot(a))), s = getScale(a) }
        end
        local pos, R = vcopy(c), R0
        for _ = 1, n do
            pos = vadd(pos, mApply(R, off))
            R = mMul(R, Q)
            for _, L in ipairs(locals) do
                out[#out + 1] = { L.a, vadd(pos, mApply(R, L.p)), mToRot(mMul(R, L.r)), L.s }
            end
        end
        return out
    end
    -- offset and turn / tilt in the (first) object's own axes: X = its front, so the copies follow its facing
    local R0 = mFromRot(getRot(sel[1]))
    local offW = mApply(R0, off)
    for i = 1, n do
        local Ri = mMul(mMul(R0, mFromRot({ Pitch = stepRot.Pitch * i, Yaw = stepRot.Yaw * i, Roll = stepRot.Roll * i })), mT(R0))
        for _, a in ipairs(sel) do
            local p = vadd(vadd(c, mApply(Ri, vsub(getLoc(a), c))), vmul(offW, i))
            out[#out + 1] = { a, p, mToRot(mMul(Ri, mFromRot(getRot(a)))), getScale(a) }
        end
    end
    return out
end
local function repeatPlan(sel, maxEntries)
    local out = {}
    -- (one selected: what is missing is the copy, not a selection - user 11-20, "select something first" with a banana selected)
    if #sel == 1 then out.why = "select your copy too: the original, then a copy you moved or turned" end
    if #sel < 2 then return out end
    local a, b = sel[1], sel[2]
    local Ra, Rb = mFromRot(getRot(a)), mFromRot(getRot(b))
    local d, Q = mApply(mT(Ra), vsub(getLoc(b), getLoc(a))), mMul(mT(Ra), Rb)
    local sa, sb = getScale(a), getScale(b)
    local k = v3(sa.X ~= 0 and sb.X / sa.X or 1, sa.Y ~= 0 and sb.Y / sa.Y or 1, sa.Z ~= 0 and sb.Z / sa.Z or 1)
    local pos, R, sc = getLoc(b), Rb, sb
    for _ = 1, copyCount(maxEntries) do
        pos, R, sc = vadd(pos, mApply(R, d)), mMul(R, Q), vmul3(sc, k)
        out[#out + 1] = { b, pos, mToRot(R), sc }
    end
    return out
end
-- Curve, Shape: one spiral, simpler shapes its special cases (user 11-19). The first selected is
-- the centre (or a point clicked), the second the object on it (its distance the radius, its height
-- the start); copies of it around the centre over the arc (360: a whole circle, the copies spread
-- evenly), each turn rising and the radius changing by their amounts (0: a circle or an arc),
-- turning with the shape or keeping its facing.
function W.copyKind() local m = get("copyMode"); return m == "mirror" and "mirror" or (m == "example" or m == "numbers") and "repeat" or "curve" end
local function shaping() return W.copyKind() == "curve" and get("copyMode") ~= "line" end
local function ringPlan(sel, maxEntries)
    local out = {}
    local c, b
    -- (what is missing, told - user 11-20)
    if get("ringAt") == "point" then
        if #sel > 0 and not S.point.at then out.why = "pick the centre point first" end
        if #sel < 1 or not S.point.at then return out end
        c, b = S.point.at, sel[1]
    else
        if #sel == 1 then out.why = "select the centre object first, then the object to copy round it" end
        if #sel < 2 then return out end
        c, b = getLoc(sel[1]), sel[2]
    end
    local n, arc = copyCount(maxEntries), num(get("arc"), 360)
    -- (any arc, user 11-21: negative goes the other way round; a whole circle or more spreads the copies
    -- evenly without the last landing on the object - 720 is two turns, a spiral's two rounds)
    local step = math.abs(arc) >= 360 and arc / (n + 1) or arc / math.max(1, n)
    local pb, Rb = vsub(getLoc(b), c), mFromRot(getRot(b))
    -- (a circle has none: the rise and widening are the spiral's)
    local rise, grow = 0, 0
    if get("copyMode") == "spiral" then rise, grow = num(get("ringRise"), 0), num(get("ringGrow"), 0) end
    local flat = v3(pb.X, pb.Y, 0)
    local radius = vlen(flat)
    for k = 1, n do
        local turns = step * k / 360
        local Rz = mFromRot({ Pitch = 0, Yaw = step * k, Roll = 0 })
        local out_ = radius > 1e-6 and vmul(flat, math.max(0, radius + grow * turns) / radius) or flat
        local at = vadd(c, vadd(mApply(Rz, out_), v3(0, 0, pb.Z + rise * turns)))
        out[#out + 1] = { b, at, get("ringTurn") ~= false and mToRot(mMul(Rz, Rb)) or getRot(b), getScale(b) }
    end
    return out
end
local function copyPlan(sel, maxEntries)
    if shaping() then return ringPlan(sel, maxEntries) end
    if get("copyMode") == "numbers" then return arrayPlan(sel, maxEntries) end
    return repeatPlan(sel, maxEntries)
end
-- The mirror plane across axis: next to the selection (its box's far side), through its middle, or
-- through the last selected object (the mirror itself, not copied).
local function mirrorPlan(sel, axis)
    local out = {}
    local at = get("mirrorAt")
    if at == "point" then   -- the plane through a point clicked in the level
        -- (the reason told: live VM2 11-20 "select something first" with three selected and no point picked)
        if #sel > 0 and not S.point.at then out.why = "pick the point first" end
        if #sel == 0 or not S.point.at then return out end
        local plane = S.point.at[axis]
        for _, a in ipairs(sel) do
            local p = getLoc(a)
            p[axis] = 2 * plane - p[axis]
            out[#out + 1] = { a, p, mirrorRot(getRot(a), axis), getScale(a) }
        end
        return out
    end
    if at == "object" then
        if #sel == 1 then out.why = "select the object to mirror at last" end
        if #sel < 2 then return out end
        local plane = getLoc(sel[#sel])[axis]
        for i = 1, #sel - 1 do
            local a = sel[i]
            local p = getLoc(a)
            p[axis] = 2 * plane - p[axis]
            out[#out + 1] = { a, p, mirrorRot(getRot(a), axis), getScale(a) }
        end
        return out
    end
    if #sel == 0 then return out end
    if #sel > 1 and not get("whole") then   -- each object mirrored next to itself
        for _, a in ipairs(sel) do for _, e in ipairs(mirrorPlan({ a }, axis)) do out[#out + 1] = e end end
        return out
    end
    local c, _, mx = groupBox(sel)
    local plane = at == "middle" and c[axis] or mx[axis]
    for _, a in ipairs(sel) do
        local p = getLoc(a)
        p[axis] = 2 * plane - p[axis]
        out[#out + 1] = { a, p, mirrorRot(getRot(a), axis), getScale(a) }
    end
    return out
end
local function runPlan(pc, plan, what)
    local list = {}
    if #plan == 0 then warn(plan.why or "select something first"); return list end
    if not owns() then warn("only the host can make copies"); return list end
    local made, why = 0, nil
    -- (the n-th copies of the objects are one set: linked and grouped among themselves as the originals are)
    local sets, nth = {}, {}
    for _, p in ipairs(plan) do
        local new, err = placeCopy(pc, p[1], p[2], p[3], p[4])
        local key = addrOf(p[1])
        nth[key] = (nth[key] or 0) + 1
        if new then
            made = made + 1; list[#list + 1] = new
            local set = sets[nth[key]] or {}
            sets[nth[key]] = set; set[#set + 1] = { p[1], new }
        else why = err; if err and err:find("limit") then break end end
    end
    for _, set in pairs(sets) do W.copies.tell(set) end
    if made < #plan then warn(what .. ": " .. made .. " of " .. #plan .. " made" .. (why and (" - " .. why) or ""))
    else status(what .. ": " .. made .. " made") end
    return list
end
-- copies + (optionally) put them into a new group and select them all
-- (with: the objects they were made from - in the group too, user 11-21: the spiral's group left its first out)
local function runPlanGroup(pc, plan, what, doGroup, with)
    local list = runPlan(pc, plan, what)
    if doGroup and #list > 0 then
        local all = {}
        for _, a in ipairs(with or {}) do all[#all + 1] = a end
        for _, a in ipairs(list) do all[#all + 1] = a end
        local ok, msg = GR.groupActors(pc, all, what)
        if ok then status(what .. ": " .. #list .. " made and grouped - one click selects them all") else warn(msg) end
    end
    return list
end
-- undo the last step (of any editor)
local function undoLast(pc)
    local label, left = WK.undo.last(pc)
    if not label then return warn(left) end
    status("undone: " .. label .. "   (" .. left .. " more)")
end
PG = dofile(scripts .. "pages.lua")({ Kit = Kit, W = W, WK = WK, log = log,
    get = get, set = set, status = status, warn = warn, act = act, runPlan = runPlan, runPlanGroup = runPlanGroup,
    select = function(pc, list) GR.select(pc, list) end, sel = function() return creativePC() and selection(creativePC()) or {} end,
    sample = function() local m = S.brush.models[1]; return m and m.actor and resolve(m.actor) or nil end,
    keyFor = function(a) return GR.keyFor(a) end, actorFor = function(k) return GR.actorFor(k) end,
    saveCurves = function(d) GR.saveCurves(d) end, loadCurves = function() return GR.loadCurves() end })
GZ = WK.newGizmo({
    snap = function() if get("gizmoSnap") then return num(get("step"), 0), num(get("angle"), 0) end return 0, 0 end,
    click = function() return get("gizmoClick") == true end })
-- Where Drop lets an object fall: the setting's values, as both windows name them, and each one's way -
-- a world direction, one of the object's sides, or (none) toward the contact point's side, in the object's
-- axes or the world's. One list for the windows and the drop (user 11-20).
local DROP = {}   -- (the list, and DROP.way(object): where it falls)
DROP.list = {
    { label = "Contact", value = "Contact point side (object)" }, { label = "Contact (world)", value = "Contact point side (world)" },
    { label = "Down", value = "Down", world = v3(0, 0, -1) }, { label = "Up", value = "Up", world = v3(0, 0, 1) },
    { label = "World +X", value = "+X", world = v3(1, 0, 0) }, { label = "World -X", value = "-X", world = v3(-1, 0, 0) },
    { label = "World +Y", value = "+Y", world = v3(0, 1, 0) }, { label = "World -Y", value = "-Y", world = v3(0, -1, 0) },
    { label = "Object down", value = "Object down (-Z)", own = v3(0, 0, -1) }, { label = "Object up", value = "Object up (+Z)", own = v3(0, 0, 1) },
    { label = "Object front", value = "Object front (+X)", own = v3(1, 0, 0) }, { label = "Object back", value = "Object back (-X)", own = v3(-1, 0, 0) },
    { label = "Object right", value = "Object right (+Y)", own = v3(0, 1, 0) }, { label = "Object left", value = "Object left (-Y)", own = v3(0, -1, 0) } }
function DROP.way(a)
    local d = get("snapDir")
    local way = {}
    for _, e in ipairs(DROP.list) do if e.value == d then way = e end end
    if way.world then return way.world end
    local loc = way.own
    if not loc then
        local f = anchorFrac()
        loc = vlen(f) > 1e-6 and vnorm(f) or v3(0, 0, -1)
        if d == "Contact point side (world)" then return loc end
    end
    if not a then return vnorm(loc) end
    return vnorm(mApply(mFromRot(getRot(a)), loc))
end
-- first surface along dir that is not one of `own`: the trace itself ignores our own objects (preview and the
-- real snap use exactly the same trace - before, the preview stepped over hits inside the objects' boxes, and
-- props with big boxes made it miss the surface). It starts at the middle of the objects (mid), level with it
-- along dir, not at the contact point: an object standing on the floor has its contact point on or just under
-- the floor's surface, and a trace from there passed through the floor and found nothing (TODO 292(3), Anium
-- 22.11: Drop on objects on the floor said "no surface found"). A surface between the middle and the contact
-- point is found too: the object comes up onto it.
local function castFrom(pc, from, mid, dir, own)
    local dist = math.max(0, num(get("snapDist"))) * 100
    if dist <= 0 then return nil end
    local ignore = {}
    for _, a in ipairs(own) do if valid(a) then ignore[#ignore + 1] = a end end
    local back = math.max(0, WK.M.vdot(vsub(from, mid), dir))
    return WK.trace(pc, vsub(from, vmul(dir, back)), vadd(from, vmul(dir, dist)), ignore)
end
local function snapTarget(pc, a)
    local p, c = anchorLocal(a)
    local cw = toWorld(a, p)
    return cw, castFrom(pc, cw, toWorld(a, c), DROP.way(a), { a })
end
-- whole selection as one piece: contact point on the box around everything
local function snapTargetGroup(pc, sel)
    local c, mn, mx = groupBox(sel)
    local f = anchorFrac()
    local h = vmul(vsub(mx, mn), 0.5)
    local cw = vadd(c, vmul3(h, f))
    local d = get("snapDir")
    local dir = DROP.way((d:find("^Object") and sel[1]) or nil)
    return cw, castFrom(pc, cw, c, dir, sel)
end
local function alignTargets(sel, how)
    local out = {}
    if #sel < 2 then return out end
    local ax = get("axis")
    local _, mn, mx = groupBox(sel)
    local target = (how == "min" and mn[ax]) or (how == "max" and mx[ax]) or (mn[ax] + mx[ax]) / 2
    for _, a in ipairs(sel) do
        local o, e = bounds(a)
        local cur = (how == "min" and o[ax] - e[ax]) or (how == "max" and o[ax] + e[ax]) or o[ax]
        local p = getLoc(a); p[ax] = p[ax] + (target - cur)
        out[#out + 1] = { a, p }
    end
    return out
end
local function spreadTargets(sel)
    local out = {}
    if #sel < 3 then return out end
    local ax = get("axis")
    local list = {}
    for _, a in ipairs(sel) do list[#list + 1] = { a = a, c = (bounds(a))[ax] } end
    table.sort(list, function(p, q) return p.c < q.c end)
    local first, last = list[1].c, list[#list].c
    for i, e in ipairs(list) do
        local p = getLoc(e.a); p[ax] = p[ax] + (first + (last - first) * (i - 1) / (#list - 1) - e.c)
        out[#out + 1] = { e.a, p }
    end
    return out
end
local function applyTargets(pc, list, what)
    if #list == 0 then return warn("select " .. (what == "spread" and "3" or (what:find("align") and "2" or "1")) .. " or more objects") end
    moveMany(pc, list)
    status(what .. ": " .. #list .. " object(s)")
end
-- The Align page's actions in rows:
-- label, run(pc, sel), and targets(sel) where the button can show its result beforehand.
local function moveTo(name, how, targetsOf)
    return { label = name, targets = targetsOf,
        run = function(pc, sel) act(how, applyTargets, pc, targetsOf(sel), how == "spread" and "spread" or "aligned (" .. name:match("%S+$") .. ")") end }
end
local function same(what, copy)
    return { label = "Same " .. what, run = function(pc, sel)
        act(what, function() if #sel > 1 then for i = 2, #sel do copy(pc, sel[1], sel[i]) end; status("same " .. what) end end)
    end }
end
ALIGN = {
    { moveTo("Align min", "align", function(sel) return alignTargets(sel, "min") end),
      moveTo("Align middle", "align", function(sel) return alignTargets(sel, "middle") end),
      moveTo("Align max", "align", function(sel) return alignTargets(sel, "max") end) },
    { moveTo("Spread evenly (first to last)", "spread", spreadTargets) },
    { same("rotation", function(pc, from, a) moveActor(pc, a, nil, getRot(from)) end),
      same("size", function(pc, from, a) moveActor(pc, a, nil, nil, getScale(from)) end) },
}
local function snapSel(pc, sel)
    if #sel == 0 then return warn("select something first") end
    if S.snapGoal then   -- a point set with the gizmo / a click: the contact point goes exactly there
        local cw
        if get("whole") and #sel > 1 then cw = snapTargetGroup(pc, sel, true) else cw = toWorld(sel[1], (anchorLocal(sel[1]))) end
        local d = vsub(S.snapGoal, cw)
        local list = {}
        for _, a in ipairs(sel) do list[#list + 1] = { a, vadd(getLoc(a), d) } end
        moveMany(pc, list)
        return status("moved to the set point" .. (#sel > 1 and " (the others keep their places around it)" or ""))
    end
    if get("whole") and #sel > 1 then
        local cw, hit = snapTargetGroup(pc, sel, true)
        if not hit then return warn("no surface found in that direction (within " .. num(get("snapDist")) .. " m)") end
        local d = v3(hit.x - cw.X, hit.y - cw.Y, hit.z - cw.Z)
        local list = {}
        for _, a in ipairs(sel) do list[#list + 1] = { a, vadd(getLoc(a), d) } end
        moveMany(pc, list)
        return status("snapped the selection as one piece")
    end
    local n = 0
    for _, a in ipairs(sel) do
        local cw, hit = snapTarget(pc, a, true)
        if hit then moveActor(pc, a, vadd(getLoc(a), v3(hit.x - cw.X, hit.y - cw.Y, hit.z - cw.Z))); n = n + 1 end
    end
    -- (each object: one after the other, so they may land on each other)
    if n == 0 then warn("no surface found in that direction (within " .. num(get("snapDist")) .. " m)") else status("snapped " .. n .. " of " .. #sel) end
end
-- Models (the brush's, the replace model): the selected objects, or else what the left palette is
-- placing (its preview: only the class is kept). A model: {actor = an object's name or nil, cls,
-- cname (its class's short name, for its picture), name}.
local function classPathOf(a) return a:GetClass():GetFullName():match("%s(%S+)$") end
local paletteModels
local function pickModels(pc)
    local out = {}
    local function add(a, own)
        out[#out + 1] = { actor = own and fullName(a) or nil, cls = classPathOf(a), cname = a:GetClass():GetFName():ToString(), name = nameOf(a) }
    end
    local now = selection(pc)
    for i = 1, math.min(#now, 16) do add(now[i], true) end
    if #out == 0 then for _, m in ipairs(paletteModels(pc)) do out[#out + 1] = m end end
    return out
end
-- What the left palette is placing now (its previews: only the class is kept).
paletteModels = function(pc)
    local out = {}
    local function add(a)
        out[#out + 1] = { cls = classPathOf(a), cname = a:GetClass():GetFName():ToString(), name = nameOf(a) }
    end
    -- (the palette's previews are pc.ActorsToPlace while it places: IsPlacing() has an out
    -- parameter Lua cannot call it with)
    for _, a in ipairs(R.values(pc.ActorsToPlace)) do if valid(a) and #out < 16 then add(a) end end
    return out
end
-- A new object like a model: a copy of its object while that is there, else a new one of its class.
local function makeLike(pc, model, loc, rot, scale)
    local a = model.actor and resolve(model.actor)
    if a then return placeCopy(pc, a, loc, rot, scale) end
    return WK.spawn(pc, model.cls, loc, rot or { Pitch = 0, Yaw = 0, Roll = 0 }, scale or v3(1, 1, 1))
end
local function replaceSel(pc, sel)
    local model = S.brush.models[1]   -- (the sample: Replace's model is the brush's first)
    if not model then return warn("pick a model first") end
    if not owns() then return warn("only the host can replace objects") end
    local m = model.actor and resolve(model.actor)
    -- (WorldKit's Replace: each new one is its old one for every editor - in its group too, TODO 321)
    local old = {}
    for _, a in ipairs(sel) do if not m or addrOf(a) ~= addrOf(m) then old[#old + 1] = a end end
    local size = not (get("keepScale") or not m) and getScale(m)
    local links = W.links.around(old)   -- (levers' links go over to the new ones)
    local made = WK.replace(pc, old, function(pose) return makeLike(pc, model, pose.loc, pose.rot, size or pose.scale) end)
    W.links.restore(links)
    if made < #old then return warn("replaced " .. made .. " of " .. #old .. " (the game's object limit); undo puts the old ones back") end
    status("replaced " .. made .. " object(s) with " .. model.name)
end

-- brush
local function brushPose(m, hit)
    local r = { Pitch = rnd(num(get("pitchMin")), num(get("pitchMax"))), Yaw = rnd(num(get("yawMin")), num(get("yawMax"))), Roll = rnd(num(get("rollMin")), num(get("rollMax"))) }
    local M = mFromRot(r)
    if get("align") and hit.nx then
        local f = anchorFrac()
        local d = vlen(f) > 1e-6 and vnorm(f) or v3(0, 0, -1)
        M = mMul(mBetween(v3(0, 0, 1), v3(hit.nx, hit.ny, hit.nz)), mMul(M, mBetween(d, v3(0, 0, -1))))
    end
    local s = rnd(num(get("sMin"), 1), math.max(num(get("sMin"), 1), num(get("sMax"), 1)))
    local scale = limitScale(m, vmul(getScale(m), s))
    local off = mApply(M, vmul3(anchorLocal(m), scale))
    local n = hit.nx and v3(hit.nx, hit.ny, hit.nz) or v3(0, 0, 1)
    return vadd(vsub(v3(hit.x, hit.y, hit.z), off), vmul(n, num(get("zOff")))), mToRot(M), scale
end
local function brushModels() return S.brush.models end
local warnedEmpty = 0
local function brushStep(pc, hit)
    -- Each stroke paints with what the palette places when it places something; an empty brush
    -- takes what is selected.
    if not S.brush.last then
        local function key(list) local k = {}; for i, m in ipairs(list) do k[i] = m.actor or m.cls end; return table.concat(k, "|") end
        local palette = paletteModels(pc)
        local now = #palette > 0 and palette or #brushModels() == 0 and pickModels(pc) or nil
        -- (the windows show the sample: built again only when it changed)
        if now and key(now) ~= key(S.brush.models) then
            S.brush.models = now
            rebuild()
        end
    end
    local models = brushModels()
    if #models == 0 then
        if os.clock() - warnedEmpty > 3 then
            warnedEmpty = os.clock()
            W.showError("Brush: select an object, or one in the palette on the left, to paint with")
        end
        return
    end
    local count = math.max(1, math.min(100, math.floor(num(get("count"), 1))))
    for _ = 1, count do
        local m = models[math.random(#models)]
        local h = hit
        local sc = math.max(0, num(get("scatter"))) * 100
        if sc > 0 then
            local ang, dist = math.random() * 2 * math.pi, math.sqrt(math.random()) * sc
            local n = v3(hit.nx or 0, hit.ny or 0, hit.nz or 1)
            local t1 = vnorm(vcross(n, math.abs(n.Z) < 0.9 and v3(0, 0, 1) or v3(1, 0, 0)))
            local t2 = vcross(n, t1)
            local p = vadd(v3(hit.x, hit.y, hit.z), vadd(vmul(t1, math.cos(ang) * dist), vmul(t2, math.sin(ang) * dist)))
            h = WK.trace(pc, vadd(p, vmul(n, 300)), vsub(p, vmul(n, 1000))) or { x = p.X, y = p.Y, z = p.Z, nx = n.X, ny = n.Y, nz = n.Z }
        end
        -- (posed from an object of its kind that has its bounds already: the sample's object, or
        -- the palette's preview; a new object has none yet, so the contact point would do nothing)
        local ref = m.actor and resolve(m.actor)
        if not ref then
            for _, a in ipairs(R.values(pc.ActorsToPlace)) do if valid(a) and classPathOf(a) == m.cls then ref = a; break end end
        end
        local new, err
        if ref then
            local loc, rot, scale = brushPose(ref, h)
            new, err = makeLike(pc, m, loc, rot, scale)
        else
            new, err = makeLike(pc, m, v3(h.x, h.y, h.z), nil, nil)
            if new then local loc, rot, scale = brushPose(new, h); moveActor(pc, new, loc, rot, scale) end
        end
        if new then
            S.brush.stroke[#S.brush.stroke + 1] = fullName(new)
        elseif err then warn(err); break end
    end
end
-- A stroke ends - the button let go, or the brush put away in any way while painting: its undo step
-- closes then (audit 11-20: put away mid-stroke, the step stayed open and nothing was undoable after).
function W.endStroke()
    if S.brush.undoOpen then S.brush.undoOpen = false; undoEnd() end
    if #S.brush.stroke > 0 then
        status("stroke: " .. #S.brush.stroke .. " object(s) placed")
        GR.objectsChanged()
    end
    S.brush.stroke, S.brush.last = {}, nil
end
-- The brush on or off: the one way to change it (off ends a stroke). One tool at a time takes the click
-- in the level (audit 11-20: the brush and a point to click could both be on): the brush on puts the
-- point away, and the point on puts the brush away (W.point).
function W.brush(on)
    S.brush.on = on == true
    if S.brush.on then S.point.on = false else W.endStroke() end
end
function W.point(on)
    S.point.on = on == true
    if S.point.on then W.brush(false) end
end
local function brushTick(pc)
    local down = WK.worldPressed()
    if not down then return W.endStroke() end
    if not owns() then
        if not S.brush.saidGuest then S.brush.saidGuest = true; log("Brush: not painting - only the host places objects") end
        return
    end
    local hit = S.cursor or WK.traceMouse(pc)
    if not hit then return end
    local last = S.brush.last
    local sp = math.max(num(get("spacing")) * 100, 10)
    if last and math.sqrt((hit.x - last.x) ^ 2 + (hit.y - last.y) ^ 2 + (hit.z - last.z) ^ 2) < sp then return end
    S.brush.last = hit
    if not S.brush.undoOpen then S.brush.undoOpen = true; undoBegin("brush stroke") end
    brushStep(pc, hit)
end
-- A measure point: the first starts a measurement, the second ends it, the next starts a new one.
local function measurePoint(hit)
    if not S.measure.a or S.measure.b then S.measure.a, S.measure.b = hit, nil else S.measure.b = hit end
    X.dirty()
end
local function measureTick(pc)
    if WK.newPress("measure") then
        local hit = WK.traceMouse(pc)
        if hit then measurePoint(hit) end
    end
end
-- Measuring (user 11-20: no page of its own; its keys only - hold M and click, or mouse button 4): on while
-- its key is held or a measurement stands; what it measured is the hint line's (one line).
local function measureOn() return S.measure.a ~= nil or W.keyHeld("measure_hold") end
local function pointsInfo()
    local a, b = S.measure.a, S.measure.b
    if not a then return "MEASURE  -  click two points in the level   (let go of " .. K("measure_hold") .. ": stop)" end
    if not b then return "MEASURE  -  point 1 set, click the second point   (Esc: clear)" end
    local d = v3(b.x - a.x, b.y - a.y, b.z - a.z)
    return string.format("MEASURE  -  %.2f m   (X %.0f   Y %.0f   Z %.0f cm,  flat %.2f m)   (Esc: clear)", vlen(d) / 100, d.X, d.Y, d.Z,
        math.sqrt(d.X * d.X + d.Y * d.Y) / 100)
end
-- The map's world settings object; a map without one gets it when its world colour is first set, as
-- the game's World settings tab does.
-- (not the palette's preview of one: user 11-20, the fog colour read black from it)
local function worldProps(pc, create)
    for _, wp in ipairs(FindAllOf(WK.WORLD_PROPERTIES:match("%.([^.]+)$")) or {}) do
        if valid(wp) and not wp.IsPreview then return wp end
    end
    if create then return assert(WK.spawn(pc, WK.WORLD_PROPERTIES, v3(0, 0, 0), { Pitch = 0, Yaw = 0, Roll = 0 }, v3(1, 1, 1))) end
end

return { PG = PG, GZ = GZ, ALIGN = ALIGN, copiesPivot = copiesPivot, shaping = shaping, copyPlan = copyPlan, mirrorPlan = mirrorPlan, runPlanGroup = runPlanGroup, undoLast = undoLast, DROP = DROP, snapTarget = snapTarget, snapTargetGroup = snapTargetGroup, snapSel = snapSel, pickModels = pickModels, replaceSel = replaceSel, brushTick = brushTick, measurePoint = measurePoint, measureTick = measureTick, measureOn = measureOn, pointsInfo = pointsInfo, worldProps = worldProps }
end
