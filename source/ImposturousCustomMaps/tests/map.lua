-- The Q map (TODO 300): Auto size or a size set, map cutouts that hide lower in their rectangle, and the editor's
-- map preview that hides what the map leaves out (and gives it back).
FText=function(s) return s end
local game=dofile('review-tests/reflection/game.lua')
local dir='candidate/anium/ImposturousCustomMaps/'
local json=dofile('candidate/runtime-source/WitchItRuntime/Scripts/json.lua')
local D=dofile(dir..'defs.lua')(json)
local B=dofile(dir..'build.lua')(D)
local Map=B.map
local function m(cat,typ,x,y,z,p,yaw) return {rec={cat=cat,type=typ,p=p or {0,0,0,0,0,0}},x=x,y=y,z=z or 0,yaw=yaw or 0,pitch=0,roll=0} end

-- Size: automatic (0) fits the markers with a 15 m border; a size set is the width; cutouts never widen it.
local task=m(D.TASK,2,4000,0)
local auto=Map.camera({m(D.MISC,D.M.MAP_CAMERA,0,0),task,m(D.MISC,D.M.MAP_CUTOUT,90000,0,0,{10,10,3})},{})
assert(auto.frame.w==2*4000+1500,'auto size: around the markers with 15 m border, the cutout left out: '..auto.frame.w)
local set=Map.camera({m(D.MISC,D.M.MAP_CAMERA,0,0,0,{30,0,0,0,0,0}),task},{})
assert(set.frame.w==3000 and set.frame.h==3000*9/16,'a size set: that many metres wide')
local camera
for _,t in ipairs(D.MISC_TYPES) do if t.id==D.M.MAP_CAMERA then camera=t end end
assert(camera.params[1].auto=='Auto size' and camera.params[1].min>0,'Map size is an Auto size check box, else a size of at least '..camera.params[1].min..' m')

-- What the picture leaves out: above the camera's height everywhere, above a cutout's in its rectangle.
local cut=m(D.MISC,D.M.MAP_CUTOUT,1000,0,100,{4,10,2},90)   -- (4 m across, 10 m along its arrow (+Y), from 2 m above it)
local rules=Map.rules({m(D.MISC,D.M.MAP_CAMERA,0,0,0,{0,8,0,0,0,0}),cut})
local function box(x,y,bottom) return {X=x,Y=y,Z=bottom+50},{X=50,Y=50,Z=50} end
assert(Map.hidden(rules,box(0,0,900)),'above the map camera\'s height: left out')
assert(not Map.hidden(rules,box(0,0,700)),'below it: in the picture')
assert(Map.hidden(rules,box(1000,450,350)),'in the cutout (along its arrow), above its height: left out')
assert(not Map.hidden(rules,box(1000,0,250)),'in the cutout, below its height: in the picture')
assert(not Map.hidden(rules,box(1250,0,350)),'beside the cutout (it is 4 m across): in the picture')
assert(not Map.any(Map.rules({task})) and Map.any(Map.rules({cut})),'a map with neither leaves nothing out')
local built
for _,e in ipairs(B.build({task,cut,m(D.SIGN,2,0,100)},{})) do if e.map then built=e end end
assert(built and #built.map.cutouts==1,'the built map camera carries the cutouts to the match\'s picture')

-- The editor's map preview: blocks left out are hidden on this machine, markers never; off gives them back.
local frames,changed,playtest={},nil,nil
local function run() local list=frames;frames={};for _,fn in ipairs(list) do fn() end end
local function part(visible)
    local c={bVisible=visible,collision=3}
    function c:SetVisibility(v) self.bVisible=v end
    function c:GetAddress() return self end
    function c:IsA() return true end
    function c:GetCollisionEnabled() return self.collision end
    function c:SetCollisionEnabled(n) self.collision=n end
    return c
end
local function block(x,bottom,marker)
    local b={x=x,bottom=bottom,marker=marker,mesh=part(true),hiddenPart=part(false),parts={}}
    function b:GetAddress() return self end
    function b:IsA() return true end
    function b:GetActorBounds(_,origin,extent) origin.X,origin.Y,origin.Z=self.x,0,self.bottom+50;extent.X,extent.Y,extent.Z=50,50,50 end
    function b:K2_GetComponentsByClass() local out={self.mesh,self.hiddenPart};for _,c in ipairs(self.parts) do out[#out+1]=c end;return out end
    return game.stub('/Script/Engine.Actor',b)
end
local roof,floor,marker=block(0,900),block(0,100),block(0,900,true)
local markers={m(D.MISC,D.M.MAP_CAMERA,0,0,0,{0,8,0,0,0,0})}
local lamp=block(50,950)   -- (a prop on the roof - Anium 04.12: the preview left props in place)
local R={find_all=function(class) return class==Map.CUT[2] and {lamp} or {roof,floor,marker} end,next_frame=function(fn) frames[#frames+1]=fn;return true end,
    on=function() end,packages={WorldKit={on_changed=function(fn) changed=fn end}}}
local C={state=function() end,on_playtest=function(fn) playtest=fn end}
local editing=true
local MM={marker=function(a) return a.marker end,values=function(t) return t end,asset=function(p) return p end,editing=function() return editing end}
dofile('candidate/runtime-source/MapMarkers/hide.lua')(R,MM)   -- (MapMarkers' one helper for parts hidden on this machine)
local match={markers=function() return markers end,starts=function() return {} end}
local V=dofile(dir..'preview.lua')(R,C,D,B,match,MM)
V.set(true)
assert(not roof.mesh.bVisible and floor.mesh.bVisible,'preview on: the roof the map leaves out is hidden, the floor stays')
assert(not lamp.mesh.bVisible,'a prop the map leaves out is hidden too')
assert(roof.mesh.collision==0,'a hidden part is met by nothing')
assert(marker.mesh.bVisible,'a marker is never hidden by the preview')
roof.bottom=100;changed({roof},false)
assert(roof.mesh.bVisible,'a block moved below the height shows again')
roof.bottom=900;changed({roof},false)
assert(not roof.mesh.bVisible,'moved above it: hidden again')
markers[1].rec.p[2]=20;V.look(markers[1],markers,{bar=function() end,arrow=function() end},{});run()
assert(roof.mesh.bVisible,'the map camera\'s height raised (its look drawn again): every block again')
markers[1].rec.p[2]=8;V.look(markers[1],markers,{bar=function() end,arrow=function() end},{});run()
roof.parts[1]=part(true);changed({roof},false)
assert(not roof.parts[1].bVisible,'a part added to a hidden block since is hidden too')
V.set(false)
assert(roof.mesh.bVisible and roof.parts[1].bVisible and roof.mesh.collision==3 and not roof.hiddenPart.bVisible,
    'preview off: what it hid comes back as it was, a part hidden before stays hidden')
V.set(true);editing=false;playtest()
assert(not V.on and roof.mesh.bVisible,'Playtest ends the preview')
print('PASS Imposturous Q map: auto size or set, cutouts, editor map preview')
