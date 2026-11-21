-- Imposturous on custom maps, as a package of the Witch It+ runtime, with its test panel (Test mode).
local dir=debug.getinfo(1,'S').source:match('^@(.+[\\/])')
return function(R,C)
    local D=dofile(dir..'defs.lua')(R.json)
    -- Its markers are MapMarkers markers, one kind per category ('imp.<cat>': info cat, type, p),
    -- each in the Utility palette (placed on the green screen); a marker of older maps may be any
    -- placed block. A marker's type and parameters are set in the edit screen (panel below).
    local MM=assert(R.packages.MapMarkers,'Imposturous needs MapMarkers')
    local tints={[D.SIGN]={R=1,G=.85,B=.3,A=1},[D.TASK]={R=.3,G=1,B=.45,A=1},[D.AREA]={R=.3,G=.75,B=1,A=1},
        [D.SAB]={R=1,G=.35,B=.35,A=1},[D.MISC]={R=.8,G=.5,B=1,A=1}}
    MM.record({id=D.ID,version=D.VERSION,encode=D.encode,
        decode=function(data) local r=D.decode(data);if r and r.cat>0 then r.kind='imp.'..r.cat;r.colour=tints[r.cat];return r end end})
    local about={[D.SIGN]='Shows which task is where.',[D.TASK]='Where hunters do a task.',
        [D.AREA]='A corner of a task area, or a spot of an item.',[D.SAB]='Where a witch sabotages, or hunters undo it.',
        [D.MISC]='Meeting table, cameras, win screen, witch portal.'}
    -- The edit screen's settings of the selected markers: type and the type's numbers (the category is
    -- the palette block's).
    local function combo(P,label,options,value,pick)
        local choice=P.cooked(P.el,'WB_ComboBoxWithLabel',P.box(P.content,446,40))
        choice.DescriptiveLabel=FText(label);choice.DescriptiveLabelText:SetText(choice.DescriptiveLabel)
        choice.Options:Empty()
        local index=0
        for i,option in ipairs(options) do choice.Options[i]=FText(option.label);if option.value==value then index=i-1 end end
        choice:SetOptionIndex(index);choice:SetIsEnabled(P.host)
        -- (laid out as the number rows: the label on the left, the game's small combo box, the
        -- one that scales to its place, on the right)
        local switch=choice.ComboboxSizeSwitcher
        choice.SelectedWidgetIndex=1;choice.ActiveComboBox=choice.ComboBoxButtonInsideScaleBox;switch:SetActiveWidgetIndex(1)
        local text=choice.DescriptiveLabelText;local labelScale=text:GetParent();local grid=labelScale:GetParent()
        grid:ClearChildren()
        for col=0,3 do grid:SetColumnFill(col,0) end
        local frame=P.box(nil,446,40);local slot=grid:AddChildToGrid(frame,0,0)
        slot:SetHorizontalAlignment(1);slot:SetVerticalAlignment(1)
        local row=P.native('HorizontalBox',frame)
        local labelBox=P.box(nil,148,32);P.auto(row,labelBox);labelBox:AddChild(labelScale)
        local font=text.Font;font.Size=14;text:SetFont(font);text:SetJustification(2)
        P.space(row,8)
        local field=P.box(nil,282,32);P.auto(row,field);field:AddChild(switch)
        P.action(choice,{select=function()
            local option=options[choice.SelectedOptionIndex+1]
            if option and option.value~=value then pick(option.value) end
        end})
    end
    -- A new type's numbers: each at its lowest (0 for most: the game's own value).
    local function blank(cat,id)
        local p={0,0,0,0,0,0};local t=D.type(cat,id)
        for _,pd in ipairs(t and t.params or {}) do p[pd.slot]=math.max(0,pd.min) end
        return p
    end
    -- What 0 means for a number (the game's own value): one note under the numbers.
    local function zero(pd)
        if pd.decoy then return pd.label..': 0 = game default ('..math.floor(pd.def*100+.5)..'%), n = n-1 %' end
        if pd.zeroText then return pd.label..': 0 = '..pd.zeroText end
    end
    -- Its numbers as the colour rows have them (label, slider, field; the arrow back to 0), a
    -- number with names as a choice.
    local B,match   -- (the map build and the match, made below)
    local panel={fields=function(P)
        local first=P.first
        local types={}
        for _,t in ipairs(D.types(first.cat)) do types[#types+1]={label=t.name,value=t.id} end
        combo(P,'Type',types,first.type,function(t) P.change('p',function() return blank(first.cat,t) end);P.change('type',t);P.rebuild() end)
        local t=D.type(first.cat,first.type)
        local function set(pd,v) P.change('p',function(p) p={table.unpack(p)};p[pd.slot]=v;return p end) end
        local zeros,last={},nil
        for _,pd in ipairs(t and t.params or {}) do
            if pd.names then
                local options={}
                for v=pd.min,pd.max do options[#options+1]={label=pd.names[v],value=v} end
                combo(P,pd.label,options,first.p[pd.slot],function(v) set(pd,v) end)
            else
                last=P.slider(P.content,pd.label,pd.min,pd.max,1,pd.unit or '',function() return first.p[pd.slot] end,
                    function(v) set(pd,v) end,'radius',math.max(0,pd.min))
                zeros[#zeros+1]=zero(pd)
            end
        end
        if #zeros>0 then
            local frame=P.box(P.content,420,0);frame:ClearHeightOverride()   -- (as tall as its lines)
            frame.Slot:SetHorizontalAlignment(2)
            local note=P.text(frame,table.concat(zeros,'\n'))
            local font=last.DescriptiveLabelText.Font;font.Size=12;note:SetFont(font)   -- (the rows' letters)
            note:SetAutoWrapText(true)
        end
    end,
    -- What the map build would warn about (as a match starts it), in the panel's check.
    check=function()
        local _,warn=B.build(match.markers(),match.starts())
        local lines={}
        for _,w in ipairs(warn) do lines[#lines+1]='Map warning: '..w end
        lines[#lines+1]=#warn==0 and 'Ready to play.' or 'The map plays, with the warnings above.'
        return 'Map check',table.concat(lines,'\n')
    end}
    -- A marker's look in the editor: the real objects it stands for (a sign, a task station, a door
    -- ...; B.one), a disc in its category's colour where it stands with an arrow the way it faces, and
    -- what the game puts around some markers: the vote scrolls at the meeting table, the players' spots
    -- and the camera of the win screen, the model and camera of the vote-out, the Q map's frame.
    local SHAPE='/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial'
    local POSTER='/Game/ImposterModeContent/SM_VotePoster.SM_VotePoster'
    local CAMERA,RED,FIELD={R=1,G=.55,B=0},{R=.9,G=.12,B=.12},{R=.75,G=.95,B=1}
    -- A marker's label (the marker labels key): its category, what it is, and its number or panel.
    local function label(info)
        local t=D.type(info.cat,info.type)
        local name=t and t.name or '?'
        if info.cat==D.SIGN and D.TASKS[info.type] then name=D.TASKS[info.type].name end
        local text='['..D.TAGS[info.cat]..'] '..name:gsub(' %(.*%)$','')
        if info.cat==D.SAB and (info.type==D.S.RUNE_CODE or info.type==D.S.RUNE_PAD) then text=text..'  (panel '..(info.p[1]+1)..')' end
        if info.cat==D.MISC and (info.type==D.M.SECURITY_CAMERA or info.type==D.M.MONITOR) then text=text..'  #'..info.p[1] end
        return text
    end
    local function basic(name) return '/Engine/BasicShapes/'..name..'.'..name end
    -- What a marker's look shows of the rest of the map (other: another marker, nil: a block that is
    -- no marker): a task's field reaches to its area corner (and only the first task of a type has
    -- it), the win screen has its camera unless a win camera marker is there, the meeting table's
    -- scrolls stand at the hunter spawns, the map camera frames everything.
    local function depends(info,other)
        if not other then return info.cat==D.MISC and (info.type==D.M.MEETING or info.type==D.M.MAP_CAMERA) end
        if info.cat==D.TASK then return (other.cat==D.AREA or other.cat==D.TASK) and other.type==info.type end
        return info.cat==D.MISC and (info.type==D.M.MAP_CAMERA or info.type==D.M.WIN and other.cat==D.MISC and other.type==D.M.WIN_CAMERA)
    end
    local seen,all   -- the map's markers, found once per batch of looks
    local function look(actor,info,L)
        local at,o=L.at,actor:K2_GetActorRotation()
        -- A mesh at a point; tinted with the basic shapes' material in colour c, or its own material.
        local function shape(mesh,x,y,z,scale,yaw,pitch,roll,c)
            local part=L.part('StaticMeshComponent',{X=x,Y=y,Z=z},scale,yaw,pitch,roll)
            local function tint() if c then part:SetVectorParameterValueOnMaterials(FName('Color'),{X=c.R,Y=c.G,Z=c.B}) end end
            L.asset(mesh,function(value) part:SetStaticMesh(value);tint() end)
            if c then L.asset(SHAPE,function(value) part:SetMaterial(0,value);tint() end) end
        end
        local function disc(x,y,z,radius,c) shape(basic('Cylinder'),x,y,z,{X=radius/50,Y=radius/50,Z=.04},0,0,0,c) end
        -- An arrow starting at a point, the way yaw and pitch look.
        local function arrow(x,y,z,yaw,pitch,c,size)
            local p,w,d=math.rad(pitch or 0),math.rad(yaw),55*(size or 1)
            shape(basic('Cone'),x+d*math.cos(p)*math.cos(w),y+d*math.cos(p)*math.sin(w),z+d*math.sin(p),
                {X=.2*(size or 1),Y=.2*(size or 1),Z=.3*(size or 1)},yaw,(pitch or 0)-90,0,c)
        end
        local function bar(x,y,z,length,width,yaw) shape(basic('Cube'),x,y,z,{X=length/100,Y=width/100,Z=.1},yaw,0,0,CAMERA) end
        local c=info.colour
        disc(at.X,at.Y,at.Z+2,40,c)
        arrow(at.X,at.Y,at.Z+8,o.Yaw,0,c)
        local m={key=actor:GetAddress(),rec=info,x=at.X,y=at.Y,z=at.Z,yaw=o.Yaw,pitch=o.Pitch,roll=o.Roll}
        if seen~=MM.batch then seen,all=MM.batch,match.markers() end
        local markers=all
        local objects=B.one(m,markers)
        -- A tile task's field: its outline and a dot on each tile (where the game puts the task's
        -- objects), as the map build sizes it (to its area corner, or the numbers).
        local td=D.TASKS[info.type]
        if info.cat==D.TASK and td and td.t and objects[1] then
            local e,T=objects[1],td.t
            local W,Lt=e.props.FieldWidth or td.w,e.props.FieldLength or td.l
            local function spot(fx,fy) local x,y=D.rotate(fx,fy,o.Yaw);return e.x+x,e.y+y end
            local function edge(ax,ay,bx,by)
                local x1,y1=spot(ax,ay);local x2,y2=spot(bx,by)
                local length=math.sqrt((x2-x1)^2+(y2-y1)^2)
                shape(basic('Cube'),(x1+x2)/2,(y1+y2)/2,at.Z+3,{X=length/100,Y=.08,Z=.05},math.deg(math.atan(y2-y1,x2-x1)),0,0,FIELD)
            end
            local x0,x1,y0,y1=-T/2,Lt*T+T/2,-T/2,W*T+T/2
            edge(x0,y0,x1,y0);edge(x0,y1,x1,y1);edge(x0,y0,x0,y1);edge(x1,y0,x1,y1)
            if (Lt+1)*(W+1)<=200 then
                for i=0,Lt do for j=0,W do local x,y=spot(i*T,j*T);disc(x,y,at.Z+3,17,FIELD) end end
            end
        end
        -- (The game loads these classes only when asked: they come when loaded.)
        for _,e in ipairs(objects) do
            L.asset(D.class(e.class),function(class)
                local object=L.spawn(function(init) return match.object(e,actor:GetWorld(),init,class) end)
                -- Runes hide themselves until a sabotage shows them.
                if object and e.rune then object:SetActorTickEnabled(false);object:SetActorHiddenInGame(false) end
            end)
        end
        local t=info.type
        if info.cat~=D.MISC then return end
        -- Meeting table: three vote scrolls stacked in the middle, and each player's scroll 1.25 m in
        -- front of a hunter spawn, where the meeting puts everyone (B_ImpostorGameState.HandleSpawnVoteCard).
        if t==D.M.MEETING then
            local z=at.Z-3
            for n=1,3 do shape(POSTER,at.X,at.Y,z+10*n-7,{X=.75,Y=.75,Z=.75},90,0,270) end
            for _,s in ipairs(match.spawns()) do
                local w=math.rad(s.yaw)
                shape(POSTER,s.x+125*math.cos(w),s.y+125*math.sin(w),z,{X=.75,Y=.75,Z=.75},s.yaw+180,0,270)
            end
        end
        -- Win screen: the players' spots (the middle one is the marker), and its camera unless the map has one.
        if t==D.M.WIN then
            for i,s in ipairs(D.WIN_SPOTS) do
                local x,y=D.rotate(s[1],s[2],o.Yaw)
                disc(at.X+x,at.Y+y,at.Z+3,i==1 and 40 or 32,c)
                if i>1 then arrow(at.X+x,at.Y+y,at.Z+4,o.Yaw+s[3],0,c,.8) end
            end
            local camera
            for _,row in ipairs(markers) do if row.rec.cat==D.MISC and row.rec.type==D.M.WIN_CAMERA then camera=true end end
            if not camera then
                local x,y,z,d=D.place(m,D.WIN_CAM)
                disc(x,y,z,30,CAMERA)
                arrow(x,y,z,D.WIN_CAM.yaw+d,D.WIN_CAM.pitch,CAMERA)
            end
        end
        -- Vote-out: where the camera starts, and which way the model faces right before it is shot up.
        if t==D.M.VOTE_OUT then
            local s=D.yeet_camera(m)
            disc(s.x,s.y,s.z,30,CAMERA)
            arrow(s.x,s.y,s.z,s.yaw,s.pitch,CAMERA)
            arrow(at.X,at.Y,at.Z+5,D.YEET.turn and o.Yaw+D.YEET.turn or math.deg(math.atan(s.y-at.Y,s.x-at.X)),0,RED)
        end
        -- Map camera: the frame of the Q map (an arrow at the side that is the top of the picture).
        if t==D.M.MAP_CAMERA then
            local f=B.camera(markers,match.starts()).frame
            local x0,x1,y0,y1,z=f.cx-f.w/2,f.cx+f.w/2,f.cy-f.h/2,f.cy+f.h/2,f.z+5
            bar(f.cx,y0,z,f.w,30,0);bar(f.cx,y1,z,f.w,30,0);bar(x0,f.cy,z,30,f.h,0);bar(x1,f.cy,z,30,f.h,0)
            arrow(f.cx,y0,z,-90,0,CAMERA,3)
        end
    end
    -- The palette's pictures: the game's own pictures of a thing of each category (user 11-20: not the
    -- drawn white icons that replaced them).
    local PICS='/Game/UserInterface/PropCollection/'
    local function pic(path) return PICS..path..'.'..path:match('[^/]+$') end
    local icons={[D.SIGN]=pic('PropIcons/B_WitchItLogo_C'),[D.TASK]=pic('PropIcons/B_WoodAx_C'),[D.AREA]=pic('PropIcons/B_WoodAx_C'),
        [D.SAB]=pic('PlacableActorIcons/BP_HunterBlockingPhysicalDoor_C'),[D.MISC]=pic('PropIcons/B_Treasuremap_C')}
    for cat=D.SIGN,D.MISC do
        MM.kind({name='imp.'..cat,code=4+cat,record=D.ID,panel=panel,
            carriers={MM.GREEN_SCREEN,'/Game/Blueprints/StaticProps/Placeable/BP_PlaceableStaticProp.BP_PlaceableStaticProp_C'},
            title='Imposturous: '..D.CATEGORIES[cat],description=about[cat]..' Select it to set its type.',
            icon=icons[cat],
            look=look,label=label,depends=depends,
            defaults=function(info)
                info.cat=cat;info.colour=tints[cat];info.type=info.type or D.types(cat)[1].id;info.p=info.p or blank(cat,info.type)
                return info
            end})
    end
    D.MM=MM
    B=dofile(dir..'build.lua')(D)
    local menu=dofile(dir..'menu.lua')(R,C,D)
    match=dofile(dir..'match.lua')(R,C,D,B)
    local P={D=D,B=B,menu=menu,match=match,PKG=D.PKG}
    P.test=dofile(dir..'debug.lua')(R,C,P,R.packages.WindowKit)
    return P
end
