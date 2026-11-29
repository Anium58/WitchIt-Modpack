-- Hunter blockers' size handles (TODO 304, from the talk with Anium 22.11): with one hunter blocker selected (the
-- game's BP_HunterBlocking* placeables: doors, physical doors, the rock, the witch door) and the Tools window
-- open, a grey dot stands just outside each of its six faces. Picked, its gizmo's arrow along the face moves that
-- face: the blocker grows or shrinks on that side only, the opposite face stays where it is (the middle dot slides
-- the face onto a surface). One undo step per drag; the game's size limits hold unless lifted.
return function(X)
    local WK = X.WK
    local M = WK.M
    local v3, vadd, vsub, vmul, vdot, mFromRot = M.v3, M.vadd, M.vsub, M.vmul, M.vdot, M.mFromRot
    local OUT = 25   -- (cm: the dots stand outside the faces, apart from the contact point's dots on them)
    local MIN = 1    -- (cm: the smallest a side can get)
    local B = {}
    function B.is(a) return WK.nameOf(a):find("^HunterBlocking") ~= nil end
    -- add(handle) for each face of the one selected blocker.
    function B.handles(add, pc, sel)
        if #sel ~= 1 or not B.is(sel[1]) then return end
        local a = sel[1]
        local mn, mx = WK.localBounds(a)
        local loc, rot, s = WK.getLoc(a), WK.getRot(a), WK.getScale(a)
        local Rm = mFromRot(rot)
        local c = vmul(vadd(mn, mx), 0.5)
        local open = false   -- (this drag's undo step)
        for _, axis in ipairs({ "X", "Y", "Z" }) do
            local size = mx[axis] - mn[axis]
            for _, side in ipairs({ 1, -1 }) do
                if size > 1e-3 and s[axis] ~= 0 then
                    local flip = s[axis] < 0 and -1 or 1
                    local n = vmul(Rm[axis], side * flip)   -- (the face's outward direction in the world)
                    local f = v3(c.X, c.Y, c.Z)
                    f[axis] = side > 0 and mx[axis] or mn[axis]
                    local pos = vadd(WK.toWorld(a, f), vmul(n, OUT))
                    local other = side > 0 and mn[axis] or mx[axis]   -- (the opposite face, which stays)
                    add({ id = axis .. side, label = "size", pos = pos, axes = rot,
                        move = function(np)
                            local now = math.max(MIN, size * math.abs(s[axis]) + vdot(vsub(np, pos), n))
                            local ns = v3(s.X, s.Y, s.Z)
                            ns[axis] = flip * now / size
                            ns = WK.limitScale(a, ns)
                            local nl = vadd(loc, vmul(Rm[axis], other * (s[axis] - ns[axis])))
                            if not open then open = true; WK.undo.begin("size") end
                            WK.move(pc, a, nl, nil, ns)
                        end,
                        done = function() if open then open = false; WK.undo.finish() end end })
                end
            end
        end
    end
    return B
end
