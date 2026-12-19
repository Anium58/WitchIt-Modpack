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
            local links = 0
            for _, sw in ipairs(saved) do
                local targets, have = sw.record.SwitchTargets, {}
                for _, id in ipairs(R.values(targets)) do have[id] = true end
                for _, target in ipairs(R.values(sw.actor.TargetList)) do
                    local id = R.valid(target) and idOf[target:GetAddress()]
                    if id and not have[id] then targets[targets:GetArrayNum() + 1] = id; have[id] = true end
                end
                for id in pairs(have) do if id > top - #saved then links = links + 1 end end
            end
            R.log("CreativeTools", "Switch links: stored %d switches, %d switch links", #saved, links)
        end)
end
