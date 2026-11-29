-- A playtest comes back to the map it left, also when another base level has a map of the same name
-- (the game looks the autosave up by name in every folder, user 11-20).
local hooks={}
local current   -- (the layout of the call the hook is in: its parameters by path)
local R={saved_root='/saves/WitchItRuntime/',log=function() end,
    native={frame=function(_,path,value) local k=path:match('^LayoutData%.(.+)$');assert(k,path)
        if value~=nil then current[k]=value;return true end;return current[k] end},
    pre=function(path,fn) hooks['pre '..path:match(':(%w+)$')]=fn end,post=function(path,fn) hooks['post '..path:match(':(%w+)$')]=fn end}
local C={}
R.packages={MapKit={LAYOUT={file='F',map='M'}}}
local files={['/saves/SaveGames/Tower/test_AutoSave.pl']=true,['/saves/SaveGames/CustomEmpty/test_AutoSave.pl']=true}
local open=io.open
io.open=function(path) if files[path] then return {close=function() end} end end
dofile('candidate/anium/CreativeToolsPlus/Scripts/playtest.lua')(R,C)
local game=dofile('review-tests/reflection/game.lua')
local world=game.stub('/Script/Engine.World',{GetFName=function() return {ToString=function() return 'Tower' end} end})
local gm=game.stub('/Game/Blueprints/Gamemodes/CreativeMode/B_CreativeGameMode.B_CreativeGameMode_C',{GetWorld=function() return world end})
local function load(layout) current=layout;hooks['pre LoadLayout'](gm);return layout end
local other=load({F='test_AutoSave',M='CustomEmpty'})
assert(other.M=='CustomEmpty','outside a playtest a layout loads as it is')
hooks['pre EndPlayTest'](gm)
local back=load({F='test_AutoSave',M='CustomEmpty'})
assert(back.M=='Tower','ending a playtest: the autosave of the level playtested, not a namesake of another level')
local full=load({F='C:/x/SaveGames/CustomEmpty/test_AutoSave.pl',M='CustomEmpty'})
assert(full.M=='Tower' and full.F=='/saves/SaveGames/Tower/test_AutoSave.pl','a layout named by its path: the path too')
local lone=load({F='only_AutoSave',M='CustomEmpty'})
assert(lone.M=='CustomEmpty','none of that name on this level: as the game chose')
hooks['post EndPlayTest']()
io.open=open
print('PASS a playtest comes back to the map it left')
