--[[
  CreativeTools - the game's prop palette (the list at the left in Creative), user 11-20:
    - every prop can be placed: one not unlocked yet (secret, event / seasonal) shows as the game shows a prop
      it has not unlocked - its picture in grey, dimmed - and a click takes it like any other;
    - "Theme" beside the search: the props of the category shown that are of a theme (music, fireworks,
      food ...) - the game's tabs stay (user 11-20: Common shows the theme's common props only, Secret its
      secret ones); "All props" shows the category whole again;
    - objects the game took out of the editor (TODO 303) - props the server's prop list lacks, blocks no longer
      Placable - are offered in their category with a black frame, as Private Cosmetics marks its items.
  From the game's scripts (WB_PropButton, WB_PropCollectionWidgetCreative, WB_GridButton):
    - a button takes a click only when Owned (unlocked by its category, or in the player's collection);
    - a prop not owned of the common category gets a grey copy of its picture (M_Grayscale) at half light,
      the others a "?" picture; the picture is loaded after the button is set up (WB_GridButton's OnLoaded);
    - which categories are open by default: AreItemsInCategroyUnlockedByDefault (the selected category);
    - the list is made from the props IsPropOrStructureInCategory lets in, then FulfillsFilterConditions
      (the search); UpdateCategoryContent makes it again.
]]
return function(R, Kit, log, icon, variants)
local PALETTE = "/Game/Blueprints/Gamemodes/CreativeMode/WB_PropCollectionWidgetCreative.WB_PropCollectionWidgetCreative_C:"
local BUTTON = "/Game/UserInterface/PropCollection/WB_PropButton.WB_PropButton_C:"
local GRID = "/Game/UserInterface/UIElements/WB_GridButton.WB_GridButton_C:"
local CREATIVE = "B_CreativePlayerController_C"
-- (B_PropData's members, as the game's struct names them)
local CLASS, ICON = "Class_4_611E99DA4E6513266E917FAD31BAF571", "Icon_8_FEE692074B47D3A0A046338C9F3EFA1E"

-- Themes: the props whose names (without B_ and _C) match one of the patterns.
local THEMES = {
    { "Music & sound", "^Gramophone$", "^Drum", "^Euphonium$", "Flute$", "^Guitar$", "^Harp$", "^Musicstand", "^Boombox$" },
    { "Fireworks & fire", "^ConfettiCannon$", "^Firecracker$", "^Rocket%d*$", "^LanternPaper", "^GlassFirefly$", "^WoodFireLog$",
        "^Torch$", "^WinterCracker$" },
    { "Figures & dolls", "Doll", "ActionFigure$", "^Snowman", "^JackGreen", "^SpongePants$", "^FruitApe", "^BunnyDucky$",
        "^RubberDucky", "^Nutcracker", "^Gingerbreadman$", "^Scarecrow$", "^Teddy$", "^HouseGnome", "^Knight0", "^PuppetHead$",
        "^RockingUnicorn$" },
    { "Food & drink", "^Apple$", "^Ananas$", "^Banana", "^BloodOrange", "^Bread", "^Cake", "Cheese", "^Carrot$", "^CocoNut",
        "^CocoDrink$", "^Grapes", "^GreenBean", "^Mango$", "^Melon", "^Pear$", "^PearBig$", "^Pickle", "^Pizza", "^Popcornbox$",
        "^IcePop", "^Salad$", "^Egg%d*$", "^Fish1?$", "^BreadPit$", "^GiantCarrot$", "^PeaBig$", "^PorridgeBowl$", "^HamBat$",
        "^RumBottle$", "^WineBottle$", "^WineFlask$", "^Teacup$", "^Teapot$", "^TeepotBig$", "^CandyCane$" },
    { "Halloween", "^Pumkin", "Pumpkin$", "^JackOLantern", "^Coffin", "^GraveStone", "^Bone", "^GiantBone$", "^Sarcophagus",
        "^MummyFoot$", "^LanternGrave", "^SpiderEgg$", "^Cocoon", "^VodooDoll", "^Urn%d" },
    { "Winter & Christmas", "^Snow", "^CandyCane$", "Present", "^Gingerbread", "^HouseGingerbread$", "^Nutcracker", "Xmas",
        "^SantaBoot", "^WinterWreath$", "^WinterCracker$", "^IceCube", "^FlowerPottSnow$", "^HouseSnow$", "^Sledge" },
    { "Spring & Easter", "^Egg0", "^CageBunny", "^SpringWreath$", "^BunnyCarpet$", "Bouquet$", "^FlowerBox$", "^WideFlowerBox$" },
    { "Lights", "^Candle", "^Candelabrum$", "^Chamberstick$", "^Lantern", "Lamp", "^Torch$", "^Spotlight", "^GlassFirefly$" },
    { "Pirates & sea", "^Anchor$", "^Cannon", "^ShipHelm$", "^Pirate", "^Treasure", "^ChestTreasure", "^Harpoon$", "^RumBottle$",
        "^BottleMessage$", "Shell", "^StarFish", "^CrabTrap", "^RowboatMini$", "^MastBroken$", "^Spyglasses$", "^Compass$",
        "^SurfBoard$", "^Cutless", "^Paddle$", "^Boje$", "^FishingRod$", "^FishHook$" },
    { "Witchcraft & alchemy", "^Potion", "^Glass", "^AlchemyTable$", "^CrystalBall$", "^Crystal", "^MagicWand", "^Broom$",
        "^Mortar", "^SpiceJar", "^Spicesack", "^Dried", "^Athame$", "^Boline$", "^Altar", "^Mandrake$", "^Tincture",
        "^WitchCookingPot$", "^WizardHat$", "^Wizards", "^Flask$", "^LaboratoryTripod$", "^Hourglass$", "^DowsingRod$" },
    { "Knights & weapons", "^Knight", "^Sword", "^Shield", "^Lance$", "^Spear$", "^BattleAxe$", "^StoneAxe$", "^Cutless",
        "^SpikedBall$", "^Bomb$", "^WeaponRack$", "^WoodenClub$", "^BoneBlade$" },
    { "Furniture", "Chair", "Stool", "Table", "Desk", "Bed$", "^Sofa", "Shelf", "Bank$", "Bench$", "^Kanapee", "^CupBoard",
        "^Dixi", "^Toilet$", "^Sink$", "^SwanTub$" },
    { "Plants & flowers", "Flower", "^PlantPot", "^Shrub", "^HedgePott", "^CactusPot", "Bouquet$", "^Mushroom", "^Pinecone$",
        "^Acorn$", "^TerracottaPot", "^EnchantedPotatoPlant$" },
    { "Paintings & books", "^Painting", "^Book", "^Scroll", "^QuillAndInk$", "^TreasureMap", "^TreasuremapPirateIsland$" },
}
local theme = nil   -- the theme shown (its row in THEMES), or nil: the game's own categories
-- Themes are of props: the palette's prop tabs are Common, Secret and Event (SelectedPropCategory 0, 1, 3); Structures
-- (5) and Utility (6) hold blocks, which no theme names (WB_PropCollectionWidgetCreative UpdateSelectedCategoryButton).
-- There the theme does not narrow the list and its button is not shown (user 12-09, Anium: "same categories are
-- everywhere, even for structures (doesnt work)").
local PROP_TABS = { [0] = true, [1] = true, [3] = true }
local function propTab(w) return PROP_TABS[tonumber(w.SelectedPropCategory)] == true end
local function nameOf(cls) return (cls:GetFName():ToString():gsub("^B_", ""):gsub("_C$", "")) end
-- The name the game shows: a block's own (BP_PlaceableActor's Name, e.g. "Saloon Doors" - Anium 12-09: the tooltip said
-- BP_SaloonDoors), else the class's.
local PLACEABLE = "/Game/Blueprints/StaticProps/Placeable/BP_PlaceableActor.BP_PlaceableActor_C"
local function shownName(cls)
    local base = StaticFindObject(PLACEABLE)
    local name = R.valid(base) and cls:IsChildOf(base) and cls:GetCDO().Name
    local text = name and name:ToString()
    return text and text ~= "" and text or nameOf(cls)
end
local function inTheme(cls)
    local name = nameOf(cls)
    for i = 2, #theme do if name:find(theme[i]) then return true end end
    return false
end
local function creative(widget)
    local pc = R.valid(widget:GetOwningPlayer())
    return pc and pc:GetClass():GetFName():ToString() == CREATIVE and pc:IsLocalController()
end

-- ---------------------------------------------------------------- every prop placeable, the locked ones dimmed
local GREY = "/Game/Materials/M_Grayscale.M_Grayscale"   -- the game's grey picture material
R.assets({ GREY })
local dimmed = {}   -- a grid button (address) -> the picture its prop shows in grey
-- (the grey material is made where it is put on the button: one made earlier and only kept here is nobody's in the
-- engine and was collected before the button loaded - live host 11-22, "Native object expired")
local function greyOf(icon, grey)
    local kml = StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary")
    local m = kml:CreateDynamicMaterialInstance(icon, grey, FName("None"), 0)
    m:SetTextureParameterValue(FName("Image"), icon)
    m:SetScalarParameterValue(FName("Opacity"), 1.0)
    return m
end
R.post(BUTTON .. "SetIndividualParameters", function(button)
    local grid = R.valid(button.GridButton)
    if not grid then return end
    dimmed[grid:GetAddress()] = nil
    if button.Owned or not creative(button) or R.valid(button.StructureClass) then return end
    local icon = R.valid(button.PropData[ICON])
    button.Owned = true   -- (a click takes it: WB_PropButton's Clicked asks Owned)
    if icon then dimmed[grid:GetAddress()] = icon end
end)
R.post(GRID .. "OnLoaded_92B1F96E414FE43917F01A856389704D", function(grid)
    local icon = R.valid(dimmed[grid:GetAddress()])
    local image = icon and R.valid(grid.Icon)
    if not image then return end
    local grey = R.asset(GREY)   -- (not in memory yet: its own picture, dimmed)
    if grey then image:SetBrushFromMaterial(greyOf(icon, grey)) end
    image:SetColorAndOpacity({ R = 0.5, G = 0.5, B = 0.5, A = 1 })
end)

-- ---------------------------------------------------------------- objects taken out of the editor (TODO 303)
-- The game offers a prop when the server's prop list (ServerStatManager.PropDatas) has it, a block when its class says
-- Placable. Objects taken out later stay in the game's files, and maps still hold and load them (a map keeps each
-- object by its asset id): every prop the game can save in a map ("Prop" asset ids) that the server's list lacks -
-- not one the others are made from - and every block with Placable off. They are offered in their category, with
-- the black frame Private Cosmetics gives what the game does not offer the player (user 11-22). A taken-out block that
-- is an offered block with one of that block's own materials (variants: tooling/structure_variants.py - the cloths
-- and posters only) is left out: it is there already as that block's material (user 12-16: "better not litter the map
-- editor"; 19.12, Anium: "keep all of these legacy structures, except the cloths, posters" - a taken-out ground tile
-- stretches its texture where Tileable Ground tiles it).
-- A prop of a category no tab shows (E_PropCategory: 0 Common, 1 Secret, 2 Gold, 3 Event, 4 Unused - the palette shows
-- a prop in its own category's tab, and has tabs for 0, 1 and 3 only) is out of the editor too, even one the server
-- lists (the key, /Game/Blueprints/Props/Unused/B_Key - Anium 12-09: "the key prop isnt anywhere"): offered in Common.
local function homeless(cls) return not PROP_TABS[tonumber(cls:GetCDO().PropCategory)] end
local KSL = "/Script/Engine.Default__KismetSystemLibrary"
local GAME = "/Game/Blueprints/Core/B_GameInstance.B_GameInstance_C"
local taken = {}       -- class address -> true: an object taken out of the editor (black frame)
local takenProps       -- the props the server's list lacks (made again as more of them arrive)
local listed, found    -- the server's props; the left-out ones loaded so far
local function assetName(ksl, cls) return ksl:GetPrimaryAssetIdFromClass(cls).PrimaryAssetName:ToString() end
-- A class other objects inherit from is a Blueprint base, not a placeable block or prop of its own.
local function isBase(cls, all)
    local addr = cls:GetAddress()
    for _, other in ipairs(all) do
        if other:GetAddress() ~= addr and other:IsChildOf(cls) then return true end
    end
    return false
end
-- (their classes are asked for without waiting: a blocking load while the game loads a level stopped the game -
-- "Loading is stuck, flush will never finish", live VM2 11-22 - so they come in as they load, and the palette
-- shows them from its next build)
local function leftOutProps()
    local ksl = StaticFindObject(KSL)
    if not listed then
        listed, found = {}, {}
        local offered = {}
        R.find(GAME).ServerStatManager.PropDatas:ForEach(function(_, v)
            local cls = R.valid(v:get()[CLASS])
            if cls then listed[#listed + 1] = cls; offered[assetName(ksl, cls)] = true end
        end)
        local ids = {}
        ksl:GetPrimaryAssetIdList({ Name = FName("Prop") }, ids)
        for _, row in ipairs(ids) do
            local id = row:get()
            if not offered[id.PrimaryAssetName:ToString()] then
                local path = R.text(ksl:Conv_SoftClassReferenceToString(ksl:GetSoftClassReferenceFromPrimaryAssetId(id)))
                R.on_asset(path, function(cls)
                    if R.valid(cls) then found[#found + 1] = cls; takenProps = nil end
                end)
            end
        end
    end
    if takenProps then return takenProps end
    takenProps = {}
    -- (a class other props are made from - the folders' bases - is no prop of its own)
    local all = {}
    for _, c in ipairs(listed) do all[#all + 1] = c end
    for _, c in ipairs(found) do all[#all + 1] = c end
    local names = {}
    for _, cls in ipairs(found) do
        if not isBase(cls, all) then takenProps[#takenProps + 1] = cls; taken[cls:GetAddress()] = true; names[#names + 1] = nameOf(cls) end
    end
    for _, cls in ipairs(listed) do
        if homeless(cls) and not isBase(cls, all) then takenProps[#takenProps + 1] = cls; taken[cls:GetAddress()] = true; names[#names + 1] = nameOf(cls) end
    end
    table.sort(names)
    if #names > 0 then log("palette: props taken out of the editor (" .. #names .. "): " .. table.concat(names, ", ")) end
    return takenProps
end
-- A class's path ("/Game/....BP_Cloth11_C"), as the variants table names it.
local function pathOf(cls) return (cls:GetFullName():gsub("^%S+%s+", "")) end
-- Adds the classes of the category shown (its theme and search too) to the list the game made; blocks also by their
-- own category, as the game lists blocks.
local function offer(w, classes, out, focus, ownCategory)
    local items, flags = R.values(out:get()), R.values(focus:get())
    local search = w.SearchBar.TextField:GetText():ToString():lower()
    local n = 0
    for _, cls in ipairs(classes) do
        local category = {}
        if not ownCategory and homeless(cls) then   -- (in Common, by the theme too)
            category.IsInCategory = tonumber(w.SelectedPropCategory) == 0 and not (theme and not inTheme(cls))
        else w:IsPropOrStructureInCategory(cls, category) end
        if category.IsInCategory and (not ownCategory or cls:GetCDO().PropCategory == w.SelectedPropCategory)
            and (nameOf(cls):lower():find(search, 1, true) or shownName(cls):lower():find(search, 1, true)) then
            local result = {}
            w.TileViewManager:GetPropButtonData(0, true, false, cls, w, {}, result)
            items[#items + 1] = result.Data; flags[#flags + 1] = false; n = n + 1
        end
    end
    if n == 0 then return end
    w.CurrentCategoryPropsCount = w.CurrentCategoryPropsCount + n
    out:set(items); focus:set(flags)
end
R.post(PALETTE .. "GetPropTileViewDatas", function(w, out, focus)   -- (its two out arrays, as the game declares them)
    if creative(w) then offer(w, leftOutProps(), out, focus, false) end
end)
R.post(PALETTE .. "GetStructureTileViewDatas", function(w, out, focus)
    if not creative(w) then return end
    local all, blocks = {}, {}
    for _, cls in ipairs(R.values(w.StructureClasses)) do
        if R.valid(cls) then all[#all + 1] = cls end
    end
    local offered = {}   -- (class path -> true: the blocks the game offers)
    for _, cls in ipairs(all) do
        if cls:GetCDO().Placable ~= false then offered[pathOf(cls)] = true end
    end
    for _, cls in ipairs(all) do
        local same = variants[pathOf(cls)]
        if cls:GetCDO().Placable == false and not isBase(cls, all) and not (same and offered[same]) then
            blocks[#blocks + 1] = cls
            if not taken[cls:GetAddress()] then taken[cls:GetAddress()] = true; log("palette: block taken out of the editor: " .. nameOf(cls)) end
        end
    end
    offer(w, blocks, out, focus, true)
end)
-- The black frame (as Private Cosmetics marks its items) and the name: a taken-out prop has no entry in the server's
-- list, where the game takes a prop's name from.
local BLACK = { R = 0, G = 0, B = 0, A = 1 }
local function takenOf(button)
    local cls = R.valid(button.StructureClass)
    return cls and taken[cls:GetAddress()] and cls
end
R.post("/Game/UserInterface/UIElements/MenuTileView/WB_TileViewButton.WB_TileViewButton_C:SetButtonParameters", function(tile)
    if not tile:IsA(StaticFindObject(BUTTON:sub(1, -2))) then return end
    local cls = takenOf(tile)
    local grid = cls and R.valid(tile.GridButton)
    if not grid then return end
    grid.IconBorderColor = BLACK
    grid.IconBorder:SetBrushColor(BLACK)
    local shimmer = R.valid(grid.ShimmerMaterial)
    if shimmer then shimmer:SetVectorParameterValue(FName("Color"), BLACK) end
end)
R.post(BUTTON .. "GetTooltip", function(button, out)
    local cls = takenOf(button)
    local tooltip = cls and R.valid(out:get())
    if not tooltip then return end
    tooltip.Name:SetText(FText(shownName(cls)))
    tooltip.Description:SetText(FText("Taken out of the editor by the game; maps still hold it"))
end)

-- ---------------------------------------------------------------- themes
local palettes = {}   -- the rows holding a theme list (address -> {widget: the palette, set, head: the list})
local function refresh()
    for key, p in pairs(palettes) do
        local w = R.valid(p.widget)
        if not w then palettes[key] = nil
        else
            log("palette: theme " .. tostring(theme and theme[1] or "All props") .. " (asks the game to build the list again)")
            p.set(theme and theme[1] or "All props")
            w:UpdateCategoryContent(w.SelectedCategoryButton, 0)
        end
    end
end
-- (secret / event props in another category's list, user 11-20 "secret props in the common tab": told
-- in the log once each, to see where they come from)
local told = {}
R.post(PALETTE .. "IsPropOrStructureInCategory", function(w, cls, out)
    if not (R.valid(cls) and out:get()) then return end
    -- (a theme narrows the category's own list - a prop tab's)
    if theme and propTab(w) and not inTheme(cls) then return out:set(false) end
    local path = cls:GetFullName()
    if (path:find("/SecretProps/", 1, true) or path:find("/EventProps/", 1, true)) and not told[path] then
        told[path] = true
        log("palette: " .. path .. " in category " .. tostring(w.SelectedPropCategory) .. " (its own " .. tostring(cls:GetCDO().PropCategory) .. ")")
    end
end)
-- Where the theme button goes: the row of the palette's title (beside "Common Props"), so the search
-- row stays as the game made it (user 11-20: in the search row it squeezed the search); the search row
-- only when the title has no row of its own.
local HBOX = "/Script/UMG.HorizontalBox"
local function rowOf(widget)
    local p = widget and R.valid(widget:GetParent())
    while p and not p:IsA(StaticFindObject(HBOX)) do p = R.valid(p:GetParent()) end
    return p
end
-- The button is recognised in the row itself (live 11-20: a table of rows forgot them - a palette
-- built again, or the mods reloaded - and the buttons piled up): the row's children that are ours.
local ours = {}
local function has(row)
    for i = 0, row:GetChildrenCount() - 1 do
        local c = R.valid(row:GetChildAt(i))
        if c and ours[c:GetAddress()] then return true end
    end
    return false
end
R.post(PALETTE .. "Construct", function(w)
    if not creative(w) then return end
    local row = rowOf(R.valid(w.CategoryTitle)) or rowOf(R.valid(w.SearchBar))
    if not row then return log("palette: no row for the theme button") end
    if has(row) then return end
    local options = { { label = "All props", value = "All props" } }
    for _, t in ipairs(THEMES) do options[#options + 1] = { label = t[1], value = t[1] } end
    local head, set = Kit.choice(row, { image = icon("themes"),   -- (made when used: one made at start had expired, live 11-20)
        size = 30, tooltip = "Props by theme: ", list_width = 260,
        options = options, value = theme and theme[1] or "All props", on_change = function(v)
        theme = nil
        for _, t in ipairs(THEMES) do if t[1] == v then theme = t end end
        refresh()
    end })
    ours[head:GetAddress()] = true
    head.Slot:SetVerticalAlignment(2)
    palettes[row:GetAddress()] = { widget = w, set = set, head = head }
    head:SetVisibility(propTab(w) and 0 or 1)   -- (0 Visible, 1 Collapsed)
end)
-- (the button is there on the prop tabs only)
R.post(PALETTE .. "UpdateSelectedCategoryButton", function(w)
    for _, p in pairs(palettes) do
        local head = R.valid(p.head)
        if head and R.valid(p.widget) and p.widget:GetAddress() == w:GetAddress() then head:SetVisibility(propTab(w) and 0 or 1) end
    end
end)
end
