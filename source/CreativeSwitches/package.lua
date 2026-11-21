-- Switch links (CreativeSwitches, by Anium_58): a Creative save numbers each switch and keeps its
-- links to other switches (the game saves all switches with id 0 and drops those links). The game's
-- loader reads them, so players without the mod play the map as it is. Only the map's author needs it.
local dir=debug.getinfo(1,'S').source:match('^@(.+[\\/])')
return function(R,C) return assert(loadfile(dir..'Scripts/main.lua'))(R,C) end
