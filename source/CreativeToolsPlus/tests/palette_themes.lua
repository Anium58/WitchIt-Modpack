-- TODO 363 (Anium 12-09: "same categories are everywhere, even for structures (doesnt work)"): a theme narrows the
-- prop tabs (Common, Secret, Event) only; Structures has its own list, by kind (Anium 20.12: "categories for structures
-- too (in the tab)"); on Utility the list stays whole and no button is shown.
FText = FText or function(s) return s end
FName = FName or function(s) return s end
local game = dofile('review-tests/reflection/game.lua')
local hooks = {}
local R = {post = function(p, f) hooks[p] = f end, valid = function(v) return v end, values = function(t) return t end,
    assets = function() end}
StaticFindObject = function(p) return p end
local buttons = {}
local Kit = {choice = function(row, o)
    local head = {o = o, Slot = {SetVerticalAlignment = function() end}, name = o.tooltip}
    function head:GetAddress() return self.name end
    function head:SetVisibility(v) self.visible = v end
    buttons[#buttons + 1] = head
    return head, function(v) head.shows = v end
end}
dofile('candidate/anium/CreativeToolsPlus/Scripts/palette.lua')(R, Kit, function() end, function() end)

local PALETTE = '/Game/Blueprints/Gamemodes/CreativeMode/WB_PropCollectionWidgetCreative.WB_PropCollectionWidgetCreative_C:'
local row = {}
function row:IsA(c) return c == '/Script/UMG.HorizontalBox' end
function row:GetAddress() return 'row' end
function row:GetChildrenCount() return 0 end
local w = {SelectedPropCategory = 0, CategoryTitle = {GetParent = function() return row end}}
function w:GetOwningPlayer() return {GetClass = function() return {GetFName = function() return {ToString = function() return 'B_CreativePlayerController_C' end} end} end,
    IsLocalController = function() return true end} end
function w:GetAddress() return 'palette' end
function w:UpdateCategoryContent() end
hooks[PALETTE .. 'Construct'](w)
local themes, kinds = buttons[1], buttons[2]
assert(#buttons == 2 and themes.visible == 0 and kinds.visible == 1, 'the theme button on a prop tab, the other not')
assert(themes.o.options[1].label == 'All props' and kinds.o.options[1].label == 'All structures' and kinds.o.options[2].label == 'Walls & blocks', 'each with its own list')
themes.o.on_change('Music & sound')
assert(themes.shows == 'Music & sound' and kinds.shows == nil, 'the chosen one is shown on its button')

local function class(name)
    local c = {}
    function c:GetFName() return {ToString = function() return name end} end
    function c:GetFullName() return 'BlueprintGeneratedClass /Game/Blueprints/Props/' .. name end
    function c:GetCDO() return {PropCategory = 0} end
    return c
end
local function shown(category, cls)
    w.SelectedPropCategory = category
    local v = true
    hooks[PALETTE .. 'IsPropOrStructureInCategory'](w, cls, {get = function() return v end, set = function(_, x) v = x end})
    return v
end
assert(shown(0, class('B_Gramophone_C')), 'a prop of the theme stays')
assert(not shown(0, class('B_Barrel_C')), 'a prop not of the theme goes, on Common')
assert(not shown(3, class('B_Barrel_C')), 'and on Event')
assert(shown(5, class('BP_WoodHouseRoof_C')), 'Structures stay whole under a theme')
kinds.o.on_change('Roofs')
assert(shown(5, class('BP_WoodHouseRoof_C')) and not shown(5, class('BP_IndoorWall01_C')), 'a kind narrows Structures')
assert(shown(0, class('B_Gramophone_C')) and not shown(0, class('B_Barrel_C')), 'and not the prop tabs')
assert(shown(6, class('BP_SaloonDoors_C')), 'nor Utility')
kinds.o.on_change('All structures')
assert(shown(5, class('BP_IndoorWall01_C')), 'whole again')
assert(shown(6, class('BP_SaloonDoors_C')), 'Utility stays whole under a theme')

w.SelectedPropCategory = 5; hooks[PALETTE .. 'UpdateSelectedCategoryButton'](w)
assert(themes.visible == 1 and kinds.visible == 0, 'on Structures its own button')
w.SelectedPropCategory = 6; hooks[PALETTE .. 'UpdateSelectedCategoryButton'](w)
assert(themes.visible == 1 and kinds.visible == 1, 'none on Utility')
w.SelectedPropCategory = 1; hooks[PALETTE .. 'UpdateSelectedCategoryButton'](w)
assert(themes.visible == 0 and kinds.visible == 1, 'back on Secret')
print('PASS Creative Tools palette: themes narrow the prop tabs, kinds Structures')
