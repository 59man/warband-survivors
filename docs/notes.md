# Open owner notes

What the owner asked for and is not built yet, in his numbering (notes of 2026-12-23 and 2026-12-24). A new note gets the next number (42), with
what was looked up about it. When a note is built, its entry and its picture in `docs/refs/` are deleted and its numbers go to `docs/decisions.md`; the notes built
so far are in git: `git show 08fc173:docs/plans/owner-notes-2026-12-23.md`.

## His answers (2026-12-23, evening)

- **Order of work:** small tasks 1 to 5, then the town screen, then the other notes.
- **Town (12):** the town screen first; the siege town after it, with walls on several sides, dense streets and a main square (with the flag of note 25).
  - Town screen: a painted, animated view with bigger details, over the whole screen; a click on a building opens its panel over the picture. Style like the street
    of the main menu, not the ink drawings. What moves: fire, smoke and flags; people and animals; buildings going up behind scaffolding; weather and time of day.
  - Each faction has its own town shape and its own buildings (the Beasts a war camp).
- **Split by type (16):** remove the button, F11 and the help line.
- **Tutorial (21):** two short lessons from the main menu, with the Lantern Holds, text only.
- **Bow or blade (22):** key R, and a button beside the orders.
- **End of a campaign (31):** a victory and a defeat scene of its own for each faction (eight scenes).
- **Owner task 46 F, ladders:** more than two men on a ladder and faster climbing, and the defenders get something against it: they can push ladders off the wall. Needs
  new balancing (with three or four men and no such defence the defender lost every siege).
- **Owner task 46 O, a calculated battle:** the loser keeps 50 % of his men, not 75 % (`CampaignData.AUTO_ROUT_KEEP`).

Added 2026-12-24 ("do every note, in order"):

- **Siege town (12):** walls all round and several gates, 1 in a village, 2 in a town, 3 in a city. The attacker can split up and attack several sides
  at once. The computer has to learn it, attacking and defending; new balancing.
- **Pictures** (town screens, main menus, end scenes): no waiting for his OK on drafts. Build them all, he looks at the end.
- **Prices (29):** correct what is clearly wrong and show him a table of old and new prices; close calls stay.
- **GitHub:** one push of `main` when all notes are done, not before.

## Notes

- [ ] **27. Make siege engines stronger against walls and gates, and give gates and walls fewer hit points** (two messages: "make sieges stronger against
  the walls and gates", then "make gates and walls weaker, having less hit points"). Looked up, one engine against a level 1 town:
  a Ram breaks the gate in about 195 s with the march, a Mangonel a tower in about 120 s and a wall section in about 215 s; two Mangonels against a level 2
  wall with four towers open the first breach only after 631 s, of the 900 s a siege lasts (`docs/decisions.md`). Gate, wall sections and towers share one factor, `GameData.GATE_HP_SCALE`
  (3.75; gate 30000 / 60000, section 6000 / 9000 by wall level). The two changes multiply: double damage and half the hit points would be four times as
  fast. Fewer hit points also let soldiers break a gate faster by hand, so that question is answered by the second message. Careful: in phase 6 a factor
  of 3.5 let the walls hold 4 of 5 against 1.5 times the men and 3 let them hold 0 of 5; troops and gates have changed since, today such an attacker without engines
  or ladders never breaks the gate (small task 4), so there is room, but it can tip suddenly. Recommendation: a third fewer hit points (3.75 to 2.5) and
  half as much damage again for the engines, together about 2.25 times as fast; towers were not named, so their own hit points go up to stay as they
  are. Numbers only in `data/`. Measure 3, 2.75 and 2.5 with `tests/siege_balance.gd`, keep `walls_hold` at 3 of 5 or more, fit the calculated sieges again, and
  do it together with small task 4.
- [ ] **29. Check the balance of the gold cost per unit for every faction.** Not checked yet, only the prices in `data/game_data.gd` were read (gold a man, promotions included): first
  tier Humans 20 to 30, Beasts 12 to 45, Cult 18 to 25, the Dead 3 to 10 plus 1 to 3 bones; second tier for example Spearman 50 (130 hit points, damage 15),
  Bone Spear 15 plus bones (90, 13), Rider 70 (100, 17), Barrow Rider 50 plus bones (110, 18, with armour). The Dead's low gold prices are meant (they
  also pay bones and have a cap on their men), but nobody has measured whether the whole price is fair. To do: fights at equal price, every
  troop against the same few opponents, both sides swapped; a price for a bone in gold; upkeep and regiment size beside it; then a table by faction with
  the troops that are too cheap or too dear, shown to the owner before a price changes. Prices only in `data/`.
