-- An object's picture: the game's own, by the object's class (PropIcons for props, PlacableActorIcons for blocks and
-- lights - the game ships them for objects it took out of the editor too), or this mod's for one the game has none of
-- (pictures/<class>.png: made from the object's model on the game's background).
-- of(cname, fn): fn(texture) once it is in memory, not called when there is none.
return function(R, dir)
    local GAME = { "PropIcons", "PlacableActorIcons" }
    local OWN = { B_YoureWinner_C = true }
    return function(cname, fn)
        if OWN[cname] then return fn(R.picture(dir .. cname .. ".png")) end
        for _, folder in ipairs(GAME) do
            R.on_asset("/Game/UserInterface/PropCollection/" .. folder .. "/" .. cname .. "." .. cname, function(texture)
                if texture then fn(texture) end
            end)
        end
    end
end
