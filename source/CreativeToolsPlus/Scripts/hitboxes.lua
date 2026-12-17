-- The hitbox view (TODO 308, user 22.11: a way to see objects' hitboxes or their meshes exactly - the outline is
-- not exact). Its key steps through three views: Hitboxes - each object's collision as the physics engine has it
-- (WorldKit's K.hitboxes: boxes, spheres, capsules and convex hulls as orange lines, seen through walls; a mesh
-- whose collision is the mesh itself - most structures - as the orange edges of its triangles); Meshes - every visible mesh
-- of the objects as a see-through copy (TODO 319: the engine's wireframe material is not in the game - the copies are
-- WorldKit's mesh marks, in the game's gizmo material like every mark); then none. Shown for the selection (up to
-- 20) or, with nothing selected or in a playtest, for the objects nearest the camera (12 within 15 m, found again as
-- the camera goes). Its lines and
-- copies are fastened to the objects' parts (WorldKit's marks on a part): the engine moves them with the objects, and
-- they are found again only when the view, the selection or the level's objects change (review 23.11: every prop and
-- placeable was searched and up to 900 lines placed again each frame while the camera moved).
return function(X)
    local R, WK, W, log = X.R, X.WK, X.W, X.log
    local M = WK.M
    local ORANGE = { R = 1, G = 0.55, B = 0.1, A = 1 }
    local CYAN = { R = 0.2, G = 0.85, B = 1, A = 1 }
    local GREEN = { R = 0.6, G = 1, B = 0.65, A = 1 }
    local SEE_THROUGH = 0.35   -- (a mesh copy's opacity: the object itself stays seen under it)
    local MAX_EDGES, NEAR, NEAR_N, MAX_SEL = 900, 1500, 12, 20
    local MESH = "/Script/Engine.StaticMeshComponent"
    local VIEWS = { "hitboxes", "meshes" }
    local LINE = 1.5   -- (cm across: the lines are the objects' shapes, of their size in the level)
    local V = { view = nil, marks = nil, cache = {} }
    local function addr(o) return tostring(o:GetAddress()) end

    -- The objects shown: the selection, else the nearest to the camera where it is when the view is drawn.
    -- (the second answer: the camera's place when the nearest ones were found, nil for the selection)
    local function camera(pc) local c = pc.PlayerCameraManager:GetCameraLocation(); return M.v3(c.X, c.Y, c.Z) end
    local function objects(pc)
        local sel = WK.playtest() and {} or WK.selection(pc)
        if #sel > 0 then
            local out = {}
            for i = 1, math.min(#sel, MAX_SEL) do out[i] = sel[i] end
            return out
        end
        local cam = camera(pc)
        local all = {}
        for _, path in ipairs({ WK.PROP, WK.PLACEABLE }) do
            for _, a in ipairs(R.find_all(path)) do
                local d = M.vlen(M.vsub(WK.getLoc(a), cam))
                if d < NEAR then all[#all + 1] = { a = a, d = d } end
            end
        end
        table.sort(all, function(p, q) return p.d < q.d end)
        local near = {}
        for i = 1, math.min(#all, NEAR_N) do near[i] = all[i].a end
        return near, cam
    end
    -- An object's hitboxes and its visible meshes, read once (its meshes and their body setups do not change).
    local function parts(a)
        local k = addr(a)
        if not V.cache[k] then
            local meshes = {}
            for _, comp in ipairs(R.values(a:K2_GetComponentsByClass(WK.class(MESH)))) do
                if WK.valid(comp) and comp:IsVisible() and R.valid(comp.StaticMesh) then meshes[#meshes + 1] = comp end
            end
            V.cache[k] = { hitboxes = WK.hitboxes(a), meshes = meshes }
        end
        return V.cache[k]
    end
    -- A see-through copy of a mesh component, on it.
    local function meshMark(comp, color)
        return { key = addr(comp), kind = "mesh", on = comp, mesh = comp.StaticMesh, color = color, opacity = SEE_THROUGH }
    end
    -- A mesh that is its own hitbox: its triangles' edges (TODO 381, Anium 12-09: the structures' see-through copies
    -- showed no shape - "there should be some outlines so you can see the shape exactly"; 16.12 "yea, in game").
    local function wireMark(comp, color)
        return { key = addr(comp) .. ":wire", kind = "mesh", on = comp, mesh = comp.StaticMesh, color = color, wire = true }
    end

    -- The view drawn (again): when it is stepped, the selection changes or objects come or go. A step runs again the
    -- next frame only while a drawing waits for its shape to be in memory.
    -- The nearest ones follow the camera (Anium 12-09: in a playtest they were "completely random" - the ones nearest
    -- where the view was switched on): while they are shown, the step runs each frame and finds them again once the
    -- camera has gone FOLLOW cm from where they were found.
    local FOLLOW = 200
    local capped, found, waiting
    local function draw(again)
        local pc = WK.pc()
        if not (V.view and pc and WK.level()) then
            if V.marks then V.marks:clear() end
            found = nil
            return false
        end
        if not again and found and V.marks then
            if M.vlen(M.vsub(camera(pc), found)) < FOLLOW then
                if waiting then waiting = V.marks:update(pc) end
                return true
            end
        end
        local list = {}
        local shown
        shown, found = objects(pc)
        for _, a in ipairs(shown) do
            if WK.valid(a) and not WK.gone(a) then
                local of = parts(a)
                if V.view == "meshes" then
                    for _, comp in ipairs(of.meshes) do if WK.valid(comp) then list[#list + 1] = meshMark(comp, CYAN) end end
                else
                    for _, p in ipairs(of.hitboxes) do
                        if WK.valid(p.comp) then
                            if p.complex then
                                list[#list + 1] = wireMark(p.comp, ORANGE)
                            else
                                local at = WK.placeOf(p.comp)
                                for i, e in ipairs(p.edges) do
                                    if #list >= MAX_EDGES then break end
                                    list[#list + 1] = { key = addr(p.comp) .. ":" .. i, on = p.comp, a = at(e[1]), b = at(e[2]), width = LINE, color = ORANGE, kind = "line" }
                                end
                            end
                        end
                    end
                end
            end
        end
        if #list >= MAX_EDGES and not capped then capped = true; log("Hitbox view: the first " .. MAX_EDGES .. " lines are drawn") end
        V.marks = V.marks or WK.newMarks()   -- (in the level, as every mark: TODO 305)
        V.marks:set(list)
        waiting = V.marks:update(pc)
        return waiting or found ~= nil
    end
    -- (a step, the selection or the level's objects changed: drawn again wherever the camera is)
    local fresh = false
    local wakeLoop = WK.during(function() local again = fresh; fresh = false; return draw(again) end)
    local function wake() fresh = true; wakeLoop() end

    local function step()
        if not WK.pc() then return end
        local i = 0
        for k, v in ipairs(VIEWS) do if v == V.view then i = k end end
        V.view = VIEWS[i + 1]   -- (after the last: none)
        capped = false
        W.showError(V.view and ("View: " .. V.view) or "View: normal", 2, GREEN)
        log("Hitbox view: " .. tostring(V.view or "off"))
        wake()
    end
    R.key("anium.hitboxes", "H", step, { label = "Hitbox view", places = {"creative", "playtest"},
        tip = "Shows the hitboxes of the selection (or the objects nearest you), then their meshes see-through, then neither" })
    -- (objects came or went: their hitboxes are read again - an address can be another object's now - and the
    -- nearest found again; a moved object takes its marks along by itself)
    WK.on_changed(function(_, added) if added then V.cache = {}; if V.view then wake() end end end)
    WK.on_selection(function() if V.view then wake() end end)
    R.on("world_end", function() V.view, V.marks, V.cache, found, waiting = nil, nil, {}, nil, nil end)
end
