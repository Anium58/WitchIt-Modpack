-- Contract tests: verify ImposturousCustomMaps against the real shapes produced by
-- WitchItRuntime (layout_loaded without info.host) and MapMarkers (panel P without P.host),
-- plus legacy Carry spot decoding.
local json=dofile('candidate/runtime-source/WitchItRuntime/Scripts/json.lua')
local D=dofile('candidate/anium/ImposturousCustomMaps/defs.lua')(json)

-- 1. Legacy v1/v2 Carry valuables item spot (removed category 3, type 15) upgrades cleanly.
local carry=D.decode('{"cat":3,"type":15,"p":[0,0,0,0,0,0]}')
assert(carry and carry.cat==D.TASK and carry.type==D.CARRY_SPOT,'legacy cat=3 type=15 upgrades to TASK/CARRY_SPOT')

-- 2. Panel combo box must be enabled when P has no P.host (MapMarkers/panel.lua removed P.host).
local capturedKind
local enabledStates={}
local comboStub
local function mkWidget(extra)
    local w=extra or {}
    w.GetParent=function() return w._parent or mkWidget() end
    w.AddChild=function(_,c) c._parent=w;return mkWidget() end
    w.AddChildToGrid=function(_,c) c._parent=w;return mkWidget() end
    w.ClearChildren=function() end
    w.SetColumnFill=function() end
    w.SetHorizontalAlignment=function() end
    w.SetVerticalAlignment=function() end
    w.SetText=function() end
    w.SetJustification=function() end
    w.SetStretch=function() end
    w.SetStretchDirection=function() end
    w.SetActiveWidgetIndex=function() end
    w.SetOptionIndex=function() end
    w.SetIsEnabled=function(_,v) enabledStates[#enabledStates+1]=v end
    w.SetToolTipText=function() end
    return w
end
comboStub=mkWidget({
    Options={Empty=function() end},
    DescriptiveLabelText=mkWidget(),
    ComboboxSizeSwitcher=mkWidget(),
    ComboBoxButtonInsideScaleBox=mkWidget(),
    SelectedOptionIndex=0,
})
local MM={
    GREEN_SCREEN='/Game/Blueprints/StaticProps/Placeable/StaticProps/BP_Greenscreen.BP_Greenscreen_C',
    record=function() end,
    kind=function(def) if def.name=='imp.1' then capturedKind=def end end,
    counts=function() return {} end,
    markers=function() return {} end,
    editing=function() return true end,
    marker=function() return nil end,
    values=function(t) return t or {} end,
    asset=function(p) return p end,
    hide=function() end,
    show=function() end,
}
local K={LAYOUT={file='f',name='n',screenshot='s'},MAP={name='mn',preview='p'},module=function() end,keep_pick=function() end,picked=function() return nil end}
local RK={declare=function() end,match_rows=function() end,get=function() return false end,on_change=function() end}
local WK={on_changed=function() end}
local Kit={window=function() return {shown=function() return false end,toggle=function() end,close=function() end} end}
local R={json=json,log=function() end,valid=function(v) return v end,text=function(v) return tostring(v or '') end,
    pre=function() end,post=function() end,on=function() end,key=function() end,key_label=function() return '[0]' end,
    next_frame=function() end,find_all=function() return {} end,find=function() return nil end,
    packages={MapMarkers=MM,MapKit=K,RulesKit=RK,WorldKit=WK,WindowKit=Kit,UIKit={message=function() end}}}
local noopScope={pre=function() end,post=function() end,on=function() end}
local C={scoped=function() return noopScope end,session=function() return {mode='none',role='offline'} end,
    owns=function() return true end,on_session=function() end,on_playtest=function() end,state=function() end,
    starts=function() return {} end,modes={register=function() end},mods={vanilla=function() return false end},
    net={publish=function() end,watch=function() end,on_event=function() end,event=function() end}}
StaticFindObject=function() return {} end
NotifyOnNewObject=function() end
FText=function(s) return s end
FName=function(s) return s end
dofile('candidate/anium/ImposturousCustomMaps/package.lua')(R,C)
assert(capturedKind and capturedKind.panel,'Imposturous: Signs kind registered')
-- Real MapMarkers/panel.lua P table: NO P.host field!
local P={
    first={cat=D.SIGN,type=13,p={0,0,0,0,0,0}},
    content=mkWidget(),
    el='',
    cooked=function() return comboStub end,
    box=function() return mkWidget() end,
    native=function() return mkWidget() end,
    auto=function() end,
    space=function() end,
    action=function() end,
    change=function() end,
    rebuild=function() end,
}
capturedKind.panel.fields(P)
assert(#enabledStates>=1 and enabledStates[1]==true,'Type combo box MUST be enabled even without P.host')
print('PASS Imposturous contracts: legacy carry spot + enabled Type combo without P.host')
