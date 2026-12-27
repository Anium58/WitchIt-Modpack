--[[
  CreativeTools - groups + object explorer (loaded by main.lua)

  Groups travel inside the map as its optional map data `anium.groups` (MAPDATA.md): written when the map is
  saved, read when it is loaded. Maps still load in the vanilla game. Objects are recognised again by
  class + position (to the centimetre).
  Groups can hold objects and other groups, any number of them.
  Export / import: this mod's groups\library\<name>.txt (+ index.txt) - a group with all its
  objects (type, position from the group's bottom middle, rotation, size, materials, light colour, names),
  placed again with the game's own "place object" function (host only).
]]
return function(C)
local Kit, W, WK, log = C.Kit, C.W, C.WK, C.log
local valid, addrOf = WK.valid, WK.addrOf
local GDIR = C.dir .. "groups\\"   -- (this mod's own folder, wherever it is installed)

local function clsName(a) return a:GetClass():GetFName():ToString() end
local function niceClass(n) return (n:gsub("^BP_", ""):gsub("^B_", ""):gsub("_C$", "")) end
-- readable name from the class ("B_WoodenBarStool_C" -> "Wooden Bar Stool"). The game's own display names are
-- localized texts (FText) - reading those from Lua is a crash suspect, so they are not used.
local function prettyClass(n)
    local t = niceClass(n):gsub("_", " ")
    t = t:gsub("(%l)(%u)", "%1 %2"):gsub("(%a)(%d)", "%1 %2")
    return t
end
local function classPath(a) return a:GetClass():GetFullName():match("^%S+%s+(.+)$") end
local function loc(a) local l = a:K2_GetActorLocation(); return { X = l.X, Y = l.Y, Z = l.Z } end
local pathOf = WK.fullName

-- ---------------------------------------------------------------- data
-- The groups data of one level (or one map loaded into it): made anew as a level begins and as a map's data is
-- loaded - nowhere else (TODO 323: a fresh level's data was tied to it only at the first selection, which wiped a
-- group or a curve made before it). level: this data's own mark - an undo step of another level's or map's data
-- is never put back into it. focus: the row clicked last (a group id or an object's path of THIS data: another
-- map's "g1" is another group). msg, warn: the Explorer's status line - of this data too (live VM2 23.11: "grouped 5
-- item(s)" stayed on the next map).
local G
local function reset()
    G = { level = {}, groups = {}, objs = {}, byActor = {}, actorOf = {},
        nextG = 1, nextO = 1, prevSel = {}, single = G and G.single or false }
end
reset()
local snapshot, later, showMsg   -- (defined further down)
C.R.on('world_begin', function() reset(); showMsg() end)

local function ser(v, ind)
    ind = ind or ""
    if type(v) == "table" then
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        local out = { "{\n" }
        for _, k in ipairs(keys) do
            local kk = type(k) == "number" and ("[" .. k .. "]") or ("[" .. string.format("%q", k) .. "]")
            out[#out + 1] = ind .. "  " .. kk .. " = " .. ser(v[k], ind .. "  ") .. ",\n"
        end
        out[#out + 1] = ind .. "}"
        return table.concat(out)
    elseif type(v) == "string" then return string.format("%q", v)
    elseif type(v) == "number" then return string.format("%.17g", v)
    else return tostring(v) end
end


-- all objects that belong to the map (blocks, props, lights, switches ...); found again after the
-- objects changed (G.objectsChanged)
-- (made anew each time: objects of the game are never kept from one frame to the next, they may be
-- gone without telling - a placement preview, a deleted object; live 11-19)
-- (the list is found again only when objects came or went, a level began or an object was renamed:
-- every selection change found it again, thousands of engine calls a click, user 11-20 'the explorer
-- lags'; the objects of it are checked valid at each use, never trusted from an earlier frame)
local cached   -- {list = the objects, facts = address -> {path, cls, base}}
local function liveObjects()
    if cached then
        local out = {}
        for _, a in ipairs(cached.list) do if valid(a) then out[#out + 1] = a end end
        return out
    end
    local out, seen = {}, {}
    -- (the classes by their short names: WorldKit's paths, and the action props)
    for _, cn in ipairs({ WK.PLACEABLE:match("%.([^.]+)$"), WK.PROP:match("%.([^.]+)$"), "B_StaticMeshActionProp_C" }) do
        for _, a in ipairs(FindAllOf(cn) or {}) do
            if valid(a) and not WK.gone(a) then   -- (deleted: the engine still finds it a while, live 11-20)
                local key = tostring(addrOf(a))
                local p = pathOf(a)
                if not seen[key] and p and not p:find("Default__", 1, true) and not p:find("/Engine/Transient", 1, true)
                    and not WK.isA(a, WK.WORLD_PROPERTIES) then
                    seen[key] = true; out[#out + 1] = a
                end
            end
        end
    end
    cached = { list = out, facts = {} }
    return out
end
-- What a row shows of an object, asked of the engine once per list.
local function facts(a)
    local key = tostring(addrOf(a))
    local f = cached and cached.facts[key]
    if not f then
        f = { path = pathOf(a), cls = clsName(a) }
        local _, kind = C.R.packages.MapMarkers.marker(a)
        f.base = kind and kind.title or prettyClass(f.cls)
        if cached then cached.facts[key] = f end
    end
    return f
end

-- An object's key <-> its path: actorOf is the record, byActor its index, both set here only (audit 11-20:
-- four places wrote the pair and an undo with a rename could leave them apart).
local function bind(g, k, p)
    local old = g.actorOf[k]
    if old and g.byActor[old] == k then g.byActor[old] = nil end
    g.actorOf[k] = p
    if p then g.byActor[p] = k end
end
local function reindex(g)
    g.byActor = {}
    for k, p in pairs(g.actorOf) do g.byActor[p] = k end
end
-- stable key of an object (made when it is first grouped / renamed)
local function keyOf(a, create)
    local p = pathOf(a)
    if not p then return nil end
    local k = G.byActor[p]
    if k and not G.objs[k] then bind(G, k, nil); k = nil end   -- stale entry (object dropped)
    if k or not create then return k end
    k = "o" .. G.nextO
    G.nextO = G.nextO + 1
    local l = loc(a)
    G.objs[k] = { cls = clsName(a), x = l.X, y = l.Y, z = l.Z }
    bind(G, k, p)
    return k
end
-- (a deleted object is gone at once, though the engine still finds it a while - WorldKit's gone)
local function actorOf(k)
    local a = WK.resolve(G.actorOf[k])
    if a and WK.gone(a) then return nil end
    if a then G.seen = G.seen or {}; G.seen[k] = true end
    return a
end

-- An object that is another one now (WorldKit's on_renamed: undo placed it again under a new name, Replace put a new
-- one in its place) stays the same member: its key follows the name, now and in the groups an undo brings back
-- (deleting a member keeps the groups in the step first).
local renamed = {}
local function follow(g, old, new)
    local k = g.byActor[old]
    if k then bind(g, k, new) end
end
WK.on_renamed(function(old, new) renamed[old] = new; follow(G, old, new); cached = nil end)
C.R.on('world_end', function() renamed = {}; cached = nil end)
WK.on_deleting(function(list)
    for _, a in ipairs(list) do if G.byActor[pathOf(a) or ""] then C.undoGroups(snapshot); return end end
end)
-- Bring the stored objects up to date: each one's object as it is now (its type and place - a Replace's new object
-- is another type); deleted objects and empty groups drop out.
local function tidy()
    later()
    -- current positions of everything we know (objects that were deleted in the game drop out)
    local objs = {}
    for k, o in pairs(G.objs) do
        local a = actorOf(k)
        if a then
            local l = loc(a)
            objs[k] = { cls = clsName(a), x = l.X, y = l.Y, z = l.Z, name = o.name, parent = o.parent }
        elseif not (G.seen and G.seen[k]) then
            -- never found in this session (not loaded yet, or not found again by type + place): keep it, so a
            -- slow load or a missed match never wipes groups / curve models. Only objects that WERE here and
            -- are gone now (deleted in the game) drop out.
            objs[k] = o
        end
    end
    G.objs = objs
    -- empty groups go away
    for _ = 1, 50 do
        local used = {}
        for _, o in pairs(G.objs) do if o.parent then used[o.parent] = true end end
        for _, g in pairs(G.groups) do if g.parent then used[g.parent] = true end end
        local removed = false
        for id in pairs(G.groups) do if not used[id] then G.groups[id] = nil; removed = true end end
        if not removed then break end
    end
end
-- The map data `anium.groups`: what a map save writes, and what a map load gives back.
local function record()
    tidy()
    if next(G.groups) == nil and next(G.objs) == nil and not G.curves then return nil end
    return { version = 1, nextG = G.nextG, nextO = G.nextO, groups = G.groups, objs = G.objs, curves = G.curves }
end
local resolveAll
local function loadRecord(data, mapName)
    reset()
    -- (a loaded map's objects are all new: the list found before it is the last map's - WorldKit tells their change
    -- a frame later; live VM2 23.11: with the Explorer open, a map loaded again showed its group "(0)")
    cached = nil
    G.mapName = mapName
    showMsg()
    if type(data) == "table" then
        G.groups = type(data.groups) == "table" and data.groups or {}
        G.objs = type(data.objs) == "table" and data.objs or {}
        G.nextG = tonumber(data.nextG) or 1
        G.nextO = tonumber(data.nextO) or 1
        G.curves = type(data.curves) == "table" and data.curves or nil
    end
    resolveAll()
    later()
end
-- find the actors of stored objects again (class + position)
resolveAll = function()
    local missing = 0
    for k in pairs(G.objs) do if not actorOf(k) then missing = missing + 1 end end
    if missing == 0 then return end
    local byClass = {}
    for _, a in ipairs(liveObjects()) do
        local p = pathOf(a)
        if p and not G.byActor[p] then
            local c = clsName(a)
            byClass[c] = byClass[c] or {}
            table.insert(byClass[c], { a = a, p = p, l = loc(a) })
        end
    end
    for k, o in pairs(G.objs) do
        if not actorOf(k) then
            local best, bd = nil, 3.0
            for _, c in ipairs(byClass[o.cls] or {}) do
                if not c.used then
                    local d = math.abs(c.l.X - o.x) + math.abs(c.l.Y - o.y) + math.abs(c.l.Z - o.z)
                    if d < bd then best, bd = c, d end
                end
            end
            if best then
                best.used = true
                bind(G, k, best.p)
            end
        end
    end
end

-- ---------------------------------------------------------------- group queries / edits
local function rootOf(gid)
    while gid and G.groups[gid] and G.groups[gid].parent do gid = G.groups[gid].parent end
    return gid
end
local function groupOfActor(a)
    local k = keyOf(a, false)
    return k and G.objs[k] and G.objs[k].parent or nil
end
-- Two objects of one (top) group.
local function together(a, b)
    local g, h = groupOfActor(a), groupOfActor(b)
    return g ~= nil and h ~= nil and rootOf(g) == rootOf(h)
end
local function kidsOf(gid)
    local gs, os_ = {}, {}
    for id, g in pairs(G.groups) do if g.parent == gid then gs[#gs + 1] = id end end
    for k, o in pairs(G.objs) do if o.parent == gid then os_[#os_ + 1] = k end end
    return gs, os_
end
local function membersOf(gid, out, depth)
    out = out or {}
    depth = depth or 0
    if depth > 100 then return out end
    local gs, os_ = kidsOf(gid)
    for _, k in ipairs(os_) do local a = actorOf(k); if a then out[#out + 1] = a end end
    for _, id in ipairs(gs) do membersOf(id, out, depth + 1) end
    return out
end
local function groupName(gid) local g = G.groups[gid]; return g and g.name or ("Group " .. tostring(gid)) end

-- select exactly these actors (add = keep the current selection)
local function selectOnly(pc, list, add)
    WK.quietSelection(0.8)
    WK.selectMany(pc, list, add)
end
-- undo support: a full copy of the group data (restore puts it back and saves)
local function deep(t, depth)
    if type(t) ~= "table" or (depth or 0) > 20 then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = deep(v, (depth or 0) + 1) end
    return o
end
snapshot = function()
    return { groups = deep(G.groups), objs = deep(G.objs), actorOf = deep(G.actorOf),
        nextG = G.nextG, nextO = G.nextO, level = G.level }
end
local function restore(snap)
    if not snap or snap.level ~= G.level then return end
    G.groups, G.objs, G.actorOf = deep(snap.groups), deep(snap.objs), deep(snap.actorOf)
    reindex(G)   -- (the index made from the record, not kept beside it)
    for old, new in pairs(renamed) do follow(G, old, new) end
    G.nextG, G.nextO = math.max(G.nextG, snap.nextG), math.max(G.nextO, snap.nextO)
    tidy()
end
-- A new, empty group within parent (nil: a top one), named label and its number.
local function newGroup(label, parent)
    local id = "g" .. G.nextG
    G.groups[id] = { name = label .. " " .. G.nextG, parent = parent, open = false }
    G.nextG = G.nextG + 1
    return id
end
-- What these objects are, by keys: the groups that are among them whole (of nested ones the outermost), and the objects
-- of none of those.
local function wholes(keys)
    local has, known = {}, {}
    for _, k in ipairs(keys) do has[k] = true end
    local function whole(gid)
        if known[gid] == nil then
            local gs, os_ = kidsOf(gid)
            known[gid] = true
            for _, k in ipairs(os_) do if not has[k] and actorOf(k) then known[gid] = false end end
            for _, id in ipairs(gs) do if not whole(id) then known[gid] = false end end
        end
        return known[gid]
    end
    local groups, objs, taken = {}, {}, {}
    for _, k in ipairs(keys) do
        local gid, top = G.objs[k].parent, nil
        while gid and G.groups[gid] and whole(gid) do top = gid; gid = G.groups[gid].parent end
        if not top then objs[#objs + 1] = k
        elseif not taken[top] then taken[top] = true; groups[#groups + 1] = top end
    end
    return groups, objs
end
-- put these (new) objects into one new group and select them (curve / copies); the whole groups among them stay groups in it
local function groupActors(pc, actors, label)
    if #actors == 0 then return false, "nothing to group" end
    C.undoGroups(snapshot)
    local keys = {}
    for _, a in ipairs(actors) do keys[#keys + 1] = keyOf(a, true) end
    local groups, objs = wholes(keys)
    local id = newGroup(label or "Group")
    for _, gid in ipairs(groups) do G.groups[gid].parent = id end
    for _, k in ipairs(objs) do G.objs[k].parent = id end
    tidy()
    selectOnly(pc, actors, false)
    return true, "grouped into " .. G.groups[id].name
end
-- The copies of a whole group are a group of their own, its groups in it (Anium 24.12: "it ungroups a group when I
-- duplicate it (it should auto create new one)"); a piece copied alone is in none. Names: the group's, with its own
-- number; a renamed object's as it is. Part of the copy's undo step.
W.copies.on(function(made)
    local keys, copyOf = {}, {}
    for _, p in ipairs(made) do
        local k = keyOf(p[1], false)
        if k then keys[#keys + 1] = k; copyOf[k] = p[2] end
    end
    local groups = wholes(keys)
    if #groups == 0 then return end
    C.undoGroups(snapshot)
    local function copy(gid, parent)
        local id = newGroup(groupName(gid):gsub("%s+%d+$", ""), parent)
        local gs, os_ = kidsOf(gid)
        for _, k in ipairs(os_) do
            local o = copyOf[k] and G.objs[keyOf(copyOf[k], true)]
            if o then o.parent, o.name = id, G.objs[k].name end
        end
        for _, sub in ipairs(gs) do copy(sub, id) end
    end
    for _, gid in ipairs(groups) do copy(gid) end
    tidy()
    log("copies: " .. #groups .. " group(s) of their own")
end)

-- Ctrl+G: everything selected (whole groups of the selected objects) into one new group
local function groupSelection(pc)
    if not C.Core.owns() then return false, "only the host can group" end
    local sel = WK.selection(pc)
    local items, seen = {}, {}
    for _, a in ipairs(sel) do
        local g = groupOfActor(a)
        local r = g and rootOf(g)
        if r then
            if not seen["g" .. r] then seen["g" .. r] = true; items[#items + 1] = { "g", r } end
        else
            local k = keyOf(a, true)
            if k and not seen["o" .. k] then seen["o" .. k] = true; items[#items + 1] = { "o", k } end
        end
    end
    if #items < 2 then return false, "select at least two objects / groups to group them" end
    C.undoGroups(snapshot)
    local id = newGroup("Group")
    for _, it in ipairs(items) do
        if it[1] == "g" then G.groups[it[2]].parent = id else G.objs[it[2]].parent = id end
    end
    tidy()
    return true, "grouped " .. #items .. " item(s) into " .. G.groups[id].name
end
-- Ctrl+U: take apart the (top) groups of the selection, one level
local function ungroupSelection(pc)
    local sel = WK.selection(pc)
    local roots = {}
    for _, a in ipairs(sel) do local g = groupOfActor(a); local r = g and rootOf(g); if r then roots[r] = true end end
    local n = 0
    if next(roots) then C.undoGroups(snapshot) end
    for gid in pairs(roots) do
        local g = G.groups[gid]
        if g then
            for _, og in pairs(G.groups) do if og.parent == gid then og.parent = g.parent end end
            for _, o in pairs(G.objs) do if o.parent == gid then o.parent = g.parent end end
            G.groups[gid] = nil
            n = n + 1
        end
    end
    if n == 0 then return false, "nothing selected is in a group" end
    tidy()
    return true, "ungrouped " .. n .. " group(s)"
end


-- clicking one piece of a group selects the whole group (unless "single pieces" is on, or E is held)
-- Whether clicks and frames pick single pieces instead of whole groups: the explorer's switch, or its key
-- held - one answer for both (audit 11-20: a frame ignored the key).
local function singlePieces() return G.single or W.keyHeld("single_pick") end
local function selected(pc, sel)
    later()
    local now = {}
    for _, a in ipairs(sel) do now[tostring(addrOf(a))] = a end
    -- (every selected piece, not only those new since the last look: live VM2 11-21 a click in the empty level
    -- cleared the selection without telling this, the old one counted as still selected, and the next click on a
    -- piece of that group picked the piece alone - its group whole whenever one of it is in, unless single pieces)
    local added = {}
    for _, a in pairs(now) do added[#added + 1] = a end
    G.prevSel = now
    if #added == 0 or WK.selectionQuiet() or not C.get("groupSelect") then return end
    if singlePieces() then return end
    local want = {}
    for _, a in ipairs(added) do
        local g = groupOfActor(a)
        local r = g and rootOf(g)
        if r then for _, m in ipairs(membersOf(r)) do if not now[tostring(addrOf(m))] then want[#want + 1] = m; now[tostring(addrOf(m))] = m end end end
    end
    if #want > 0 then
        WK.quietSelection(0.8)
        WK.selectMany(pc, want, true)
        G.prevSel = now
    end
end

-- ---------------------------------------------------------------- explorer panel
local E = { page = 1, filter = "", focus = nil, key = nil }
local PER_PAGE = 100
-- (a map marker (a cauldron, a teleporter, ...) by its kind's name, not its block's class)
local function displayName(a)
    local f = facts(a)
    local k = f.path and G.byActor[f.path]
    if k and G.objs[k] and G.objs[k].name then return G.objs[k].name end
    return f.base
end
-- the flattened tree: { kind="g", id, depth } or { kind="o", path, name, cls, depth }: an object row
-- keeps what it shows and its object's path, never the object (it may go before the list is new)
local function objectRow(a, depth) local f = facts(a); return { kind = "o", path = f.path, name = displayName(a), cls = f.cls, depth = depth } end
local function byName(list)
    local named = {}
    for _, a in ipairs(list) do named[#named + 1] = { a = a, name = displayName(a) } end
    table.sort(named, function(x, y) return x.name < y.name end)
    local out = {}
    for i, n in ipairs(named) do out[i] = n.a end
    return out
end
local function rows()
    local out = {}
    local filter = (E.filter or ""):lower()
    local live = liveObjects()
    if filter ~= "" then
        for id in pairs(G.groups) do if groupName(id):lower():find(filter, 1, true) then out[#out + 1] = { kind = "g", id = id, depth = 0 } end end
        for _, a in ipairs(live) do
            local n = displayName(a)
            if n:lower():find(filter, 1, true) or facts(a).cls:lower():find(filter, 1, true) then out[#out + 1] = objectRow(a, 0) end
        end
        return out
    end
    local function addGroup(id, depth)
        out[#out + 1] = { kind = "g", id = id, depth = depth }
        if G.groups[id].open and depth < 50 then
            local gs, os_ = kidsOf(id)
            table.sort(gs, function(a, b) return groupName(a) < groupName(b) end)
            for _, cid in ipairs(gs) do addGroup(cid, depth + 1) end
            local acts = {}
            for _, k in ipairs(os_) do local a = actorOf(k); if a then acts[#acts + 1] = a end end
            for _, a in ipairs(byName(acts)) do out[#out + 1] = objectRow(a, depth + 1) end
        end
    end
    local roots = {}
    for id, g in pairs(G.groups) do if not g.parent then roots[#roots + 1] = id end end
    table.sort(roots, function(a, b) return groupName(a) < groupName(b) end)
    for _, id in ipairs(roots) do addGroup(id, 0) end
    local loose = {}
    for _, a in ipairs(live) do
        local k = G.byActor[facts(a).path]
        if not (k and G.objs[k] and G.objs[k].parent) then loose[#loose + 1] = a end
    end
    for _, a in ipairs(byName(loose)) do out[#out + 1] = objectRow(a, 0) end
    return out
end

local function boxText(tb) return tb:GetText():ToString() end

-- object pictures (pictures.lua), shown in a plain Image - no game widgets are created. Asked for as a row shows one,
-- never waited for: the picture is put when it is in; an object without one has none.
local ICON = 44
-- An object's picture in parent, size px square (empty until it is in, or when there is none).
local function picture(parent, cname, size)
    local tree = parent:GetOuter()
    local box = WK.construct("SizeBox", tree)
    local px = size or ICON
    box:SetWidthOverride(px); box:SetHeightOverride(px)
    local slot = parent:AddChild(box)
    -- (keep the icon square: HorizontalBox defaults to VAlign_Fill, which stretched 44x44 icons to the 2-line row height)
    if slot then
        if slot.SetVerticalAlignment then slot:SetVerticalAlignment(2) end
        if slot.SetHorizontalAlignment then slot:SetHorizontalAlignment(2) end
    end
    C.pictureOf(cname, function(texture)
        if not valid(box) then return end
        local img = WK.construct("Image", tree)
        img:SetBrushFromTexture(texture, false)
        box:SetContent(img)
    end)
    return box
end

-- ---------------------------------------------------------------- export / import (group library)
-- (in the mods' saved files, made here: the mod's own folder had no library folder - live VM2 11-21 "could not
-- write", export never worked - and an update of the mod would take it away)
local LIB = C.R.saved_root .. "CreativeToolsPlus/library/"
pcall(C.R.prepare_directory, "CreativeToolsPlus")
pcall(C.R.prepare_directory, "CreativeToolsPlus/library")
-- (every group file in the folder, a file someone gave you too - user 11-21 "where is import": a file dropped in
-- the folder did not show unless its name was added to index.txt; index.txt keeps the ones taken off the list)
local function libIndex()
    local t, seen, hidden = {}, {}, {}
    for line in (W.readFile(LIB .. "index.txt") or ""):gmatch("[^\r\n]+") do
        local n = line:match("^%s*%-%s*(.-)%s*$")
        if n and n ~= "" then hidden[n] = true end
    end
    local ok, files = pcall(C.R.native.file_list, LIB)
    for _, f in ipairs(ok and files or {}) do
        local n = tostring(f):match("([^\\/]+)%.txt$")
        if n and n:lower() ~= "index" and not hidden[n] and not seen[n] then seen[n] = true; t[#t + 1] = n end
    end
    table.sort(t, function(a, b) return a:lower() < b:lower() end)
    return t
end
-- The list shown in Import (the player's: a file stays when it is taken off the list), written in one place.
local function writeIndex(names)
    -- (the files taken off the list, one "-name" line each: every other group file in the folder shows)
    local lines = {}
    for _, n in ipairs(names) do lines[#lines + 1] = "-" .. n end
    return W.writeFile(LIB .. "index.txt", "; group files taken off the Library list (\"-name\"); every other .txt here shows\n" .. table.concat(lines, "\n") .. "\n")
end
local libInfoCache = {}
local function libInfo(name)
    local c = libInfoCache[name]
    if c then return c end
    local info = { name = name, count = "?", map = "?", date = "" }
    local text = W.readFile(LIB .. name .. ".txt")
    if text then
        info.count = text:match('\n  %["count"%] = (%d+)') or info.count
        info.map = text:match('\n  %["map"%] = "([^"]*)"') or info.map
        info.date = text:match('\n  %["date"%] = "([^"]*)"') or ""
        info.group = text:match('\n  %["name"%] = "([^"]*)"') or name
    else
        info.missing = true
    end
    libInfoCache[name] = info
    return info
end
local function safeName(n) return (n:gsub("[^%w%-_ ]", "_"):sub(1, 60)) end
local function readBool(a, prop)
    local v = a[prop]
    if type(v) == "boolean" then return v end
end
-- the group to export: the clicked group row, else the top group of the selection
local function exportRoot(pc)
    if G.focus and G.focus.kind == "g" and G.groups[G.focus.id] then return G.focus.id end
    for _, a in ipairs(WK.selection(pc)) do local g = groupOfActor(a); if g then return rootOf(g) end end
end
local function exportGroup(pc)
    local root = exportRoot(pc)
    if not root then return false, "click a group row (or select a grouped object) first" end
    local members = membersOf(root)
    if #members == 0 then return false, "that group has no objects in this map" end
    local c, mn = WK.groupBox(members)
    local base = { X = c.X, Y = c.Y, Z = mn.Z }        -- bottom middle of the group
    -- (the name its author gave the map: the file may be given to others - it had the map file's whole path, with the
    -- author's Windows user name, in it and in its own name, TODO 404)
    local mapName = G.mapName or "?"
    local data = { version = 1, name = groupName(root), map = mapName, date = os.date("%Y-%m-%d %H:%M"), groups = {}, objs = {} }
    local stored, place = {}, {}   -- (the objects as stored, and each one's number there)
    local function walk(gid, depth)
        if depth > 100 then return end
        data.groups[gid] = { name = groupName(gid), parent = (gid ~= root) and G.groups[gid].parent or nil }
        local gs, os_ = kidsOf(gid)
        for _, k in ipairs(os_) do
            local a = actorOf(k)
            if a then
                local l, r, sc = a:K2_GetActorLocation(), a:K2_GetActorRotation(), a:GetActorScale3D()
                local rec = { cls = classPath(a), x = l.X - base.X, y = l.Y - base.Y, z = l.Z - base.Z,
                    pitch = r.Pitch, yaw = r.Yaw, roll = r.Roll, sx = sc.X, sy = sc.Y, sz = sc.Z,
                    parent = gid, name = G.objs[k].name, mat = WK.isA(a, WK.PLACEABLE) and C.R.values(a.SavedMaterialIndices) or nil,
                    act = readBool(a, "Activated"), awake = readBool(a, "StartAwake"), frozen = readBool(a, "IsFreezed"),
                    breaks = readBool(a, "BreaksAfterUse") }
                if WK.isA(a, WK.LIGHT) then local col = a.Color; rec.color = { col.X, col.Y, col.Z } end
                if rec.cls then data.objs[#data.objs + 1] = rec; stored[#data.objs] = a; place[addrOf(a)] = #data.objs end
            end
        end
        for _, cid in ipairs(gs) do walk(cid, depth + 1) end
    end
    walk(root, 0)
    -- (a switch's links to the group's objects, by their numbers)
    for i, a in ipairs(stored) do
        local links = {}
        for _, target in ipairs(W.links.targets(a) or {}) do links[#links + 1] = place[addrOf(target)] end
        if #links > 0 then data.objs[i].links = links end
    end
    data.root = root
    data.count = #data.objs
    -- a file name of its own (group names like "Group 1" repeat in every map)
    local base = safeName(data.name .. " - " .. mapName)
    local fname, n = base, 1
    local idx0 = libIndex()
    local taken = {}
    for _, x in ipairs(idx0) do taken[x] = true end
    while taken[fname] or W.readFile(LIB .. fname .. ".txt") do n = n + 1; fname = base .. " (" .. n .. ")" end
    local ok = W.writeFile(LIB .. fname .. ".txt", "-- CreativeTools exported group\nreturn " .. ser(data) .. "\n")
    if not ok then return false, "could not write " .. LIB .. fname .. ".txt (is the library folder there?)" end
    -- (the new file shows by itself - the list is the folder's files; one taken off before under this name comes back)
    local off = {}
    for line in (W.readFile(LIB .. "index.txt") or ""):gmatch("[^\r\n]+") do
        local n = line:match("^%s*%-%s*(.-)%s*$")
        if n and n ~= "" and n ~= fname then off[#off + 1] = n end
    end
    writeIndex(off)
    libInfoCache[fname] = nil   -- (what the list says of it is read again)
    E.libPick = fname
    return true, "exported '" .. data.name .. "' (" .. #data.objs .. " objects) as '" .. fname .. "'"
end
local importGroup1
local function importGroup(pc, name)
    WK.undo.begin("import " .. name)
    return C.R.finally(importGroup1, WK.undo.finish, pc, name)
end
importGroup1 = function(pc, name)
    if not C.Core.owns() then return false, "only the host can place objects" end
    C.undoGroups(snapshot)
    local text = W.readFile(LIB .. safeName(name) .. ".txt")
    if not text then return false, "no file " .. LIB .. safeName(name) .. ".txt" end
    -- (a library file may come from someone else: one that does not read is told, not run)
    local fn = _G.load(text, "import", "t", {})
    local ok, data = pcall(fn or function() end)
    if not ok or type(data) ~= "table" or type(data.objs) ~= "table" then return false, "the file could not be read" end
    local at = WK.screenPoint(pc)   -- (the surface in the middle of the screen, or 6 m in front)
    -- new group ids
    local map = {}
    for gid in pairs(data.groups or {}) do map[gid] = "g" .. G.nextG; G.nextG = G.nextG + 1 end
    for gid, g in pairs(data.groups or {}) do
        G.groups[map[gid]] = { name = g.name, parent = g.parent and map[g.parent] or nil, open = false }
    end
    local made, failed = 0, 0
    local placed, byNumber = {}, {}
    for i, o in ipairs(data.objs) do
        local a, err = WK.spawn(pc, o.cls, { X = at.X + o.x, Y = at.Y + o.y, Z = at.Z + o.z },
            { Pitch = o.pitch or 0, Yaw = o.yaw or 0, Roll = o.roll or 0 }, { X = o.sx or 1, Y = o.sy or 1, Z = o.sz or 1 },
            { act = o.act, awake = o.awake, frozen = o.frozen, breaks = o.breaks, color = o.color, mat = o.mat })
        if a then
            made = made + 1
            local k = keyOf(a, true)
            if k then G.objs[k].parent = o.parent and map[o.parent] or nil; G.objs[k].name = o.name end
            placed[#placed + 1] = a
            byNumber[i] = a
        else
            failed = failed + 1
            if err and err:find("limit") then break end
        end
    end
    for i, o in ipairs(data.objs) do
        local targets = {}
        for _, n in ipairs(byNumber[i] and o.links or {}) do targets[#targets + 1] = byNumber[n] end
        W.links.link(byNumber[i], targets)
    end
    tidy()
    if #placed > 0 then selectOnly(pc, placed, false) end
    return made > 0, "imported '" .. tostring(data.name) .. "': " .. made .. " objects" .. (failed > 0 and (", " .. failed .. " failed") or "")

end

-- The status line shows the last message of this level's or map's data (a window built again shows it again; only a
-- new message is logged - TODO 321: each opening logged the one shown, a blank line when there was none).
showMsg = function()
    local s, warnColor = G.msg or "", G.warn
    if E.status and valid(E.status) then
        E.status:SetText(FText(s))
        E.status:SetVisibility(s == "" and 1 or 0)   -- (no message: no line)
        E.status:SetColorAndOpacity({ SpecifiedColor = { R = warnColor and 1 or 0.7, G = warnColor and 0.65 or 0.95, B = warnColor and 0.45 or 0.7, A = 1 }, ColorUseRule = 0 })
    end
end
local function emsg(s, warnColor)
    G.msg, G.warn = s, warnColor
    showMsg()
    log(s)
end

local function goTo(pc, list)
    if #list == 0 then return end
    do
        local c, mn, mx = WK.groupBox(list)
        local ext = math.max(mx.X - mn.X, mx.Y - mn.Y, mx.Z - mn.Z)
        local pawn = pc:K2_GetPawn()
        local r = pc:GetControlRotation()
        local yaw, pitch = math.rad(r.Yaw), math.rad(r.Pitch)
        local fx, fy, fz = math.cos(pitch) * math.cos(yaw), math.cos(pitch) * math.sin(yaw), math.sin(pitch)
        local d = math.max(300, ext * 1.6)
        pawn:K2_TeleportTo({ X = c.X - fx * d, Y = c.Y - fy * d, Z = c.Z - fz * d }, { Pitch = r.Pitch, Yaw = r.Yaw, Roll = 0 })
    end
end

local function setSingle(on)
    G.single = on and true or false
    later()
    return G.single
end

-- ---------------------------------------------------------------- the window (Witch It+ UIKit)
-- The top part (search, buttons, library) is built with the window; the rows below it in a box of
-- their own, built again when the list or the selection changes (so the search filters at once).
local window
local function pcNow() return WK.pc() end
local function refresh() C.R.next_frame(function() if window.shown() then window.refresh() end end) end
-- Keys held with a click (the engine's key codes).
local LEFT, SHIFT, CTRL = C.R.codes.LEFT_MOUSE, C.R.codes.SHIFT, C.R.codes.CTRL
local function held(code) return C.R.native.key_down(code) end
local function rowKey(r) return r.kind == "g" and ("g:" .. r.id) or ("o:" .. tostring(r.path)) end
local function rowActors(r)
    if r.kind == "g" then return membersOf(r.id) end
    local a = WK.resolve(r.path)
    return a and { a } or {}
end
-- A click on a row, as in a file list: alone it selects the row; Ctrl adds it or takes it away;
-- Shift selects the rows from the one clicked before to this one (Ctrl+Shift adds them).
local function clickRow(list, i)
    local pc, r = pcNow(), list[i]
    local ctrl = W.keyHeld("list_add")
    if W.keyHeld("list_range") and E.anchor then
        local from
        for j, x in ipairs(list) do if rowKey(x) == E.anchor then from = j end end
        if from then
            local acts = {}
            for j = math.min(from, i), math.max(from, i) do
                for _, a in ipairs(rowActors(list[j])) do acts[#acts + 1] = a end
            end
            selectOnly(pc, acts, ctrl)
            return
        end
    end
    E.anchor = rowKey(r)
    local acts = rowActors(r)
    if not ctrl then selectOnly(pc, acts, false); return end
    local sel = {}
    for _, a in ipairs(WK.selection(pc)) do sel[tostring(addrOf(a))] = true end
    local all = #acts > 0
    for _, a in ipairs(acts) do if not sel[tostring(addrOf(a))] then all = false end end
    if all then
        WK.quietSelection(0.8)
        pc:DeselectMultipleActors(acts)
    else selectOnly(pc, acts, true) end
end
-- The object of the row clicked last, while it is in the level (deleted: gone at once, WorldKit's gone).
local function focusObject()
    local a = G.focus and G.focus.kind == "o" and WK.resolve(G.focus.path)
    if a and not WK.gone(a) then return a end
end
-- The name of the row clicked last (the rename field shows it; "" once its group or object is gone).
local function focusName()
    if G.focus and G.focus.kind == "g" and G.groups[G.focus.id] then return groupName(G.focus.id) end
    local a = focusObject()
    return a and displayName(a) or ""
end
-- A row clicked: the selection follows (the rows light again a frame later, none is built again), and the
-- rename field shows the row's name (later).
local function clicked(list, i, focus)
    G.focus = focus
    E.named = nil
    clickRow(list, i)
    later()
end
-- Each row's light from the selection: {set(on), members() or path}.
local function paintRows(sel)
    local selSet = {}
    for _, a in ipairs(sel) do selSet[tostring(pathOf(a))] = true end
    for _, row in ipairs(E.lights or {}) do
        local on
        if row.members then
            local members = row.members()
            on = #members > 0
            for _, m in ipairs(members) do if not selSet[tostring(pathOf(m))] then on = false end end
        else on = selSet[tostring(row.path)] == true end
        row.set(on)
    end
end
-- The rows of the page shown: a row by its group or object (WindowKit's keyed list): rows kept
-- change their own texts and lights, only new ones are built, the rest of the window stays.
local function rowOf(box, entry)
    local row = Kit.flow(box)
    local indent = Kit.text(row, { text = "" })
    local cur = entry
    local view = {}
    local function pad() indent.Slot:SetPadding({ Left = 2 + cur.r.depth * 18, Top = 0, Right = 0, Bottom = 0 }) end
    if entry.r.kind == "g" then
        local _, setOpen = Kit.button(row, { label = "+", on_click = function()
            local g = G.groups[cur.r.id]; if g then g.open = not g.open; tidy() end
        end })
        local widget, set = Kit.toggle(row, { label = "", value = false, on_change = function()
            clicked(cur.list, cur.i, { kind = "g", id = cur.r.id })
        end })
        Kit.fill(widget)
        function view.update(e)
            cur = e; pad()
            local g = G.groups[e.r.id]
            setOpen(g and g.open and "-" or "+")
            set(false, groupName(e.r.id) .. "   (" .. #membersOf(e.r.id) .. ")")
        end
        view.light = { set = set, members = function() return membersOf(cur.r.id) end }
    else
        if C.get("explorerIcons") then picture(row, entry.r.cls) end
        local widget, set = Kit.toggle(row, { label = "", wrap = true, value = false, on_change = function()
            clicked(cur.list, cur.i, { kind = "o", path = cur.r.path })
        end })
        Kit.fill(widget)
        function view.update(e)
            cur = e; pad()
            set(false, e.r.name .. "\n" .. e.r.cls)
        end
        view.light = { set = set, path = function() return cur.r.path end }
    end
    view.update(entry)
    return view
end
local function buildRows(pc, sel, list)
    if not (E.list and E.rows and valid(E.rows)) then
        E.rows = (Kit.section(E.rowsHolder, {}))
        E.views = {}
        local _, keyed = Kit.list(E.rows, { key = function(e) return rowKey(e.r) end, build = function(box, e)
            local view = rowOf(box, e); E.views[rowKey(e.r)] = view; return view end })
        E.list = keyed
        E.footer = nil
    end
    local pages = math.max(1, math.ceil(#list / PER_PAGE))
    E.page = math.max(1, math.min(E.page, pages))
    local first = (E.page - 1) * PER_PAGE + 1
    local last = math.min(#list, first + PER_PAGE - 1)
    local entries = {}
    for i = first, last do entries[#entries + 1] = { r = list[i], i = i, list = list } end
    E.list.set(entries)
    local shown = {}
    for _, e in ipairs(entries) do shown[rowKey(e.r)] = true end
    for key in pairs(E.views) do if not shown[key] then E.views[key] = nil end end
    E.lights = {}
    for _, e in ipairs(entries) do
        local view = E.views[rowKey(e.r)]
        if view then
            local l = view.light
            E.lights[#E.lights + 1] = { set = l.set, members = l.members, path = l.path and l.path() }
        end
    end
    -- The page's footer (pages, or the count) is small: made again.
    if E.footer and valid(E.footer) then Kit.remove(E.footer) end
    E.footer = Kit.flow(E.rows)
    if pages > 1 then
        Kit.button(E.footer, { label = "<", on_click = function() E.page = E.page - 1; later() end })
        Kit.fill((Kit.button(E.footer, { label = first .. " - " .. last .. "  /  " .. #list })))
        Kit.button(E.footer, { label = ">", on_click = function() E.page = E.page + 1; later() end })
    else
        Kit.text(E.footer, { text = #list .. " objects / groups", note = true })
    end
    paintRows(sel)
end
local function deleteGroup(pc)
    local root = exportRoot(pc)
    if not root then return emsg("click a group row (or select a grouped object) first", true) end
    local members = membersOf(root)
    WK.undo.begin("delete group")
    C.undoGroups(snapshot)
    pc:DeselectMultipleActors(WK.selection(pc))
    WK.delete(pc, members)
    G.groups[root] = nil
    tidy()
    WK.undo.finish()
    emsg("deleted the group (" .. #members .. " objects) - Undo " .. W.K("undo") .. " brings it back")
    G.focus = nil
end
local function rename()
    local n = boxText(E.rename)
    if n == "" then return emsg("type a name first", true) end
    if G.focus and G.focus.kind == "g" and G.groups[G.focus.id] then G.groups[G.focus.id].name = n; tidy(); emsg("renamed")
    elseif G.focus and G.focus.kind == "o" then
        local a = focusObject()
        local k = a and keyOf(a, true)
        if not k then return emsg("this object cannot be renamed", true) end
        G.objs[k].name = n; tidy(); emsg("renamed")
    else return emsg("click a row first", true) end
    later(); refresh()
end
-- The part above the list stays in sight (user 11-21: only the list of objects and groups scrolls).
local function head(box)
    local function act(fn) return function() local ok, m = fn(pcNow()); if m then emsg(m, not ok) end; later() end end
    E.search = W.input(box, { value = E.filter, hint = "search name / type", on_change = function(f) E.filter = f; E.page = 1; later() end })
    local r1 = Kit.flow(box)
    Kit.fill((Kit.button(r1, { label = "Group  " .. W.K("group"), on_click = act(groupSelection) })))
    Kit.fill((Kit.button(r1, { label = "Ungroup  " .. W.K("ungroup"), on_click = act(ungroupSelection) })))
    Kit.fill((Kit.toggle(r1, { label = "Single pieces", value = G.single, on_change = function(on)
        setSingle(on); emsg(G.single and "single pieces ON: clicks in the level pick one object" or "single pieces OFF: clicks pick whole groups")
    end })))
    local r2 = Kit.flow(box)
    -- (one button: opens every group while any is closed, else closes them all)
    local closed = false
    for _, g in pairs(G.groups) do if not g.open then closed = true end end
    Kit.fill((Kit.button(r2, { label = closed and "Expand all" or "Collapse all", on_click = function()
        for _, g in pairs(G.groups) do g.open = closed end; refresh(); later() end })))
    Kit.fill((Kit.button(r2, { label = "Go to", on_click = function() goTo(pcNow(), WK.selection(pcNow())) end })))
    Kit.fill((Kit.button(r2, { label = "Select all", on_click = function() selectOnly(pcNow(), liveObjects(), false); later() end })))
    Kit.fill((Kit.button(r2, { label = "Delete group", on_click = function() deleteGroup(pcNow()) end })))
    local r3 = Kit.flow(box)
    E.named = focusName()
    E.rename, E.setRename = W.input(r3, { value = E.named, hint = "new name" })
    Kit.fill(E.rename:GetParent())
    Kit.button(r3, { label = "Rename", on_click = rename })
    -- The library of groups saved to files: export the selected group, place a saved one (folded).
    local lib = Kit.section(box, { label = "Library", folded = true })
    Kit.button(lib, { label = "Export group", on_click = function() local ok, m = exportGroup(pcNow()); emsg(m, not ok); refresh() end })
    do
        local idx = libIndex()
        libInfoCache = {}
        if #idx == 0 then Kit.text(lib, { text = "No groups yet: export one, or put a group's .txt file into " .. LIB, note = true }) end
        for _, n in ipairs(idx) do
            local info = libInfo(n)
            local label = (info.group or n) .. "  -  " .. info.count .. " objects, " .. info.map .. (info.date ~= "" and ("  " .. info.date) or "")
                .. (info.missing and "  (file missing)" or "")
            Kit.toggle(lib, { label = label, wrap = true, value = E.libPick == n, on_change = function(on) E.libPick = on and n or nil; refresh() end })
        end
        if #idx > 0 then
            local r5 = Kit.flow(lib)
            Kit.fill((Kit.button(r5, { label = "Place", tooltip = "Place the picked group in the level", on_click = function()
                if not E.libPick then return emsg("click a saved group in the list first", true) end
                local ok, m = importGroup(pcNow(), E.libPick); emsg(m, not ok); later()
            end })))
            Kit.fill((Kit.button(r5, { label = "Remove", tooltip = "Take the picked group off this list (its file stays)", on_click = function()
                if not E.libPick then return emsg("click a saved group in the list first", true) end
                local off = {}
                for line in (W.readFile(LIB .. "index.txt") or ""):gmatch("[^\r\n]+") do
                    local n = line:match("^%s*%-%s*(.-)%s*$")
                    if n and n ~= "" then off[#off + 1] = n end
                end
                off[#off + 1] = E.libPick
                writeIndex(off)
                emsg("removed '" .. E.libPick .. "' from the list (the file stays in " .. LIB .. ")")
                E.libPick = nil; refresh()
            end })))
        end
    end
    local foot = Kit.flow(box)
    E.status = Kit.fill(Kit.text(foot, { text = "" }))
    window.help(W.K("explorer") .. " hides this. Click a row = select it; " .. W.K("list_add") .. "+click adds or removes it; " .. W.K("list_range") .. "+click selects the rows between. Hold " .. W.K("frame_select") .. " and drag in the level: everything in the frame is selected (" .. W.K("frame_add") .. " held too: added to it). Hold " .. W.K("single_pick")
        .. " (or switch Single pieces on): a click in the level picks one object of a group. " .. W.K("go_to") .. " goes to the selection. Library: groups saved to files (groups\\library), placed on any map.")
    showMsg()
end
-- The list: the window's scrolling body.
local function build(box)
    E.rowsHolder = (Kit.section(box, {}))
    E.rows = nil
    later()
end
window = Kit.window{ id = "WitchItUI explorer", title = "Object Explorer", icon = "Explorer", tint = { R = 0.024, G = 0.032, B = 0.06 },
    width = 624, scale = 0.56,   -- (it grows downward with its list: fold up only, no fold down, no focus)
    available = function() local s = C.Core.session(); return s.mode == "creative" and not s.is_playtest end,
    head = head, build = build,
    on_close = function() E.rows, E.rowsHolder, E.search, E.rename, E.status = nil, nil, nil, nil, nil end }

-- In Creative, a frame dragged in the level with the frame key held (Shift unless rebound) selects
-- everything in it instead of the selection, as icons on a desktop; with the add key held too it
-- adds them (both Shift by default: a Shift frame adds; a click on nothing clears the selection). It follows the mouse while the
-- button is held, and the view holds still meanwhile (the game turns the camera with the left
-- button held); a press that does not move is the game's own click.
local EDIT_UI = "/Game/Blueprints/Gamemodes/CreativeMode/PlacementAndEditUI/WB_PlaceAndEditUI.WB_PlaceAndEditUI_C"
local MOVE = 6   -- (px before a press becomes a frame)
local frame
C.R.on('world_end', function() frame = nil end)   -- (its rectangle went with the old level)
local function overUi()
    if Kit.under_mouse() then return true end
    local ui = C.R.find(EDIT_UI)
    return ui ~= nil and ui.IsMouseOverUi == true
end
-- (a plain copy: the engine's vector is not kept from one frame to the next)
local function mouse(pc) local m = WK.libs().layout:GetMousePositionOnViewport(pc); return { X = m.X, Y = m.Y } end
local function frameBounds(f, at)
    return math.min(f.from.X, at.X), math.min(f.from.Y, at.Y), math.max(f.from.X, at.X), math.max(f.from.Y, at.Y)
end
-- The frame: a faint fill and its four edges (canvas slots of a widget on the mods' layer, UIKit's U.overlay: under
-- the tool windows, hidden while a game menu is open - review 23.11, it went straight onto the screen).
local function drawFrame(pc, at)
    if not frame.widget then
        local w, root = C.R.packages.UIKit.overlay(pc, 90)
        frame.parts = {}
        for i = 1, 5 do
            local part = WK.construct("Border", w.WidgetTree)
            part:SetBrushColor(i == 1 and { R = .66, G = .47, B = 1, A = .15 } or { R = .66, G = .47, B = 1, A = .95 })
            frame.parts[i] = root:AddChildToCanvas(part)
        end
        w:SetVisibility(3)   -- (seen, never in the way of the mouse)
        frame.widget = w
    end
    local l, t, r, b = frameBounds(frame, at)
    local width, height, line = r - l, b - t, 1.5
    for i, box in ipairs({ { l, t, width, height }, { l, t, width, line }, { l, b - line, width, line },
        { l, t, line, height }, { r - line, t, line, height } }) do
        frame.parts[i]:SetPosition({ X = box[1], Y = box[2] }); frame.parts[i]:SetSize({ X = box[3], Y = box[4] })
    end
end
-- (f: the frame that ended - live 11-20 it was taken off first and its bounds read a frame already
-- gone: every frame selected nothing)
local function selectInFrame(pc, at, f)
    local L = WK.libs()
    local dpi = L.layout:GetViewportScale(pc)
    local l, t, r, b = frameBounds(f, at)
    -- (adding: to the selection as it was at the press; the game's click on nothing clears it)
    local picked, seen = {}, {}
    for _, a in ipairs(f.kept or {}) do
        local k = tostring(addrOf(a))
        if not seen[k] then seen[k] = true; picked[#picked + 1] = a end
    end
    for _, a in ipairs(liveObjects()) do
        local screen = {}
        if L.statics:ProjectWorldToScreen(pc, a:K2_GetActorLocation(), screen, false) then
            local x, y = screen.X / dpi, screen.Y / dpi
            if x >= l and x <= r and y >= t and y <= b then
                local whole = { a }
                local g = not singlePieces() and groupOfActor(a)
                if g then whole = membersOf(rootOf(g)) end
                for _, m in ipairs(whole) do
                    local k = tostring(addrOf(m))
                    if not seen[k] then seen[k] = true; picked[#picked + 1] = m end
                end
            end
        end
    end
    selectOnly(pc, picked, false)
    later()
end
-- A frame ends in one place, whatever ends it - let go (it selects), the player gone, or a failing step:
-- its rectangle is taken off and frame-select works again (audit 11-20: those left it on the screen and
-- every later frame refused to start).
local function endFrame(pc, at)
    local f = frame
    frame = nil
    if f and f.widget and C.R.valid(f.widget) then
        f.widget:RemoveFromParent()
        if pc and at then selectInFrame(pc, at, f) end
    end
end
local function follow()
    local pc = pcNow()
    if not (frame and pc) then return endFrame() end
    local at = mouse(pc)
    if not held(LEFT) then return endFrame(pc, at) end
    local ok, err = pcall(function()
        pc:SetControlRotation(frame.view)
        if frame.widget or math.abs(at.X - frame.from.X) + math.abs(at.Y - frame.from.Y) > MOVE then drawFrame(pc, at) end
    end)
    if not ok then endFrame(); error(err, 0) end
    C.R.next_frame(follow)
end
-- With the setting "Drag selects" (user 11-20) a plain drag on nothing frames too: a frame after the press
-- the game has had it - when it took nothing (no gizmo or object it drags, nothing it selected) and no tool
-- of ours has it, the frame starts as the mouse moves.
local function plainPress(pc, from, view)
    local tries = 0
    local function check()
        if frame or not held(LEFT) then return end
        -- (placing from the palette: the press places, no frame; a press that selected something is a click on
        -- it - unless "Gizmo-only drag" keeps objects from being picked up: then a drag from one frames too)
        if pc.IsModifyingActor or pc.IsDraggingActor or WK.worldPressed() or C.busy()
            or (#WK.selection(pc) > 0 and not C.get("gizmoOnlyDrag")) or pc.ActorsToPlace:GetArrayNum() > 0 then return end
        local at = mouse(pc)
        if math.abs(at.X - from.X) + math.abs(at.Y - from.Y) > MOVE then
            frame = { from = from, view = view }
            C.R.next_frame(follow)
        elseif tries < 120 then tries = tries + 1; C.R.next_frame(check) end
    end
    C.R.next_frame(check)
end
-- "Gizmo-only drag" (user 11-20): a press on an object's body does not pick it up (the game would drag it
-- along with the camera, StartDraggingSelectedActor) - as a press beside it. Its gizmo still drags it: the
-- yellow centre is axis 3 of the press's TransformTrace, the body axis 4. (With "Drag selects" too, a drag
-- from it frames.)
local pressAxis
C.R.post("/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C:TransformTrace",
    function(_, _, _, axis) pressAxis = axis:get() end)
C.R.pre("/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C:StartDraggingSelectedActor",
    function(pc)
        if not (C.get("gizmoOnlyDrag") and pc:IsLocalController()) then return end
        local hold = pressAxis == 4 and not C.busy()
        C.log("Gizmo-only drag: press axis " .. tostring(pressAxis) .. (hold and ", drag held back" or ", drag allowed"))
        if hold then return true end
    end)
C.R.native.on_input(function(code)
    if code ~= LEFT or frame then return end
    local framing = W.keyHeld("frame_select")
    if not framing and not C.get("dragSelect") then return end
    local s = C.Core.session()
    if s.mode ~= "creative" or s.is_playtest then return end
    local pc = pcNow()
    if not pc or overUi() then return end
    local r = pc:GetControlRotation()
    local view = { Pitch = r.Pitch, Yaw = r.Yaw, Roll = r.Roll }
    if not framing then plainPress(pc, mouse(pc), view); return end
    frame = { from = mouse(pc), kept = W.keyHeld("frame_add") and WK.selection(pc) or nil, view = view }
    C.R.next_frame(follow)
end)

-- A frame after the list, the groups or the selection changed (changes in one frame: one update):
-- the keyed list keeps the rows that stay, each changing itself, and builds only new ones; the rename field
-- follows the row clicked last when its name changed - renamed, its group or object gone, another map's data
-- (TODO 323: it kept "copies 1" after that group was deleted), never over a name being typed otherwise.
local waiting = false
later = function()
    if waiting or not window.shown() then return end
    waiting = true
    C.R.next_frame(function()
        waiting = false
        if not (window.shown() and E.rowsHolder and valid(E.rowsHolder)) then return end
        local pc = pcNow()
        buildRows(pc, WK.selection(pc), rows())
        local name = focusName()
        if E.setRename and name ~= E.named then E.named = name; E.setRename(name) end
    end)
end

return {
    selected = selected, picture = picture, name = displayName, pretty = prettyClass,
    -- objects were placed or deleted: the explorer's list is found again, and the groups lose the deleted ones (a
    -- group left empty goes - TODO 321: one stayed, "(0)")
    objectsChanged = function() cached = nil; tidy() end,
    toggleExplorer = function() window.toggle(); if window.shown() then resolveAll() end; return window.shown() end,
    goTo = function(pc, list) goTo(pc, list) end,
    restore = restore, groupActors = groupActors, together = together,
    select = function(pc, list) selectOnly(pc, list, false) end,
    keyFor = function(a) return keyOf(a, true) end, actorFor = function(k) return actorOf(k) end,
    saveCurves = function(d) G.curves = d; tidy() end, loadCurves = function() return G.curves end,
    record = record, load = loadRecord,
    explorerOn = function() return window.shown() end,
    message = function(s, bad) emsg(s, bad) end,
    group = function(pc) return groupSelection(pc) end,
    ungroup = function(pc) return ungroupSelection(pc) end,
}
end
