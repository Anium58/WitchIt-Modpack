--[[
  CreativeTools - Tools 5's controls, drawn as prototype2.html has them (user 11-20: Tools 5 made of
  Tools 4's forms looked nothing like the prototype):
    tabs     a strip of the game's buttons, each as wide as its caption, the open one lit
    grid     fields two to a row: the label, then the field (the number on its right, its unit inside)
    check    a tick box and its caption (a switch)
    options  a page's switches: tick boxes in a line, always in sight
    cube     the object's box seen turned: drag to turn it, click a dot to pick that point,
             Shift+click on a face: that very point of the face
]]
return function(R, Kit, icon)
local UI = R.packages.UIKit
local I = UI.parts
local T = {}
local LAYOUT = "/Script/UMG.Default__WidgetLayoutLibrary"
local DIM = { SpecifiedColor = { R = 0.7, G = 0.65, B = 0.84, A = 1 }, ColorUseRule = 0 }   -- (labels: dimmer than values)

-- (tabs as tabs, not buttons: plain names, the open one bright and underlined - user 11-20, every tab, switch
-- and action was the same purple button)
-- (page: a tab can be pulled out into a window of its own - page.pull(name, mouse); page.out(name) is that
-- window while it is out: the tab is faint and a click brings the window up; user 11-20)
function T.tabs(parent, list, now, pick, page)
    -- (a row that wraps: a tab never cut at the window's edge - live VM2 11-20, Brush's Replace was out of sight)
    local row = I.native(parent, "WrapBox")
    for _, name in ipairs(list) do
        local out = page and page.out(name)
        local function click() if out then out.raise() elseif name ~= now then pick(name) end end
        local b = Kit.tab(row, { label = name, active = name == now, apart = out ~= nil, on_click = click,
            on_pull = page and function(mouse) if out then out.raise() else page.pull(name, mouse) end end })
        b.Slot:SetPadding({ Left = 0, Top = 0, Right = 4, Bottom = 10 })   -- (folder tabs side by side, as prototype2)
    end
    return row
end

-- cells: { {label, value, on_change(v), unit=, step=, digits=, min=, max=}, ... } two to a row.
-- As the prototype: a grid - each label column as wide as its longest label, the labels dim and
-- against their fields, each field filling its column, the number on the right with its unit inside
-- the field (user 11-20: fixed 120 px labels left the fields too narrow, numbers and labels cut).
function T.grid(parent, cells)
    local grid = I.native(parent, "GridPanel")
    grid:SetColumnFill(1, 1); grid:SetColumnFill(3, 1)
    local fields = {}
    for j, c in ipairs(cells) do
        local row, col = (j - 1) // 2, ((j - 1) % 2) * 2
        local text = Kit.text(grid, { text = c[1], wrap = false })
        text.Slot:SetRow(row); text.Slot:SetColumn(col)
        text:SetColorAndOpacity(DIM)
        text.Slot:SetVerticalAlignment(2); text.Slot:SetHorizontalAlignment(3)
        text.Slot:SetPadding({ Left = col == 0 and 0 or 14, Top = 4, Right = 10, Bottom = 4 })
        local cell = I.native(grid, "SizeBox")
        cell.Slot:SetRow(row); cell.Slot:SetColumn(col + 1)
        cell.Slot:SetHorizontalAlignment(0); cell.Slot:SetPadding({ Left = 0, Top = 4, Right = 0, Bottom = 4 })
        fields[j] = Kit.number(cell, { value = c[2], step = c.step or 1, min = c.min, max = c.max, digits = c.digits or 0,
            on_change = c[3], plain = true, unit = c.unit })
    end
    return fields
end

-- value() reads the switch's setting (the one truth: the box shows it, it keeps no copy); change(on)
-- sets it. Returns the row and paint() to show the setting again.
function T.check(parent, label, value, change)
    -- (the tick box alone, not in a button's frame - user 11-20: a square in a square button; the box and its
    -- name are one thing to click)
    local button = Kit.bare(parent)
    local row = I.native(button, "HorizontalBox")
    local size = I.native(row, "SizeBox")
    size:SetWidthOverride(24); size:SetHeightOverride(24); size.Slot:SetVerticalAlignment(2)
    local image = I.native(size, "Image")
    local function paint() image:SetBrushFromTexture(icon(value() and "check_on" or "check_off"), false) end
    paint()
    local text = Kit.text(row, { text = "  " .. label, wrap = false })
    text.Slot:SetVerticalAlignment(2)
    R.packages.UIKit.on_press(button, function() change(not value()); paint() end)
    return button, paint
end

-- items: { {label, value(), change(on)}, ... }: the page's switches as tick boxes in a line under row, always in
-- sight (user 11-20: an "Options" button to open one switch - a box in a box in a box); returns paint() for them all
function T.options(row, under, items)
    local line = I.native(under, "HorizontalBox")
    local paints = {}
    for i, it in ipairs(items) do
        local box
        box, paints[i] = T.check(line, it[1], it[2], it[3])
        box.Slot:SetPadding({ Left = 0, Top = 2, Right = 18, Bottom = 2 })
    end
    return function() for _, p in ipairs(paints) do p() end end
