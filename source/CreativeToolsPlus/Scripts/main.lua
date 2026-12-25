--[[
  CreativeTools  (UE4SS Lua mod)  -  v1.1
  Building tools + colours for creative mode, in one panel (top-right corner), plus groups and an object explorer.

    [9] tools panel   [8] mouse lock   [7] object explorer   [G] group   [U] ungroup   hold [E] single pieces
    [Z] undo   [F] go to the selection
    (keys: the game's Settings > Input > Edit Key Bindings (the Witch It+ part at the end of the list); window size: mouse wheel while the title is held)

  Pages: Brush (with Replace), Copies (Repeat, Curve: Shape / Interpolate, Mirror), Arrange, Measure, Colours (pages.lua: Curve).
  The game's prop palette: every prop placeable (locked ones dimmed), themes beside the search (palette.lua).
  Every number can be typed in (click it, type, Enter) or dragged; there are no limits except where the game
  itself has one (object size - can be switched off on the Options page).
  Several objects selected: actions work on each object on its own, or on the selection as ONE piece.
  Contact point (Brush, Align & Snap): centre, the middle of one of the 6 sides, one of the 8 corners, or a
  custom % from the centre. Screen markers (always visible, also through walls):
     pink = contact point / centre, blue = where it will land, green = copies, yellow = preview of the button
     under the mouse, white = middle of the selection, cyan = measuring.
  Groups + explorer: groups.lua (groups travel in the map's own data; exported groups in this mod's groups\library).
  Errors never crash on purpose: a red line at the top says what failed and nothing is changed.

  Everything uses the game's own creative functions: results are ordinary objects (vanilla friendly).
  Copies need you to be the host.
  Settings: with every mod's (WitchItRuntime\CreativeToolsPlus\settings.json)   Log: ue4ss\UE4SS.log ([CreativeTools])
]]

-- A package of the Witch It+ runtime: R is the runtime, Core its Core package, Kit its WindowKit
-- package (the compact windows); scripts is this folder.
local R, Core, Kit, scripts = ...
local ICONS = scripts:gsub("Scripts[\\/]$", "") .. "icons/"   -- (this mod's pictures)
local function icon(name) return Kit.picture(ICONS .. name .. ".png") end
local W = dofile(scripts .. "support.lua")(R)   -- files, keys, loops, failures on the screen
local WK = assert(R.packages.WorldKit, "Creative Tools needs WorldKit")   -- the level's objects, changes and undo
W.editorKeys = dofile(scripts .. "editorkeys.lua")(R, function() return WK.pc() end, Core)   -- the game's editor keys, rebindable
dofile(scripts .. "world_properties.lua")(R, Core)   -- World Properties on every Creative map
W.copies = dofile(scripts .. "copies.lua")(R, Core)   -- what was copied together, told to those who keep what ties objects
W.links = dofile(scripts .. "switches.lua")(R, Core, WK, W.copies)   -- links between switches kept in a saved map, by copies, by undo and Replace
local function log(msg) R.log("CreativeTools", "%s", tostring(msg)) end
local valid, addrOf = W.valid, W.addrOf
local function rnd(a, b) if b <= a then return a end return a + math.random() * (b - a) end
local nameOf = WK.nameOf
local function num(v, d) v = tonumber(v); if not v or v ~= v or v == math.huge or v == -math.huge then return d or 0 end; return v end

-- ---------------------------------------------------------------- settings (kept between sessions)
local DEF = {
    -- (tool: the tool chosen - Brush, Copies or Arrange; its page is derived from it and Copies' mode)
    tool = "Brush", spacing = 3, scatter = 0.5, count = 1, yawMin = -180, yawMax = 180, pitchMin = 0, pitchMax = 0,
    rollMin = 0, rollMax = 0, sMin = 1, sMax = 1, zOff = 0, align = false,
    whole = false,
    copies = 3, arc = 360, ringRise = 0, ringGrow = 0, ringTurn = true, ringAt = "object", mirrorAt = "next",
    offX = 2, offY = 0, offZ = 0, turn = 0, tiltY = 0, tiltX = 0, chain = false,
    -- (the turn point's own turn in the object's axes: the step is the first copy's gizmo relative to it - user 09.12)
    pivotYaw = 0, pivotPitch = 0, pivotRoll = 0,
    -- Copies' mode: the ONE place it is kept (audit 11-20: it was in six) - example, numbers, circle,
    -- spiral, line or mirror; repeat/curve/mirror and the page are derived from it
    copyMode = "example",
    step = 50, angle = 15, group = true, scaleStep = 10,
    axis = "X", snapDir = "Contact point side (object)", snapDist = 100,
    keepScale = true, anchor = "Bottom", ax = 0, ay = 0, az = -100,
    markSize = 12, groupSelect = true, explorerIcons = true, hideKeyHints = false, dragSelect = false, gizmoOnlyDrag = false, focusOnTouch = false, maxSel = 2000, limits = true, world = 1,
    gizmoSnap = false, gizmoClick = false, canchor = "Centre", cax = 0, cay = 0, caz = 0,
    curveCount = 10, curveSpace = 0, curveLift = 0, curveTurn = "line", curveShape = "Through points", copiesGroup = false,
}
local SET = R.settings("CreativeToolsPlus", DEF)
-- The colour picker of the colour panel (picker.lua), its settings in this mod's.
-- A playtest comes back to the map it left (playtest.lua; user 11-20: in Creative Tools).
dofile(scripts .. "playtest.lua")(R, Core)
-- A new map starts with the layout chosen on the host screen (layouts.lua; user 11-30: Empty or one of the game's).
dofile(scripts .. "layouts.lua")(R, Core, R.packages.WorldKit, dofile(scripts .. "structures.lua"))
local PK = dofile(scripts .. "picker.lua")(R, Core, R.packages.UIKit, R.packages.UIKit.parts, SET)
-- The game's prop palette: every prop placeable, locked ones dimmed; themes beside the search (palette.lua).
local pictureOf = dofile(scripts .. "pictures.lua")(R, (scripts:gsub("Scripts[\\/]$", "") .. "pictures/"))
dofile(scripts .. "palette.lua")(R, Kit, function(msg) R.log("CreativeTools", "%s", tostring(msg)) end,
    icon, dofile(scripts .. "variants.lua"), pictureOf)
local stale = true   -- the view (screen dots, gizmo points, texts) is computed again in the next frame step
local wake           -- (further down) the frame step runs again (WorldKit's loop for the editors)
local function touch() stale = true; if wake then wake() end end
local raise          -- (further down) the game's selection limit, as the settings have it
local function get(k) return SET[k] end
local function set(k, v)
    if v == nil or SET[k] == v then return end
    SET[k] = v; touch()
    if k == "maxSel" then raise() end
    if k == "limits" then WK.lift_limits(v == false) end
    R.save_settings("CreativeToolsPlus")
end

-- ---------------------------------------------------------------- vector / rotation math (WorldKit)
local deg = math.deg
local v3, vcopy, vadd, vsub, vmul, vmul3, vcross, vlen, vnorm, axes, mFromRot, mToRot, mApply, mMul, mT, mBetween, mirrorRot =
    WK.M.v3, WK.M.vcopy, WK.M.vadd, WK.M.vsub, WK.M.vmul, WK.M.vmul3, WK.M.vcross, WK.M.vlen, WK.M.vnorm, WK.M.axes, WK.M.mFromRot, WK.M.mToRot, WK.M.mApply, WK.M.mMul, WK.M.mT, WK.M.mBetween, WK.M.mirrorRot

-- ---------------------------------------------------------------- the level's objects (WorldKit)
local creativePC, playTest, cls, isA = WK.pc, WK.playtest, WK.class, WK.isA
local owns = Core.owns   -- (whether this machine runs the level: the host, or Creative alone - Core's one answer)
local LIGHT_PATH = WK.LIGHT
local selection, getLoc, getRot, getScale, bounds, groupBox, localBounds = WK.selection, WK.getLoc, WK.getRot, WK.getScale, WK.bounds, WK.groupBox, WK.localBounds
local limitScale = WK.limitScale
-- The game's size limits: WorldKit keeps them unless this setting lifts them (its one writer: here, and on change in set).
WK.lift_limits(get("limits") == false)

-- ---------------------------------------------------------------- contact point
local ANCHORS = { { "Centre", 0, 0, 0 }, { "Bottom", 0, 0, -1 }, { "Top", 0, 0, 1 }, { "Front (+X)", 1, 0, 0 }, { "Back (-X)", -1, 0, 0 },
    { "Right (+Y)", 0, 1, 0 }, { "Left (-Y)", 0, -1, 0 } }
for _, z in ipairs({ -1, 1 }) do for _, x in ipairs({ 1, -1 }) do for _, y in ipairs({ -1, 1 }) do
    ANCHORS[#ANCHORS + 1] = { "Corner " .. (z < 0 and "bottom" or "top") .. "-" .. (x > 0 and "front" or "back") .. "-" .. (y < 0 and "left" or "right"), x, y, z }
end end end
ANCHORS[#ANCHORS + 1] = { "Custom %" }
-- the Copies page has its own point ("copies turn around / start from"), the other pages share the contact point
-- The page a computation or a click belongs to (nil: the chosen page); see "the window".
local pageNow
local function ak(k) if (pageNow or W.page()) == "Copies" then return "c" .. k end return k end
local function anchorFrac()
    for _, a in ipairs(ANCHORS) do
        if a[1] == get(ak("anchor")) and a[2] then return v3(a[2], a[3], a[4]) end
    end
    return v3(num(get(ak("ax"))) / 100, num(get(ak("ay"))) / 100, num(get(ak("az"))) / 100)
end
local function isCustom() return get(ak("anchor")) == "Custom %" end
local function anchorLocal(a)
    local mn, mx = localBounds(a)
    local c, h = vmul(vadd(mn, mx), 0.5), vmul(vsub(mx, mn), 0.5)
    return vadd(c, vmul3(h, anchorFrac())), c
end
local toWorld = WK.toWorld

-- ---------------------------------------------------------------- changing the level and undo (WorldKit)
local moveMany, moveActor, fullName, resolve = WK.moveMany, WK.move, WK.fullName, WK.resolve
local placeCopy = WK.copy
local undoBegin, undoEnd = WK.undo.begin, WK.undo.finish

-- ---------------------------------------------------------------- groups + object explorer (groups.lua)
local GR   -- (declared first: its undo step below refers to it)
local toolsBusy   -- (a tool of ours has the mouse: set further down, where the tools are)
GR = dofile(scripts .. "groups.lua")({ Kit = Kit, W = W, WK = WK, R = R, Core = Core, log = log, pictureOf = pictureOf, get = function(k) return SET[k] end,
    busy = function() return toolsBusy ~= nil and toolsBusy() end,
    icon = icon, dir = scripts:gsub("Scripts[\\/]$", ""),
    undoGroups = function(snap) WK.undo.add("groups", function() local before = snap(); return function() GR.restore(before) end end) end })
-- Groups travel inside the map as its optional map data (MAPDATA.md).
local MapKit = R.packages.MapKit
MapKit.module("anium.groups", { optional = true, save = function()
    local data = GR.record()
    if data then return 1, R.json.encode(data) end
end })
MapKit.on_load(function(records, _, info)
    local r = records["anium.groups"]
    GR.load(r and R.json.decode(r.data), info.layout_id)
end)

-- ---------------------------------------------------------------- state
local TOOLS = { "Brush", "Copies", "Mirror", "Curve", "Move & Turn", "Snap", "Align", "Colours", "Options" }
local S = {
    lock = false,
    brush = { models = {}, on = false, stroke = {}, last = nil },
    measure = { a = nil, b = nil },
    point = { on = false, at = nil },   -- (a point clicked in the level: Ring's centre, Mirror's plane)
}
local hint = nil   -- the line at the top telling what a click in the level does now
local MK = WK.newMarks()
local lastMarks = {}   -- the screen marks of the view (the frame step adds the gizmo's)
-- The window's controls of this build: the status line, the measure texts, and per page the
-- buttons whose result shows while the mouse is over them.
local view = { buttons = {}, live = {} }
local function status(text, r, g, b)
    if view.status and valid(view.status) then
        view.status:SetText(FText(text))
        view.status:SetVisibility(text == "" and 1 or 0)   -- (no message: no line)
        view.status:SetColorAndOpacity({ SpecifiedColor = { R = r or 0.7, G = g or 0.95, B = b or 0.7, A = 1 }, ColorUseRule = 0 })
    end
    log(text)
end
local function warn(text) status(text, 1, 0.65, 0.45) end
local K = W.K
-- An action is one undo step; a failure still closes the step, then reaches the runtime (its log
-- and the mods' failure notice, as every mod's).
local function act(name, fn, ...)
    undoBegin(name)
    R.finally(fn, undoEnd, ...)
    return true
end
local PG   -- the Curve page (pages.lua), loaded further down
local ALIGN   -- the Align page's actions, made further down (after the targets they use)
local GZ   -- gizmo for the tools' points (gizmo.lua), loaded further down
local gizmoHandles   -- (further down) the gizmo points of the pages shown

-- ---------------------------------------------------------------- the window (Witch It+ UIKit)
-- The Tools window: the page chosen at its top, and every page pulled out of it into a window of
-- its own (they work at the same time, each with its own settings' context).
local window   -- the Tools window
local pageOf   -- (below: the page a tool shows)
local ctxOf = setmetatable({}, { __mode = "k" })   -- a pulled-out page's window -> its context (set as it is built)
-- Shown: the Tools window, or a page out of it (an anchored one stays open when Tools closes).
local function shown() return window ~= nil and (window.shown() or #Kit.opened(window) > 0) end
local PAGES5   -- (the pages, below)
local tabOut, tabPull   -- (below: a tab of a page pulled out)
-- A page pulled out into a window of its own has its own context (user 11-20): its Copies mode and open tabs.
-- They are put in place for what it builds and does, then the main window's are back; outerMode: the main
-- window's Copies mode while that is so (what the window's shape is told by).
local outerMode
local function inCtx(ctx, fn, ...)
    if not ctx then return fn(...) end
    local mode, was, outer = SET.copyMode, PAGES5.context(ctx), outerMode
    outerMode = outer or mode
    if ctx.mode then SET.copyMode = ctx.mode end
    return R.finally(fn, function()
        if ctx.mode then ctx.mode = SET.copyMode end
        SET.copyMode, outerMode = mode, outer
        PAGES5.context(was)
    end, ...)
end
-- The window that is focused (user 11-21: a window never takes focus by itself; the marks, gizmo points and
-- previews in the world are its page's, none focused: none drawn), and its context (a pulled-out page's).
local function focusedWindow() local f = Kit.focused(); return f ~= nil and f.shown() and f or nil end
local function focusCtx() local f = focusedWindow(); return f and ctxOf[f] end
local function pages()
    local f = focusedWindow()
    if f == window then return { W.page() } end
    local ctx = f and ctxOf[f]
    return ctx and { inCtx(ctx, pageOf, ctx.tool) } or {}
end
local function active(t)
    if not shown() then return false end
    for _, p in ipairs(pages()) do if p == t then return true end end
    return false
end
-- Run fn as page t's (its contact point and settings; ctx: a pulled-out page's own context).
local function within(t, fn, ctx)
    return function(...)
        local was = pageNow
        pageNow = t
        return R.finally(inCtx, function() pageNow = was end, ctx, fn, ...)
    end
end
-- Built again a frame later (never inside the click of a control it removes); the mouse lock and
-- the frame step follow (state, further down).
local state
local shape, sel_now   -- (further down)
local function rebuild()
    stale = true
    R.next_frame(function()
        -- (the Tools window closed with pages anchored out of it: they are built again alone, in a fresh view)
        if not window.shown() then view = { buttons = {}, live = {} }; view.shape = shape(sel_now()) end
        window.refresh()
        state()
    end)
end
-- What the windows show of the selection and the tools' state changes in place (view.live: each
-- fn(sel) sets a text or a caption); they are built again only when what they are made of changes
-- (view.shape: the page, a selection or none, what the Curve page is made of).
local function refresh()
    if not shown() then return state() end
    local sel = sel_now()
    if shape(sel) ~= view.shape then return rebuild() end
    for _, fn in ipairs(view.live) do fn(sel) end
    state()
end
-- A text that follows: its widget, and how it reads from the selection.
local function follow(widget, text) view.live[#view.live + 1] = function(sel) widget:SetText(FText(text(sel))) end end
local function fracDigits(fmt) local d = fmt and fmt:match("%%%.(%d)f"); return tonumber(d) or 0 end
-- The page button the mouse is over (its result shows as yellow dots): told by WindowKit's hover.
local function hovered(b) return b ~= nil and b == S.over end

-- A page's builder: headings open sections in the page; controls go into the current one and
-- act as the page's (within). form: the redesigned window's look (labels in one column, the values
-- beside them, min and max in one row, a few choices as segments, the page's main action wide).
local function builder(t, body, notes, form, ctx)
    local P = { form = form }
    local outer = within
    local function within(page, fn) return outer(page, fn, ctx) end
    local cur = body
    local function number(parent, value, fmt, step, min, max, fn)
        local field = Kit.number(parent, { value = value, step = step, min = min, max = max, digits = fracDigits(fmt),
            on_change = fn and within(t, fn) })
        return field
    end
    -- (opts.folded: in the form, a section of seldom used settings shown folded at first)
    function P.heading(s, opts) cur = Kit.section(body, { label = s, folded = form and opts and opts.folded }) end
    function P.text(s, tip) return (Kit.text(cur, { text = s, tooltip = tip, wrap = false })) end
    function P.note(s) if notes then notes[#notes + 1] = s else Kit.text(cur, { text = s, note = true }) end end
    -- A colour picker (WindowKit's, in the player's preferred shape): fn(h, s, v) as it is dragged.
    function P.colour(h, s, v, fn) return PK.colour(cur, { h = h, s = s, v = v, on_change = within(t, fn) }) end
    -- (a second action: its own look - the page's main action alone is the game's purple button, P.primary)
    function P.button(label, fn) return Kit.action(cur, { label = label, on_click = fn and within(t, fn) }) end
    -- (Tools 5 builds its own controls: where they go now, and a function acting as the page's)
    function P.box() return cur end
    function P.wrap(fn) return within(t, fn) end
    -- buttons side by side: { {label, fn}, ... } -> their widgets
    function P.buttons(list)
        -- (a row that wraps, packed at the left: none cut at the window's edge - live VM2 11-20 Align's last was)
        local row, out = R.packages.UIKit.parts.native(cur, "WrapBox"), {}
        for i, e in ipairs(list) do
            out[i] = (Kit.action(row, { label = e[1], tooltip = e[3], on_click = e[2] and within(t, e[2]) }))
            out[i].Slot:SetPadding({ Left = 0, Top = 0, Right = 6, Bottom = 6 })
        end
        return out
    end
    function P.toggle(label, value, fn)
        if form then return Kit.fill((Kit.toggle(Kit.row(cur, ""), { label = label, value = value, on_change = within(t, fn) }))) end
        return (Kit.toggle(cur, { label = label, value = value, on_change = within(t, fn) }))
    end
    -- a setting of two ways: in the form two segments (label: the row's, off / on: each way's),
    -- else a switch whose caption says the way it is
    function P.switch(key, label, off, on, long)
        local function change(v) set(key, v); refresh() end
        if form then
            return Kit.segments(Kit.row(cur, label), { options = { { label = off, value = false }, { label = on, value = true } },
                value = get(key) == true, on_change = within(t, change) })
        end
        return P.toggle(long(get(key) == true), get(key), change)
    end
    -- three numbers of one kind (form: one row, else cells with their own labels): { {key, label}, ... }
    function P.numTriple(label, list, fmt, step, min, max)
        if not form then
            local cells = {}
            for i, e in ipairs(list) do cells[i] = { e[2], num(get(e[1])), function(v) set(e[1], v) end } end
            return P.cells(cells, fmt, step, min, max)
        end
        local cell = Kit.row(cur, label)
        for _, e in ipairs(list) do
            Kit.fill(number(cell, num(get(e[1])), fmt, step, min, max, function(v) set(e[1], v) end):GetParent())
        end
    end
    -- the models a page works with, as their pictures (form)
    if form then
        function P.models(list)
            if #list == 0 then return end
            local row = Kit.flow(Kit.row(cur, "Uses"))
            for i = 1, math.min(#list, 6) do GR.picture(row, list[i].cname, 44) end
            if #list > 6 then Kit.text(row, { text = "+" .. (#list - 6), wrap = false }) end
        end
    end
    -- the page's main action
    -- (label: a text, or fn(sel) -> the text, which then follows)
    function P.primary(label, fn)
        -- (the page's main action: its own bright look, WindowKit's main - the one such button on a page)
        local widget, set = Kit.main(form and Kit.flow(cur) or cur, { label = "", on_click = fn and within(t, fn) })
        local function show(sel) set(true, type(label) == "function" and label(sel) or label) end
        show(sel_now())
        if type(label) == "function" then view.live[#view.live + 1] = show end
        return widget
    end
    -- a switch for a setting
    function P.setting(key, label) return P.toggle(label, get(key), function(on) set(key, on) end) end
    function P.choice(label, options, value, fn)
        -- (an option: its text, or {label, value} where the shown text is shorter than the value)
        local list, short = {}, #options <= 4
        for i, o in ipairs(options) do
            list[i] = type(o) == "table" and o or { label = o, value = o }
            if #list[i].label > 12 then short = false end
        end
        -- (no label: the segments take the whole width)
        if form and short then return Kit.segments(label and Kit.row(cur, label) or cur, { options = list, value = value, on_change = within(t, fn) }) end
        if form then return Kit.choice(Kit.row(cur, label), { options = list, value = value, on_change = within(t, fn) }) end
        return Kit.choice(cur, { label = label, options = list, value = value, on_change = within(t, fn) })
    end
    -- a number setting: its label at the left, the field at the right; after(value) once it changed
    function P.numRow(key, label, fmt, step, min, max, after)
        if form then
            local field = number(Kit.row(cur, label), num(get(key)), fmt, step, min, max, function(v) set(key, v); if after then after(v) end end)
            Kit.fill(field:GetParent())
            return field
        end
        local row = Kit.flow(cur)
        Kit.fill(Kit.text(row, { text = label, wrap = false }))
        local field = number(row, num(get(key)), fmt, step, min, max, function(v) set(key, v); if after then after(v) end end)
        Kit.fill(field:GetParent())
        return field
    end
    -- numbers in cells side by side, their labels above: { {label, value, fn}, ... } -> fields and setters
    function P.cells(list, fmt, step, min, max)
        local row, fields = Kit.flow(cur), {}
        for i, e in ipairs(list) do
            local cell = Kit.fill((Kit.section(row, {})))
            Kit.text(cell, { text = e[1], wrap = false })
            fields[i] = number(cell, e[2], fmt, step, min, max, e[3])
        end
        return fields
    end
    -- an object's picture (the explorer's) beside a button
    function P.picture(cname, label, fn)
        local row = Kit.flow(cur)
        GR.picture(row, cname, 40)
        Kit.fill((Kit.button(row, { label = label, on_click = within(t, fn) })))
    end
    function P.numPair(k1, l1, k2, l2, fmt, step, min, max)
        if form then
            -- (a range: "X min" / "X max", or "X from" / "X to", in one row)
            local both, to = l1:match("^(.-) min$"), " max"
            if not both then both, to = l1:match("^(.-) from$"), " to" end
            if both and l2 == both .. to then
                local cell = Kit.row(cur, both)
                Kit.fill(number(cell, num(get(k1)), fmt, step, min, max, function(v) set(k1, v) end):GetParent())
                Kit.text(cell, { text = " - ", wrap = false })
                Kit.fill(number(cell, num(get(k2)), fmt, step, min, max, function(v) set(k2, v) end):GetParent())
            else
                P.numRow(k1, l1, fmt, step, min, max)
                P.numRow(k2, l2, fmt, step, min, max)
            end
            return
        end
        P.cells({ { l1, num(get(k1)), function(v) set(k1, v) end }, { l2, num(get(k2)), function(v) set(k2, v) end } }, fmt, step, min, max)
    end
    return P
end

-- The contact point section (the Copies page has its own point).
local function anchorSection(P, title)
    P.heading(title or "Contact point")
    -- (picked on the object: its 26 dots; the pink one dragged freely, sticking to them)
    local key = ak("anchor")
    -- (the value on one line; how to pick it on hover: no instructions in the window, user 11-20)
    local function text() return "Point: " .. get(key) end
    follow(P.text(text(), "The point of the object that touches where you click. Pick it on the object in the level: click one of its dots, or drag the pink one (it sticks to the dots; Shift: free)."), text)
end
local function wholeToggle(P)
    P.switch("whole", "Acts on", "Each", "As one",
        function(on) return on and "Acts on: the selection as ONE piece" or "Acts on: each object on its own" end)
end

-- World Properties' four colours: each one's name, field, setter and the game's colour button, one row
-- each (audit 11-20: four parallel lists tied by their order).
local WORLD = {
    { name = "Fog colour", prop = "FogColor", fn = "ChangeFogColorServer", button = "ShowcaseFogColorButton" },
    { name = "Fog light colour", prop = "FogLightColor", fn = "ChangeFogLightColorServer", button = "ShowcaseFogLightColorButton" },
    { name = "Sun colour", prop = "DirectionalLightColor", fn = "ChangeDirectionLightColorServer", button = "ShowcaseDirectionalColorButton" },
    { name = "Sky colour", prop = "SkyLightColor", fn = "ChangeSkyLightColorServer", button = "ShowcaseSkyColorButton" },
}

-- Planning, shared by previews and actions (plan.lua).
local PL = dofile(scripts .. "plan.lua"){ R = R, Kit = Kit, scripts = scripts, W = W, WK = WK, log = log, valid = valid, addrOf = addrOf, rnd = rnd, nameOf = nameOf, num = num, get = get, set = set, v3 = v3, vcopy = vcopy, vadd = vadd, vsub = vsub, vmul = vmul, vmul3 = vmul3, vcross = vcross, vlen = vlen, vnorm = vnorm, mFromRot = mFromRot, mToRot = mToRot, mApply = mApply, mMul = mMul, mT = mT, mBetween = mBetween, mirrorRot = mirrorRot, creativePC = creativePC, owns = owns, cls = cls, selection = selection, getLoc = getLoc, getRot = getRot, getScale = getScale, bounds = bounds, groupBox = groupBox, limitScale = limitScale, anchorFrac = anchorFrac, anchorLocal = anchorLocal, toWorld = toWorld, moveMany = moveMany, moveActor = moveActor, fullName = fullName, resolve = resolve, placeCopy = placeCopy, undoBegin = undoBegin, undoEnd = undoEnd, GR = GR, S = S, status = status, warn = warn, K = K, act = act, rebuild = rebuild, dirty = function() stale = true end }
PG, GZ, ALIGN = PL.PG, PL.GZ, PL.ALIGN
-- Every object sized with the game's scale tools (scaling.lua), the hitbox view (hitboxes.lua: its lines are WorldKit
-- marks, in the level as the tools' are), a playtest's physics pause and props kept into the map (playtools.lua).
dofile(scripts .. "scaling.lua")(R, GR.together)
dofile(scripts .. "hitboxes.lua"){ R = R, WK = WK, W = W, log = log }
dofile(scripts .. "playtools.lua"){ R = R, Core = Core, WK = WK, W = W, log = log }
-- ---------------------------------------------------------------- the pages
-- Each page builds its controls with a builder (P); clicks and changes act at once, as the page's.
sel_now = function() return creativePC() and selection(creativePC()) or {} end
-- The pages: name -> { build(P, pc, sel, lights, B), marks(m, pc, sel, B), handles(add, pc, sel) },
-- each optional. B: the page's buttons whose result shows while the mouse is over them. Every page
-- registers here (the extra pages of pages.lua too, and other mods through the package's page()).
local PAGES = {}
local function on(name) PAGES[name] = PAGES[name] or {}; return PAGES[name] end
local function buildPage(t, P, pc, sel, lights)
    local B = {}
    view.buttons[t] = B
    local p = PAGES[t]
    if p and p.build then p.build(P, pc, sel, lights, B) end
end
on("Colours").build = function(P)
    local place = S.colourPlace
    S.colourSync = nil
    if not place then return end
    local c = place.get()
    if not c then return end
    local st = place.strength
    -- a colour of the game -> the picker's hue, saturation and brightness (with a strength: its shade, its size apart)
    local function read(col)
        local mx = st and math.max(col.R, col.G, col.B, 1e-6) or 1
        local h, s, v = PK.hsv(math.max(col.R, 0) / mx, math.max(col.G, 0) / mx, math.max(col.B, 0) / mx)
        if st then v = math.max(0, math.min(st.max, vlen(v3(col.R, col.G, col.B)))) / st.max end
        return h, s, v
    end
    local h, s, v = read(c)
    local field, setPicker
    local hh, ss, vv = h, s, v
    local last = { R = c.R, G = c.G, B = c.B }   -- (the colour as the picker last saw or set it)
    local function apply()
        local r, g, b = PK.rgb(hh % 360, math.max(0, math.min(1, ss)), st and 1 or vv)
        if st then
            local k = math.max(0, field:GetValue() / st.scale)
            local n = math.max(math.sqrt(r * r + g * g + b * b), 1e-6)
            r, g, b = r / n * k, g / n * k, b / n * k
        end
        last = { R = r, G = g, B = b }
        act("colour", function() place.set({ R = r, G = g, B = b }) end)
    end
    local function shown(nv) return tonumber(string.format(st.fmt, nv * st.max * st.scale)) end
    _, setPicker = P.colour(h, s, v, function(nh, ns, nv)
        hh, ss, vv = nh, ns, nv
        if field then field:SetValue(shown(nv)) end
        apply()
    end)
    if st then field = P.cells({ { st.label, shown(v), function() apply() end } }, st.fmt, st.step)[1] end
    -- The colour changed in the game (its own swatches, user 11-20: the picker did not follow): shown.
    S.colourSync = function()
        local now = place.get()
        if not now or math.abs(now.R - last.R) + math.abs(now.G - last.G) + math.abs(now.B - last.B) < 1e-4 then return end
        last = { R = now.R, G = now.G, B = now.B }
        hh, ss, vv = read(now)
        if setPicker then setPicker(hh, ss, vv) end
        if field then field:SetValue(shown(vv)) end
    end
end

-- The window: the chosen page at its top, then each page as a section (a page pulled out works on
-- in its own window).

-- (the page changed - another tool, or Copies' mode: the tools start afresh)
local function choose()
    W.brush(false); W.point(false)   -- (another page: no tool stays armed for the one left)
    PG.reset()
    lastMarks = {}; MK:set({})
    rebuild()
end
-- What the tool works on, in one line.
-- Tools 3: fewer tools and buttons for the same work. One sample (the brush's and the replace
-- model) taken in the context line; Copies with modes (row, circle, mirror, curve); Arrange (drop
-- to a surface, align, spread, match); Exact (values and steps, no step buttons: the fields step
-- with the wheel); the brush takes the mouse itself. The marks and the gizmo follow the old page
-- each tool stands for.
local TOOLS3 = {
    { name = "Brush", icon = "brush", page = "Brush" },
    { name = "Copies", icon = "copies" },
    { name = "Arrange", icon = "align", page = "Snap" },
}
-- The tools as the player picks them (user 11-20: one tile per tool, all in sight, in three groups - not
-- Copies' modes in a drop-down and Arrange's in tabs): each tile is a tool (TOOLS3) with its mode or part.
local TILES = {
    { label = "Brush", icon = "brush", tool = "Brush", tip = "Paint the sample onto surfaces" },
    { label = "Array", icon = "copies", tool = "Copies", modes = { example = true, numbers = true }, mode = "example", gap = true,
        tip = "Copies in a row: like your own copy, or by numbers" },
    { label = "Circle", icon = "turn", tool = "Copies", mode = "circle", tip = "Copies round a centre" },
    { label = "Spiral", icon = "spiral", tool = "Copies", mode = "spiral", tip = "A circle that rises and widens" },
    { label = "Path", icon = "curve", tool = "Copies", mode = "line", tip = "Copies along a line through points" },
    { label = "Mirror", icon = "mirror", tool = "Copies", mode = "mirror", tip = "A mirrored copy" },
    { label = "Drop", icon = "place", tool = "Arrange", part = "Drop", gap = true, tip = "Drop the selection onto a surface" },
    { label = "Align", icon = "align", tool = "Arrange", part = "Line up", tip = "Line the selection up" },
    { label = "Match", icon = "match", tool = "Arrange", part = "Tidy", tip = "Same turn or size as the first" },
}
local function copyPage()
    if get("copyMode") == "mirror" then return "Mirror" end
    return get("copyMode") == "line" and PG.CURVE or "Copies"
end
function pageOf(tool) return tool.page or copyPage() end
local function toolNow()
    for _, x in ipairs(TOOLS3) do if x.name == get("tool") then return x end end
    return TOOLS3[1]
end
-- The page shown: the chosen tool's (and Copies' mode's) - derived, never kept (audit 11-20: the tool
-- was kept twice, and a build overwrote the saved one).
W.page = function() return pageOf(toolNow()) end
local function choose3(tool)
    set("tool", tool.name)
    choose()
end
local function takeSample()
    local picked = PL.pickModels(creativePC())
    if #picked == 0 then return warn("select objects, or an object in the palette, first") end
    S.brush.models = picked
    rebuild()
end
-- The point clicked in the level (Ring's centre, Mirror's plane): set it by a click, shown in pink.
local function pointRow(P)
    local function text() return S.point.on and "Clicking..." or (S.point.at and "Repick" or "Pick point") end
    local _, set = P.button(text(), function()
        W.point(not S.point.on); WK.takePress("point"); refresh()
    end)
    view.live[#view.live + 1] = function() set(false, text()) end
end
-- A value onto the nearest whole step (0: as it is).
local function snapv(v, step) if not step or step <= 0 then return v end return math.floor(v / step + 0.5) * step end
-- The pages (pages5.lua).
PAGES5 = dofile(scripts .. "pages5.lua"){ tabOut = function(...) return tabOut(...) end, tabPull = function(...) return tabPull(...) end, R = R, Kit = Kit, scripts = scripts, icon = icon, W = W, num = num, touch = touch, get = get, set = set, v3 = v3, creativePC = creativePC, getLoc = getLoc, getRot = getRot, ANCHORS = ANCHORS, anchorFrac = anchorFrac, moveActor = moveActor, GR = GR, S = S, act = act, PG = PG, ALIGN = ALIGN, rebuild = rebuild, sel_now = sel_now, refresh = refresh, copyPlan = PL.copyPlan, mirrorPlan = PL.mirrorPlan, runPlanGroup = PL.runPlanGroup, DROP = PL.DROP, snapSel = PL.snapSel, pickModels = PL.pickModels, replaceSel = PL.replaceSel, on = on, buildPage = buildPage, choose = choose, pointRow = pointRow, snapv = snapv, view = function() return view end }
local SAMPLED = { Brush = true, ["Curve"] = true }   -- (the pages that use the sample)
local GIZMO_TOOLS = { Brush = true, Snap = true }   -- (pages with gizmo points even with nothing selected yet)
-- What a window is made of (built again when it changes; the rest follows in place: refresh).
-- (the page and whether anything is selected: the lights and the gizmo's points were parts of it for the
-- Colours page and the Gizmo section, both out of the window now - a light or a gizmo point coming in
-- rebuilt it for nothing, 11-20)
shape = function(sel)
    local was = SET.copyMode
    if outerMode then SET.copyMode = outerMode end   -- (the main window's page, also when a pulled-out one acts)
    local page = W.page()
    SET.copyMode = was
    return table.concat({ page, tostring(#sel > 0), PG.shape(), tostring(S.snapGoal ~= nil) }, "|")
end
-- Is the tile lit: its tool, mode or part is the page the main window shows.
local function tileLit(x)
    local tool = toolNow()
    return x.tool == tool.name and (x.tool == "Brush" or (x.modes and x.modes[get("copyMode")]) or x.mode == get("copyMode")
        or (x.part ~= nil and x.part == PAGES5.part("Arrange"))) and true or false
end
local function lightsOf(sel)
    local lights = {}
    for _, a in ipairs(sel) do if isA(a, LIGHT_PATH) then lights[#lights + 1] = a end end
    return lights
end
-- One page of a window (the main window's, or a pulled-out one's with its ctx): the top line - the sample,
-- the tool's main action, undo - and the page. Returns the notes (the help's) and the page.
local function drawPage(main, tool, ctx, pc, sel, lights)
    local notes, t = {}, nil
    local n0, before = #view.live, {}
    for k, list in pairs(view.buttons) do before[k] = list end
    inCtx(ctx, function()
        local line = Kit.flow(main)
        line.Slot:SetPadding({ Left = 0, Top = 0, Right = 0, Bottom = 8 })
        -- (the tool's main action goes in the top line; the sample name fills remaining space and wraps so
        -- long prop names never push Sample / Create / Undo off the right edge of the window)
        if SAMPLED[pageOf(tool)] then
            local m = S.brush.models[1]
            if m then GR.picture(line, m.cname, 40) end
            local label = Kit.fill(Kit.text(line, { text = m and (" " .. GR.pretty(m.cname) .. (#S.brush.models > 1 and (" +" .. (#S.brush.models - 1)) or "") .. " ") or " No sample ", wrap = true }))
            label.Slot:SetVerticalAlignment(2)
            local sampleBtn = Kit.action(line, { label = "Sample", tooltip = "Take the selected objects (or the palette's) as the sample", on_click = takeSample })
            sampleBtn.Slot:SetVerticalAlignment(2)
        end
        local heads = Kit.flow(line)
        heads.Slot:SetVerticalAlignment(2)
        if not SAMPLED[pageOf(tool)] then Kit.fill(Kit.text(line, { text = "", wrap = false })) end
        local function undoTip() return WK.undo.top() and ("Undo: " .. WK.undo.top() .. "  " .. K("undo")) or "Nothing to undo" end
        local undoIcon = Kit.icon(line, { image = icon("undo"), size = 26, tooltip = undoTip(),
            on_click = function() act("undo", PL.undoLast, creativePC()); refresh() end })
        undoIcon.Slot:SetVerticalAlignment(2)
        view.live[#view.live + 1] = function() undoIcon:SetToolTipText(FText(undoTip())) end
        -- (no heading of its own: the rail's lit icon names the tool)
        local body = Kit.section(main, {})
        t = pageOf(tool)
        pageNow = t
        -- (a pulled-out page has buttons of its own: the main window's previews stay with its)
        local B = ctx and {} or view.buttons[t] or {}
        if not ctx then view.buttons[t] = B end
        PAGES5[tool.name](builder(t, body, notes, true, ctx), pc, sel, lights, B, builder(t, heads, notes, false, ctx))
        -- (the page's buttons with a preview tell when the mouse comes over them and leaves)
        local function watch(list)
            for _, b in pairs(list) do
                if type(b) == "table" and not b.IsHovered then watch(b)
                else Kit.on_hover(b, function(on)
                    if on then S.over = b elseif S.over == b then S.over = nil end
                    touch()
                end) end
            end
        end
        if ctx then
            watch(B)
            for k, list in pairs(view.buttons) do if before[k] ~= list then watch(list) end end
        else
            for _, list in pairs(view.buttons) do watch(list) end
        end
        pageNow = nil
    end)
    -- (what follows in place, in the page's own context)
    if ctx then
        for i = n0 + 1, #view.live do
            local fn = view.live[i]
            view.live[i] = function(sel) inCtx(ctx, fn, sel) end
        end
    end
    return notes, t
end
-- A page pulled out of the Tools window (user 11-20: a tile or a tab, by its key "tile:Label" or
-- "tab:Label:strip:Name"): its title, its content and its own context, made from the key alone so
-- that it comes back after a restart.
local function pageSpec(key)
    local kind, label, strip, name = key:match("^(%a+):([^:]+):?([^:]*):?(.*)$")
    local x
    for _, e in ipairs(TILES) do if e.label == label then x = e end end
    if not x or (kind == "tab") ~= (name ~= "") then return end
    local tool
    for _, e in ipairs(TOOLS3) do if e.name == x.tool then tool = e end end
    local ctx = { tool = tool, label = label, tabs = {}, hide = kind == "tab" }
    ctx.mode = x.modes and (x.modes[get("copyMode")] and get("copyMode") or x.mode) or x.mode
    if x.part then ctx.tabs.Arrange = x.part end
    if kind == "tab" then
        ctx.tabs[strip] = name
        if strip == "Array" then ctx.mode = name == "Numbers" and "numbers" or "example"
        elseif strip == "Copies" then ctx.mode = "numbers" end
    end
    return kind == "tab" and (label .. " · " .. name) or label, function(box, win)
        if win then ctxOf[win] = ctx end   -- (the focus finds the page's context by its window)
        local pc = creativePC()
        local sel = selection(pc)
        drawPage(Kit.section(box, {}), tool, ctx, pc, sel, lightsOf(sel))
    end
end
-- Brought out under the mouse; or, where it stood apart before, opened again as the window is built.
local function pullKey(key, mouse)
    local title, build = pageSpec(key)
    if not title then return end
    if mouse then Kit.pull_page(window, key, title, build, rebuild, mouse)
    elseif not Kit.out(window, key) then Kit.pullout(window, key, title, build, rebuild).open() end
end
-- The tile of a window's page: that of the page it shows now.
local function tileLabel(ctx)
    if ctx then return ctx.label end
    for _, x in ipairs(TILES) do if tileLit(x) then return x.label end end
end
function tabOut(ctx, strip, name) return Kit.out(window, "tab:" .. tostring(tileLabel(ctx)) .. ":" .. strip .. ":" .. name) end
function tabPull(ctx, strip, name, mouse)
    if not window.locked then pullKey("tab:" .. tostring(tileLabel(ctx)) .. ":" .. strip .. ":" .. name, mouse) end
end
-- The Explorer icon: at the right of the window's bottom bar (the tile column stays light, user 11-21).
local function foot3(bar)
    local _, lit = Kit.icon(bar, { image = icon("groups"), size = 30, tooltip = "Groups and objects " .. K("explorer"), active = GR.explorerOn(),
        on_click = function() GR.toggleExplorer(); refresh() end })
    view.live[#view.live + 1] = function() lit(GR.explorerOn()) end
end
local function build3(box)
    view = { buttons = {}, live = {} }
    local pc = creativePC()
    local sel = selection(pc)
    local lights = lightsOf(sel)
    local tool = toolNow()
    for _, key in ipairs(Kit.outs(window)) do pullKey(key) end
    local split = Kit.flow(box)
    local rail = Kit.section(split, {})
    for _, x in ipairs(TILES) do
        local on, key = tileLit(x), "tile:" .. x.label
        local out = Kit.out(window, key)
        local function click()
            if out then return out.raise() end
            if on then return end
            if x.mode and not (x.modes and x.modes[get("copyMode")]) then set("copyMode", x.mode) end
            if x.part then PAGES5.part("Arrange", x.part) end
            for _, t in ipairs(TOOLS3) do if t.name == x.tool then choose3(t) end end
        end
        -- (pulled out: its page in a window of its own, the tile stays faint; a locked window gives none out)
        Kit.tile(rail, { label = x.label, image = icon(x.icon), tooltip = x.label .. " - " .. x.tip, active = on, apart = out ~= nil, on_click = click,
            on_pull = function(mouse) if window.locked or out then click() else pullKey(key, mouse) end end
        }).Slot:SetPadding({ Left = 0, Top = x.gap and 10 or 0, Right = 0, Bottom = 4 })
    end
    local main = Kit.fill((Kit.section(split, {})))
    main.Slot:SetPadding({ Left = 8, Top = 0, Right = 0, Bottom = 0 })
    local notes, t = drawPage(main, tool, nil, pc, sel, lights)
    -- (the gizmo's settings: its own panel at the bottom left while its points show, user 11-20)
    local gizmo = #gizmoHandles(pc, sel) > 0 or GIZMO_TOOLS[t] ~= nil
    -- (the status line wraps at the window's edge: a report as "Copies: 7 made and grouped - one click selects them
    -- all" was cut off there, live VM2 22.11, TODO 319)
    view.status = Kit.text(main, { text = "" })
    if gizmo then notes[#notes + 1] = "Gizmo: drag its arrows, rings or middle dot in the level; click a grey dot to pick that point." end
    notes[#notes + 1] = K("tools_panel") .. " Tools window. Numbers: drag sideways, click to type, or turn the wheel over them."
    notes[#notes + 1] = "Hold " .. K("single_pick") .. ": a click picks just one object of a group. Hold " .. K("frame_select") .. " and drag in the level: everything in the frame is selected (" .. K("frame_add") .. " held too: added). " .. K("go_to") .. " goes to the selection. "
        .. K("group") .. " group, " .. K("ungroup") .. " ungroup."
    notes[#notes + 1] = R.key_label("anium.hitboxes") .. " shows hitboxes, then meshes. In a playtest: " .. R.key_label("anium.physics")
        .. " pauses physics, " .. R.key_label("anium.pose") .. " keeps the prop you are into the map."
    window.help(table.concat(notes, "\n"))
    view.shape = shape(sel)
    state()
end
window = Kit.window{ id = "WitchItUI tools", icon = "Tools", tint = { R = 0.04, G = 0.03, B = 0.063 },
    width = 760, scale = 0.56,   -- (the prototype's width, user 11-20: at 540 the tabs and fields were cut)
    fold_down = true, focus = true, anchor = false, foot = foot3,   -- (no anchor: nothing closes it but itself - user 11-21)
    on_focus = function() touch() end, focus_on_touch = function() return get("focusOnTouch") == true end,   -- (user 11-21: the frame's fold down and focus; its page's marks)
    available = function() local s = Core.session(); return s.mode == "creative" and not s.is_playtest end,
    build = build3,
    on_close = function()
        W.brush(false)
        PG.reset()
        rebuild()
    end }

-- Colours where colours are edited (TODO 48, 50; user 11-20): every colour place announced (UIKit's
-- U.colour_place: this mod's own below - the light tab's colour and World Properties' four - and other
-- mods', a map marker's) gets a small drop button by it, which opens this window for that one colour,
-- named for it, beside the panel it stands in and in that panel's look.
do   -- (the colour panel: its own locals)
local HBOX, BORDER = StaticFindObject("/Script/UMG.HorizontalBox"), StaticFindObject("/Script/UMG.Border")
local VBOX, USERWIDGET = StaticFindObject("/Script/UMG.VerticalBox"), StaticFindObject("/Script/UMG.UserWidget")
-- (up through the widgets a widget is made of, to the screen)
local function up(w)
    local p = R.valid(w:GetParent())
    if p then return p end
    local tree = R.valid(w:GetOuter())
    local owner = tree and R.valid(tree:GetOuter())
    if owner and owner:IsA(USERWIDGET) then return owner end
end
-- Shown: it and every widget around it visible.
local function visible(w)
    for _ = 1, 80 do
        if not w then return true end
        if not w:IsVisible() then return false end
        w = up(w)
    end
    return true
end
-- The game's edit panel a colour stands in: what lies on the edit UI's canvas around it (the first
-- canvas up from the colour; live 11-20: UiSwitcher on CanvasPanel_31, its frame EditBorder - by a name
-- "OuterBorder" nothing was found) and the frame nearest that, whose look the colour panel takes.
local CANVAS = StaticFindObject("/Script/UMG.CanvasPanel")
local function frameOf(w)
    local p, prev, look = w, nil, nil
    while p do
        if p:IsA(CANVAS) then return prev, look end
        -- (only a border that draws: live 11-20 EditBorder and OuterBorder draw nothing, Border_0 draws the
        -- game's frame picture T_UIFrame)
        if p:IsA(BORDER) and p.Background.DrawAs ~= 0 then look = p end
        prev, p = p, up(p)
    end
end
-- The colour panel (user 11-20: as the game's own window, an extension of its panel to the right, not a
-- window of ours): a frame of the same look as the edit panel's, on the same canvas, right of it at its
-- top, so it shows, hides and goes with the game's edit UI. One at a time.
local colour = { frame = nil, place = nil }
local function colourShown() return colour.frame ~= nil and valid(colour.frame) end
local function closeColour()
    if colourShown() then colour.frame:RemoveFromParent() end
    colour.frame, colour.place, S.colourPlace = nil, nil, nil
end
-- Its colour no longer shown (the game's panel folded, its mode or tab switched, the panel built anew) closes
-- it: checked when the game changes its edit UI (the next frame, laid out), never each frame (user 11-20).
local function followPanel()
    if not colourShown() then return end
    local place = colour.place
    if not (place and valid(place.widget) and visible(place.widget)) then closeColour() end
end
for _, fn in ipairs({ "Minimize", "Maximize", "UpdateByPlayMode", "UpdateNonCollapsedUI" }) do
    R.post("/Game/Blueprints/Gamemodes/CreativeMode/PlacementAndEditUI/WB_PlaceAndEditUI.WB_PlaceAndEditUI_C:" .. fn,
        function() R.next_frame(followPanel) end)
end
-- Its colour changed in the game (the mod whose colour it is tells: U.colour_changed): shown at once.
R.packages.UIKit.on_colour_change(function(widget)
    -- (by address: each time the engine hands a new object for the same widget)
    if colourShown() and colour.place and valid(colour.place.widget) and valid(widget)
        and colour.place.widget:GetAddress() == widget:GetAddress() and S.colourSync then S.colourSync() end
end)
local function openColour(place)
    local edit, look = frameOf(place.widget)
    local canvas = edit and look and R.valid(edit:GetParent())
    if not canvas then
        -- (not found: what the colour stands in, to the log; live 11-20 the drop opened nothing)
        local names, p = {}, place.widget
        while p and #names < 40 do names[#names + 1] = p:GetFName():ToString() .. ":" .. p:GetClass():GetFName():ToString(); p = up(p) end
        log("colour panel: no edit frame around " .. table.concat(names, " < "))
        return
    end
    local tree = canvas:GetOuter()
    local frame = StaticConstructObject(BORDER, tree)
    frame:SetBrush(look.Background); frame:SetBrushColor(look.BrushColor)
    local slot = canvas:AddChildToCanvas(frame)
    local es = edit.Slot
    slot:SetAnchors(es:GetAnchors()); slot:SetAlignment(es:GetAlignment()); slot:SetAutoSize(true)
    edit:ForceLayoutPrepass()
    local at = es:GetPosition()
    local width = es:GetAutoSize() and edit:GetDesiredSize().X or es:GetSize().X
    slot:SetPosition({ X = at.X + width + 8, Y = at.Y })
    -- (room around the content as in the game's panels - the frame's own padding held it tight - and one
    -- width, the picker's, user 11-20)
    frame:SetPadding({ Left = 24, Top = 16, Right = 24, Bottom = 24 })
    local width = StaticConstructObject(StaticFindObject("/Script/UMG.SizeBox"), tree)
    width:SetWidthOverride(PK.WIDTH)
    frame:SetContent(width)
    local box = StaticConstructObject(VBOX, tree)
    width:SetContent(box)
    colour.frame, colour.place, S.colourPlace = frame, place, place
    R.packages.UIKit.text(box, { text = place.title, heading = true, wrap = false })
    pageNow = "Colours"
    buildPage("Colours", builder("Colours", box, {}, true))
    width:SetWidthOverride(PK.WIDTH)   -- (the picker's widest row, measured as it was built)
    pageNow = nil
end
-- (a press on it is its own, never a click in the level)
WK.blockWorld(function() return colourShown() and R.packages.UIKit.under(colour.frame, true) end)
local colourButtons = {}   -- a colour's row (address) -> our button in it
-- (the game's colour square sits in a SizeBox, which holds one child: the button goes into the row
-- around it, live 11-20: put into the SizeBox it never showed)
R.packages.UIKit.on_colour_place(function(place)
    local box = place.widget:GetParent()
    while box and valid(box) and not box:IsA(HBOX) do box = box:GetParent() end
    if not (box and valid(box)) then return end
    local had = colourButtons[box:GetAddress()]
    if had and valid(had) then return end   -- (once per row)
    colourButtons[box:GetAddress()] = Kit.icon(box, { image = icon("colours"), size = 22, tooltip = "Any colour",
        on_click = function()
            -- (its own drop again: it closes; another colour: it opens for that one)
            local again = colourShown() and colour.place == place
            closeColour()
            if not again then openColour(place) end
        end })
end)
-- The panel is about the selection's colour: another selection closes it.
WK.on_selection(closeColour)
local function lightsNow()
    local out = {}
    for _, a in ipairs(sel_now()) do if isA(a, LIGHT_PATH) then out[#out + 1] = a end end
    return out
end
local EDITUI = "/Game/Blueprints/Gamemodes/CreativeMode/PlacementAndEditUI/Tabs/"
-- (the game's own light tab only: a marker's panel is made of a copy of it and announces its own colour)
R.post(EDITUI .. "WB_LightColorTab.WB_LightColorTab_C:UpdateShowcaseColorButton", function(tab)
    local b = R.valid(tab.ShowcaseColorButton)
    if not b or tab:GetFName():ToString() ~= "WB_LightColorTab" then return end
    R.packages.UIKit.colour_changed(b)   -- (the game shows the light's colour anew)
    R.packages.UIKit.colour_place({ widget = b, title = "Light colour",
        strength = { max = 5, label = "Brightness (0-5)", scale = 1, fmt = "%.2f", step = 0.25 },
        get = function() local l = lightsNow()[1]; if l then local c = l.Color; return { R = c.X, G = c.Y, B = c.Z } end end,
        set = function(c)
            local pc = creativePC()
            for _, l in ipairs(lightsNow()) do pc:ChangeLightColorServer(v3(c.R, c.G, c.B), l) end
            -- (the game's own square shows the new colour: it is drawn anew only when the game changes it -
            -- user 11-20, the cauldron's followed, the lamp's and the world's did not)
            R.next_frame(function() if R.valid(tab) then tab:UpdateShowcaseColorButton() end end)
        end })
end)
R.post(EDITUI .. "WB_WorldProperties.WB_WorldProperties_C:UpdateShowcaseColorButton", function(w)
    for _, row in ipairs(WORLD) do
        local name = row.button
        local b = R.valid(w[name])
        if b then R.packages.UIKit.colour_changed(b) end
        if b then R.packages.UIKit.colour_place({ widget = b, title = row.name,
            strength = { max = 2, label = "Strength (%)", scale = 100, fmt = "%.0f", step = 5 },
            get = function() local wp = PL.worldProps(creativePC()); if wp then local c = wp[row.prop]; return { R = c.X, G = c.Y, B = c.Z } end return { R = 1, G = 1, B = 1 } end,
            set = function(c)
                local pc = creativePC(); pc[row.fn](pc, v3(c.R, c.G, c.B), PL.worldProps(pc, true))
                R.next_frame(function() if R.valid(w) then w:UpdateShowcaseColorButton() end end)
            end }) end
    end
end)
end

-- The mod's options (Settings > Mods).
R.options(function(rows, U)
    local function check(key, label, tooltip)
        return (U.checkbox(rows, { label = label, tooltip = tooltip, value = get(key), on_change = function(on) set(key, on) end }))
    end
    local function number(key, label, lo, hi, step, tooltip)
        return (U.slider(rows, { label = label, tooltip = tooltip, min = lo, max = hi, step = step, kind = step >= 1 and "int" or nil,
            value = num(get(key)), on_commit = function(v) set(key, v) end }))
    end
    local list = {
        number("markSize", "Marker size", 2, 40, 1, "Screen dots of the tools, in pixels."),
        check("limits", "Game size limits", "Sizes stay inside what the game allows."),
        check("groupSelect", "Click selects group", "A click on a grouped object selects the whole group (hold " .. K("single_pick") .. " for one)."),
        number("maxSel", "Selection limit", 25, 2000, 25, "Objects selected at once (the game: 25)."),
        check("explorerIcons", "Explorer pictures", "Object pictures in the explorer " .. K("explorer") .. "."),
        check("dragSelect", "Drag selects", "A drag with the left button on nothing (no gizmo, no object) selects what is in its frame, without " .. K("frame_select") .. "."),
        check("focusOnTouch", "Focus on touch", "Any click in a tool window makes it the focus: its points show in the level."),
        check("gizmoOnlyDrag", "Gizmo-only drag", "A press on an object does not pick it up: only its gizmo moves it. With Drag selects, a drag from an object frames."),
        (U.checkbox(rows, { label = "Hide key hints", tooltip = "The game's key hints at the bottom right of Creative are hidden.",
            value = get("hideKeyHints"), on_change = function(on) set("hideKeyHints", on); S.keyHints() end })),
    }
    for _, row in ipairs(PK.options(rows)) do list[#list + 1] = row end
    return list
end)

-- Featured levels as Creative bases (user 11-20: a featured map could be built on only as a copy, not from
-- nothing): the game hides its map list's Featured tab when the list is Creative's (Get_Button_UserMaps_
-- Visibility: collapsed for the Creative game mode) - here it shows there too. Only the builder needs this:
-- the game itself hosts a layout on a featured level in Custom Match.
R.post("/Game/UserInterface/Maps/WB_MapList.WB_MapList_C:Get_Button_UserMaps_Visibility_0", function(w)
    local mode = R.valid(w.NextMatchOptions.GameMode)
    if mode and mode:GetFName():ToString():find("Creative", 1, true) then return 0 end
end)

-- ---------------------------------------------------------------- markers (WorldKit marks: balls and rods in the level)
local PINK, BLUE, GREEN, YELLOW, WHITE, CYAN = WK.colors.pink, WK.colors.blue, WK.colors.green, WK.colors.yellow, { R = 1, G = 1, B = 1, A = 1 }, { R = 0.2, G = 1, B = 1, A = 1 }
-- One page's marks (run as that page: its contact point); keys are the page's own.
local function pageMarkers(t, pc, sel, list)
    local B = view.buttons[t] or {}
    local sz = math.max(2, num(get("markSize"), 12))
    local function dot(key, p, color, mul) list[#list + 1] = { key = t .. key, pos = p, color = color, size = sz * (mul or 1), kind = "dot" } end
    local function line(key, a, b, color) list[#list + 1] = { key = t .. key, a = a, b = b, color = color, size = math.max(2, sz / 4), kind = "line" } end
    local function contact(a, i)
        local p, c = anchorLocal(a)
        local pw = toWorld(a, p)
        if isCustom() then dot("cc" .. i, toWorld(a, c), PINK, 0.8); dot("cp" .. i, pw, BLUE); line("cl" .. i, toWorld(a, c), pw, PINK)
        else dot("cp" .. i, pw, PINK) end
        return pw
    end
    local function targets(prefix, tl, color)
        for i = 1, math.min(#tl, 60) do
            local e = tl[i]
            if valid(e[1]) then dot(prefix .. i, e[2], color); line(prefix .. "l" .. i, getLoc(e[1]), e[2], color) end
        end
    end
    local N = math.min(#sel, 30)
    local p = PAGES[t]
    if p and p.marks then p.marks({ dot = dot, line = line, contact = contact, targets = targets, N = N }, pc, sel, B) end
end
local replaceMarks   -- (further down)
on("Brush").marks = function(m, pc, sel, B)
    local dot, line, contact, targets, N = m.dot, m.line, m.contact, m.targets, m.N
        if B and hovered(B.replace) then return replaceMarks(m, sel) end
        for i = 1, N do contact(sel[i], i) end
        local hit = S.brush.on and S.cursor or nil
        if hit then
            local hp = v3(hit.x, hit.y, hit.z)
            local sc = math.max(0, num(get("scatter"))) * 100
            if sc > 0 then
                local n = v3(hit.nx or 0, hit.ny or 0, hit.nz or 1)
                local t1 = vnorm(vcross(n, math.abs(n.Z) < 0.9 and v3(0, 0, 1) or v3(1, 0, 0)))
                local t2 = vcross(n, t1)
                for k = 1, 16 do
                    local ang = k / 16 * 2 * math.pi
                    dot("ring" .. k, vadd(hp, vadd(vmul(t1, math.cos(ang) * sc), vmul(t2, math.sin(ang) * sc))), GREEN, 0.5)
                end
            end
        end
end
on("Copies").marks = function(m, pc, sel, B)
    -- green: where the copies go
    for i, e in ipairs(PL.copyPlan(sel, 200)) do m.dot("a" .. i, e[2], GREEN) end
    if PL.shaping() and get("ringAt") == "point" and S.point.at then m.dot("point", S.point.at, PINK, 1.3) end
end
on("Mirror").marks = function(m, pc, sel, B)
    local dot, line, contact, targets, N = m.dot, m.line, m.contact, m.targets, m.N
    if get("mirrorAt") == "point" and S.point.at then dot("point", S.point.at, PINK, 1.3) end
        for _, k in ipairs({ { B.mx, "X" }, { B.my, "Y" }, { B.mz, "Z" } }) do
            if hovered(k[1]) then
                local mp = PL.mirrorPlan(sel, k[2])
                for i = 1, math.min(#mp, 60) do dot("m" .. i, mp[i][2], YELLOW); line("ml" .. i, getLoc(mp[i][1]), mp[i][2], YELLOW) end
            end
        end
end
on("Move & Turn").marks = function(m, pc, sel)
    if m.N > 0 then m.dot("mid", (groupBox(sel)), WHITE, 0.8) end
end
on("Align").marks = function(m, pc, sel, B)
    local dot, line, contact, targets, N = m.dot, m.line, m.contact, m.targets, m.N
        for i, row in ipairs(ALIGN) do for j, a in ipairs(row) do
            if a.targets and B.align and hovered(B.align[i][j]) then targets("al", a.targets(sel), YELLOW) end
        end end
end
replaceMarks = function(m, sel)
    local dot, N = m.dot, m.N
        local sample = S.brush.models[1]
        local m = sample and sample.actor and resolve(sample.actor)
        if m then dot("model", getLoc(m), PINK, 1.3) end
        for i = 1, N do if not m or addrOf(sel[i]) ~= addrOf(m) then dot("r" .. i, getLoc(sel[i]), YELLOW) end end
end
on(PG.CURVE).marks = function(m, pc, sel) PG.markers(PG.CURVE, pc, sel, m.dot, m.line, { PINK = PINK, BLUE = BLUE, GREEN = GREEN, YELLOW = YELLOW }) end
on("Measure").marks = function(m, pc, sel, B)
    local dot, line = m.dot, m.line
        local a, b = S.measure.a, S.measure.b
        if a then dot("ma", v3(a.x, a.y, a.z), CYAN, 1.3) end
        if b then dot("mb", v3(b.x, b.y, b.z), CYAN, 1.3); line("mab", v3(a.x, a.y, a.z), v3(b.x, b.y, b.z), CYAN) end
end
on("Snap").marks = function(m, pc, sel, B)
    local dot, line, contact, targets, N = m.dot, m.line, m.contact, m.targets, m.N
    if S.snapGoal and N > 0 then
            local cw
            if get("whole") and #sel > 1 then cw = PL.snapTargetGroup(pc, sel, false); dot("gc", cw, PINK)
            else cw = contact(sel[1], 1) end
            dot("goal", S.snapGoal, BLUE, 1.3); line("goall", cw, S.snapGoal, BLUE)
            local d = vsub(S.snapGoal, cw)
            for i = 1, N do dot("gm" .. i, vadd(getLoc(sel[i]), d), YELLOW, 0.6) end
    else
            if get("whole") and #sel > 1 then
                local cw, hit = PL.snapTargetGroup(pc, sel, false)
                dot("gc", cw, PINK)
                if hit then
                    local hp = v3(hit.x, hit.y, hit.z)
                    dot("gh", hp, BLUE); line("ghl", cw, hp, BLUE)
                    local d = vsub(hp, cw)   -- yellow: where each object ends up
                    for i = 1, N do dot("gm" .. i, vadd(getLoc(sel[i]), d), YELLOW, 0.6) end
                end
            else
                for i = 1, N do
                    local cw = contact(sel[i], i)
                    local _, hit = PL.snapTarget(pc, sel[i], false)
                    if hit then local hp = v3(hit.x, hit.y, hit.z); dot("h" .. i, hp, BLUE); line("hl" .. i, cw, hp, BLUE) end
                end
            end
    end
end
-- (the window's pages when it is shown; Measure's while measuring, window or not)
local function shownPages()
    local list = shown() and pages() or {}
    if PL.measureOn() then list[#list + 1] = "Measure" end
    return list
end
local function markers(pc, sel)
    local list, ctx = {}, focusCtx()
    for _, t in ipairs(shownPages()) do
        pageNow = t
        inCtx(t ~= "Measure" and ctx or nil, pageMarkers, t, pc, sel, list)
        pageNow = nil
    end
    return list
end
-- ---------------------------------------------------------------- gizmo handles (points the tools use)
-- Only numbers are kept (no game objects): the handles live for one tick, a drag can last seconds.
-- A handle acts as its page's (its moves set that page's points).
local function r2(v, d) local m = 10 ^ (d or 1); return math.floor(v * m + 0.5) / m end
local function setCustomFrac(f)
    if get(ak("anchor")) ~= "Custom %" then set(ak("anchor"), "Custom %"); S.gzRebuild = true end
    set(ak("ax"), r2(f.X * 100)); set(ak("ay"), r2(f.Y * 100)); set(ak("az"), r2(f.Z * 100))
end
-- The 26 points of a box (its corners, the middles of its edges and faces), -1..1 per axis.
local POINTS26 = {}
for x = -1, 1 do for y = -1, 1 do for z = -1, 1 do
    if x ~= 0 or y ~= 0 or z ~= 0 then POINTS26[#POINTS26 + 1] = v3(x, y, z) end
end end end
-- A contact point dragged near one of the 26 sticks to it (Shift held: it does not).
local function stick(f)
    if R.native.key_down(R.codes.SHIFT) then return f end
    for _, p in ipairs(POINTS26) do
        if math.abs(f.X - p.X) < 0.2 and math.abs(f.Y - p.Y) < 0.2 and math.abs(f.Z - p.Z) < 0.2 then return p end
    end
    return f
end
-- The contact point set (the gizmo's dots, the cube of Tools 5): a named one when it is one, else
-- Custom % - one setter for every way of picking it (audit 11-20: the cube and the gizmo set it apart).
function W.setAnchor(f)
    for _, a in ipairs(ANCHORS) do
        if a[2] and math.abs(a[2] - f.X) + math.abs(a[3] - f.Y) + math.abs(a[4] - f.Z) < 1e-3 then set(ak("anchor"), a[1]); S.gzRebuild = true; return end
    end
    setCustomFrac(f); S.gzRebuild = true
end
local function pickPoint(f) W.setAnchor(f) end
-- The contact point of Brush, Snap and Copies (Copies: the point the copies turn around): its gizmo,
-- and the 26 points of the object's box as dots to click (user 11-18: the point is picked on the
-- object, not in the window).
local function stepRotSet(r) set("turn", r2(r.Yaw, 2)); set("tiltY", r2(r.Pitch, 2)); set("tiltX", r2(r.Roll, 2)) end
local function contactHandle(add, sel, label, whole)
    if #sel == 0 then return end
    if whole and get("whole") and #sel > 1 then
        local c, mn, mx = groupBox(sel)
        local h = vmul(vsub(mx, mn), 0.5)
        add({ id = "contact", label = "contact point", gizmo = true, pos = vadd(c, vmul3(h, anchorFrac())),
            move = function(np)
                local d = vsub(np, c)
                setCustomFrac(stick(v3(h.X > 0.01 and d.X / h.X or 0, h.Y > 0.01 and d.Y / h.Y or 0, h.Z > 0.01 and d.Z / h.Z or 0)))
            end })
        for i, f in ipairs(POINTS26) do
            add({ id = "p" .. i, label = "point", pos = vadd(c, vmul3(h, f)), move = function() end, picked = function() pickPoint(f) end })
        end
    else
        local a = sel[1]
        local p = anchorLocal(a)
        local mn, mx = localBounds(a)
        local c, h = vmul(vadd(mn, mx), 0.5), vmul(vsub(mx, mn), 0.5)
        local loc, Rm, sc = getLoc(a), mFromRot(getRot(a)), getScale(a)
        add({ id = "contact", label = label, gizmo = true, pos = toWorld(a, p), axes = getRot(a),
            move = function(np)
                local l = mApply(mT(Rm), vsub(np, loc))
                l = v3(sc.X ~= 0 and l.X / sc.X or 0, sc.Y ~= 0 and l.Y / sc.Y or 0, sc.Z ~= 0 and l.Z / sc.Z or 0)
                local d = vsub(l, c)
                setCustomFrac(stick(v3(h.X > 0.01 and d.X / h.X or 0, h.Y > 0.01 and d.Y / h.Y or 0, h.Z > 0.01 and d.Z / h.Z or 0)))
            end })
        for i, f in ipairs(POINTS26) do
            add({ id = "p" .. i, label = "point", pos = toWorld(a, vadd(c, vmul3(h, f))), move = function() end, picked = function() pickPoint(f) end })
        end
    end
end
on("Brush").handles = function(add, pc, sel) contactHandle(add, sel, "contact point", false) end
on("Snap").handles = function(add, pc, sel)
    contactHandle(add, sel, "contact point", true)
    if #sel == 0 then return end
    -- where it lands: the traced surface point until it is set by hand
    local pos = S.snapGoal
    if not pos then
        local cw, hit
        if get("whole") and #sel > 1 then cw, hit = PL.snapTargetGroup(pc, sel, false) else cw, hit = PL.snapTarget(pc, sel[1], false) end
        pos = hit and v3(hit.x, hit.y, hit.z) or vadd(cw, vmul(PL.DROP.way((#sel == 1 or not get("whole")) and sel[1] or nil), 100))
    end
    add({ id = "landing", label = "landing point", gizmo = true, colour = WK.GIZMO_SECOND, pos = pos,
        move = function(np) local was = S.snapGoal; S.snapGoal = v3(np.X, np.Y, np.Z); if not was then S.gzRebuild = true end end })
end
on("Copies").handles = function(add, pc, sel)
    if get("copyMode") ~= "numbers" then return end
    if #sel == 0 then return end
    local base = (#sel > 1 and not get("whole")) and { sel[1] } or sel
    local c = PL.copiesPivot(base)
    local off = v3(num(get("offX")) * 100, num(get("offY")) * 100, num(get("offZ")) * 100)
    local Q = mFromRot({ Pitch = num(get("tiltY")), Yaw = num(get("turn")), Roll = num(get("tiltX")) })
    local R1 = mFromRot(getRot(base[1]))
    -- Two gizmos, the step is the second relative to the first (user 09.12: "the diff between these gizmos sets the
    -- transform"; the first turns too): the turn point (A, turned QA in the object's axes) and the first copy (B, turned
    -- QB = step * QA). Turning A keeps B where it is (the step changes), turning B sets the step.
    local QA = mFromRot({ Pitch = num(get("pivotPitch")), Yaw = num(get("pivotYaw")), Roll = num(get("pivotRoll")) })
    contactHandle(function(h)
        if h.id == "contact" then
            h.frame = mToRot(mMul(R1, QA))
            h.turn = function(r)
                local QB = mMul(Q, QA)
                local nA = mMul(mT(R1), mFromRot(r))
                local a = mToRot(nA)
                set("pivotYaw", r2(a.Yaw, 2)); set("pivotPitch", r2(a.Pitch, 2)); set("pivotRoll", r2(a.Roll, 2))
                stepRotSet(mToRot(mMul(QB, mT(nA))))
            end
        end
        add(h)
    end, sel, "turn point", true)
    -- offset + turn are in the object's own axes (both modes)
    -- (the first copy's gizmo sticks to the 26 points of the object's box too, as the turn point does - user 04.12: two
    -- gizmos, the step is what lies between them, each aligned to the 26 points; Shift held: free)
    local function onPoint(np)
        if #base == 1 then
            local a = base[1]
            local mn, mx = localBounds(a)
            local bc, h = vmul(vadd(mn, mx), 0.5), vmul(vsub(mx, mn), 0.5)
            local loc, Ra, sc = getLoc(a), mFromRot(getRot(a)), getScale(a)
            local l = mApply(mT(Ra), vsub(np, loc))
            l = v3(sc.X ~= 0 and l.X / sc.X or 0, sc.Y ~= 0 and l.Y / sc.Y or 0, sc.Z ~= 0 and l.Z / sc.Z or 0)
            local d = vsub(l, bc)
            local f = stick(v3(h.X > 0.01 and d.X / h.X or 0, h.Y > 0.01 and d.Y / h.Y or 0, h.Z > 0.01 and d.Z / h.Z or 0))
            for _, p in ipairs(POINTS26) do if f == p then return toWorld(a, vadd(bc, vmul3(h, p))) end end
            return np
        end
        local gc, mn, mx = groupBox(base)
        local h = vmul(vsub(mx, mn), 0.5)
        local d = vsub(np, gc)
        local f = stick(v3(h.X > 0.01 and d.X / h.X or 0, h.Y > 0.01 and d.Y / h.Y or 0, h.Z > 0.01 and d.Z / h.Z or 0))
        for _, p in ipairs(POINTS26) do if f == p then return vadd(gc, vmul3(h, p)) end end
        return np
    end
    add({ id = "copy1", label = "first copy", gizmo = true, colour = WK.GIZMO_SECOND, pos = vadd(c, mApply(R1, off)), frame = mToRot(mMul(mMul(R1, Q), QA)), axes = getRot(base[1]),
        move = function(np) np = onPoint(np); local o = mApply(mT(R1), vsub(np, c)); set("offX", r2(o.X / 100, 3)); set("offY", r2(o.Y / 100, 3)); set("offZ", r2(o.Z / 100, 3)) end,
        turn = function(r) stepRotSet(mToRot(mMul(mMul(mT(R1), mFromRot(r)), mT(QA)))) end })
end
on("Measure").handles = function(add)
    for _, k in ipairs({ "a", "b" }) do
        local q = S.measure[k]
        if q then
            add({ id = "m" .. k, label = "point " .. k, gizmo = true, colour = k == "b" and WK.GIZMO_SECOND or nil, pos = v3(q.x, q.y, q.z),
                move = function(np) S.measure[k] = { x = np.X, y = np.Y, z = np.Z } end })
        end
    end
end
on(PG.CURVE).handles = function(add) for _, h in ipairs(PG.handles(PG.CURVE)) do add(h) end end
local function pageHandles(t, pc, sel, out, ctx)
    local function add(h)
        h.id = t .. h.id
        for _, k in ipairs({ "move", "turn", "done" }) do if h[k] then h[k] = within(t, h[k], ctx) end end
        out[#out + 1] = h
    end
    local p = PAGES[t]
    if p and p.handles then p.handles(add, pc, sel) end
end
gizmoHandles = function(pc, sel)
    local out, ctx = {}, focusCtx()
    for _, t in ipairs(shownPages()) do
        pageNow = t
        inCtx(t ~= "Measure" and ctx or nil, pageHandles, t, pc, sel, out, ctx)
        pageNow = nil
    end
    return out
end
local function updateMarkers(pc, sel)
    local list = {}
    if shown() or PL.measureOn() then list = markers(pc, sel) end
    lastMarks = list
end

-- ---------------------------------------------------------------- clicks in the level, and the hint
-- A tool armed (the brush painting, Measure, a curve's points) takes the clicks in the level; the
-- gizmo takes those on its parts. Every other click is the game's (WorldKit's claimed clicks): no
-- shield over the screen, no mouse lock.
-- Measuring: Measure's "Click two points" on, or its key held (user 11-20: hold M, left clicks measure).
local function measuring() return W.keyHeld("measure_hold") end
local function armed()
    if active("Brush") and S.brush.on then return true end
    if measuring() then return true end
    if S.point.on and (active("Copies") or active("Mirror")) then return true end
    if active(PG.CURVE) and PG.wantsShield(PG.CURVE) then return true end
    return false
end
WK.claimWorld(function() return shown() and creativePC() ~= nil and not playTest() and (armed() or GZ.wants()) end)
-- (a tool of ours has the mouse - Measure's key held, the brush, a point to set, the gizmo: no frame starts,
-- user 11-20: with "Drag selects" M's clicks drew frames)
toolsBusy = function() return armed() or GZ.wants() end
-- (a press on any of the mods' windows is the window's, never a click in the level)
WK.blockWorld(function() return Kit.under_mouse() end)
local function hintText()
    if active("Brush") and S.brush.on then return "BRUSH  -  hold the left mouse and drag to paint   (Esc or right click: stop)" end
    if PL.measureOn() then return PL.pointsInfo() end
    if S.point.on and (active("Copies") or active("Mirror")) then return "POINT  -  click in the level to set the point   (Esc or right click: stop)" end
    if active(PG.CURVE) and PG.wantsShield(PG.CURVE) then return PG.shieldLabel(PG.CURVE) end
end
local function updateHint(pc, hidden)
    local text = not hidden and hintText()
    if text then
        if not (hint and valid(hint.widget)) then hint = WK.hint(pc, text) end
        if hint and hint.shows ~= text then W.setText(hint.text, text); hint.shows = text end
    elseif hint then
        if valid(hint.widget) then hint.widget:RemoveFromParent() end
        hint = nil
    end
end

-- ---------------------------------------------------------------- what runs when
-- Nothing runs on a timer. A selection, a moved, placed or deleted object, a changed setting or page
-- make the view stale and wake the frame step (in WorldKit's loop for the editors): it computes the
-- view again (the screen dots, the gizmo's points, the measure texts), draws the dots with the
-- camera, and works the gizmo, the brush and the clicks in the level - each frame only while there
-- is something of it: dots or gizmo points shown, a tool armed, a drag on. It stops with the window.
local function needed() return creativePC() ~= nil and not playTest() and (shown() or PL.measureOn()) end
-- The hint of what a click in the level does follows the tools, and the frame step runs.
state = function()
    local pc = creativePC()
    updateHint(pc, not pc or playTest())
    touch()
end
-- The game lets you select at most 25 objects (MaxGroupSize of the creative controller): raised so a
-- whole group can be selected (and deleted / moved) at once. Only your own editing is affected.
raise = function()
    local pc = creativePC()
    if pc then pc.MaxGroupSize = math.max(1, math.floor(num(get("maxSel"), 2000))) end
end
-- An armed tool (painting, measuring, a point to click) is put down by the right mouse button, or by
-- Esc, which then does only that (the game's menu does not open on that press).
local function putDown()
    W.brush(false); W.point(false)
    S.measure.a, S.measure.b = nil, nil
    state()
    PG.reset()
    refresh()
end
-- Esc puts an armed tool down instead of opening the game's menu (decided with the key's own event).
W.editorKeys.take("editor.menu", function()
    if (shown() and armed()) or S.measure.a then putDown(); return true end
end)
local function frameTick()
    local pc = creativePC()
    updateHint(pc)   -- (Measure's line follows its key and points; set only when its text changes)
    if armed() and R.native.key_down(R.codes.RIGHT_MOUSE) then putDown() end
    local brushing = active("Brush") and S.brush.on
    S.cursor = brushing and WK.traceMouse(pc) or nil
    if S.cursor or GZ.dragging() then stale = true end
    if stale then
        stale = false
        local sel = selection(pc)
        updateMarkers(pc, sel)
        -- (a drag keeps its handle - it holds only numbers; the tool's other points follow it)
        local held
        for _, h in ipairs(GZ.dragging() and S.handles or {}) do if h.id == GZ.active() then held = h end end
        local handles = gizmoHandles(pc, sel)
        for i, h in ipairs(handles) do if held and h.id == held.id then handles[i] = held end end
        S.handles = handles
        -- (another tool or page - the focus moved too: the gizmo put away by its x is back, TODO 309)
        local pagesNow = table.concat(shownPages(), ",")
        if pagesNow ~= S.gizmoPages then S.gizmoPages = pagesNow; GZ.back("another tool or page") end
        S.gizmoPanel(pc, S.handles ~= nil and #S.handles > 0 and not GZ.dismissed())
    end
    if S.gzRebuild and not GZ.dragging() then S.gzRebuild = false; refresh() end
    -- gizmo on the tool's points (first: a click on the gizmo is not a click for the tool)
    -- (no points: it puts its actors away)
    local gzList, consumed, finished = GZ.update(pc, S.handles or {}, WK.worldPressed())
    -- (the button is the gizmo's until it is let go: no tool takes it; what it picked - a point, or the gizmo back
    -- by a dot's click - is drawn again next step, its panel with it: live VM2 22.11 the gizmo came back without it)
    if consumed then WK.takePress(); stale = true end
    if finished then refresh(); PG.takeDirty() end
    if not WK.taken() then
        if brushing then
            pageNow = "Brush"
            PL.brushTick(pc)
            pageNow = nil
        elseif measuring() then PL.measureTick(pc)
        elseif S.point.on and (active("Copies") or active("Mirror")) then
            if WK.newPress("point") then
                local hit = WK.traceMouse(pc)
                if hit then S.point.at, S.point.on = v3(hit.x, hit.y, hit.z), false; refresh() end
            end
        elseif active(PG.CURVE) and PG.wantsShield(PG.CURVE) then
            PG.frame(PG.CURVE, pc, WK.worldPressed())
            if PG.takeDirty() then refresh() end
        end
    end
    local list = lastMarks
    if #gzList > 0 or S.cursor then
        list = {}
        for i = 1, #lastMarks do list[i] = lastMarks[i] end
        for _, m in ipairs(gzList) do list[#list + 1] = m end
    end
    if S.cursor then
        list[#list + 1] = { key = "cursor", pos = v3(S.cursor.x, S.cursor.y, S.cursor.z), color = BLUE, size = math.max(2, num(get("markSize"), 12)) * 1.3, kind = "dot" }
    end
    MK:set(list)
    MK:update(pc)
end
wake = WK.during(function()
    if not needed() then   -- (the marks go when they are drawn again, empty)
        lastMarks = {}; MK:set({}); MK:update(creativePC())
        updateHint(creativePC(), true)   -- (its line goes too: Measure's key let go, nothing measured)
        S.gizmoPanel(nil, false); GZ.hide()
        return false
    end
    frameTick()
    return stale or #lastMarks > 0 or (S.handles ~= nil and #S.handles > 0) or armed() or WK.taken() or S.gzRebuild
        or PL.measureOn() or hint ~= nil   -- (a hint line stays until its last frame takes it away)
end)

-- The gizmo's settings (user 11-20: not a section of each page): a small panel at the bottom left, in the
-- game's frame, while the gizmo has points in the level (any tool's, Measure's); it goes with them.
do
    local panel
    local function frameLook()
        for _, b in ipairs(FindAllOf("Border") or {}) do
            local pic = valid(b) and R.valid(b.Background.ResourceObject)
            if pic and pic:GetFName():ToString() == "T_UIFrame" then return b end
        end
    end
    local function close()
        if panel and valid(panel.widget) then panel.widget:RemoveFromParent() end
        panel = nil
    end
    local function open(pc)
        -- (on the mods' layer: hidden while a game menu is open - user 22.11, it stood over Exit To Main Menu)
        local w, root = R.packages.UIKit.overlay(pc, 50)
        local tree = w.WidgetTree
        local frame = WK.construct("Border", tree)
        local look = frameLook()
        if look then frame:SetBrush(look.Background); frame:SetBrushColor(look.BrushColor)
        else frame:SetBrushColor({ R = .05, G = .03, B = .08, A = .9 }) end
        frame:SetPadding({ Left = 20, Top = 12, Right = 20, Bottom = 16 })
        local slot = root:AddChildToCanvas(frame)
        -- (bottom centre: at the bottom left it covered the game's prop palette, user 11-20)
        slot:SetAnchors({ Minimum = { X = 0.5, Y = 1 }, Maximum = { X = 0.5, Y = 1 } }); slot:SetAlignment({ X = 0.5, Y = 1 })
        slot:SetAutoSize(true); slot:SetPosition({ X = 0, Y = -24 })
        local box = WK.construct("VerticalBox", tree)
        frame:SetContent(box)
        panel = { widget = w, frame = frame }
        -- (its heading with an x at the right: puts the gizmo away - no point picked until a dot is clicked; user 11-21)
        local head = Kit.flow(box)
        Kit.fill(R.packages.UIKit.text(head, { text = "Gizmo", heading = true, wrap = false }))
        Kit.button(head, { label = "×", tooltip = "Put the gizmo away (a click on a point's dot, another selection or another tool brings it back)",
            on_click = function() GZ.dismiss(); touch() end })
        local row = Kit.flow(box)
        Kit.fill((Kit.toggle(row, { label = "Snap", tooltip = "The gizmo moves, turns and sizes by the steps below", value = get("gizmoSnap"), on_change = function(on) set("gizmoSnap", on) end })))
        -- (what it does, by its name: a click in the level moves the picked point - a dot's click picks a point
        -- anyway; user 11-20 "Pick point" was turned on for that and then every click moved the gizmo)
        Kit.fill((Kit.toggle(row, { label = "Click moves", tooltip = "A click anywhere in the level puts the picked point there (a grey dot's click always picks that point)", value = get("gizmoClick"), on_change = function(on) set("gizmoClick", on) end })))
        builder("Gizmo", box, nil, true).numTriple("Steps", { { "step", "Move" }, { "angle", "Turn" }, { "scaleStep", "Size" } }, "%.1f", 1)
    end
    S.gizmoPanel = function(pc, on)
        if on and not panel and pc then open(pc) elseif not on and panel then close() end
    end
    WK.blockWorld(function() return panel ~= nil and valid(panel.frame) and R.packages.UIKit.under(panel.frame, true) end)
    R.on("world_end", function() panel = nil end)
end

-- The game's key hints at the bottom right of Creative, hidden with the setting (user 11-20): made
-- see-through (their visibility is the screen's own, set again as its mode changes), on the screen's
-- making and on the setting's change.
-- The mods' shortcuts are told where the game's are (user 12-16, Anium 12-09 "the shortcuts should be noted somewhere
-- directly in creative"): a line "Mod shortcuts" with the key of the key help (UIKit: the shortcuts that work here)
-- at the top of the game's hints, made as the game's own lines are (its text and key icons, as the screenshot line
-- has them), hidden with them.
local MOD_HINT = "ModShortcutsHint"
local function modHint(h, col, icon, panel)
    local sample, row
    local function find(w)
        if not R.valid(w) then return end
        local name = w:GetFName():ToString()
        if name == "ScreenshotHorizontalBox" then sample = w elseif name == MOD_HINT then row = w end
        if w:IsA(panel) then for _, c in ipairs(R.values(w:GetAllChildren())) do find(R.valid(c)) end end
    end
    find(R.valid(h.WidgetTree.RootWidget))
    if not sample then return log("Mod shortcuts line: no screenshot line to make it as") end
    local text, iconClass = StaticFindObject("/Script/UMG.TextBlock"), R.asset("/Game/UserInterface/ControllerIcons/WB_ControllerIcon.WB_ControllerIcon_C")
    if row then row:ClearChildren() else
        row = StaticConstructObject(StaticFindObject("/Script/UMG.HorizontalBox"), h.WidgetTree, FName(MOD_HINT))
        -- (at the top of the hints: after the mode's icon, the game's lines after it again)
        local kids = R.values(col:GetAllChildren())
        local slot = col:AddChildToVerticalBox(row)
        local first = R.valid(kids[1])
        if first and first.Slot then
            slot:SetHorizontalAlignment(first.Slot.HorizontalAlignment); slot:SetPadding(first.Slot.Padding)
        end
        for _, c in ipairs(kids) do
            c = R.valid(c)
            if c and c:GetAddress() ~= icon:GetAddress() then
                local s = c.Slot
                local pad, ha, va = s.Padding, s.HorizontalAlignment, s.VerticalAlignment
                c:RemoveFromParent()
                local s2 = col:AddChildToVerticalBox(c)
                s2:SetPadding(pad); s2:SetHorizontalAlignment(ha); s2:SetVerticalAlignment(va)
            end
        end
    end
    local keys = R.chord_keys(R.hotkey("ui.help_line").current)
    row:SetVisibility(keys and 0 or 1)   -- (no key: no line)
    row:SetRenderOpacity(get("hideKeyHints") and 0 or 1)
    if not keys then return end
    local library = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    local function place(w, like)
        local s = row:AddChildToHorizontalBox(w)
        if like and like.Slot then
            s:SetPadding(like.Slot.Padding); s:SetHorizontalAlignment(like.Slot.HorizontalAlignment)
            s:SetVerticalAlignment(like.Slot.VerticalAlignment)
        end
    end
    local named, keyed = false, false   -- (one text, one set of keys: the line's first of each)
    for _, part in ipairs(R.values(sample:GetAllChildren())) do
        part = R.valid(part)
        if part and part:IsA(text) then
            if named then goto next end
            named = true
            local t = StaticConstructObject(text, h.WidgetTree)
            t:SetFont(part.Font); t:SetColorAndOpacity(part.ColorAndOpacity); t:SetJustification(part.Justification)
            t:SetText(FText("Mod shortcuts"))
            place(t, part)
        elseif part and not keyed then
            keyed = true
            for _, key in ipairs(keys) do
                local k = library:Create(h, iconClass, h:GetOwningPlayer())
                k:SetBoundKey({ KeyName = FName(key) })
                place(k, part)
            end
        end
        ::next::
    end
end
-- (every Creative HUD there is - user 11-20 the box did nothing: one found first may be another than the one
-- shown; how many boxes it changed is told in the log)
S.keyHints = function(hud)
    local huds = R.valid(hud) and { hud } or (FindAllOf("WB_CreativeHUD_C") or {})
    local changed = 0
    for _, h in ipairs(huds) do
        if R.valid(h) then
            -- (each mode's box, and the rows every mode shows: camera, mode, speed, saved selections, screenshot -
            -- user 11-20 those stayed; found by name in the screen's tree, not all are the screen's variables)
            -- (the tree walked by name, as UIKit finds a screen's titles: the tree has no FindWidget here -
            -- live 11-20 calling it stopped the mod as the HUD was made)
            local wanted = { PlaceModeVerticalBox = true, EditModeVerticalBox = true, ConnectModeVerticalBox = true,
                MoveRightMouseBox = true, ChangeModeHorizontalBox = true, ChangeSPeedHorizontalBox = true,
                SaveSelectionHorizontalBox = true, SelectSavedHorizontalBox = true, ScreenshotHorizontalBox = true }
            local panel = StaticFindObject("/Script/UMG.PanelWidget")
            local function walk(w)
                if not R.valid(w) then return end
                if wanted[w:GetFName():ToString()] then w:SetRenderOpacity(get("hideKeyHints") and 0 or 1); changed = changed + 1 end
                if w:IsA(panel) then for _, c in ipairs(R.values(w:GetAllChildren())) do walk(R.valid(c)) end end
            end
            walk(R.valid(h.WidgetTree.RootWidget))
            -- (the mode's round icon stays, at the bottom right where the hints were - user 11-21: it hung over
            -- the empty space; its column is the hints' own: the icon goes last while they are hidden, first again)
            local icon
            local col
            local function find(w)
                if not R.valid(w) or col then return end
                if w:GetFName():ToString() == "NonPlayTestModeIcon" then icon, col = w, R.valid(w:GetParent()); return end
                if w:IsA(panel) then for _, c in ipairs(R.values(w:GetAllChildren())) do find(R.valid(c)) end end
            end
            find(R.valid(h.WidgetTree.RootWidget))
            if icon and col then
                modHint(h, col, icon, panel)
                local hide = get("hideKeyHints") == true
                local kids = R.values(col:GetAllChildren())
                local first = R.valid(kids[1])
                local atTop = first and first:GetAddress() == icon:GetAddress()
                -- (moved by taking out and adding at the end, its slot's settings kept)
                local function toEnd(w)
                    local slot = w.Slot
                    local pad, ha, va = slot.Padding, slot.HorizontalAlignment, slot.VerticalAlignment
                    w:RemoveFromParent()
                    local s2 = col:AddChildToVerticalBox(w)
                    s2:SetPadding(pad); s2:SetHorizontalAlignment(ha); s2:SetVerticalAlignment(va)
                end
                if hide and atTop then toEnd(icon)
                elseif not hide and not atTop then
                    for _, c in ipairs(kids) do c = R.valid(c); if c and c:GetAddress() ~= icon:GetAddress() then toEnd(c) end end
                end
            end
        end
    end
    log("Key hints " .. (get("hideKeyHints") and "hidden" or "shown") .. ": " .. changed .. " boxes in " .. #huds .. " HUDs")
end
R.post("/Game/UserInterface/CreativeMode/WB_CreativeHUD.WB_CreativeHUD_C:Construct", function(hud) S.keyHints(hud) end)
R.on("hotkeys", function() S.keyHints() end)   -- (the key help's key changed: the line shows the new one)
-- A utility block that places a real object of the game outlines that object's own parts when hovered or selected; the
-- saloon doors' real object holds its two bar doors as child actors, which stayed dark (Anium 04.12, live VM2 06.12: no
-- outline on hover). The child actors' parts follow the block's outline and its channel.
do
    local UTILITY = "/Game/Blueprints/StaticProps/Placeable/Utility/BP_BaseUtilityPlaceable.BP_BaseUtilityPlaceable_C:"
    local LIB = "/Game/Blueprints/Player/Libraries/B_WitchHuntFunctionLibrary.Default__B_WitchHuntFunctionLibrary_C"
    local function children(block, fn)
        local real = R.valid(block.SpawnedActor)
        if not real then return end
        local list = {}
        real:GetAllChildActors(list, true)
        for _, c in ipairs(list) do
            c = R.valid(c.get and c:get() or c)
            if c then
                for _, part in ipairs(R.values(c:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.PrimitiveComponent")))) do fn(part, c) end
            end
        end
    end
    local function value(v) if type(v) == "userdata" and v.get then return v:get() end return v end
    R.post(UTILITY .. "RefreshHighlight", function(block, out)
        local on = value(out) == true
        children(block, function(part) part:SetRenderCustomDepth(on) end)
    end)
    R.post(UTILITY .. "SetHighlightChannel", function(block, channel)
        local lib = StaticFindObject(LIB)
        children(block, function(part, owner) lib:SetHighlightChannel(part, value(channel), owner) end)
    end)
end

-- A new level: what was made for the old one is gone (forget it, never touch it).
R.on("world_end", function()
    hint = nil
    S.brush.stroke, S.brush.last = {}, nil
    S.brush.on, S.brush.undoOpen = false, false   -- (the old level's undo is gone with it)
    S.measure.a, S.measure.b = nil, nil
    S.point.on, S.point.at = false, nil
    S.snapGoal, S.handles = nil, nil
    GZ.reset(); PG.reset()   -- (the groups data: made anew as the next level begins, groups.lua)
    lastMarks, stale = {}, true
    MK:set({})
end)
Core.on_session(function() raise(); state() end)
-- The selection: whole groups are picked, the window and the explorer show it.
WK.on_selection(function(pc)
    raise()
    GZ.back("another selection")
    GR.selected(pc, selection(pc))
    if shown() then refresh() end
end)
-- Objects moved, placed, copied or deleted, or a layout loaded (WorldKit tells it once a frame).
-- (while a brush stroke places objects the explorer waits for the stroke's end: PL.brushTick)
WK.undo.on_change(function() if shown() then refresh() end end)   -- (the undo button names the step it takes back at once; touch only marked it stale, live VM1 11-20)
-- Objects that came or went (deleted, a map loaded) may have been selected: the windows follow the selection as
-- it is now (TODO 323: "Replace 5" stayed after the selection was deleted).
WK.on_changed(function(_, added)
    touch()
    if added and #S.brush.stroke == 0 then GR.objectsChanged(); if shown() then refresh() end end
end)
-- The game's Transform panel shows a prop's size divided by its default size but takes what is
-- typed as the size itself (a cutlass of default 1.2 typed 2 shows 1.67): it shows the size itself,
-- as it takes it and as these tools show it.
R.post("/Game/Blueprints/Gamemodes/CreativeMode/PlacementAndEditUI/Tabs/WB_WorldSettingsTab.WB_WorldSettingsTab_C:UpdateScaleTextFields", function(tab)
    local a = tab.TargetActor
    if not valid(a) then return end
    local s = a:GetActorScale3D()
    for axis, field in pairs({ X = tab.ScaleX, Y = tab.ScaleY, Z = tab.ScaleZ }) do
        if valid(field) then field:SetText(FText(string.format("%.2f", s[axis]))) end
    end
end)

W.bindKeys({
    tools_panel = function()
        window.toggle()
        state()
        log("panel " .. (shown() and "ON" or "OFF"))
    end,
    explorer = function()
        log("explorer " .. (GR.toggleExplorer() and "ON" or "OFF"))
    end,
})
-- G group / U ungroup / Z undo / F go to (the editor's keys: they work in Creative only, keys set in the game's Key
-- Bindings); hold E: GR.selected
local function groupKey(which)
    return function()
        local pc = creativePC()
        if not pc then log(which .. " key ignored: no Creative player"); return end
        do
            local ok, msg
            if which == "goto" then
                ok, msg = true, nil
                GR.goTo(pc, selection(pc))
            elseif which == "undo" then
                ok, msg = true, nil
                act("undo", PL.undoLast, pc)
            else
                undoBegin(which)
                ok, msg = GR[which](pc)
                undoEnd()
                if ok then W.showError(msg, 2.5, { R = 0.6, G = 1, B = 0.65, A = 1 }) else W.showError(msg, 3) end
            end
            refresh()
            if not msg then return end
            if GR.explorerOn() then GR.message(msg, not ok) else log(msg) end
        end
    end
end
-- Measure's keys (user 11-20): hold M and left clicks set the measure points; mouse button 4 sets one
-- under the mouse. What they measure shows in the hint line (no page of its own, user 11-20).
local function measureKey(point)
    return function()
        local pc = creativePC()
        if not pc then log("measure key ignored: no Creative player"); return end
        WK.takePress("measure")   -- (a click begins after the key)
        if point then local hit = WK.traceMouse(pc); if hit then PL.measurePoint(hit) end end
        touch()
    end
end
W.bindKeys({ measure_hold = measureKey(false), measure_point = measureKey(true) })
W.bindKeys({ group = groupKey("group"), ungroup = groupKey("ungroup"), undo = groupKey("undo"), go_to = groupKey("goto"),
    single_pick = function() end, frame_select = function() end, frame_add = function() end,
    list_range = function() end, list_add = function() end })   -- (keys to hold: asked with W.keyHeld)
math.randomseed(os.time())
local ver = R.manifests.CreativeToolsPlus.version   -- (its manifest: the one place of its version)
log("==== loaded v" .. ver .. " - " .. K("tools_panel") .. " tools window, " .. K("explorer") .. " explorer, " .. K("group") .. " / " .. K("ungroup") .. " group / ungroup, " .. "hold " .. K("single_pick") .. " single pieces, " .. K("undo") .. " undo, " .. K("go_to") .. " go to ====")
