-- The Imposturous test panel ([0] in an Imposturous match with the Test mode rule, host): test modes,
-- minimum players, no win, sabotages, cooldowns, position to the log. Everything reacts to game
-- events and to the window's controls; nothing runs on a timer.
return function(R,C,P,Kit)
local UI=R.packages.UIKit
local IMP=P.D.IMP
local GM=IMP.."B_ImpostorGameMode.B_ImpostorGameMode_C"
local GS=IMP.."B_ImpostorGameState.B_ImpostorGameState_C"
local PS=IMP.."B_ImpostorPlayerState.B_ImpostorPlayerState_C"
local function log(msg) R.log("ImposturousDebug","%s",tostring(msg)) end
local function valid(o) return R.valid(o)~=nil end
local hooks=C.scoped(function(s) return s.mode==P.D.ID end)
local MODES={[0]="Off","Test: 0 witches (everyone gets tasks)","Test: 1 witch"}
local T={mode=0,minPlayers=1,noWin=false,noCooldowns=false,on=false,said=nil}   -- said: what the last sabotage button did
local window   -- (the test window, made below)
local function imposturous() return C.session().mode==P.D.ID and R.packages.RulesKit.get(P.PKG,'debug')==true end

-- Status line at the top of the host's Imposturous match: the test settings that are on, or the
-- key of the test panel.
local status
local function showStatus()
    local text
    if imposturous() and C.session().role=="host" then
        text=R.key_label("anium.test_panel").." Imposturous test panel"
        if T.mode>0 or T.noWin or T.noCooldowns then
            local parts={}
            if T.mode>0 then parts[#parts+1]=MODES[T.mode];parts[#parts+1]="min players "..T.minPlayers end
            if T.noWin then parts[#parts+1]="no win" end
            if T.noCooldowns then parts[#parts+1]="cooldowns at 0" end
            text=table.concat(parts," · ")
        end
    end
    if not text then if status and valid(status.widget) then status.widget:SetVisibility(1) end;return end
    if not (status and valid(status.widget)) then
        -- (below the game's own title and countdown at the top - live VM2 05.12: at Y 56 it covered "Start voting in")
        status=UI.label(C.session().pc,{anchor={x=.5,y=0},pos={X=0,Y=170},size=18,z=950})
        status.colour({R=1,G=.85,B=.3,A=1})
    end
    status.set(text);status.widget:SetVisibility(3)
end

-- Test modes: witches per round and the players needed to start one, in this match only (its used
-- options; the menu's settings stay the player's). Off gives the match its own numbers back.
-- (the match's own witches are the player's setting, read from the menu's options each time - a copy
-- taken from the used options could hold a test value, audit 11-20; its players needed are kept for
-- this match only, cleared at its start)
local own   -- the match's own {min} while a test mode changed it
local function applyMode()
    local gs,gi=C.session().gs,C.session().gi
    local options=gi.UsedMatchOptions
    if T.mode==0 and not own then return end
    own=own or {min=valid(gs) and gs.MinimumPlayersNeeded}
    local test=T.mode>0
    if valid(gs) and gs:HasAuthority() then gs.MinimumPlayersNeeded=test and T.minPlayers or own.min end
    options.ImpostorWitchAmount=test and (T.mode==2 and 1 or 0) or gi.NextMatchOptions.ImpostorWitchAmount
    if not test then own=nil end
    log("mode "..MODES[T.mode]..", min players "..(test and T.minPlayers or "the game's"))
end
hooks.post(GM..":ReceiveBeginPlay",function() own=nil;applyMode();R.next_frame(showStatus) end)
-- No win: the team check does not run.
hooks.pre(GM..":CheckTeamWin",function() return T.noWin end)

-- Cooldowns to 0: sabotages, the meeting, kills (marked for replication so a guest witch sees it).
local function zeroCooldowns()
    for _,a in ipairs(R.find_all(IMP.."Sabotage/SabotageActors/B_SabotageActor.B_SabotageActor_C")) do a.Cooldown=0.0 end
    for _,ps in ipairs(R.find_all(PS)) do
        if ps.KillCooldown>0 then C.replicate(ps,"KillCooldown",0,60) end
    end
    for _,k in ipairs(R.find_all("/Game/Blueprints/Skills/ImpostorMode/B_KillSkill.B_KillSkill_C")) do k.currentCooldown=0 end
    local gs=C.session().gs
    if valid(gs) then gs.MeetingCooldown=0 end
end
-- Keep at 0: after each moment the game starts a cooldown (from the game's scripts, Anium 04.12 "keep cooldown needs
-- to be reenabled for it to work": the state change of a round or meeting - OnRep_State - and the global sabotage
-- cooldown - TriggerGlobalCooldowns - set them again and were not followed).
local MANAGER=IMP.."Sabotage/SabotageActors/B_SabotageManager.B_SabotageManager_C"
for _,path in ipairs({GM..":HandleStartMatch",GM..":TimerFinished",GS..":FinishMeetingSequence",GS..":OnRep_State",
    PS..":KillPlayerServer",PS..":TryKillPlayer",PS..":SabotageServer",MANAGER..":TriggerGlobalCooldowns"}) do
    hooks.post(path,function() if T.noCooldowns and C.session().role=="host" then zeroCooldowns() end end)
end

-- Sabotages (host). What a button did is said under the buttons (Anium 22.11: "Fog storm" showed nothing and
-- nobody could tell why): none on this map, or started - the fog only for hunters while the round runs
-- (B_SabotageStorm's tick: not for the witch, only while B_ImpostorGameState.IsTickingCooldowns).
local refresh
local SEEN={B_SabotageStorm=" - only hunters see the fog, and only while the round runs"}
-- A sabotage is every machine's own act, as when the game starts it (SabotageMulti): started at the host alone, a closed
-- door stood there unseen by the guests (Anium 26.12: "doors are invisible for clients"; two players, 27.12).
local function all(class) return R.find_all(P.D.class(class)) end
C.net.on_event('imp.sabotage',function(class) for _,a in ipairs(all(class)) do a.Cooldown=0.0;a:Sabotage() end end)
C.net.on_event('imp.open_doors',function() for _,door in ipairs(all('B_SabotageDoor')) do door:Stop() end end)
local function trigger(class,label)
    local any=#all(class)>0
    if any then C.net.event('imp.sabotage',class) end
    T.said=any and label..": started"..(SEEN[class] or "") or label..": none on this map"
    log(T.said)
    refresh()
end
local function stopAll()
    C.net.event('imp.open_doors',true)
    for _,crystal in ipairs(all('B_SabotageStormCrystal')) do C.replicate(crystal,'IsActive',false,10) end   -- (the storm ends with its last one)
    -- (the portal stops one rune panel at a time: StopPortal(Index) takes it out of ActiveIndices, the last one ends it -
    -- 09.12 your report: called without one, "Stop all" failed)
    for _,p in ipairs(all('B_SabotagePortal')) do
        local active={}
        p.ActiveIndices:ForEach(function(_,v) table.insert(active,v:get()) end)
        for _,i in ipairs(active) do p:StopPortal(i) end
    end
    for _,b in ipairs(all('B_SabotageBomb')) do b:StopBomb() end
end
local function logState()
    local gi=C.session().gi
    for _,n in ipairs({"NextMatchOptions","CustomMatchOptions","UsedMatchOptions"}) do
        local o=gi[n]
        log(n..": custom="..tostring(o.CustomMapSelected).." layout="..o.LayoutData.FileName_6_F3CC8069497D007AD2E96A9AE00D2700:ToString())
    end
    log("picked custom map: "..tostring(P.menu.picked()).."  built: "..tostring(P.match.built()~=nil))
end
local function logPosition()
    local pc=C.session().pc
    local l,r=pc:K2_GetPawn():K2_GetActorLocation(),pc:GetControlRotation()
    log(string.format("my position: x = %.0f, y = %.0f, z = %.0f, look yaw = %.0f",l.X,l.Y,l.Z,r.Yaw))
end

-- The window (Imposturous matches): test mode, no win, sabotages, cooldowns, the log.
function refresh() R.next_frame(function() if window.shown() then window.refresh() end end) end
local function build(box)
    local mode=Kit.section(box,{label="Test mode"})
    Kit.segments(mode,{options={{label="Off",value=0},{label="0 witches",value=1},{label="1 witch",value=2}},value=T.mode,
        on_change=function(v) T.mode=v;applyMode();showStatus();refresh() end})
    local players=Kit.flow(mode)
    Kit.fill((Kit.text(players,{text="Min players",wrap=false})))
    local field=Kit.number(players,{value=T.minPlayers,step=1,min=1,max=16,on_change=function(v)
        T.minPlayers=math.max(1,math.min(16,math.floor(v+.5)));applyMode();showStatus()
    end})
    Kit.fill(field:GetParent())
    Kit.toggle(mode,{label="No win (round never ends)",value=T.noWin,on_change=function(on) T.noWin=on;showStatus() end})
    local sab=Kit.section(box,{label="Sabotages"})
    local r=Kit.flow(sab)
    for _,s in ipairs({{"Fog storm","B_SabotageStorm"},{"Bomb","B_SabotageBomb"},{"Portal","B_SabotagePortal"},{"Doors","B_SabotageDoor"}}) do
        Kit.fill((Kit.button(r,{label=s[1],on_click=function() trigger(s[2],s[1]) end})))
    end
    Kit.button(sab,{label="Stop all",on_click=stopAll})
    if T.said then Kit.text(sab,{text=T.said,note=true}) end
    local cool=Kit.section(box,{label="Cooldowns"})
    local c=Kit.flow(cool)
    Kit.fill((Kit.button(c,{label="All cooldowns to 0",on_click=zeroCooldowns})))
    Kit.fill((Kit.toggle(c,{label="Keep at 0",value=T.noCooldowns,on_change=function(on) T.noCooldowns=on;if on then zeroCooldowns() end;showStatus() end})))
    local l=Kit.flow(box)
    Kit.fill((Kit.button(l,{label="State to log",on_click=logState})))
    Kit.fill((Kit.button(l,{label="Position to log",on_click=logPosition})))
    Kit.text(box,{text=R.key_label("anium.test_panel").." hides this window.",note=true})
end
-- (a corner button "Test" opens and closes it too, user 11-20; stays visible when Esc/Tab opens the pause/tab menu so you can click it without Alt-Tabbing)
window=Kit.window{id="WitchItUI test",title="Imposturous test",icon="Test",tint={R=.056,G=.036,B=.02},width=580,scale=.56,
    over_menu=true,available=imposturous,build=build}
R.packages.RulesKit.on_change(function(pkg,key)
    if pkg==P.PKG and key=='debug' then
        if not imposturous() and window.shown() then window.close() end
        showStatus()
    end
end)
R.key("anium.test_panel","0",function() window.toggle() end,{label="Test panel",places={P.D.ID}})
end
