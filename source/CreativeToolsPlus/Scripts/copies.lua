-- What was copied together. The game's own copy of a selection tells its pairs, original -> copy, on the machine that
-- runs the level; the tools' copies are made one by one, so the tools tell theirs (plan.lua). Whoever keeps what ties
-- objects to one another makes it anew among the copies: the switches' links (switches.lua), the groups (groups.lua).
--   on(fn)      fn(made): made = { {original, copy}, ... }, at least two
--   tell(made)  these were copied together
return function(R, C)
    local heard = {}
    local function tell(made)
        if #made < 2 then return end
        for _, fn in ipairs(heard) do fn(made) end
    end
    R.post(C.CREATIVE_GS .. ":NotifyDuplicatedActors", function(_, pairs_)
        if not C.owns() then return end
        local made = {}
        pairs_:ForEach(function(original, copy)
            local a, b = R.valid(original:get()), R.valid(copy:get())
            if a and b then made[#made + 1] = {a, b} end
        end)
        tell(made)
    end)
    return {on = function(fn) heard[#heard + 1] = fn end, tell = tell}
end
