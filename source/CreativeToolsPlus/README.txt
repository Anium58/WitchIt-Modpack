CreativeTools  v1.1  (UE4SS Lua mod)
====================================

Building tools and colours for creative mode, in one panel in the top-right corner.

  [9] tools panel   [8] mouse lock   [7] object explorer   [G] group   [U] ungroup
  hold [E] + click = pick a single piece of a group   [Z] undo (also the Undo button)   [F] go to the selection
  (letters do nothing while you type in a text field or the chat)

Undo [Z]: every action of the tools can be taken back, one step at a time (50 steps): moves, turns, sizes,
  snapping, aligning, exact values, copies / mirror / curve / brush strokes / replace / extra props / imported
  groups (undo deletes what was made, and puts back what Replace deleted), grouping and ungrouping.
  (Changes made with the game's own tools are not in this list - use the game's own undo for those.)
Pages (drop-down at the top): Brush, Copies, Mirror, Curve, Move & Turn, Snap, Align, Replace,
  Measure, Colours, Options. Each page does one thing, and only its own markers are shown.
  Every window has an x (close) button; the buttons at the top right open the windows with the mouse.
Selection limit: the game selects at most 25 objects - the mod raises that (Options: "Max. selected
  objects", default 2000), so a whole group can be selected, moved and deleted at once.
  Keys: the game's Settings > Input > Edit Key Bindings (the Witch It+ part at the end of the list). Window size: the mouse wheel while the window's title is held. (F4 / F5 are the game's creative keys, F11 full screen - never used.) The game also uses the
  number keys to recall selection groups saved with Ctrl+number.

Several objects selected: "Acts on" switch (Copies, Mirror, Move & Turn, Snap pages)
  each object on its own   every object gets its own copies / turns / grows / snaps around its own middle
  the selection as ONE     copies, turning, size and snapping treat the selection as one piece

Groups (mod data - the map file is not changed, maps stay vanilla)
  G    groups everything selected (objects, and whole groups of selected objects) into a new group.
       Groups can hold groups: any size, any depth.
       A copy of a whole group is a group of its own, with its inner groups.
  U    takes the selected group apart (one level).
  E    hold it while clicking: the click picks just one object of a group (the explorer also has a
       "Single pieces" switch that keeps it on).
  Normally clicking any object of a group selects the whole group (switch: Options page). Groups travel
  inside the map's own data, saved with it; objects are found again by type and position. Only the host (who saves the map) can group.

Object explorer [7]  (dark panel, top-right next to the others)
  Every object of the map: picture, name, type. Groups ([G]) with +/- to open / close them.
  Click a row = select it (a group row selects the whole group, an object row just that object).
  Shift + click adds. Search box (name or type; press Enter). Buttons: Group, Ungroup, Single pieces,
  Expand / Collapse all, Go to (flies the camera to the selection), Rename (click a row, type, Rename).
  Export group: click a group row (or select a grouped object) -> Export: the group with all its objects is
  saved in groups\library\<group name> - <map name>.txt (never overwrites an older export).
  Import ...: the list of saved groups (name, number of objects, map, date). Click one to pick it, then
  "Place the picked group": a copy of the whole group (sub-groups, names, materials, light colours) goes on
  the surface in the middle of the screen - in any map (host only). "Remove it from the list" hides it.
  Files from friends: copy them into groups\library and add the file name (without .txt) as a line to
  groups\library\index.txt.
  Pictures can be switched off on the Options page.

Gizmo (Brush / Snap contact point, Copies, Curve fixed points, Measure points)
  The point the tool uses gets a gizmo on the screen: red / green / blue arrows = drag along X / Y / Z (the
  object's own axes for its contact point and the first copy, world axes otherwise),
  middle dot = drag it over the surface under the mouse, rings (Copies) = turn around the copy's own axes,
  white arrow = which way it faces. Other points of the tool are grey dots - click one to pick it.
  It needs the mouse lock [8] (or the tool's own click mode), so clicks don't select objects.
  Switches at the top of the panel: "Gizmo: snap to steps" (Move & Turn step / angle step) and
  "Click moves the point" (a click in the level puts the picked point there).
  Dragging the contact point switches it to "Custom %" and fills in the X / Y / Z %.
  Snap: the blue landing point can be dragged / clicked too - then "Move to the set point" puts the contact
  point exactly there (several objects keep their places around the first one); "Forget the set point"
  goes back to landing on the surface.
  Copies: offset and turn / tilt are in the object's own axes (X = its front), so they follow its facing;
  after "Make copies" the new copies are selected (the next copies go on from them).
  Copies: own point "Copies start from / turn around" (centre, sides, corners, custom % - like the contact
  point); turn / tilt go around it. The gizmo has that point and the first copy (arrows = offset, rings =
  turn / tilt, white arrow = its front).

Numbers: click a number to type it (Enter to confirm) or drag left/right on it. No limits - except object
  sizes, which stay inside what the game allows unless you switch that off (Options > game size limits).
  While you type, the mod keys do nothing (so typing 8 or 9 does not toggle anything).
Errors: if something fails, a red line at the top says what, and nothing is changed (details in the log).
Mouse lock [8]: left clicks in the level do nothing - only the panels get them. Right mouse, wheel and
  keyboard still work. Brush and Measure switch it on by themselves.

Screen markers (always visible, also through walls; size on the Options page, optional 3D balls):
  pink = contact point / model, blue = where it will land, green = copies / brush spread,
  yellow = what the button under the mouse will do, white = middle of the selection, cyan = measuring.

Contact point (Brush, Align & Snap): Centre, the middle of one of the 6 sides, one of the 8 corners, or
  "Custom %" (X / Y / Z % from the centre; pink = centre, blue = the point).

Pages
  Brush           select object(s) -> "Use selected as brush" -> "Brush ON" -> hold the LEFT mouse button and
                  drag. Floors, walls, ceilings. "Follow the surface": the contact side faces the surface.
                  Spacing, scatter, objects per step, lift, random turn / tilts / size (min..max). Undo stroke.
  Copies          Copies + offset X/Y/Z + turn Z / tilt Y / tilt X per copy.
                  "Each copy from the previous one": the offset and turn are taken from the previous copy's
                  own position and facing - offset X 2 m + turn 30 deg + 12 copies = a circle; add offset Z
                  for a spiral staircase, tilt for arches. Mirror X / Y / Z.
  Move & Turn     step / angle step / size step buttons, snap to grid / angles, reset rotation, and the exact
                  position / rotation / size of the first selected object (type them in).
  Align & Snap    Snap to surface (world directions, the object's own sides, or the contact point side),
                  align min / middle / max, spread evenly, same rotation / size as the first selected.
  Curve           copies of a model along a 3D curve. Points: "+ selected objects (linked)" - the curve
                  goes through / is pulled by those objects; move them with the game's arrows and the curve
                  follows. "+ selected (fixed spot)", or "Click in the level adds points". Each point can be
                  typed in (X / Y / Z), set to an object, unlinked or removed. Shape: Bezier (first and last
                  point on the curve, the middle ones pull it) or "Through all points". Copies: a number, or a
                  spacing in metres; lift; "Turn with the curve" turns each copy's front along the curve.
                  "Group the copies" (on): the new objects become one group - one click selects them all.
                  Several curves per map ("<  curve 1 / 3  >", New, Delete); curves are saved with the map
                  (in the groups file) and find their linked objects again after loading.
  Replace         every selected object becomes a copy of a model (same place and facing).
  The game's prop palette (left): every prop can be placed - secret and event props not unlocked yet show
                  dimmed, as the game shows locked props. "Theme" beside the search: props by what they
                  are (music, fireworks, food, Halloween ...) from every category; a category button goes back.
                  Objects the game took out of the editor are offered too, with a black frame - but not a block
                  that is another offered block with one of its own materials (cloths, posters, ground tiles ...).
  Measure         selection size, distance between two objects or two clicked points.
  Colours         lights selected: light colour; nothing selected: fog / fog light / sun / sky colour.
  Options         marker size, 3D balls, game size limits, group selection, explorer pictures.

Object sizes the game allows (same rules as the creative editor): blocks 0.1 - 25, lights 0.4 - 3,
  objects marked "not scalable" 1, hideable props depend on their size (0.15 .. about 6x their default).

Vanilla friendly: everything uses the game's own creative functions - the results are normal objects and
normal colours, saved normally and loaded the same without mods. Copies (brush, copies, mirror, replace)
need you to be the host.
Settings: with every mod's (WitchItRuntime\CreativeToolsPlus\settings.json)   Log: ue4ss\UE4SS.log ([CreativeTools])

World Properties on every map: the blue sphere (fog, sun, sky, music) can be placed on any Creative map, not only on
  the empty template (one per map, as the game says). The map plays the same without the mod.
Switch links: the game saves every switch (lever, pressure plate, book switch) with id 0 and loses a link from one
  switch to another; when the map is saved each switch gets its own number and keeps its links to other switches.
  The game's own loader reads them, so players without the mod play the map as built.