- [ ] **68. The hills must be part of the land, and the battlefields more varied, with proper slopes** (owner, 2026-12-24). Looked up: the simulation is flat; a hill is one patch of ground (`GameData.TERRAIN.hill`) with the same effect
  all over it, and the view lays a separate mound mesh on a flat plane there (`BattleView._hill_height`, `_dome_point`), so it looks set on top. The rules know only on or off a hill (15 % slower, 30 % more range, 25 % more damage to anyone below), not the way up or down. Recommendation: one height map for
  the whole battlefield, made from the seed and the campaign cell's ground (rolling land, ridges, valleys, a slope on one side), one terrain mesh as on the campaign map, and everything drawn stands on it. Rules read the
  slope from the same map: slower uphill, faster and a stronger charge downhill, arrows further from above, the hill's present numbers as the guide. Positions stay flat 2D (design rule), only a height is looked up. This is a big
  piece: its own design and plan first, with the computer's choice of ground, sieges, rivers and the balance; belongs together with note 61. To ask him: only the look first, or the look and the rules for slopes at once
  (recommended: both, in that order).
- [ ] **69. More units for the Briarhorn Kin and the Sallow Covenant; they have fewer than the Humans and the Hollow Host** (owner, 2026-12-24). Looked up (`GameData.UNITS`, without heroes): Humans 16, Hollow Host 16, Covenant 14 (with the
  ash fiend and the bound horror), Briarhorn Kin 11. The Kin have no third rank on foot, one engine and no foot shooters but the rock thrower; the Covenant have no third rank of shooters and one engine. Recommendation: bring
  both to about 16 with kinds of their own, never copies of the Humans' tree: the Kin stay without mages, the Covenant without cavalry (his rule). First a list of proposed units with their role for him to choose from, then models
  (skill `blender-asset-check`), animations, cards, prices (with note 29) and a balance measurement.
  **His answers, 2026-12-25:** the Kin get a Horned Axe-lord (third rank on foot, two-handed axe, breaks shield walls), Thorn Thrower (foot shooter, short range, heavy javelins), Boar Rider pack (boars without riders, strong
  charge, weak afterwards), Tusk Ram beast (second engine, breaks gates) and one more foot unit of our choice. The Covenant get an Ash Arbalest (third-rank shooter, burning bolts), Ember Censer (second engine, burning
  coals over walls), Chained Penitents (cannot flee) and two sea-horror units with tentacles, "Cthulhu-like" (our own beings and names). Some of the cultists should look as if they slowly change into strange creatures.
