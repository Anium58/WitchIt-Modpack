-- TODO 303: objects the game took out of the editor are offered again, with a black frame: props the server's prop
-- list lacks (not the bases others are made from), blocks with Placable off - each in its category, by the search.
FText = FText or function(s) return s end
FName = FName or function(s) return s end
local game = dofile('review-tests/reflection/game.lua')
local hooks, logs = {}, {}
local R = {post = function(p, f) hooks[p] = f end, valid = function(v) return v end,
    values = function(t) return t end}
local function class(name, o)
    o = o or {}
    local c = {name = name, cdo = game.stub({'/Game/Blueprints/Props/Bases/B_StaticMeshProp.B_StaticMeshProp_C',
        '/Game/Blueprints/StaticProps/Placeable/BP_PlaceableActor.BP_PlaceableActor_C'}, {PropCategory = o.category or 0, Placable = o.placable,
        Name = o.title and {ToString = function() return o.title end}})}
    function c:GetFName() return {ToString = function() return name end} end
    function c:GetAddress() return name end
    function c:GetCDO() return self.cdo end
    function c:IsChildOf(other) return self == other or other == 'placeable' and o.title ~= nil or (o.parent ~= nil and o.parent:IsChildOf(other)) end
    function c:GetFullName() return 'BlueprintGeneratedClass /Game/Blueprints/Props/' .. name .. '.' .. name end
    return game.stub('/Script/CoreUObject.Class', c)
