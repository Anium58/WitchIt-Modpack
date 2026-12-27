-- The witch's hand: given once, to the three cursors the game's settings name, by a path from the game's Content folder.
local game=dofile('review-tests/reflection/game.lua')
local given,logs,told={},{},nil
-- (the engine's own note that the mouse is over the window: a field no reflection shows, at its place in this version)
PropertyTypes={Int8Property='int8'}
local field
RegisterCustomProperty=function(info) field=info end
local client={WitchCursor_IsMouseOverClient=0}
local pc={Player={ViewportClient=client}}
StaticFindObject=function(path) assert(path=='/Script/UMG.Default__WidgetBlueprintLibrary')
    return game.stub('/Script/UMG.WidgetBlueprintLibrary',{SetHardwareCursor=function(_,pc,shape,path,spot)
        assert(client.WitchCursor_IsMouseOverClient~=0,'the mouse is noted before the pictures are given')
        assert(pc==field.pc and spot.X==.1 and spot.Y==.1);given[#given+1]={shape,path};return shape~=9 end}) end
FName=function(s) return s end
local R={log=function(_,text,...) logs[#logs+1]=text:format(...) end}
local C={on_session=function(fn) told=fn;fn({}) end}
-- (the mod's folder is where its file was loaded from)
local file=assert(io.open('candidate/anium/WitchCursor/package.lua','rb'));local text=file:read('a');file:close()
local function mod(folder) return assert(load(text,'@'..folder..'package.lua'))() end
mod([[G:\Steam\WitchIt\WitchIt\Binaries\Win64\ue4ss\Mods\WitchCursor/]])(R,C)
assert(#given==0,'no player yet: nothing given')
assert(field.OffsetInternal==0x3BD and field.BelongsToClass=='/Script/Engine.GameViewportClient' and field.Type=='int8')
field.pc=pc;told({pc=pc});told({pc=pc})
assert(client.WitchCursor_IsMouseOverClient==1,'a start that lost the mouse')
assert(#given==3,'once, however many sessions follow')
table.sort(given,function(a,b) return a[1]<b[1] end)
assert(given[1][1]==1 and given[2][1]==3 and given[3][1]==9,'the arrow, the left-right arrow, the hand')
assert(given[1][2]=='../Binaries/Win64/ue4ss/Mods/WitchCursor/T_WitchItCursor',given[1][2])
assert(#logs==2 and logs[1]:find('not noted',1,true) and logs[2]:find('refused',1,true) and logs[2]:find('Hand',1,true),'a refusal is in the log')
logs={}
-- another version of the game with something else there: said, left alone, the pictures given all the same
client.WitchCursor_IsMouseOverClient=77;mod([[G:\Steam\WitchIt\WitchIt\Binaries\Win64\ue4ss\Mods\WitchCursor/]])(R,C)
field.pc=pc;told({pc=pc})
assert(client.WitchCursor_IsMouseOverClient==77 and #given==6 and logs[1]:find('something else (77)',1,true),logs[1])
logs={}
told=nil;mod('/elsewhere/WitchCursor/')(R,C)
assert(not told and logs[1]:find('outside the game',1,true),'a mod outside the game\'s folder: said, not tried')
print('PASS the witch\'s hand is the cursor')
