-- Creative Tools: the tools' pages (user 11-20: the prototype's design, prototype2.html): each tool's
-- settings drawn as the prototype draws them (tools5.lua) - the main action in the top line, parts in tabs,
-- fields two to a row with units, tick boxes, seldom switches under Options (in the row of the page's
-- choices, each choice as wide as its value), the contact point on a cube.
-- X: what main.lua lends them (its helpers, settings and actions; view() the window's view now).
return function(X)
local R, Kit, scripts, icon, W, num, touch, get, set, v3, creativePC, getLoc, getRot, ANCHORS, anchorFrac, moveActor, GR, S, act, PG, ALIGN, rebuild, sel_now, refresh, copyPlan, mirrorPlan, runPlanGroup, DROP, snapSel, pickModels, replaceSel, on, buildPage, choose, pointRow, snapv = X.R, X.Kit, X.scripts, X.icon, X.W, X.num, X.touch, X.get, X.set, X.v3, X.creativePC, X.getLoc, X.getRot, X.ANCHORS, X.anchorFrac, X.moveActor, X.GR, X.S, X.act, X.PG, X.ALIGN, X.rebuild, X.sel_now, X.refresh, X.copyPlan, X.mirrorPlan, X.runPlanGroup, X.DROP, X.snapSel, X.pickModels, X.replaceSel, X.on, X.buildPage, X.choose, X.pointRow, X.snapv
local function views() return X.view() end
local T5 = dofile(scripts .. "tools5.lua")(R, Kit, icon)
local PAGES5 = {}
local tab5 = {}   -- a tool -> its open tab
-- The context of the page being built or acted on (main.lua's ctx): the open tabs of a page pulled out
-- into a window of its own (cx.tabs), and whether it shows no tab strip (cx.hide: a tab alone). nil: the main window's.
local cx
function PAGES5.context(c) local was = cx; cx = c; return was end
local function tabs() return cx and cx.tabs or tab5 end
-- A tool's part shown (Arrange's: Drop / Line up / Tidy, picked by its tile in the rail); with a value, set.
function PAGES5.part(tool, value)
    if value then tabs()[tool] = value end
    return tabs()[tool] or "Drop"
end
-- A strip of tabs, its key naming it for a pulled-out tab (user 11-20); none in a window of one tab.
local function strip(P, key, list, now, pick)
    if cx and cx.hide then return end
    local own = cx
    T5.tabs(P.box(), list, now, pick, { out = function(name) return X.tabOut(own, key, name) end,
        pull = function(name, mouse) X.tabPull(own, key, name, mouse) end })
end
local function tabs5(P, tool, list)
    local store = tabs()
    local now = store[tool]
    local ok = false
    for _, x in ipairs(list) do if x == now then ok = true end end
    if not ok then now = list[1]; store[tool] = now end
    strip(P, tool, list, now, function(v) store[tool] = v; rebuild() end)
    return now
end
-- a cell of the grid for a setting
local function cell(P, key, label, unit, step, digits, min, max)
    return { label, num(get(key)), P.wrap(function(v) set(key, v) end), unit = unit, step = step, digits = digits, min = min, max = max }
end
-- (tick boxes show the setting itself, again on each refresh: the same setting in two windows agrees)
-- (into: the row it stands in, else a line of its own)
local function check(P, key, label, into)
    local row, paint = T5.check(into or P.box(), label, function() return get(key) == true end, P.wrap(function(on) set(key, on) end))
    if into then row.Slot:SetPadding({ Left = 10, Top = 0, Right = 0, Bottom = 0 }) end
    views().live[#views().live + 1] = paint
end
-- (the Options button at the end of row, its switches under that row)
local function options(P, row, list)
    local items = {}
    for i, e in ipairs(list) do items[i] = { e[2], function() return get(e[1]) == true end, P.wrap(function(on) set(e[1], on) end) } end
    views().live[#views().live + 1] = T5.options(row, P.box(), items)
end
-- The contact point (or Copies' turning point) on the cube: a dot of the box, or a point of a face.
local function anchorName(p)
    for _, a in ipairs(ANCHORS) do
        if a[2] and math.abs(a[2] - p[1]) + math.abs(a[3] - p[2]) + math.abs(a[4] - p[3]) < 1e-3 then return a[1] end
    end
    return string.format("Point %.0f / %.0f / %.0f %%", p[1] * 100, p[2] * 100, p[3] * 100)
end
local function cube(P)
    T5.cube(P.box(), P.wrap(function() local f = anchorFrac(); return { f.X, f.Y, f.Z } end),
        P.wrap(function(p) W.setAnchor(v3(p[1], p[2], p[3])); touch() end), anchorName)
end
PAGES5.Brush = function(P, pc, sel, lights, B, head)
    head.primary(function() return S.brush.on and "Stop" or "Paint" end, function()
        W.brush(not S.brush.on)
        if S.brush.on and #S.brush.models == 0 then S.brush.models = pickModels(creativePC()); return rebuild() end
        refresh()
    end)
    local tab = tabs5(P, "Brush", { "Placement", "Rotation", "Contact", "Replace" })
    if tab == "Placement" then
        T5.grid(P.box(), { cell(P, "spacing", "Spacing", "m", 0.25, 2, 0), cell(P, "scatter", "Scatter", "m", 0.25, 2, 0),
            cell(P, "count", "Density", nil, 1, 0, 1), cell(P, "zOff", "Lift", "cm", 1, 0),
            cell(P, "sMin", "Smallest", nil, 0.05, 2), cell(P, "sMax", "Largest", nil, 0.05, 2) })
        check(P, "align", "Follow ground")
    elseif tab == "Rotation" then
        T5.grid(P.box(), { cell(P, "yawMin", "Yaw", "deg", 5), cell(P, "yawMax", "to", "deg", 5),
            cell(P, "pitchMin", "Pitch", "deg", 5), cell(P, "pitchMax", "to", "deg", 5),
            cell(P, "rollMin", "Roll", "deg", 5), cell(P, "rollMax", "to", "deg", 5) })
    elseif tab == "Contact" then cube(P)
    else
        check(P, "keepScale", "Keep size")
        B.replace = P.primary(function(now) return "Replace " .. #now end,
            function() act("replace", replaceSel, creativePC(), sel_now()) end)
    end
end
-- Path (user 11-20, prototype2.html): tabs Points and Copies. Points: which point, add / remove, its place (a point
-- that follows its object has none to type); Copies: how many, the line's shape, which way they face. Its main
-- action in the top line (PAGES5.Copies). (pages.lua keeps the lines and their points; several lines: a choice of
-- the line before the tabs.)
local function line(P, row)
    local L = PG.line
    local c, ci, n = L.now()
    -- (the curve's two shape modes always in sight, as in Anium's original Curve tool: Catmull-Rom through all points, or Bezier)
    local shapeChoice = Kit.choice(row, { options = {
        { label = "Through points", value = "Through points", tooltip = "Smooth curve passing through every point" },
        { label = "Bezier", value = "Smooth", tooltip = "Bezier curve: first and last point on the curve, middle points pull it" } },
        value = get("curveShape") == "Smooth" and "Smooth" or "Through points", on_change = P.wrap(function(v) set("curveShape", v) end) })
    if #c.pts > 0 or n > 1 then
        local list = {}
        for i = 1, n do list[i] = { label = "Line " .. i .. "/" .. n, value = i } end
        list[#list + 1] = { label = "New line", value = "new" }; list[#list + 1] = { label = "Delete line", value = "delete" }
        Kit.choice(row, { options = list, value = ci, on_change = P.wrap(function(v)
            if v == "new" then L.newLine() elseif v == "delete" then L.deleteLine() else L.chooseLine(v) end
            rebuild()
        end) }).Slot:SetPadding({ Left = 4, Top = 0, Right = 0, Bottom = 0 })
    end
    local tab = tabs5(P, "Line", { "Points", "Copies" })
    if tab == "Points" then
        local r = Kit.flow(P.box())
        if #c.pts > 0 then
            local pts = {}
            for i = 1, #c.pts do pts[i] = { label = "Point " .. i .. "/" .. #c.pts, value = i } end
            Kit.choice(r, { options = pts, value = math.max(1, math.min(c.cur, #c.pts)), on_change = P.wrap(function(v) L.pick(v); rebuild() end) })
        else Kit.text(r, { text = "Points: the selection  ", wrap = false }).Slot:SetVerticalAlignment(2) end
        -- (clear names matching Anium's original "+ selected (linked)" / "+ selected (fixed)")
        local actions = { { "+ Linked", function() L.add(sel_now(), true); rebuild() end, "Add the selected objects as points that follow them when moved" },
            { "+ Fixed", function() L.add(sel_now(), false); rebuild() end, "Add fixed points where the selected objects are" },
            { L.clicking() and "Stop" or "Click", function() L.setClicking(not L.clicking()); rebuild() end, "Add points by clicking in the level" } }
        if #c.pts > 0 then
            for _, e in ipairs({ { "Link", function() L.link(sel_now()) end, "This point follows the selected object" },
                { "Unlink", function() L.unlink() end, "This point stays where it is" },
                { "Remove", function() L.remove() end, "Remove this point" }, { "Clear", function() L.clear() end, "Remove all points" } }) do
                actions[#actions + 1] = { e[1], function() e[2](); rebuild() end, e[3] }
            end
        end
        P.buttons(actions)
        if #c.pts > 0 and not L.linked() then
            local at = L.pos()
            local f
            local function moved() L.setPos(f[1]:GetValue(), f[2]:GetValue(), f[3]:GetValue()) end
            f = T5.grid(P.box(), { { "X", at.X, P.wrap(moved), step = 10, digits = 1 }, { "Y", at.Y, P.wrap(moved), step = 10, digits = 1 },
                { "Z", at.Z, P.wrap(moved), step = 10, digits = 1 } })
            -- (a point moved by the gizmo or added by a click: its numbers follow)
            local shown = at
            views().live[#views().live + 1] = function()
                local now = L.pos()
                if now.X == shown.X and now.Y == shown.Y and now.Z == shown.Z then return end
                shown = now; f[1]:SetValue(now.X); f[2]:SetValue(now.Y); f[3]:SetValue(now.Z)
            end
        end
    else
        local r = Kit.flow(P.box())
        Kit.choice(r, { options = { { label = "Follow", value = "line" }, { label = "Keep", value = "model" },
            { label = "Aim", value = "objects" } }, value = get("curveTurn"), on_change = P.wrap(function(v) set("curveTurn", v) end) })
        views().live[#views().live + 1] = T5.options(r, P.box(), {
            { "Group", function() return get("copiesGroup") == true end, P.wrap(function(on) set("copiesGroup", on) end) } })
        T5.grid(P.box(), { cell(P, "curveCount", "Copies", nil, 1, 0, 1), cell(P, "curveSpace", "Every", "m", 0.25, 2, 0),
            cell(P, "curveLift", "Lift", "cm", 5, 0) })
    end
end
local function create(n) return "Create " .. n end
PAGES5.Copies = function(P, pc, sel, lights, B, head)
    local m = get("copyMode")
    if m == "mirror" then
        local function mirror(axis) return function() act("mirror " .. axis, runPlanGroup, creativePC(), mirrorPlan(sel_now(), axis), "mirror " .. axis, get("copiesGroup")) end end
        local b = {}
        b.mx, b.my, b.mz = head.primary("Mirror X", mirror("X")), head.primary("Y", mirror("Y")), head.primary("Z", mirror("Z"))
        views().buttons.Mirror = b
    elseif m == "line" then
        head.primary(function() return create(#(PG.line.plan())) end, function() PG.line.make(creativePC()) end)
    else
        head.primary(function() return create(math.floor(num(get("copies"), 0))) end, function()
            local pc, now = creativePC(), sel_now()
            act("copies", function()
                local made = runPlanGroup(pc, copyPlan(now), "copies", get("copiesGroup"), now)
                if #made > 0 then
                    local all = {}
                    for _, a in ipairs(now) do all[#all + 1] = a end
                    for _, a in ipairs(made) do all[#all + 1] = a end
                    GR.select(pc, all)
                end
            end)
        end)
    end
    -- (Array's two tabs first, right under the main action, both pages alike: user 11-21, on Example its Group row stood
    -- above them and on Numbers under them, the tabs jumped)
    if m == "example" or m == "numbers" then
        -- (Array: like your own copy, or by numbers - its two tabs)
        strip(P, "Array", { "Example", "Numbers" }, m == "numbers" and "Numbers" or "Example",
            P.wrap(function(v) set("copyMode", v == "Numbers" and "numbers" or "example"); rebuild() end))
    end
    local row = Kit.flow(P.box())
    if m == "line" then return line(P, row) end
    if m == "mirror" then
        local at = get("mirrorAt")
        Kit.choice(row, { options = { { label = "Beside", value = "next" }, { label = "Centre", value = "middle" },
            { label = "Last object", value = "object" }, { label = "Point", value = "point" } },
            value = at, on_change = P.wrap(function(v) set("mirrorAt", v); rebuild() end) })
        options(P, row, { { "whole", "Whole" }, { "copiesGroup", "Group" } })
        if at == "point" then pointRow(P) end
        return
    end
    if m == "example" then
        check(P, "copiesGroup", "Group", row)
        -- (how it works, in sight: user 11-20 did not know what the page wanted)
        Kit.text(P.box(), { text = "Select an object, then a copy you moved or turned: that step repeats.", wrap = true, note = true })
        T5.grid(P.box(), { { "Copies", num(get("copies")), P.wrap(function(v) set("copies", v); refresh() end), min = 0 } })
    elseif m == "numbers" then
        options(P, row, { { "whole", "Whole" }, { "chain", "Chain" }, { "copiesGroup", "Group" } })
        local tab = tabs5(P, "Copies", { "Offset", "Rotation", "Pivot" })
        local copies = { "Copies", num(get("copies")), P.wrap(function(v) set("copies", v); refresh() end), min = 0 }
        if tab == "Offset" then
            T5.grid(P.box(), { copies, cell(P, "offX", "X", "m", 0.25, 2), cell(P, "offY", "Y", "m", 0.25, 2), cell(P, "offZ", "Z", "m", 0.25, 2) })
        elseif tab == "Rotation" then
            T5.grid(P.box(), { copies, cell(P, "turn", "Yaw", "deg", 5, 1), cell(P, "tiltY", "Pitch", "deg", 5, 1), cell(P, "tiltX", "Roll", "deg", 5, 1) })
        else cube(P) end
    else
        Kit.choice(row, { options = { { label = "Object", value = "object" }, { label = "Point", value = "point" } },
            value = get("ringAt"), on_change = P.wrap(function(v) set("ringAt", v); rebuild() end) })
        options(P, row, { { "ringTurn", "Rotate" }, { "copiesGroup", "Group" } })
        if get("ringAt") == "point" then pointRow(P) end
        Kit.text(P.box(), { text = get("ringAt") == "point" and "Pick the centre point, select the object: copies go round the point."
            or "Select the centre object, then the object to copy round it.", wrap = true, note = true })
        local cells = { { "Copies", num(get("copies")), P.wrap(function(v) set("copies", v); refresh() end), min = 0 }, cell(P, "arc", "Arc", "deg", 15, 0) }   -- (any angle: negative the other way round, past 360 more turns - user 11-21)
        if m == "spiral" then cells[3] = cell(P, "ringRise", "Rise", "cm", 25); cells[4] = cell(P, "ringGrow", "Widen", "cm", 25) end
        T5.grid(P.box(), cells)
    end
end
-- Arrange: the part its tile chose (Drop, Line up, Tidy - shown as Drop, Align, Match).
PAGES5.Arrange = function(P, pc, sel, lights, B, head)
    local part = PAGES5.part("Arrange")
    if part == "Drop" then
        head.primary(function() return S.snapGoal and "To point" or "Drop" end, function() act("snap", snapSel, creativePC(), sel_now()) end)
        -- (a labelled choice in a form row: in a flow its label took half the room and the value shrank
        -- unreadable, live VM2 22.11)
        Kit.choice(Kit.row(P.box(), "Fall"), { options = DROP.list,
            value = get("snapDir"), on_change = P.wrap(function(d) set("snapDir", d) end) })
        options(P, Kit.flow(P.box()), { { "whole", "Whole" } })
        T5.grid(P.box(), { cell(P, "snapDist", "Range", "m", 10, 0, 0) })
        if S.snapGoal then P.button("Clear point", function() S.snapGoal = nil; refresh() end) end
        cube(P)
    elseif part == "Line up" then
        Kit.choice(Kit.row(P.box(), "Axis"), { options = { { label = "X", value = "X" }, { label = "Y", value = "Y" }, { label = "Z", value = "Z" } },
            value = get("axis"), on_change = P.wrap(function(axis) set("axis", axis) end) })
        -- (each way its own button: the one under the mouse shows where the objects go)
        B.align = {}
        local rows = { { ALIGN[1][1], "Bottoms", "Line up their lowest edges" }, { ALIGN[1][2], "Centres", "Line up their centres" },
            { ALIGN[1][3], "Tops", "Line up their highest edges" }, { ALIGN[2][1], "Distribute", "Spread them evenly" } }
        local list = {}
        for i, e in ipairs(rows) do list[i] = { e[2], function() e[1].run(creativePC(), sel_now()) end, e[3] } end
        local r = P.buttons(list)
        B.align[1] = { r[1], r[2], r[3] }; B.align[2] = { r[4] }
        views().buttons.Align = B
        P.buttons({ { "Grid snap", function()
            local pc, step, an = creativePC(), num(get("step"), 50), num(get("angle"), 15)
            act("steps", function() for _, a in ipairs(sel_now()) do
                local q, o = getLoc(a), getRot(a)
                moveActor(pc, a, v3(snapv(q.X, step), snapv(q.Y, step), snapv(q.Z, step)), { Pitch = snapv(o.Pitch, an), Yaw = snapv(o.Yaw, an), Roll = snapv(o.Roll, an) })
            end end); refresh()
        end, "Onto the gizmo's steps" } })
    else
        local r = P.buttons({ { "Rotation", function() ALIGN[3][1].run(creativePC(), sel_now()) end, "Same turn as the first selected" },
            { "Size", function() ALIGN[3][2].run(creativePC(), sel_now()) end, "Same size as the first selected" },
            { "Reset", function()
                local pc = creativePC()
                act("reset", function() for _, a in ipairs(sel_now()) do moveActor(pc, a, nil, { Pitch = 0, Yaw = 0, Roll = 0 }, v3(1, 1, 1)) end end); refresh()
            end, "Turn and size back to the model's own" } })
        B.align = { [3] = { r[1], r[2] } }
    end
end
return PAGES5
end
