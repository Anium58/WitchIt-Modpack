-- Switch links (Anium_58's Switch links mod, part of Creative Tools since 19.12). The game's save
-- (BFL_MapLayoutLoading.StoreMapLayout) numbers the props, blocks and lights of a Creative map for links, but not
-- the switches: each switch is saved with id 0 and a link to another switch (lever -> lever, plate -> lever) is
-- dropped. As the layout is stored, before the game writes it, each switch gets the next number and its live links
-- to other switches. The game's loader reads them, so the map plays without the mod; only its author needs it.
return function(R,C)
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
end
