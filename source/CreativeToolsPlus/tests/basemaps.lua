-- The night Grunewald of Fill a Pot is a base for new maps: whether the game made its map manager before the mods or
-- after, told apart from the day one in the Creative list alone.
local LEVEL='/Game/Maps/GameMaps/Library/LibraryHalloween'
local FLAG='UsableAsCreativeTemplate_22_36A180374A5577A6907EC3AD049D918D'
local hooks,logs,creative
FText=function(s) return s end
local function manager(level)
    local map={[FLAG]=false,F=level,N='Grunewald Library'}
    return {map=map,MapDataByFileName={Contains=function(_,k) return k==level end,
        Find=function(_,k) assert(k==level);return {get=function() return map end} end}}
end
local function start(gi)
    hooks,logs={},{}
    local R={post=function(path,fn) hooks[path:match(':(%w+)$')]=fn end,log=function(_,f,...) logs[#logs+1]=f:format(...) end,
        valid=function(o) return o end,values=function(t) return t end,text=function(v) return v end}
    dofile('candidate/anium/CreativeToolsPlus/Scripts/basemaps.lua')(R,{session=function() return {gi=gi} end},
        {MAP={file='F',name='N'},creative=function() return creative end})
end
local before=manager(LEVEL);start({MapManager=before})
assert(before.map[FLAG]==true,'the manager made before the mods')
local after=manager(LEVEL);start(nil);hooks.Initialize(after)
assert(after.map[FLAG]==true,'the manager made after them')
assert(before.map.N=='Grunewald Library' and after.map.N=='Grunewald Library','the game\'s own table keeps its name')
local function list() return {{MapData={F=LEVEL,N='Grunewald Library'}},{MapData={F='/Game/Maps/GameMaps/Library/Library',N='Grunewald Library'}}} end
local function show(items) hooks.GetIndividualItemDataAndFocus({},nil,nil,{get=function() return items end});return items[1].MapData.N,items[2].MapData.N end
creative=true;local night,day=show(list())
assert(night=='Grunewald Halloween' and day=='Grunewald Library','told apart in Creative')
creative=false;assert(show(list())=='Grunewald Library','any other list as the game has it')
start(nil);hooks.Initialize(manager('/Game/Other'))
assert(#logs==1 and logs[1]:find('has no',1,true),'a game without it: said')
print('PASS the night Grunewald as a base map')