- [ ] **70. Better graphics and more detail on the battle map and the campaign map, and the two should look alike** (owner, 2026-12-25). Looked up on `main`: the two share almost nothing. The battle has a pale warm sun, shadows and
  filmic tone mapping; the map a cold blue sun, no shadows (`sun.shadow_enabled = false` in `view/map_view.gd`, a limit from the integrated GPU that is gone) and no tone mapping. The ground colours differ (`view/ground.gdshader`
  brown mud and olive grass, `view/map_terrain.gdshader` brighter green) and the map's trees are plain cones. A battle takes only the ground type, river yes or no and the weather from the map, never a road, a town near by or
  the slope. Steps, in this order: (1) one look: the same sun, tone mapping, ground colours and tree shapes on both, shadows on the map, soft contact shadows (SSAO; Godot's docs list it for the present renderer, not tried
  here); (2) more detail: thicker grass in clumps, pebbles and worn ground in battle; mixed forests, rocks on hills, fields round towns and a softer edge on the map; (3) the battlefield matches its place on the map: its road,
  a town or hills on the horizon, the same kind of forest; (4) perhaps the Forward+ renderer: both scenes draw with it on the RX 9060 XT, but all lights need setting again and the frame rate is not measured. No photo
  textures (`docs/design.md`: low-poly, readable from above). Step 1 can go before note 68; the battlefield's ground in steps 2 and 3 comes after 68, which replaces that ground. Build after the notes round is merged, its
  branches change both view files. Start step 1 with before and after pictures for him. Skills for it: `godot-3d-essentials`, `godot-shaders`.
- [ ] **71. New faction: a cannibal people from the depths of the jungle** (owner, 2026-12-25). His words: they ride spiders, and have jungle creatures, fantastic and mysterious, "like big snakes or snake hybrids", Amazon-like.
  Looked up: a faction is a block in `GameData.FACTIONS` with its troops in `UNITS`, four heroes, `recruits` for the four recruit buildings, a town look (`town_style`), two rival names, `CampaignData.HOME` / `START` / `AI`, a menu
  picture and victory and defeat scenes. The rigs of `GameData.GAITS` are man, rider, beast, giant and engine: a spider (eight legs) and a snake each need a new rig and new clips. An invented people, not a real one (`docs/design.md`, setting).
  **His answers, 2026-12-25:** the people are mostly snake hybrids. Being cannibals does three things: they heal in battle by eating the fallen (needs note 74), captives are their food on the campaign map, and they cause fear.
  To settle in the design: how their fear differs from the Hollow Host's (`fear` in a unit block).
  Bodies are mixed: common troops and spider riders have legs, with a snake head, scales and a tail (the present animations fit); elites and heroes have a snake's lower body instead of legs (new rig). They live in real towns that look
  like Mayan pyramids. Creatures besides the spider riders: a giant snake, poison spitters, big hunting cats; big gorillas are possible too.
- [ ] **73. More varied land on the generated campaign map: deep forest, jungle (a new kind), mountains, plains; a map need not have all of them** (owner, 2026-12-25). Looked up: the land kinds are plain, hills, forest, marsh, road and ford
  (`CampaignData.MAP_TERRAIN`), laid from noise over the whole map (`campaign/map_grid.gd`), so every map looks like the same mix. New: large areas drawn by lot per map, with jungle, deep forest and mountains as kinds of their own,
  and a battle ground for each (`CampaignData.GROUND`). Belongs with notes 68 and 70. Before 71, whose people live in the jungle.
  **His answers, 2026-12-25:** mountains block the way (armies go through passes); jungle is slow and hides armies; each kind has its own battlefield; a map may be mixed or have one main kind of land, drawn at random.
- [ ] **74. Dead bodies stay on the battlefield** (owner, 2026-12-25). Looked up: a fallen man tips over and sinks into the ground within 1 s (`DEATH_TIME`, `DEATH_SINK` in `view/unit_renderer.gd`), and the simulation keeps no place
  for him. For note 71 the simulation must know where bodies lie and how much is left to eat. To measure first: up to 3000 bodies drawn at once. Before 71.
- [ ] **75. Skeleton animation for animals: snakes and spiders, and the mounts and beasts there are now** (owner, 2026-12-25: "for the beast ones also, probably for Briarhorn Kin and horses"). Looked up: every unit is moved as stiff parts by the
  vertex shader (`GameData.ANIM`, `view/unit_anim.gdshaderinc`); a horse's leg has one joint below the hip, its back and neck do not bend. Four-legged today: horses of the riders (Squire, Rider, Outrider, Knight, Barrow Rider, Doom Rider),
  the beasts (Charger, Ghoul Hound, War Hound) and the centaurs of the Kin with the Brood Chief. The Kin on two legs (Brute, Gorehorn, Bramblehide, Horn Caller) and the men stay with stiff parts; the giants (Colossus,
  Rock Thrower, Bound Horror) only if the test is good. Way: bones in Blender, their positions baked into a texture, still one MultiMesh per look; no `Skeleton3D` per unit. **Test before anything is rebuilt:** one horse and one giant
  snake, each with stiff parts (the snake as a wave in the shader) and with baked bones, 300 of them on the field; frame rate and pictures, then he chooses. Before 71. The rider on a horse and armour on the horse must follow its back.
