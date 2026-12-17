-- Creative Tools in a playtest (user 22.11, from the talk with Anium):
-- * Pause physics (TODO 307): every prop stops where it is - its physics off, as the game freezes a prop
--   (UpdateFromFrozenState) - except the props players control; again it lets them go as the game's playtest
--   sets them (UpdateFreezeStatus), each going on as it moved when stopped (its speed and spin kept). A prop a witch
--   leaves while it is on stops too. The host's: physics is its.
--   A row of the game's menu in a playtest (user 24.11: "pause physics - a button in the menu"), and its key.
-- * Prop to map (TODO 311): as a prop, the key (K: keep) keeps that prop's exact place, turn and size; when the playtest
--   ends - the game then loads the map as it was before the playtest (EndPlayTest: its autosave), so nothing
--   placed during it would stay - each kept prop is placed into the map there, selected, as one undo step.
return function(X)
    local R, Core, WK, W, log = X.R, X.Core, X.WK, X.W, X.log
    local GM = "/Game/Blueprints/Gamemodes/CreativeMode/B_CreativeGameMode.B_CreativeGameMode_C:"
    local PAWN = "/Script/PropWitchHuntModule.PropPawnPhysics"
    local GREEN = { R = 0.6, G = 1, B = 0.65, A = 1 }
    local function say(msg, good) W.showError(msg, 3, good and GREEN or nil) end
    local function addr(o) return tostring(o:GetAddress()) end
    -- Why the keys do nothing for this player, or nil (they work in a playtest only: their places).
    local function refused(what)
        if not Core.owns() then return "Only the host can use " .. what end
    end
    -- The props players control now (every witch's, the guests' too: theirs never stop under them).
    local function controlled()
        local set = {}
        for _, pawn in ipairs(R.find_all(PAWN)) do
            local p = R.valid(pawn.ControllingProp)
            if p then set[addr(p)] = true end
        end
        return set
    end

    local paused   -- the props this pause stopped, each with its motion then (nil: physics runs)
    local NONE = FName("None")
    local function stop(prop)
        -- (its motion kept: the pause goes on where it stopped - Anium 12-09: "props do not keep their velocity")
        local mesh = prop.Mesh
        paused[#paused + 1] = { prop = prop, move = mesh:GetPhysicsLinearVelocity(NONE),
            turn = mesh:GetPhysicsAngularVelocityInDegrees(NONE) }
        prop:UpdateFromFrozenState()
    end
    -- The motion back, once the game simulates the prop again (it may do so a frame later).
    local function resume(p, tries)
        if not R.valid(p.prop) then return end
        local mesh = p.prop.Mesh
        if not mesh:IsSimulatingPhysics(NONE) then
            if tries > 0 then R.next_frame(function() resume(p, tries - 1) end) end
            return
        end
        mesh:SetPhysicsLinearVelocity(p.move, false, NONE)
        mesh:SetPhysicsAngularVelocityInDegrees(p.turn, false, NONE)
    end
    local function physics()
        local why = refused("Pause physics")
        if why then return say(why) end
        if paused then
            local n = 0
            for _, p in ipairs(paused) do
                if R.valid(p.prop) then p.prop:UpdateFreezeStatus(false); resume(p, 3); n = n + 1 end
            end
            paused = nil
            log("Physics resumed: " .. n .. " props")
            return say("Physics on", true)
        end
        paused = {}
        local mine = controlled()
        for _, prop in ipairs(R.find_all(WK.PROP)) do
            if not mine[addr(prop)] and prop.Mesh:IsSimulatingPhysics(FName("None")) then stop(prop) end
        end
        log("Physics paused: " .. #paused .. " props (controlled ones go on)")
        say("Physics paused", true)
    end
    -- (a prop a witch leaves while physics is paused stops where it is)
    R.post(WK.PROP .. ":SetUncontrolledByWitch", function(prop)
        if paused and R.valid(prop) and Core.owns() and not controlled()[addr(prop)] then stop(prop) end
    end)

    local poses = {}   -- the props kept in this playtest: {cls, name, loc, rot, scale}
    local function pose()
        local why = refused("Prop to map")
        if why then return say(why) end
        local pawn = R.valid(WK.pc():K2_GetPawn())
        local prop = pawn and pawn:IsA(WK.class(PAWN)) and R.valid(pawn.ControllingProp)
        if not prop then return say("Become a prop first") end
        poses[#poses + 1] = { cls = prop:GetClass():GetFullName():match("%s(%S+)$"), name = WK.nameOf(prop),
            loc = WK.getLoc(prop), rot = WK.getRot(prop), scale = WK.getScale(prop) }
        log(string.format("Prop pose kept: %s at %.0f %.0f %.0f", poses[#poses].name, poses[#poses].loc.X, poses[#poses].loc.Y, poses[#poses].loc.Z))
        say(poses[#poses].name .. " kept - placed when the playtest ends (" .. #poses .. ")", true)
    end
    -- The playtest ends: the map is loaded again as it was; then the kept props go into it.
    R.post(GM .. "EndPlayTest", function()
        paused = nil
        if #poses == 0 then return end
        local list = poses
        poses = {}
        R.next_frame(function()
            local pc = WK.pc()
            if not pc then return log("Kept prop poses lost: no Creative player after the playtest") end
            local made = {}
            WK.undo.begin("props from playtest")
            R.finally(function()
                for _, p in ipairs(list) do
                    local a, failed = WK.spawn(pc, p.cls, p.loc, p.rot, p.scale)
                    if a then made[#made + 1] = a else log(p.name .. " not placed: " .. tostring(failed)) end
                end
            end, WK.undo.finish)
            if #made > 0 then WK.selectMany(pc, made) end
            say(#made .. " of " .. #list .. " props placed from the playtest", #made == #list)
        end)
    end)
    R.on("world_end", function() paused, poses = nil, {} end)

    R.packages.UIKit.menu_entry("/Game/UserInterface/CreativeMode/WB_CreativeIngameMenu.WB_CreativeIngameMenu_C", "Settings",
        "Pause physics", physics, nil, function() local s = Core.session(); return s.is_playtest and Core.owns(s) end,
        function() return paused and "Resume physics" or "Pause physics" end)
    R.key("anium.physics", "P", physics, { label = "Pause physics", places = {"playtest"},
        tip = "In a playtest (host): every prop stops where it is, except the ones players control; again: they go on" })
    R.key("anium.pose", "K", pose, { label = "Prop to map", places = {"playtest"},
        tip = "In a playtest, as a prop: that prop goes into the map at exactly this place, turn and size when the playtest ends" })
    -- (what the tests see)
    return { physics = physics, pose = pose, paused = function() return paused end, poses = function() return poses end }
end
