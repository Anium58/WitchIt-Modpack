-- CreativeTools as a package of the Witch It+ runtime (one Lua state with the other packages): its
-- windows are WindowKit's, the level WorldKit's. Scripts/main.lua receives the runtime, Core and WindowKit.
local dir=debug.getinfo(1,'S').source:match('^@(.+[\\/])')
return function(R,C) return assert(loadfile(dir..'Scripts/main.lua'))(R,C,assert(R.packages.WindowKit,'Creative Tools needs WindowKit'),dir..'Scripts/') end
