--[[
  CreativeTools - the game's prop palette (the list at the left in Creative), user 11-20:
    - every prop can be placed: one not unlocked yet (secret, event / seasonal) shows as the game shows a prop
      it has not unlocked - its picture in grey, dimmed - and a click takes it like any other;
    - "Theme" beside the search: the props of the category shown that are of a theme (music, fireworks,
      food ...) - the game's tabs stay (user 11-20: Common shows the theme's common props only, Secret its
      secret ones); "All props" shows the category whole again.
  From the game's scripts (WB_PropButton, WB_PropCollectionWidgetCreative, WB_GridButton):
    - a button takes a click only when Owned (unlocked by its category, or in the player's collection);
    - a prop not owned of the common category gets a grey copy of its picture (M_Grayscale) at half light,
      the others a "?" picture; the picture is loaded after the button is set up (WB_GridButton's OnLoaded);
    - which categories are open by default: AreItemsInCategroyUnlockedByDefault (the selected category);
    - the list is made from the props IsPropOrStructureInCategory lets in, then FulfillsFilterConditions
      (the search); UpdateCategoryContent makes it again.
]]
return function(R, Kit, log, icon)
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
local function nameOf(cls) return (cls:GetFName():ToString():gsub("^B_", ""):gsub("_C$", "")) end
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
local grey   -- the game's grey picture material
local dimmed = {}   -- a grid button (address) -> the grey picture its prop shows
local function greyOf(icon)
    grey = grey or R.valid(StaticFindObject("/Game/Materials/M_Grayscale.M_Grayscale")) or R.valid(LoadAsset("/Game/Materials/M_Grayscale.M_Grayscale"))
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
    if icon then dimmed[grid:GetAddress()] = greyOf(icon) end
end)
R.post(GRID .. "OnLoaded_92B1F96E414FE43917F01A856389704D", function(grid)
    local m = dimmed[grid:GetAddress()]
    local image = m and R.valid(grid.Icon)
    if not image then return end
    image:SetBrushFromMaterial(m)
    image:SetColorAndOpacity({ R = 0.5, G = 0.5, B = 0.5, A = 1 })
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
    -- (a theme narrows the category's own list)
    if theme and not inTheme(cls) then return out:set(false) end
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
end)
end
