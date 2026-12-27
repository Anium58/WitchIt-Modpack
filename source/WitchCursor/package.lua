-- The witch's hand as the mouse cursor. The game asks for it itself - DefaultEngine.ini, HardwareCursors:
-- Slate/T_WitchItCursor for the arrow, the left-right arrow and the hand - and ships no such file (looked for 25.12 in
-- today's version and in six of October-December 2017, the patch that announced the cursor among them), so Windows'
-- arrow stays. Here the same three get the picture, once: the game's window keeps its cursors from map to map. The
-- picture is the game's Discord emoji PokeIt pixel by pixel (30x30, its own size). Each player's own screen only.
local folder=debug.getinfo(1,'S').source:match('^@(.+[\\/])')
return function(R,C)
    local SHAPES={Default=1,ResizeLeftRight=3,Hand=9}   -- (EMouseCursor)
    -- (the game takes a picture by its path from its Content folder, without the extension)
    local inside=folder:match('[\\/](Binaries[\\/].+)$')
    if not inside then R.log('WitchCursor','Not used: this mod is outside the game\'s folder (%s)',folder);return end
    local path='../'..inside:gsub('\\','/')..'T_WitchItCursor'
    -- The engine hands a window's pictures to Windows only once it was told that the mouse came over the window - its
    -- viewport client's bIsMouseOverClient, which no reflected field shows; a shipped game never takes it back. A mouse
    -- lying still over the window as the game starts, taken and let go by the game meanwhile, counts as there without
    -- that being told: the arrow then stays till the mouse leaves the window, in fullscreen for good (2 of 6 starts,
    -- live VM2 26.12; the engine's FSlateUser::ReleaseCapture). So it is told here.
    RegisterCustomProperty({Name='WitchCursor_IsMouseOverClient',Type=PropertyTypes.Int8Property,
        BelongsToClass='/Script/Engine.GameViewportClient',OffsetInternal=0x3BD})
    local function mouseOver(client)
        local told=client.WitchCursor_IsMouseOverClient
        if told==0 then
            client.WitchCursor_IsMouseOverClient=1
            R.log('WitchCursor','The game had not noted the mouse over its window')
        elseif told~=1 then R.log('WitchCursor','The game keeps something else (%s) where it notes the mouse: left alone',tostring(told)) end
    end
    local done=false
    C.on_session(function(session)
        if done or not session.pc then return end
        done=true
        mouseOver(session.pc.Player.ViewportClient)
        local library=StaticFindObject('/Script/UMG.Default__WidgetBlueprintLibrary')
        for name,shape in pairs(SHAPES) do
            if not library:SetHardwareCursor(session.pc,shape,FName(path),{X=.1,Y=.1}) then
                R.log('WitchCursor','The game refused the picture for %s',name)
            end
        end
    end)
end
