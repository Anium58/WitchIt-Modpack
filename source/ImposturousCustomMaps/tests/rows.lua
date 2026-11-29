-- The marker panel's number rows: a real name of at most two words (details in the row's tooltip), a unit
-- that fits the value field (live VM2 22.11: "Hide blocks higher than" shrank to a speck and "m above this"
-- did not fit beside its number).
local json=dofile('candidate/runtime-source/WitchItRuntime/Scripts/json.lua')
local D=dofile('candidate/anium/ImposturousCustomMaps/defs.lua')(json)
local rows=0
for cat in pairs(D.CATEGORIES) do
    for _,t in ipairs(D.types(cat)) do
        for _,pd in ipairs(t.params or {}) do
            rows=rows+1
            local words=select(2,pd.label:gsub('%(.-%)',''):gsub('%S+',''))
            assert(words<=2,t.name..': the row "'..pd.label..'" has more than two words')
            assert(not pd.unit or #pd.unit<=6,t.name..': the unit "'..tostring(pd.unit)..'" of "'..pd.label..'" does not fit the field')
        end
    end
end
assert(rows>0)
local camera=D.type(D.MISC,D.M.MAP_CAMERA).params
assert(camera[2].label=='Hide above' and camera[2].help and camera[2].zeroText,'the map camera\'s roof line: named as the cutout\'s, its meaning in the tooltip')
print('PASS Imposturous panel rows: '..rows..' rows of at most two words')
