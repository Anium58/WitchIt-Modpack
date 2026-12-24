-- Switch links (Anium_58's Switch links mod, part of Creative Tools since 19.12). The game's save
-- (BFL_MapLayoutLoading.StoreMapLayout) numbers the props, blocks and lights of a Creative map for links, but not
-- the switches: each switch is saved with id 0 and a link to another switch (lever -> lever, plate -> lever) is
-- dropped. As the layout is stored, before the game writes it, each switch gets the next number and its live links
-- to other switches. The game's loader reads them, so the map plays without the mod; only its author needs it.
-- Copies too (Anium 20.12: "when duplicating chain of levers / anything connected, it duplicates, but its all
-- disconnected"; user 24.12: every fix of levers needs no mod on the players): the game's copy leaves a switch's
-- targets out, so the copies are linked among themselves as their originals are, with the editor's own link call -
-- links like those the author makes by hand. A target that was not copied stays the original's alone.
-- And a deleted object's links come back with it (undo), and go over to the object Replace puts in its place: the game
-- forgets them with the object.
return function(R,C,WK)
    local SWITCH = "/Game/Blueprints/StaticProps/Placeable/Utility/BP_Switch.BP_Switch_C"
    local function near(a, b) return math.abs(a.X - b.X) < .5 and math.abs(a.Y - b.Y) < .5 and math.abs(a.Z - b.Z) < .5 end
    R.post("/Game/Blueprints/Match/BFL_MapLayoutLoading.BFL_MapLayoutLoading_C:StoreMapLayout",
        function(_, _, props, statics, lights, switches, properties)
            local s = C.session()
            if not (s.is_creative and C.owns(s)) then return end
            local top = -1
            for _, list in ipairs({props, statics, lights, properties}) do
                list:get():ForEach(function(_, entry) top = math.max(top, entry:get().Id) end)
            end
            local live, saved, idOf = R.find_all(SWITCH), {}, {}
            switches:get():ForEach(function(_, entry)
                local record = entry:get()
                top = top + 1
                record.Id = top
                for _, actor in ipairs(live) do
                    if near(actor:K2_GetActorLocation(), record.Location) then
                        idOf[actor:GetAddress()] = top
                        saved[#saved + 1] = {record = record, actor = actor}
                        break
                    end
                end
            end)
            -- A switch's targets in the order of its live list (user 19.12, TODO 394: a press goes through them in that
            -- order, and the loader keeps the file's order): the game's ids are its other targets in that order
            -- (GetSwitchTargetIds skips the switches), each switch target goes back to its place between them.
            local links = 0
            for _, sw in ipairs(saved) do
                local targets = sw.record.SwitchTargets
                local others, order, have, n = R.values(targets), {}, {}, 0
                local live = R.values(sw.actor.TargetList)
                local plain = 0
                for _, target in ipairs(live) do if R.valid(target) and not idOf[target:GetAddress()] then plain = plain + 1 end end
                for _, target in ipairs(live) do
                    local id = R.valid(target) and idOf[target:GetAddress()]
                    -- (a target the game left out of its ids - one not saved - leaves the others' places unknown: then
                    -- the switches go after them, as before)
                    if not id and R.valid(target) and plain == #others then n = n + 1; id = others[n] end
                    if id and not have[id] then order[#order + 1] = id; have[id] = true end
                end
                for _, id in ipairs(others) do if not have[id] then order[#order + 1] = id; have[id] = true end end
                for i, id in ipairs(order) do targets[i] = id end
                for id in pairs(have) do if id > top - #saved then links = links + 1 end end
            end
            R.log("CreativeTools", "Switch links: stored %d switches, %d switch links", #saved, links)
        end)

    -- The switch's targets, in this order, each by the game's own call: it sets the list it is given and the one target
    -- more, or leaves the switch as it was when a switch cannot drive that object or the link would close a loop (looked
    -- for from the editor's SelectedSwitch: this one, while it is linked).
    local function link(switch, targets)
        if #targets == 0 then return end
        local pc, list = C.session().pc, {}
        local selected = pc.SelectedSwitch
        pc.SelectedSwitch = switch
        for _, target in ipairs(targets) do
            pc:AddTargetToSwitchServer(target, switch, list)
            local now = R.values(switch.TargetList)
            if #now == #list + 1 and now[#now]:GetAddress() == target:GetAddress() then list = now end
        end
        pc.SelectedSwitch = selected
        if #list ~= #targets then R.log("CreativeTools", "Switch links: %d of %d made (the game takes no more)", #list, #targets) end
    end
    -- What a switch is linked to; nil: not a switch.
    local function targetsOf(actor)
        local class = R.valid(StaticFindObject(SWITCH))   -- (not in memory: no switch in the level)
        if not (class and actor:IsA(class)) then return end
        local out = {}
        for _, target in ipairs(R.values(actor.TargetList)) do if R.valid(target) then out[#out + 1] = target end end
        return out
    end
    -- made: { {original, copy}, ... } copied together.
    local function relink(made)
        if #made < 2 then return end
        local copyOf, links = {}, 0
        for _, p in ipairs(made) do copyOf[p[1]:GetAddress()] = p[2] end
        for _, p in ipairs(made) do
            local targets = {}
            for _, target in ipairs(targetsOf(p[1]) or {}) do targets[#targets + 1] = copyOf[target:GetAddress()] end
            link(p[2], targets)
            links = links + #targets
        end
        if links > 0 then R.log("CreativeTools", "Switch links: %d links between the copies", links) end
    end
    -- The links these objects are part of, by the objects' names: every switch among them or with one of them as a
    -- target; back: what is to come back with them (the rest of a switch's list is only its order).
    local function around(list)
        local hit, kept = {}, {}
        if not R.valid(StaticFindObject(SWITCH)) then return kept end
        for _, a in ipairs(list) do hit[a:GetAddress()] = true end
        for _, switch in ipairs(R.find_all(SWITCH)) do
            local all, any = hit[switch:GetAddress()] == true, false
            local targets = {}
            for i, target in ipairs(WK.gone(switch) and {} or targetsOf(switch)) do
                local back = all or hit[target:GetAddress()] == true
                targets[i] = {name = WK.fullName(target), back = back}
                any = any or back
            end
            if any then kept[#kept + 1] = {switch = WK.fullName(switch), targets = targets} end
        end
        return kept
    end
    local function there(name)
        local a = WK.resolve(name)
        if a and not WK.gone(a) then return a end
    end
    -- Gives them back to the objects those are now, each at its place in the switch's list; what was linked since stays.
    local function restore(kept)
        if not C.owns() then return end
        for _, k in ipairs(kept) do
            local switch = there(k.switch)
            local now = switch and targetsOf(switch)
            if now then   -- (nil: Replace put another kind of object in the switch's place)
                local linked, targets = {}, {}
                for _, target in ipairs(now) do linked[target:GetAddress()] = target end
                local function add(target) targets[#targets + 1] = target; linked[target:GetAddress()] = nil end
                for _, t in ipairs(k.targets) do
                    local target = there(t.name)
                    if target and (t.back or linked[target:GetAddress()]) then add(target) end
                end
                for _, target in ipairs(now) do if linked[target:GetAddress()] then add(target) end end
                link(switch, targets)
            end
        end
        if #kept > 0 then R.log("CreativeTools", "Switch links: given back to %d switches", #kept) end
    end
    WK.on_deleting(function(list)
        local kept = around(list)
        if #kept > 0 then WK.undo.add(kept, function() return function() restore(kept) end end) end
    end)
    -- (the game's copy of a selection tells its pairs, on the machine that runs the level; the tools' copies are made
    -- one by one, so the tools give theirs - plan.lua)
    R.post(C.CREATIVE_GS .. ":NotifyDuplicatedActors", function(_, pairs_)
        if not C.owns() then return end
        local made = {}
        pairs_:ForEach(function(original, copy)
            local a, b = R.valid(original:get()), R.valid(copy:get())
            if a and b then made[#made + 1] = {a, b} end
        end)
        relink(made)
    end)
    return {link = link, targets = targetsOf, relink = relink, around = around, restore = restore}
end
