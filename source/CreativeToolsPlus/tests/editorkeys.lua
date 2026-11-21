-- The game's editor keys made rebindable: on the game's key nothing is held back; on another key
-- the game's key is held back in Creative and the new key calls the game's event (press, and the
-- release once the key is let go).
local dir=debug.getinfo(1,'S').source:match('^@(.+[\\/])')
FName=function(s) return s end
StaticFindObject=function(path)
    if path=='/Script/Engine.Default__InputSettings' then
        return {ActionMappings={{ActionName={ToString=function() return 'ActivateUtilitySkill' end},Key={KeyName={ToString=function() return 'E' end}}}}}
    end
    return path
end
local pre,post,events,keys,frames,held={},{},{},{},{},false
local R={log=function() end,values=function(t) return t end,valid=function(v) return v end,
    pre=function(path,fn) pre[path]=pre[path] or {};table.insert(pre[path],fn) end,
    post=function(path,fn) post[path]=fn end,on=function(name,fn) events[name]=fn end,
    chord_keys=function(chord) if chord=='Disabled' then return {} end return {(chord=='Shift' and 'LeftShift' or chord=='Ctrl' and 'LeftControl' or chord)} end,
    key=function(id,chord,fn,about) keys[id]={chord=chord,fn=fn,default=chord,about=about} end,
    hotkeys=function() local out={};for id,k in pairs(keys) do out[#out+1]={id=id,current=k.chord,spare=k.spare or 'Disabled'} end;return out end,
    key_held=function() return held end,
    next_frame=function(fn) frames[#frames+1]=fn end}
R.finally=R.finally or function(fn,after,...) local r=table.pack(xpcall(fn,debug.traceback,...)) after() if not r[1] then error(r[2],0) end return table.unpack(r,2,r.n) end   -- (the runtime's)
local calls={}
local player=setmetatable({IsA=function() return true end},{__index=function(_,name) return function(_,key) calls[#calls+1]=name..':'..key.KeyName end end})
dofile(dir..'../Scripts/editorkeys.lua')(R,function() return player end)
local function fire(path) local stop;for _,fn in ipairs(pre[path] or {}) do stop=fn(player) or stop end;return stop end
local C='/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C:'
local B='/Game/Blueprints/Player/B_PlayerController.B_PlayerController_C:'
assert(keys['editor.tool'].default=='E','an action key defaults to the game\'s binding')
assert(keys['editor.group'].chord=='Shift' and keys['editor.saved1'].chord=='1' and keys['editor.saved0'].chord=='0')
assert(not keys['editor.delete'],'Delete is not rebindable')
-- On the game's keys: nothing held back, our keys do nothing.
assert(not fire(C..'InpActEvt_LeftShift_K2Node_InputKeyEvent_20'))
keys['editor.group'].fn('Shift');assert(#calls==0)
-- Shift moved to Ctrl: the game's Shift is held back; Ctrl presses and, let go, releases it.
keys['editor.group'].chord='Ctrl'
assert(fire(C..'InpActEvt_LeftShift_K2Node_InputKeyEvent_20')==true,'the game\'s own Shift is held back')
held=true;keys['editor.group'].fn('Ctrl')
assert(calls[1]=='InpActEvt_LeftShift_K2Node_InputKeyEvent_20:LeftShift')
local wait=table.remove(frames,1);wait();assert(#calls==1,'still held: no release yet')
held=false;table.remove(frames,1)()
assert(calls[2]=='InpActEvt_LeftShift_K2Node_InputKeyEvent_21:LeftShift','let go: the release (the higher node number, user 11-20)')
-- The game's key kept, another as the spare (user 11-20: Tab and T): the game's key is not held back,
-- the spare calls the game's event.
keys['editor.group'].chord,keys['editor.group'].spare='Shift','Ctrl';held=false;calls={};frames={}
assert(not fire(C..'InpActEvt_LeftShift_K2Node_InputKeyEvent_20'),'the game\'s own key still works')
keys['editor.group'].fn('Ctrl');table.remove(frames,1)()
assert(calls[1]=='InpActEvt_LeftShift_K2Node_InputKeyEvent_20:LeftShift' and calls[2]=='InpActEvt_LeftShift_K2Node_InputKeyEvent_21:LeftShift','the spare key presses and releases it')
keys['editor.group'].spare=nil
-- Q moved: held back in Creative only (the base controller's event also runs in matches).
keys['editor.tool'].chord='T'
assert(fire(B..'InpActEvt_ActivateUtilitySkill_K2Node_InputActionEvent_2')==true)
player.IsA=function() return false end
assert(not fire(B..'InpActEvt_ActivateUtilitySkill_K2Node_InputActionEvent_2'),'a match keeps the game\'s Q')
-- The edit window catches Shift / Tab / Escape itself: a rebound one passes through it, the game's own does not.
local EDIT='/Game/Blueprints/Gamemodes/CreativeMode/PlacementAndEditUI/WB_PlaceAndEditUI.WB_PlaceAndEditUI_C:OnPreviewKeyDown'
local function preview(key) local stop;for _,fn in ipairs(pre[EDIT] or {}) do stop=fn({}, {}, {get=function() return key end}) or stop end;return stop end
local settingsStub=StaticFindObject('/Script/Engine.Default__InputSettings')
StaticFindObject=function(p) if p=='/Script/Engine.Default__InputSettings' then return settingsStub end return {GetKey=function(_,e) return {KeyName={ToString=function() return e end}} end} end
-- (the library is read when the module loads: load it again with this stub)
pre={};keys={};dofile(dir..'../Scripts/editorkeys.lua')(R,function() return player end)
assert(not preview('Tab'),'Tab on its own key: the window handles it')
keys['editor.mode'].chord='T'
assert(preview('Tab')==true,'Tab rebound: the window lets it pass')
keys['editor.group'].chord='Ctrl'
assert(preview('RightShift')==true and preview('LeftShift')==true,'Shift rebound: both Shifts pass')
assert(keys['editor.f5'],'F5 is rebindable too (only Delete is not)')
-- Every key registers in the real runtime too (its refusals, e.g. F5 for a mod shortcut, end the mod's start).
local saved={}
local real={settings=function(name,d) saved[name]=saved[name] or d;return saved[name] end,save_settings=function() end,
    mod_name=function() return 'Creative Tools' end,owner=function() return 'CreativeToolsPlus' end,
    native={on_input=function() end}}
dofile('candidate/runtime-source/WitchItRuntime/Scripts/keys.lua')(real,function() end,function() end)
for id,k in pairs(keys) do
    local ok,why=pcall(real.key,id,k.default,function() end,k.about or {})
    assert(ok,id..' is refused by the runtime: '..tostring(why))
end
-- The Creative screen's key hints show the key the player gave the action (live 11-19: still Q).
local hud,nested,others
local function tex(key) return {GetFName=function() return {ToString=function() return 'T_Keyboard_Black_'..key end} end,key=key} end
local TEX={}   -- (one texture object per picture, as the engine's)
local function picture(key) TEX[key]=TEX[key] or tex(key);return TEX[key] end
local NAMES={Tab='Tab',LeftAlt='Alt',LeftShift='Shift',One='1',Zero='0'}
local function icon(key,outer)
    local i={BoundKey={KeyName={ToString=function(self) return self.v end,v=key}}}
    local drawn={IsA=function() return true end}   -- (the icon's picture: an Image)
    drawn.Brush={}
    setmetatable(drawn.Brush,{__index=function(_,f) if f=='ResourceObject' then return picture(NAMES[i.BoundKey.KeyName.v] or i.BoundKey.KeyName.v) end end})
    i.WidgetTree={RootWidget={IsA=function() return false end,GetAllChildren=function() return {drawn} end}}
    function i:GetAddress() return self end
    function i:GetOuter() return outer end
    function i:SetBoundKey(k) self.BoundKey.KeyName.v=k.KeyName;if post[ICONPATH] then post[ICONPATH](self) end end
    return i
end
ICONPATH='/Game/UserInterface/ControllerIcons/WB_ControllerIcon.WB_ControllerIcon_C:SetBoundKey'
-- (the screen's icons, one of them inside a nested widget of it; another screen's icon stays as it is)
hud={GetAddress=function(self) return self end}
nested={GetAddress=function(self) return self end,GetOuter=function() return hud end}
hud.ModifyModeIcon,hud.SwitchModeIcon,hud.DeleteIcon=icon('E',hud),icon('Tab',nested),icon('Delete',hud)
others=icon('E',{GetAddress=function(self) return self end,GetOuter=function() return nil end})
-- The pictures of keys: Tab (change mode), Alt + 1 (save selection), the mouse wheel (not a rebindable key).
local function image(key)
    local m={Brush={ResourceObject=picture(key)}}
    function m:GetAddress() return self end
    function m:GetOuter() return hud end
    function m:SetBrushFromTexture(t) self.Brush.ResourceObject=t end
    return m
end
local tabImage,altImage,oneImage,wheelImage=image('Tab'),image('Alt'),image('1'),image('Mouse_Middle')
FindFirstOf=function() return hud end
FindAllOf=function(class)
    if class=='Image' then return {tabImage,altImage,oneImage,wheelImage} end
    return {hud.ModifyModeIcon,hud.SwitchModeIcon,hud.DeleteIcon,others}
end
keys['editor.tool'].chord='E';keys['editor.mode'].chord='Tab'
post['/Game/UserInterface/CreativeMode/WB_CreativeHUD.WB_CreativeHUD_C:Construct'](hud)
assert(hud.ModifyModeIcon.BoundKey.KeyName.v=='E' and hud.SwitchModeIcon.BoundKey.KeyName.v=='Tab','own keys: the game\'s hints')
keys['editor.tool'].chord='T';events.hotkeys()
assert(hud.ModifyModeIcon.BoundKey.KeyName.v=='T' and hud.DeleteIcon.BoundKey.KeyName.v=='Delete','rebound: the hint shows the new key')
assert(others.BoundKey.KeyName.v=='E','an icon outside the Creative screen is not touched')
hud.ModifyModeIcon:SetBoundKey({KeyName='E'})
assert(hud.ModifyModeIcon.BoundKey.KeyName.v=='T','the screen setting its hints again keeps the new key')
keys['editor.tool'].chord='E';events.hotkeys()
assert(hud.ModifyModeIcon.BoundKey.KeyName.v=='E','back on the game\'s key: its hint')
-- A picture of a rebound key shows the new key's picture (the one the game's key icon draws for it).
keys['editor.mode'].chord='T';keys['editor.mouse'].chord='Ctrl';events.hotkeys()
assert(tabImage.Brush.ResourceObject==picture('T') and altImage.Brush.ResourceObject==picture('LeftControl'),'Tab and Alt pictures: the new keys')
assert(oneImage.Brush.ResourceObject==picture('1') and wheelImage.Brush.ResourceObject==picture('Mouse_Middle'),'the others as they were')
assert(hud.ModifyModeIcon.BoundKey.KeyName.v=='E','the icon lent to draw a picture shows its own key again')
keys['editor.mode'].chord='Tab';keys['editor.mouse'].chord='Alt';events.hotkeys()
assert(tabImage.Brush.ResourceObject==picture('Tab') and altImage.Brush.ResourceObject==picture('Alt'),'back on the game\'s keys: its pictures')
print('Editor keys passed')
