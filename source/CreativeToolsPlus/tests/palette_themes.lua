-- TODO 363 (Anium 12-09: "same categories are everywhere, even for structures (doesnt work)"): a theme narrows the
-- prop tabs (Common, Secret, Event) only; on Structures and Utility the list stays whole and the theme button is not shown.
FText = FText or function(s) return s end
FName = FName or function(s) return s end
local game = dofile('review-tests/reflection/game.lua')
local hooks = {}
local R = {post = function(p, f) hooks[p] = f end, valid = function(v) return v end, values = function(t) return t end,
    assets = function() end}
StaticFindObject = function(p) return p end
local chosen
local head = {visible = nil}
function head:GetAddress() return 'head' end
function head:SetVisibility(v) self.visible = v end
head.Slot = {SetVerticalAlignment = function() end}
local Kit = {choice = function(row, o) chosen = o; return head, function() end end}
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
assert(chosen and head.visible == 0, 'the theme button on a prop tab')
chosen.on_change('Music & sound')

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
assert(shown(5, class('BP_WallStone_C')), 'Structures stay whole under a theme')
assert(shown(6, class('BP_SaloonDoors_C')), 'Utility stays whole under a theme')

w.SelectedPropCategory = 5; hooks[PALETTE .. 'UpdateSelectedCategoryButton'](w)
assert(head.visible == 1, 'no theme button on Structures')
w.SelectedPropCategory = 1; hooks[PALETTE .. 'UpdateSelectedCategoryButton'](w)
assert(head.visible == 0, 'back on Secret')
print('PASS Creative Tools palette: themes narrow the prop tabs only')
