-- Imposturous in the match menu: custom maps with Imposturous markers are offered in its Custom Maps tab
-- (Core's catalogue), and a custom map picked there (C.catalog.picked) stays picked where the game resets
-- the choice.
return function(R,C,D)
    local LNAME='LayoutName_8_C5C516E347406BABDAF0F59A6150BC5A'
    local SHOT='ScreenshotFile_15_EAD1980E4D724129C57CEE95149A80DD'
    local MNAME='InterfaceName_12_C1C05170469A93A0C7D243A1F45D7B13'
    local MENU='/Game/UserInterface/Play/WB_Custommatch.WB_Custommatch_C:'
    local GI='/Game/Blueprints/Core/B_GameInstance.B_GameInstance_C:'
    local text=R.text
    -- Imposturous on a server that is not vanilla (on a vanilla one the game's own menu, untouched).
    local function imposturous(options)
        local mode=R.valid(options) and R.valid(options.GameMode)
        return mode~=nil and mode:GetFName():ToString()==D.MODE and not C.mods.vanilla(options)
    end
    -- Test mode (user 11-20, was Debug mode; the key stays 'debug'): the host's test window in the match (debug.lua), a rule on the Custom Match screen
    -- beside Vanilla server (a second column below the mode's sliders).
    C.rules.declare(D.PKG,{{key='debug',label='Test mode',kind='bool',initial=false,page='none',live=true,
        help="The test window in the match: its Test button at the top right, or its key (Settings > Input)."}})
    R.packages.UIKit.match_rows(D.PKG,{'debug'},imposturous,'Slider_ImpostorCooldown')
    C.map.module(D.ID,{mode=true,custom_maps=true,selected=imposturous,
        -- An Imposturous match (host or guest) plays this mode.
        plays=function(s) return s.gs~=nil and s.gs:GetClass():GetFName():ToString()=='B_ImpostorGameState_C' end,
        playable=function(file) return (D.MM.counts(file)[D.ID] or 0)>0 end})

    -- The menu's ForceImpostorMaps clears the custom choice (also as the pick returns to the menu).
    local function keep(options) if imposturous(options) then C.catalog.keep_pick(options) end end
    local function keepAll(gi) for _,n in ipairs({'NextMatchOptions','CustomMatchOptions','UsedMatchOptions'}) do keep(gi[n]) end end
    R.post(MENU..'ForceImpostorMaps',function(w)
        keep(w.NextMatchOptions)
        keepAll(StaticFindObject('/Script/Engine.Default__GameplayStatics'):GetGameInstance(w))
    end)
    R.pre(MENU..'OnApply',function(w)
        keep(w.NextMatchOptions)
        keepAll(StaticFindObject('/Script/Engine.Default__GameplayStatics'):GetGameInstance(w))
    end)
    -- HostGame(…, UseCustomLayouts or CustomMapSelected) decides the level: the menu's apply above has
    -- the custom flag on by then (a Blueprint function's arguments are values here, not to be changed).
    R.pre(GI..'HostGame',function(gi) if C.catalog.picked() and imposturous(gi.CustomMatchOptions) then keepAll(gi) end end)
    R.pre(GI..'OpenMatchByOptions',function(gi) keepAll(gi) end)

    -- The menu's map box shows the official map the game put in MapData; with a custom map picked it shows
    -- the custom map's picture and name instead.
    local textures={}
    local function picture(file,shot)
        if textures[file] then return textures[file] end
        for _,path in ipairs({shot,(file:gsub('%.pl$','.jpg')),(file:gsub('%.pl$','.png'))}) do
            local f=path and path~='' and io.open(path,'rb')
            if f then
                f:close()
                local t=StaticFindObject('/Script/Engine.Default__KismetRenderingLibrary'):ImportFileAsTexture2D(C.session().world,path)
                if R.valid(t) then textures[file]=t;return t end
            end
        end
    end
    local function walk(w,fn,depth)
        if depth>16 or not R.valid(w) then return end
        fn(w)
        if w:IsA('/Script/UMG.PanelWidget') then for i=0,w:GetChildrenCount()-1 do walk(w:GetChildAt(i),fn,depth+1) end end
        local root=w.WidgetTree and R.valid(w.WidgetTree.RootWidget)
        if root and root:GetAddress()~=w:GetAddress() then walk(root,fn,depth+1) end
    end
    local function mapBox(menu)
        local options=menu.NextMatchOptions
        local picked=C.catalog.picked()
        if not picked or not imposturous(options) or not options.CustomMapSelected then return end
        local official=options.MapData
        local oldImage,oldName=official.PreviewImage_6_3020A08A433639F165C92FA2C9A4ED43,text(official[MNAME])
        local name=text(options.LayoutData[LNAME]);if name=='' then name=picked:match('([^/\\]+)%.pl$') or picked end
        local image=picture(picked,text(options.LayoutData[SHOT]))
        walk(menu.MapSelection,function(w)
            local class=w:GetClass():GetFName():ToString()
            if class=='Image' and image and R.valid(oldImage) and R.valid(w.Brush.ResourceObject)
                and w.Brush.ResourceObject:GetAddress()==oldImage:GetAddress() then w:SetBrushFromTexture(image,false)
            elseif (class=='TextBlock' or class=='RichTextBlock') and oldName~='' and text(w:GetText())==oldName then w:SetText(FText(name)) end
        end,0)
    end
    local hooked
    R.post(MENU..'Construct',function(menu)
        if hooked then return end
        hooked=true
        local class=menu.MapSelection:GetClass():GetFullName():match('%s(%S+)$')
        R.post(class..':UpdateDisplayedMapSelectionInfo',function(box) mapBox(box:GetOuter():GetOuter()) end)
    end)
    return {picked=C.catalog.picked}
end
