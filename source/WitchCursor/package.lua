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
    local done=false
    C.on_session(function(session)
        if done or not session.pc then return end
        done=true
        local library=StaticFindObject('/Script/UMG.Default__WidgetBlueprintLibrary')
        for name,shape in pairs(SHAPES) do
            if not library:SetHardwareCursor(session.pc,shape,FName(path),{X=.1,Y=.1}) then
                R.log('WitchCursor','The game refused the picture for %s',name)
            end
        end
    end)
end
