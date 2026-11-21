Switch links (CreativeSwitches, by Anium_58)

The game saves every switch of a Creative map (lever, pressure plate, book switch) with id 0, so a
link from one switch to another switch (lever -> lever, plate -> lever) is lost on save.
As the game stores the map for a save or an auto-save, this mod gives each switch its own number
(the game numbers props, blocks and lights only) and its links to other switches. The game's own
loader reads them, so players without the mod play the map as built: only its author needs the mod.
After a save with switches a green line says how many switches and switch links were saved.

