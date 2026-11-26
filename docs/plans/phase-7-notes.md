
## Task 8: Models: the Dead's new types, building pictures

Built in worktree `p7-t8`; all new code is appended (units.py: one block before `main()`, buildings.py: new parts before
`BUILDINGS`), so it merges beside Task 7's `units.py` additions.

- **Models** (`tools/blender/units.py`, `side` "enemy" as the old Dead): `ossuary_guard` (rusted mail with ribs showing,
  skull under a rust kettle, big shield with the team face and a nailed skull), `gravebow` (rag-wrapped skeleton in a coif,
  tall bone-limbed bow, bone-fletched quiver, team mantle), `barrow_rider` (rotting warhorse in team barding, rust chanfron,
  horns, rider in rust plate with a bone-antlered great helm, pennoned lance, shield; built from `horse`, `seat`, `polearm`,
  `shield_heater`), `corpse_candle` (shrouded corpse, crown of five candles, a tall pole with a brazier of grave-fire),
  `rot_cantor` (stooped robe, tall bone mitre, swinging censer with green reek, a book of curses), `gravedigger` (smock
  with a team yoke, floppy cap, sack of bones, rusted spade). Shared parts everywhere; new parts only `candle`, `censer`,
  `shovel` (Ruling 21 allowed lantern, censer, crossbow, halberd, ram; the candle and the spade stand in for the
  "lantern on a pole" and the sapper's tool). Heights: 1.8 to 2.7 m (spear, bow, pole and sword included), 440 to 1140 triangles.
- **Colour**: from above in the game camera the Dead's armour reads dark (as the Spearman's does); the team colour shows on
  the shield face, mantle, tabard or yoke of every new type, the glow of the candle and the brazier picks out the two
  mages. The kettle of the Ossuary Guard is rust (brown from above) so he is not mistaken for a Spearman's grey.
- **Pictures** (`tools/blender/buildings.py`): `sanctum` levels 0 to 2 (a chapel with a bell tower in a fenced graveyard,
  level 2 a cross-shaped church with a taller spire, candle stands and an ossuary heap), `workshop` levels 0 to 2 (a
  timber hall with a hoist and forge chimney, a ram under a pitched hide roof with its iron head out at the front, logs and
  ladders; level 2 two halls and a mangonel), `barracks` level 3 (a third wing closing the yard, a tower, more racks and
  banners, a palisade). One building for every faction, as Ruling 14. Barracks levels 0 to 2 were rendered again (the frame
  now spans three levels); they come out almost the same as before. `ui/ink.gd` marks: a candle for the sanctum, a cart
  wheel for the workshop (`Ink.building`; the town screen draws the 512 px pictures, the marks are for the ink shot and
  any plain-house use).
- **Tests**: `tests/test_unit_models.gd` (new, shared file with Task 7): `test_dead_models_exist` (the six keys: `_ss.glb`
  loads, one mesh with one surface, 1.4 to 3.2 m high, the plain `.glb` exists) and `test_dead_building_pictures_exist`.
  Task 6 switches the key list to `GameData.UNITS`.
- **Dev tools**: `tests/render_units_shot.gd` gained `--keys=a,b,c` (only those kinds, one row each; a key not yet in
  `GameData.UNITS` is drawn with the Recruit's numbers), `tests/render_ink_shot.gd` shows sanctum and workshop in its
  building row (spacing narrowed to fit seven kinds). Pictures: `build/shots/p7t8_units.png`, `p7t8_units_action.png`,
  `p7t8_new6.png`, `p7t8_buildings_sheet.png`, `p7t8_nw.png`, `p7t8_ink_marks.png`.
- **Build order note**: `units.py` needs two runs per key, `--no-render` (the plain `.glb`) and `--single-surface` (`_ss.glb`,
  the one the game draws), then `godot --headless --path . --import`.