- [ ] **76. The new campaign screen: a properly drawn map, and a proper place to pick your faction** (owner, 2026-12-25). His words: the map "should be drawn, not how it is created today"; picking a faction should tell about the faction, its
  advantages and disadvantages and its playstyle. Looked up: `ui/map_preview.gd` draws only rivers, dashed roads, small rings for towns and a coloured disc for each home on plain paper, no land at all. A faction is one button,
  "The Lantern Holds: Person", that steps through Person / Computer / Absent, with a hero button beside it; nothing says what a faction is like (`game/new_campaign.gd`). Recommendation: (1) the map as an old hand-drawn one: woods,
  hills, marshes and later the kinds of note 73 as small ink drawings at their true places on the generated map, towns as little houses, homes with the faction's banner; (2) a picture card for each faction; the chosen one opens a panel with a
  picture, a few lines of story, strong and weak sides, playstyle, its special troops and its heroes to choose from; who plays the others stays a small setting. Room for six factions (notes 71, 72). Strong and weak sides
  must be true to the rules and numbers in `data/`. Show him a picture of the layout before building.
- [ ] **78. Repair the music** (owner, 2026-12-25: later, only noted). **Installed the same day:** the project skills `game-music` (how to order, several takes, how to judge) and `acestep-songwriting` (ACE-Step's own guide), the listening
  check `tools/listen_music.py`, and the MCP server `audio-analyzer`; `tools/make_music.sh` now makes four takes and keeps the best. **Left to do:** 19 of the 27 tracks sound too little like medieval or orchestral music by that check (`fits` under
  0.70 of 1.00), worst the Beasts' tracks, `battle_music_2`, `campaign_music_dead`, `victory_music`. Two were remade as a trial, neither good enough yet: `battle_music` 0.69 (before 0.61), `battle_music_2` 0.68 (before 0.15) with four gaps;
  they lie in `build/music` of the worktree `select`, not in the game. The check cannot judge drums alone or choirs, so the owner's ears decide. First thing to try: more takes, and orders with fewer drums; old orders are lists of words, which
  gave 0.00 in the test.
- [ ] **79. The Rock Thrower's lower row of spikes on the back sits wrong** (owner, 2026-12-26: "incorrectly placed, the second row, the lower ones"). Looked up: `rock_thrower` in `tools/blender/units.py`, the `thorns`
  line: both rows (heights 1.18 and 1.40 m) start at the same depth, 0.16 m behind the middle, though the back is not equally deep at both heights. Likely cause, not yet looked at in a picture. Look at the other troops with rows of thorns too.
- [ ] **82. The unit models sorted into folders by faction** (owner, 2026-12-26: easier to search and to look through the models). His sentence was garbled ("please not to split the asset models of units by factions
  for on main"); read as "please note: split them", on `main`. Looked up: 254 `.glb` files lie side by side in `assets/models/`, each troop twice or more (`<key>.glb` to look at, `<key>_ss.glb` and its variants `_v1`, `_v2` for the game);
  only `city/` has a folder. The path is written out in about 25 places (`view/unit_renderer.gd`, `view/map_view.gd`, the tools and the tests), so first one function `GameData.model_path(key)`, then the move with `git mv` together
  with the `.import` files; `units.py`, `tools/build_units.sh` and `tools/view_model.sh` must write and find the same folders. Models that several factions share go into a folder `shared`. Best done after the Crown is merged, or its new models clash with the move.
