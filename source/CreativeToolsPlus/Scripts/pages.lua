--[[
  CreativeTools - the Curve page (loaded by main.lua):
    "Curve"           Copies' Curve, Interpolate: copies of a model along a line through points. Its points are the selected
                      objects (in their order), or points of its own: typed in, clicked in the level, or
                      LINKED to objects - move a linked object with the game's own arrows and the line follows.
]]
return function(C)
local WK = C.WK
local valid = WK.valid
local M = WK.M
local v3, vadd, vsub, vmul, vcross, vlen, vnorm = M.v3, M.vadd, M.vsub, M.vmul, M.vcross, M.vlen, M.vnorm
local mFromRot, mToRot, mMul = M.mFromRot, M.mToRot, M.mMul
local get, num = C.get, WK.num

local CURVE = "Curve"
local function newCurve() return { pts = {}, cur = 1, model = nil } end
local P = { curve = newCurve(), curves = { newCurve() }, ci = 1, click = false }

-- Curves belong to the map: its groups record holds them (C.loadCurves / saveCurves), and the page works
-- on those very tables - no copy (audit 11-20: a copy taken once per world kept the last map's lines after
-- another map was loaded in the same world, and the next save wrote them into it). Points and the model
-- are remembered by the groups' object keys, so they find their objects again after loading.
local fresh   -- the lines of a map with none yet (saved with the map once they have points)
local function syncCurves()
    local d = C.loadCurves and C.loadCurves()
    if type(d) == "table" and type(d.list) == "table" and #d.list > 0 then
        fresh = nil
        P.curves = d.list
        P.ci = math.max(1, math.min(tonumber(d.ci) or 1, #P.curves))
    else
        if not fresh then fresh = { newCurve() } end
        P.curves = fresh
        P.ci = math.max(1, math.min(P.ci, #P.curves))
    end
    P.curve = P.curves[P.ci]
end
local function persist()
    P.curves[P.ci] = P.curve
    fresh = nil
    C.saveCurves({ ci = P.ci, list = P.curves })
end
local function actorOfRef(r)
    if r == nil then return nil end
    if type(r) == "string" and r:match("^o%d+$") then return C.actorFor(r) end
    return WK.resolve(r)
end
local function refOf(a) return (C.keyFor and C.keyFor(a)) or WK.fullName(a) end

-- ---------------------------------------------------------------- curve math
local function ptPos(p)
    local ref = p.key or p.path
    if ref then
        local a = actorOfRef(ref)
        if a then local l = a:K2_GetActorLocation(); return v3(l.X, l.Y, l.Z) end
        return nil
    end
    return p.pos
end
local function points()
    local out, objs = {}, {}
    if #(P.curve.pts or {}) > 0 then
        for _, p in ipairs(P.curve.pts) do
            local q = ptPos(p)
            if q then out[#out + 1] = q; objs[#objs + 1] = (p.key or p.path) and actorOfRef(p.key or p.path) or false end
        end
        return out, objs
    end
    for _, a in ipairs(C.sel()) do local l = a:K2_GetActorLocation(); out[#out + 1] = v3(l.X, l.Y, l.Z); objs[#objs + 1] = a end
    return out, objs
end
local function lerpAngle(x, y, t) return x + (((y - x + 180) % 360) - 180) * t end
local function bezier(pts, t)   -- de Casteljau: first and last point on the curve, the others pull it
    local w = {}
    for i = 1, #pts do w[i] = pts[i] end
    for k = #w - 1, 1, -1 do
        for i = 1, k do w[i] = vadd(vmul(w[i], 1 - t), vmul(w[i + 1], t)) end
    end
    return w[1]
end
local function catmull(pts, t)  -- goes through every point
    local n = #pts
    local f = t * (n - 1)
    local i = math.min(n - 1, math.floor(f) + 1)
    local u = f - (i - 1)
    local p0, p1, p2, p3 = pts[math.max(1, i - 1)], pts[i], pts[i + 1], pts[math.min(n, i + 2)]
    local u2, u3 = u * u, u * u * u
    local function c(a, b, cc, d) return 0.5 * (2 * b + (-a + cc) * u + (2 * a - 5 * b + 4 * cc - d) * u2 + (-a + 3 * b - 3 * cc + d) * u3) end
    return v3(c(p0.X, p1.X, p2.X, p3.X), c(p0.Y, p1.Y, p2.Y, p3.Y), c(p0.Z, p1.Z, p2.Z, p3.Z))
end
local function curveAt(pts, t)
    if #pts == 1 then return pts[1] end
    if get("curveShape") == "Smooth" then return bezier(pts, t) end
    return catmull(pts, t)
end
-- evenly spaced samples (by length): list of { pos, tangent }
local function samples(pts, count, spacing)
    if #pts < 2 then return {} end
    local N = 400
    local raw, len = {}, { 0 }
    for i = 0, N do raw[i + 1] = curveAt(pts, i / N) end
    for i = 2, #raw do len[i] = len[i - 1] + vlen(vsub(raw[i], raw[i - 1])) end
    local total = len[#len]
    if total < 1e-3 then return {} end
    local wantN
    if spacing and spacing > 0 then wantN = math.floor(total / spacing + 1e-6) + 1 else wantN = math.max(1, math.floor(count)) end
    wantN = math.min(wantN, 1000)
    local out, j = {}, 1
    for k = 0, wantN - 1 do
        local d = (wantN == 1) and 0 or (spacing and spacing > 0 and k * spacing or total * k / (wantN - 1))
        while j < #len - 1 and len[j + 1] < d do j = j + 1 end
        local seg = len[j + 1] - len[j]
        local f = seg > 1e-9 and (d - len[j]) / seg or 0
        local pos = vadd(raw[j], vmul(vsub(raw[j + 1], raw[j]), f))
        local tan = vnorm(vsub(raw[j + 1], raw[j]))
        out[#out + 1] = { pos = pos, tan = tan, t = (j - 1 + f) / (#raw - 1) }
    end
    return out, total
end
local function modelOf(objs)
    return C.sample() or (objs and objs[1] or nil) or nil
end
local function curvePlan(pts, objs)
    local model = modelOf(objs)
    if not model then return {}, nil end
    local sp = num(get("curveSpace"), 0) * 100
    local list = samples(pts, num(get("curveCount"), 10), sp > 0 and sp or nil)
    local mr = model:K2_GetActorRotation()
    local mrot = { Pitch = mr.Pitch, Yaw = mr.Yaw, Roll = mr.Roll }
    local ms = model:GetActorScale3D()
    local scale = v3(ms.X, ms.Y, ms.Z)
    local lift = num(get("curveLift"), 0)
    local out = {}
    local turn = get("curveTurn")
    local function objAt(i) return objs and objs[math.max(1, math.min(#objs, i))] or false end
    for _, s in ipairs(list) do
        local rot, sc = mrot, scale
        if turn == "objects" and objs and #objs >= 2 then
            -- turn and size pass from one point's object to the next
            local u = s.t * (#pts - 1)
            local i = math.min(#pts - 1, math.floor(u) + 1)
            local f, a, b = u - (i - 1), objAt(i), objAt(i + 1)
            if a and b then
                local ra, rb, sa, sb = a:K2_GetActorRotation(), b:K2_GetActorRotation(), a:GetActorScale3D(), b:GetActorScale3D()
                rot = { Pitch = lerpAngle(ra.Pitch, rb.Pitch, f), Yaw = lerpAngle(ra.Yaw, rb.Yaw, f), Roll = lerpAngle(ra.Roll, rb.Roll, f) }
                sc = v3(sa.X + (sb.X - sa.X) * f, sa.Y + (sb.Y - sa.Y) * f, sa.Z + (sb.Z - sa.Z) * f)
            end
        elseif turn ~= "model" then
            local X = s.tan
            local up = math.abs(X.Z) > 0.98 and v3(1, 0, 0) or v3(0, 0, 1)
            local Y = vnorm(vcross(up, X))
            local Z = vcross(X, Y)
            rot = mToRot(mMul({ X = X, Y = Y, Z = Z }, mFromRot({ Pitch = 0, Yaw = mrot.Yaw, Roll = 0 })))
            rot = mToRot(mMul(mFromRot(rot), mFromRot({ Pitch = mrot.Pitch, Yaw = 0, Roll = mrot.Roll })))
        end
        out[#out + 1] = { model, vadd(s.pos, v3(0, 0, lift)), rot, sc }
    end
    return out, model
end

-- The Along-a-line page's operations (pages5.lua draws the page, user 11-20: as the prototype).
local L = {}
-- The line now (its points, the point being edited) and all lines: syncs with the map first.
function L.now() syncCurves(); return P.curve, P.ci, #P.curves end
function L.chooseLine(i) P.ci = (i - 1) % #P.curves + 1; P.curve = P.curves[P.ci]; persist() end
function L.newLine() P.curves[#P.curves + 1] = newCurve(); L.chooseLine(#P.curves) end
function L.deleteLine()
    table.remove(P.curves, P.ci)
    if #P.curves == 0 then P.curves = { newCurve() } end
    L.chooseLine(math.min(P.ci, #P.curves))
end
-- The selected objects as points: linked (they follow their objects) or fixed where they stand.
function L.add(now, linked)
    if #now == 0 then return C.warn("select objects first") end
    local c = P.curve
    for _, a in ipairs(now) do
        if linked then table.insert(c.pts, { key = refOf(a) })
        else local l = a:K2_GetActorLocation(); table.insert(c.pts, { pos = v3(l.X, l.Y, l.Z) }) end
    end
    c.cur = #c.pts
    persist()
end
function L.clicking() return P.click end
function L.setClicking(on) P.click = on end
function L.pick(i) local c = P.curve; c.cur = (i - 1) % #c.pts + 1 end
local function cur() local c = P.curve; return c.pts[math.max(1, math.min(c.cur, #c.pts))] end
function L.linked() local p = cur(); return p ~= nil and (p.key or p.path) ~= nil end
function L.pos() return ptPos(cur()) or v3(0, 0, 0) end
-- (a point's fields may outlive it for a frame - Clear, then a typed number: nothing to move)
function L.setPos(x, y, z) local q = cur(); if q then q.pos = v3(x, y, z); persist() end end
function L.link(now)
    if #now == 0 then return C.warn("select an object first") end
    local q = cur(); q.key = refOf(now[1]); q.path = nil; q.pos = nil; persist()
end
function L.unlink() local q = cur(); q.pos = ptPos(q); q.path, q.key = nil, nil; persist() end
function L.remove() table.remove(P.curve.pts, P.curve.cur); persist() end
function L.clear() P.curve.pts = {}; P.curve.cur = 1; persist() end
-- The copies the line makes now, and making them.
function L.plan() return curvePlan(points()) end
function L.make(pc)
    C.act("curve", function()
        local plan, model = curvePlan(points())
        if not model then return C.warn("take a sample, or select the objects to fill between") end
        if #plan == 0 then return C.warn("select two or more objects, or add points") end
        C.runPlanGroup(pc, plan, "Curve", get("copiesGroup"))
    end)
end

local function markers(t, pc, sel, dot, line, colors)
    if t ~= CURVE then return end
    syncCurves()
    local c = P.curve
    local pts, objs = points()
    for i, p in ipairs(pts) do dot("cp" .. i, p, i == c.cur and colors.BLUE or colors.PINK, i == c.cur and 1.3 or 1) end
    if #pts >= 2 then
        if get("curveShape") == "Smooth" then
            for i = 2, #pts do line("cpl" .. i, pts[i - 1], pts[i], colors.PINK) end   -- the control polygon
        end
        local prev
        for i = 0, 60 do
            local q = curveAt(pts, i / 60)
            if prev then line("cv" .. i, prev, q, colors.YELLOW) end
            prev = q
        end
        local plan = curvePlan(pts, objs)
        for i = 1, math.min(#plan, 200) do dot("cc" .. i, plan[i][2], colors.GREEN, 0.6) end
    end
end

-- clicking in the level adds a curve point (the click is the tool's, like Measure)
local function wantsShield(t) return t == CURVE and P.click end
local function shieldLabel(t) return "CURVE  -  click in the level to add points   (Esc or right click: stop)" end
local function frame(t, pc, pressed)
    if t ~= CURVE or not P.click then return end
    if WK.newPress("curve") then
        local hit = WK.traceMouse(pc)
        if hit then
            syncCurves()
            local c = P.curve
            table.insert(c.pts, { pos = v3(hit.x, hit.y, hit.z) }); c.cur = #c.pts; persist(); P.dirty = true
        end
    end
end
local function takeDirty() local d = P.dirty; P.dirty = false; return d end
-- What the Curve page is made of (the window is built again when it changes; a point added, picked or
-- moved changes it in place).
local function shape()
    syncCurves()
    local c = P.curve
    local p = c and c.pts[math.max(1, math.min(c.cur, #c.pts))]
    return (c and #c.pts > 0 and "p" or "-") .. (#P.curves > 1 and "l" or "-") .. ((p and (p.key or p.path)) and "k" or "-") .. tostring(P.click)
end
-- gizmo: the fixed curve points (linked points follow their objects - move those with the game's arrows)
local function handles(t)
    if t ~= CURVE then return {} end
    syncCurves()
    local c, out = P.curve, {}
    for i, p in ipairs(c.pts or {}) do
        if p.pos and not (p.key or p.path) then
            out[#out + 1] = { id = "curve" .. i, label = "curve point " .. i, pos = v3(p.pos.X, p.pos.Y, p.pos.Z),
                move = function(np) p.pos = v3(np.X, np.Y, np.Z); c.cur = i end,
                done = function() persist(); P.dirty = true end }
        end
    end
    return out
end
local function reset() P.click = false end

return { CURVE = CURVE, line = L,
    markers = markers, wantsShield = wantsShield, shieldLabel = shieldLabel, frame = frame, takeDirty = takeDirty, reset = reset, shape = shape,
    handles = handles }
end