end
local base = class('B_PropBase')
local barrel = class('B_Barrel_C', {parent = base})
local drum = class('B_Drum_C', {parent = base, category = 0})
local relic = class('B_Relic_C', {parent = base, category = 1})
local key = class('B_Key_C', {parent = base, category = 4})   -- (listed by the server, of the Unused category: no tab)
local classes = {B_PropBase = base, B_Barrel = barrel, B_Drum = drum, B_Relic = relic, B_Key = key}
local PROPCLASS = 'Class_4_611E99DA4E6513266E917FAD31BAF571'
local gameInstance = game.stub('/Game/Blueprints/Core/B_GameInstance.B_GameInstance_C', {ServerStatManager = {PropDatas = {ForEach = function(_, fn) fn(1, {get = function() return {[PROPCLASS] = barrel} end}); fn(2, {get = function() return {[PROPCLASS] = key} end}) end}}})
R.find = function() return gameInstance end
local ksl = {}
local KSL = '/Script/Engine.KismetSystemLibrary'
function ksl:GetPrimaryAssetIdFromClass(c) return {PrimaryAssetName = {ToString = function() return (c.name:gsub('_C$', '')) end}} end
function ksl:GetPrimaryAssetIdList(t, out)
    assert(t.Name == 'Prop', 'the game\'s prop asset ids')
    for _, n in ipairs({'B_PropBase', 'B_Barrel', 'B_Drum', 'B_Relic', 'B_Key'}) do
        out[#out + 1] = {get = function() return {PrimaryAssetName = {ToString = function() return n end}, n = n} end}
    end
end
local loads = {}
function ksl:GetSoftClassReferenceFromPrimaryAssetId(id) return id.n end
function ksl:LoadClassAsset_Blocking(n) error('a blocking load stops the game while it loads a level') end
function ksl:Conv_SoftClassReferenceToString(ref) return ref end
game.stub(KSL, ksl)
R.text = R.text or function(v) return tostring(v) end
R.on_asset = function(path, fn) loads[#loads + 1] = path; fn(classes[path]) end
local said = {}
R.assets = function(paths) for _, path in ipairs(paths) do said[path] = true end end
function LoadAsset() error('a blocking load stops the game while it loads a level') end
local BUTTONCLASS = game.stub('/Script/CoreUObject.Class', {})
StaticFindObject = function(p)
    if p == '/Script/Engine.Default__KismetSystemLibrary' then return ksl end
    if p == '/Game/UserInterface/PropCollection/WB_PropButton.WB_PropButton_C' then return BUTTONCLASS end
    if p == '/Game/Blueprints/StaticProps/Placeable/BP_PlaceableActor.BP_PlaceableActor_C' then return 'placeable' end
end
local P = '/Game/Blueprints/Props/'
local variants = {[P .. 'BP_Cloth11_C.BP_Cloth11_C'] = P .. 'BP_Cloth01_C.BP_Cloth01_C',
    [P .. 'BP_Cloth12_C.BP_Cloth12_C'] = P .. 'BP_Cloth02_C.BP_Cloth02_C'}
local asked = {}   -- an object's class -> what waits for its picture
dofile('candidate/anium/CreativeToolsPlus/Scripts/palette.lua')(R, {}, function(m) logs[#logs + 1] = m end, function() end, variants,
    function(cname, fn) asked[cname] = fn end)
assert(said['/Game/Materials/M_Grayscale.M_Grayscale'], 'the grey material is said as the palette starts, never loaded at its use')

local PALETTE = '/Game/Blueprints/Gamemodes/CreativeMode/WB_PropCollectionWidgetCreative.WB_PropCollectionWidgetCreative_C:'
local PALETTE_CLASS = '/Game/Blueprints/Gamemodes/CreativeMode/WB_PropCollectionWidgetCreative.WB_PropCollectionWidgetCreative_C'
local function palette(category, search)
    local w = {SelectedPropCategory = category, CurrentCategoryPropsCount = 5,
        SearchBar = {TextField = {GetText = function() return {ToString = function() return search or '' end} end}},
        TileViewManager = game.stub('/Game/UserInterface/UIElements/MenuTileView/B_MenuTileViewManager.B_MenuTileViewManager_C',
            {GetPropButtonData = function(_, id, unlocked, focus, cls, _, _, out) out.Data = {StructureClass = cls} end})}
    function w:GetOwningPlayer() return game.stub('/Game/Blueprints/Gamemodes/CreativeMode/B_CreativePlayerController.B_CreativePlayerController_C', {GetClass = function() return {GetFName = function() return {ToString = function() return 'B_CreativePlayerController_C' end} end} end,
        IsLocalController = function() return true end}) end
    function w:IsPropOrStructureInCategory(cls, out) out.IsInCategory = true end
    return game.stub(PALETTE_CLASS, w)
end
local function list(start)
    local items, flags = start or {}, {}
    return {get = function() return items end, set = function(_, v) items = v end}, {get = function() return flags end, set = function(_, v) flags = v end}
end

-- Props: the one the server lists stays the game's; the base is no prop; the two left out come in.
local w = palette(0)
local out, focus = list({'game item'})
hooks[PALETTE .. 'GetPropTileViewDatas'](w, out, focus)
local got = out:get()
assert(#got == 4 and got[1] == 'game item', 'the game\'s own list stays, the taken-out props after it')
assert(got[2].StructureClass == drum and got[3].StructureClass == relic, 'the props the server\'s list lacks, not their base')
assert(got[4].StructureClass == key, 'a listed prop of a category no tab shows, in Common (Anium 12-09: the key)')
assert(#focus:get() == 3 and w.CurrentCategoryPropsCount == 8, 'counted as the game counts')
assert(#loads == 3, 'only the classes the list lacks are loaded')
assert(logs[1]:find('(3): Drum, Key, Relic', 1, true), 'the taken-out props are named in the log once')
local s3, f3 = list()
hooks[PALETTE .. 'GetPropTileViewDatas'](palette(1), s3, f3)
for _, item in ipairs(s3:get()) do assert(item.StructureClass ~= key, 'the key in Common only') end
-- found once: a second list loads nothing more
hooks[PALETTE .. 'GetPropTileViewDatas'](palette(0), list())
assert(#loads == 3 and #logs == 1, 'found once')
-- the search narrows them
local s1, f1 = list()
hooks[PALETTE .. 'GetPropTileViewDatas'](palette(0, 'dru'), s1, f1)
assert(#s1:get() == 1 and s1:get()[1].StructureClass == drum, 'by the search')

-- Blocks: only leaf classes with Placable off (not abstract bases other blocks inherit from), and of the category shown.
local utilityBase = class('BP_BaseUtilityPlaceable_C', {placable = false, category = 5})
local doorBase = class('BP_UtilityDoor_C', {parent = utilityBase, placable = false, category = 5})
local wall = class('BP_OldWall_C', {placable = false, category = 6})
local sign = class('BP_Sign_C', {placable = true, category = 6})
local gate = class('BP_SaloonDoors_C', {parent = doorBase, placable = false, category = 5, title = 'Saloon Doors'})
-- (user 12-16: a taken-out block that is an offered block with one of its own materials is left out; one whose
-- block is taken out too stays)
local cloth01 = class('BP_Cloth01_C', {placable = true, category = 6})
local cloth11 = class('BP_Cloth11_C', {placable = false, category = 6})
local cloth02 = class('BP_Cloth02_C', {placable = false, category = 6})
local cloth12 = class('BP_Cloth12_C', {placable = false, category = 6})
local wb = palette(6); wb.StructureClasses = {utilityBase, doorBase, wall, sign, gate, cloth01, cloth11, cloth02, cloth12}
local bo, bf = list()
hooks[PALETTE .. 'GetStructureTileViewDatas'](wb, bo, bf)
local shown = {}
for _, item in ipairs(bo:get()) do shown[item.StructureClass.name] = true end
assert(#bo:get() == 3 and shown.BP_OldWall_C and shown.BP_Cloth02_C and shown.BP_Cloth12_C,
    'a block no longer Placable, in its own category; not one that is an offered block with its material')
local wu = palette(5); wu.StructureClasses = {utilityBase, doorBase, wall, sign, gate}
local uo, uf = list()
hooks[PALETTE .. 'GetStructureTileViewDatas'](wu, uo, uf)
assert(#uo:get() == 1 and uo:get()[1].StructureClass == gate, 'utility keeps leaf SaloonDoors and drops abstract bases')

-- The black frame on a taken-out object's button, not on another; its name in the tooltip.
local function button(cls)
    local grid = game.stub('/Game/UserInterface/UIElements/WB_GridButton.WB_GridButton_C', {IconBorder = game.stub('/Script/UMG.Border', {SetBrushColor = function(self, c) self.c = c end}),
        SetIconImage = function(self, texture) self.image = texture end})
    local b = {GridButton = grid, StructureClass = cls}
    function b:IsA(c) return c == BUTTONCLASS end
    game.stub('/Game/UserInterface/PropCollection/WB_PropButton.WB_PropButton_C', b)   -- (a child of WB_TileViewButton_C)
    return b, grid
end
local TILE = '/Game/UserInterface/UIElements/MenuTileView/WB_TileViewButton.WB_TileViewButton_C:SetButtonParameters'
local b1, g1 = button(drum); hooks[TILE](b1)
assert(g1.IconBorderColor.R == 0 and g1.IconBorderColor.A == 1 and g1.IconBorder.c == g1.IconBorderColor, 'black frame')
-- A taken-out prop's picture, by its class (the game's list has none for it - Anium 20.12); a block has its own.
asked.B_Drum_C('drum picture')
assert(g1.image == 'drum picture', 'a taken-out prop shows its picture once it is in')
b1.StructureClass = sign
asked.B_Drum_C('late picture')
assert(g1.image == 'drum picture', 'not on a tile that shows another object by then')
b1.StructureClass = drum
hooks[TILE](button(gate))
assert(not asked.BP_SaloonDoors_C, 'a taken-out block keeps the picture its class names')
local b2, g2 = button(sign); hooks[TILE](b2)
assert(g2.IconBorderColor == nil, 'an offered block keeps the game\'s frame')
local tip = {Name = game.stub('/Script/UMG.TextBlock', {SetText = function(self, t) self.t = t end}),
    Description = game.stub('/Script/UMG.TextBlock', {SetText = function(self, t) self.t = t end})}
hooks['/Game/UserInterface/PropCollection/WB_PropButton.WB_PropButton_C:GetTooltip'](b1, {get = function() return tip end})
assert(tip.Name.t == 'Drum' and tip.Description.t ~= nil, 'its name in the tooltip')
local b3 = button(gate)
hooks['/Game/UserInterface/PropCollection/WB_PropButton.WB_PropButton_C:GetTooltip'](b3, {get = function() return tip end})
assert(tip.Name.t == 'Saloon Doors', 'a block\'s own name, not its class (Anium 12-09: BP_SaloonDoors)')
local so, sf = list()
local ws = palette(5, 'saloon d'); ws.StructureClasses = {gate}
hooks[PALETTE .. 'GetStructureTileViewDatas'](ws, so, sf)
assert(#so:get() == 1, 'found by its own name too')
print('PASS Creative Tools palette: objects taken out of the editor are offered with a black frame')

-- The pictures: the game's by class, this mod's for the one the game ships none of.
local want = {}
local of = dofile('candidate/anium/CreativeToolsPlus/Scripts/pictures.lua')({picture = function(file) return file end,
    on_asset = function(path, fn) want[#want + 1] = path; fn(path:find('/PropIcons/', 1, true) and path or nil) end}, 'pictures/')
local texture
of('B_Key_C', function(t) texture = t end)
assert(#want == 2 and texture == '/Game/UserInterface/PropCollection/PropIcons/B_Key_C.B_Key_C', 'the picture the game ships')
of('B_YoureWinner_C', function(t) texture = t end)
assert(#want == 2 and texture == 'pictures/B_YoureWinner_C.png', 'the winner cup: the mod\'s own')
assert(io.open('candidate/anium/CreativeToolsPlus/pictures/B_YoureWinner_C.png', 'rb'), 'it is in the package'):close()
print('PASS Creative Tools pictures: an object taken out of the editor has its picture')
