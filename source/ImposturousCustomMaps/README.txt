ImposturousCustomMaps  v0.16  (UE4SS Lua mod)
============================================

Play Imposturous on custom (.pl) maps, and build those maps in creative mode.

The markers for building are in Creative's Utilities palette. The test panel for a match: the Debug
mode rule (Custom Match, Imposturous, second column; not on a vanilla server).

Who needs it
  Host: the whole mod.
  Other players: the mod too (signs, meeting button, stages, runes are not replicated by the game,
  every machine creates its own). Task fields, sabotages, cameras, witch portals come from the host.

Keys
  This mod has no keys: custom maps in Imposturous are always on.
  Markers: the "Imposturous" blocks of Creative's Utilities palette; a selected marker's type and settings
  are in the edit screen's panel.
  [0] test panel in a match with Debug mode on (below).
  Keys: the game's Settings > Input > Edit Key Bindings (the Witch It+ part at the end of the list).
  Log: ue4ss\UE4SS.log (lines marked [Imposturous] / [ImposturousDebug])

Picking a custom map for Imposturous
  Custom match -> mode Imposturous -> map list -> Custom Maps tab -> your map -> start.
  (If the tab stays empty: pick the map in another mode first, then switch to Imposturous.)

Building a map
  1. Build normally in creative.
  2. Place an "Imposturous" block of the Utilities palette (its category: Signs, Tasks, Sabotages,
     Miscellaneous) where something should go. Its position and facing (the coloured arrow starting
     at it) are exactly where that thing goes; objects stand on that point. It shows the real object.
  3. Select it - the edit screen's panel shows its settings:
       Type -> settings (0 = game default)
     Signs       the sign players press E on (one per task)
     Tasks       the task itself (amount, decoy %, size for tile tasks);
                 "Carry valuables - item spot": where the item lies
     Sabotages   door, fog storm + storm crystals, rune code + rune pad (panel 1/2), portal, bomb + cauldrons
     Miscellaneous  meeting table, win screen (+ camera), vote out (model start; the orange arrow shows where the camera starts), map camera (Q map), map cutout,
                 security camera + monitor (same number), witch portal
     Markers of older maps (any block) stay markers and are edited the same way.
  4. Save the layout. Everything is stored inside the map file. Copy-paste keeps the settings,
     selecting several markers edits them all.
  In the match all markers are hidden and walk-through.

Tile tasks (Garlic, Shooting range, Chicken feed, Rotten eggs, Anvil, Catch Luaq, Pumpkin ghost, Voodoo)
  The game lays the task out as a grid of tiles starting at the task marker, going forward (arrow)
  and to the right (the pumpkin ghost's tiles go up instead: its pumpkins stand on a wall of stands).
  Size = width/length sliders (= number of tiles). In creative the task marker shows the task as a hunter
  sees it while doing it: the stands, dummies and targets on the tiles (chickens at the feed bowls, the ghost
  among the pumpkins), and the field's outline. The game picks the target tiles at random each round; the
  editor spreads them evenly. A clicked thing of the task selects its marker.

Sabotages: the witch starts them from the sabotage map; hunters fix them at physical objects.
  Fog storm   map button = "Fog storm - map button" marker; hunters touch the storm crystals
  Bomb        map button = "Bomb - map button"; hunters defuse the bomb cauldrons
  Portal      map button = "Portal - map button"; hunters read the code on the rune code boards
              and enter it on the rune pads (panel 1 + panel 2)
  Door        the door itself is the map button; it shuts for a while
  The "map button" markers are invisible in the match - they only decide where the icon is on the map.

A sign whose task has no "Tasks" marker is not created (it would give everyone a task that can't be done).

Other mods can store their own data in the same block (e.g. CreativePaint textures) - both are kept.

Label colours: yellow = sign, green = task, red = sabotage, magenta = miscellaneous.
Bomb / Portal map buttons: "Countdown" = seconds the hunters get (0 = game default 30 / 45 s).
Rune code boards: both boards always show the SAME code - the game has one code per match and the
portal needs it entered on both rune pads (panel 1 and panel 2).
Portal map button "Code length" = how many runes the code has (1-9, 0 = game default 5). The host
makes the code that long every round; the code boards show that many runes. In the editor the rune
boards + pads are shown as previews (the code board shows example runes).
Vote out marker (editor): circle + arrow = where the model stands and faces at the start, red arrow =
which way it faces right before it is shot up, orange arrow + small circle = where the camera starts.
Win screen marker (editor): a circle for each of the 10 player spots (middle = you) with arrows = which
way each model faces; without a Win screen camera marker the automatic camera is shown (orange).
Meeting table (editor preview): skipped-vote scrolls stack in the middle; each player's vote scroll appears
1.25 m in front of a hunter spawn (at the meeting everyone is put back on a hunter spawn), at the height of
the middle scrolls - so put the hunter spawns around the table, facing it.
Editor arrows, circles, frames and texts are unlit (not darkened by the sun / lamps) and cast no shadows.
Match menu: with Imposturous + a custom map chosen, the map box shows the custom map's picture and name
(the game puts Snowbreeze there; the custom map is what loads). Picking Snowbreeze in the list leaves it alone.

Q map (map camera)
  Without a "Map camera" marker the mod centres the map on the middle of all markers + spawn points
  and zooms out until everything fits (+15 m border) - works on any map.
  With a "Map camera" marker: its position = centre of the map; "Auto size" ticked = sized to fit as above,
  unticked = "Map size", how many metres wide (it starts at the automatic width); "Hide above"
  removes roofs from the picture (interiors).
  "Map cutout" markers hide lower in one place: in the rectangle around the marker (Width across, Length
  along its arrow) the blocks whose bottom is higher than "Hide above" (metres above the marker) are left
  out - a block counts as inside when its middle is.
  "Map preview" (the panel of a map camera or cutout): the blocks the map leaves out are hidden in the
  editor on your machine, so what you see from above is what the map shows. The camera's frame and the
  cutouts' rectangles are drawn in orange.
  The map is always turned the same way as Snowbreeze (screen up = world -Y): the game draws the
  player arrows assuming that, so the marker's facing is ignored.
  The picture only contains the level itself: the mod gives the map camera a list of the blocks, props and
  lights of the map and nothing else, so players, hunters and items can never end up in it.

Defaults if a marker is missing
  win screen    50 m above the meeting table
  vote out      next to the win screen
  cameras       placed like on Snowbreeze relative to their stage
  map camera    above the middle of all markers, sized to fit (players are kept out of the picture)

Debug mode (you are the host; Imposturous lobby / match, the Debug mode rule on)
  [0]  test panel on/off (top-right; the mouse cursor shows while it is open):
         Test mode       Off / "0 witches" (everyone gets tasks) / "1 witch"
         Min players     players needed to start a round while a test mode is on (1-16; game default 4)
                         e.g. you + one friend: test mode on, min players 2
         No win          the round does not end by the team check (tasks done, no witch, ...)
         Sabotages       fog storm / bomb / portal (runes) / doors, stop all; the line below says what
                         happened (none on this map, or started - the fog only hunters see, while the round runs)
         Cooldowns       "All cooldowns to 0" (kill, sabotage, meeting) and "Keep at 0" (holds them at 0)
         State           write the match options and the custom map's state to the log
         Position        write my position to the log
  A status line at the top shows what is on.