end

-- ---------------------------------------------------------------- the cube
local W, H, SIDE = 220, 180, 52   -- the place, the cube's half side (px)
local view = { az = 35, el = -25 }   -- (how it is turned: kept while the game runs)
local FACES = {   -- normal, corners
    { { 1, 0, 0 }, { { 1, -1, -1 }, { 1, 1, -1 }, { 1, 1, 1 }, { 1, -1, 1 } } },
    { { -1, 0, 0 }, { { -1, -1, -1 }, { -1, 1, -1 }, { -1, 1, 1 }, { -1, -1, 1 } } },
    { { 0, 1, 0 }, { { -1, 1, -1 }, { 1, 1, -1 }, { 1, 1, 1 }, { -1, 1, 1 } } },
    { { 0, -1, 0 }, { { -1, -1, -1 }, { 1, -1, -1 }, { 1, -1, 1 }, { -1, -1, 1 } } },
    { { 0, 0, 1 }, { { -1, -1, 1 }, { 1, -1, 1 }, { 1, 1, 1 }, { -1, 1, 1 } } },
    { { 0, 0, -1 }, { { -1, -1, -1 }, { 1, -1, -1 }, { 1, 1, -1 }, { -1, 1, -1 } } },
}
-- (x front, y right, z up, the object's axes) -> screen x, y and depth (smaller: nearer)
local function project(p)
    local a, e = math.rad(view.az), math.rad(view.el)
    local x1 = p[1] * math.cos(a) - p[2] * math.sin(a)
    local y1 = p[1] * math.sin(a) + p[2] * math.cos(a)
    local up = p[3] * math.cos(e) - x1 * math.sin(e)
    local depth = -x1 * math.cos(e) - p[3] * math.sin(e)
    return W / 2 + y1 * SIDE, H / 2 - up * SIDE, depth
end
local function facing(n) local _, _, d = project(n); return d < -1e-3 end
local function visible(p)
    if p[1] == 0 and p[2] == 0 and p[3] == 0 then return true end
    for _, f in ipairs(FACES) do
        local n = f[1]
        for k = 1, 3 do if n[k] ~= 0 and p[k] == n[k] and facing(n) then return true end end
    end
    return false
end
local SHADE = { { 0.37, 0.25, 0.65 }, { 0.29, 0.18, 0.54 }, { 0.18, 0.11, 0.38 } }   -- top, sides, bottom
local LINES = 24   -- (a face is filled with this many bands, each as thick as their spacing and a
-- pixel over: no gaps at any turn - user 11-20, bands of a fixed 4 px drew stripes)

-- get() -> {x,y,z} the point now (-1..1 each); set(p) picks it; name(p) its name for the caption.
function T.cube(parent, get, set, name)
    local box = I.native(parent, "SizeBox")
    box:SetWidthOverride(W); box:SetHeightOverride(H)
    box.Slot:SetHorizontalAlignment(2)
    local canvas = I.native(box, "CanvasPanel")
    -- (the pictures are made once per kind and kept: one Image per line or dot, moved on each draw)
    local pools, used = { px = {}, dot = {} }, { px = 0, dot = 0 }
    local function image(kind)
        used[kind] = used[kind] + 1
        local im = pools[kind][used[kind]]
        if not im then
            im = I.native(canvas, "Image")
            im:SetBrushFromTexture(icon(kind), false)
            im.Slot:SetAlignment({ X = 0.5, Y = 0.5 })
            pools[kind][used[kind]] = im
        end
        im:SetVisibility(4)
        return im
    end
    local function line(ax, ay, bx, by, width, colour)
        local im = image("px")
        local dx, dy = bx - ax, by - ay
        im.Slot:SetPosition({ X = (ax + bx) / 2, Y = (ay + by) / 2 })
        im.Slot:SetSize({ X = math.sqrt(dx * dx + dy * dy) + 1, Y = width })
        im:SetRenderTransformAngle(math.deg(math.atan(dy, dx)))
        im:SetColorAndOpacity(colour)
    end
    local function dot(x, y, size, colour)
        local im = image("dot")
        im.Slot:SetPosition({ X = x, Y = y }); im.Slot:SetSize({ X = size, Y = size })
        im:SetRenderTransformAngle(0)
        im:SetColorAndOpacity(colour)
    end
    local caption = Kit.text(parent, { text = "", wrap = false })
    caption.Slot:SetHorizontalAlignment(2)
    Kit.text(parent, { text = "drag to turn the cube", wrap = false, note = true }).Slot:SetHorizontalAlignment(2)
    local points = {}
    local function draw()
        used.px, used.dot = 0, 0
        for _, f in ipairs(FACES) do
            if facing(f[1]) then
                local c = f[2]
                local p = {}
                for i = 1, 4 do local x, y = project(c[i]); p[i] = { x, y } end
                local s = SHADE[f[1][3] > 0 and 1 or (f[1][3] < 0 and 3 or 2)]
                local fill = { R = s[1], G = s[2], B = s[3], A = 1 }
                -- (bands along the side 1-2, stepping to the side 4-3; a band's thickness: the step across it)
                local ux, uy, vx, vy = p[2][1] - p[1][1], p[2][2] - p[1][2], p[4][1] - p[1][1], p[4][2] - p[1][2]
                local thick = math.abs(ux * vy - uy * vx) / math.sqrt(ux * ux + uy * uy) / LINES + 1
                for k = 1, LINES do
                    local t = (k - 0.5) / LINES
                    line(p[1][1] + vx * t, p[1][2] + vy * t, p[2][1] + vx * t, p[2][2] + vy * t, thick, fill)
                end
                for i = 1, 4 do
                    local q = p[i % 4 + 1]
                    line(p[i][1], p[i][2], q[1], q[2], 2.5, { R = 0.79, G = 0.65, B = 1, A = 1 })
                end
            end
        end
        local now = get()
        points = {}
        for x = -1, 1 do for y = -1, 1 do for z = -1, 1 do
            local p = { x, y, z }
            if visible(p) then
                local sx, sy = project(p)
                points[#points + 1] = { p = p, x = sx, y = sy }
            end
        end end end
        local mark
        for _, e in ipairs(points) do
            local on = math.abs(e.p[1] - now[1]) + math.abs(e.p[2] - now[2]) + math.abs(e.p[3] - now[3]) < 1e-3
            if on then mark = e else dot(e.x, e.y, 10, { R = 0.85, G = 0.78, B = 1, A = 1 }) end
        end
        -- (the point picked: also one off the dots, typed or picked on a face)
        local mx, my = project(now)
        dot(mx, my, 18, { R = 1, G = 1, B = 1, A = 1 })
        dot(mx, my, 14, { R = 1, G = 0.44, B = 0.71, A = 1 })
        for kind, list in pairs(pools) do for i = used[kind] + 1, #list do list[i]:SetVisibility(1) end end
        caption:SetText(FText("Contact: " .. name(now)))   -- (what the dot is: the point that touches - user 11-20, "Down or Front?")
    end
    -- The mouse over the place, in its own pixels.
    local function at()
        local pc = R.valid(R.packages.WorldKit.pc())
        if not pc then return nil end
        local m = StaticFindObject(LAYOUT):GetMousePositionOnViewport(pc)
        local r = R.native.widget_rect(box)
        return (m.X - r.left) / math.max(1, r.right - r.left) * W, (m.Y - r.top) / math.max(1, r.bottom - r.top) * H
    end
    -- Shift+click on a face: the point of that face under the mouse.
    local function onFace(mx, my)
        for _, f in ipairs(FACES) do
            local n = f[1]
            if facing(n) then
                local c = f[2]
                local ox, oy = project(c[1])
                local ux, uy = project(c[2]); local vx, vy = project(c[4])
                ux, uy, vx, vy = ux - ox, uy - oy, vx - ox, vy - oy
                local det = ux * vy - uy * vx
                if math.abs(det) > 1e-6 then
                    local s = ((mx - ox) * vy - (my - oy) * vx) / det
                    local t = (ux * (my - oy) - uy * (mx - ox)) / det
                    if s >= 0 and s <= 1 and t >= 0 and t <= 1 then
                        local p = {}
                        for k = 1, 3 do p[k] = c[1][k] + (c[2][k] - c[1][k]) * s + (c[4][k] - c[1][k]) * t end
                        return p
                    end
                end
            end
        end
    end
    UI.on_press(box, function()
        local x0, y0 = at()
        if not x0 then return end
        local az0, el0, moved = view.az, view.el, false
        local function drag()
            if not R.valid(box) then return end
            local x, y = at()
            if R.native.key_down(R.codes.LEFT_MOUSE) then
                if x and math.abs(x - x0) + math.abs(y - y0) > 3 then moved = true end
                if moved then
                    view.az = az0 - (x - x0) * 0.8
                    view.el = math.max(-80, math.min(80, el0 + (y - y0) * 0.6))
                    draw()
                end
                return R.next_frame(drag)
            end
            if moved or not x then return end
            if R.native.key_down(R.codes.SHIFT) then
                local p = onFace(x, y)
                if p then set(p); return draw() end
            end
            local best, bd = nil, 14
            for _, e in ipairs(points) do
                local d = math.sqrt((e.x - x) ^ 2 + (e.y - y) ^ 2)
                if d < bd then best, bd = e, d end
            end
            if best then set(best.p); draw() end
        end
        drag()
    end, { area = true })
    draw()
    return box, draw
end
return T
end
