# Warband Survivors

Single-player game made for its owner to play, on a CachyOS desktop (dedicated AMD Radeon RX 9060 XT 16 GB since 2026-12-21; no integrated-GPU limits any more). Desktop only: no Steam Deck port, gamepad or 1280x800 rules (owner, 2026-12-21).
Godot 4.7, GDScript, no addons.

**Start here, in this order:** `docs/owner/user_task.md` (the owner's open tasks; read his comments there and act on them; finished ones move to `docs/owner/user_task_finished.md`), `tasks/todo.md` (handoff and next action), `docs/plan.md` (12 phases, status table,
how sessions run), the current phase plan in `docs/plans/`, `docs/decisions.md` (dated decisions with their numbers),
and `docs/design.md` (the approved design) when a task needs the why.

## Commands

- Play: `tools/play.sh` (imports first, then `godot --path .`; use it after a merge or a branch switch, or new
  fonts/models fail to load). It opens the main menu (new campaign, continue, load, quick battle, battle size). In a battle
  Esc or Start shows all controls (six help pages). Dev: `godot --path . -- --preset=siege [--seed=N]` starts a
  battle at once (presets in `game/presets.gd`: skirmish, last_stand, mirror, field, siege, defence, crossing, roster).
- Self-check, the one command to run before saying anything works: `tools/selfcheck.sh`. It parse-checks every
  `.gd`, runs the tests (`godot --headless --path . -s tests/run.gd`, last line `TESTS passed=N failed=M`), eight
  scripted battles (the eighth, `roster`, has every troop type and the mages) with every side computer-played (`BATTLE preset=... step_avg=... peak_units=...` lines) and one
  scripted campaign on each map size small, medium and large plus one each with the bot playing the Beasts' horde and the Cult (`CAMPAIGN ...` lines), checks `assets/sounds/SOURCES.txt`, and exits non-zero on the first
  failure, a `SCRIPT ERROR`, or `last_stand` peaking under 300 units.
- Self-check for agents and long waits: `tools/selfcheck_logged.sh [log]` (default `build/selfcheck.log`; the log always
  ends with `exit=N`, also on a crash) and `tools/wait_log.sh <log> [timeout_s]` (waits for that line, prints the result
  lines, exits with N). See "Agents" below.
- One scripted battle: `godot --headless --path . -s tests/scripted_battle.gd -- --preset=last_stand --seed=1 [--size=N] [--profile] [--river]`
- Scripted campaign (a bot plays the Humans): `godot --headless --path . -s tests/scripted_campaign.gd -- --seed=1 [--size=small|medium|large]`
  (with `--size` a generated map; `CAMPAIGN_MAP` and `CAMPAIGN_SIEGE` lines with neutral towns, first take, siege lengths)
- Mage balance (phase 7 Ruling 10, about 8 min; `MAGE spell=... wins=N/5` lines, target 3 or 4 each, plus `MATCH` and
  `SPELL` lines, the measured `ai_dps`): `godot --headless --path . -s tests/mage_check.gd [-- --seeds=N] [--only=<spell>]`
- Siege balance measurement (`SIEGE` lines with targets; each battle runs in its own process, `--jobs=6` at once; all cases
  about 15 min, walls_hold runs to the 900 s siege limit): `godot --headless --path . -s tests/siege_balance.gd [-- --ladders=N] [--rams=N] [--mangonels=N] [--cases=..] [--jobs=N]`
- Auto-resolve against fought battles (`AUTO`, `AUTO_HOLDOUT`, `AUTO_SIEGE`, `AUTO_ROSTER`, `AUTO_MANGONEL` lines, targets in
  `docs/decisions.md` "Auto-resolve (phase A)" and "Roster"): fight the shards as parallel processes
  (`godot --headless --path . -s tests/auto_resolve_check.gd -- --fight=I/8` for I = 0..7, about 15 min), then the report
  `godot --headless --path . -s tests/auto_resolve_check.gd`
- Frame rate of the real game at three battle sizes and on a large campaign map (opens a window, owner runs it): `tools/perf_game.sh`
- Screenshots on a virtual display, so the desktop is not touched (look at them for anything visible):
  - whole battle with HUD, real input path: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -- --shot=build/shots/battle`
  - battle view only: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_battle_shot.gd -- --out=build/shots/b.png [--preset=..] [--seconds=10] [--live=4 (draw frame by frame: missiles, dust, smoke)] [--hold] [--hill] [--ladders=N] [--ground=plain|hills|forest|marsh] [--river]`
    (a siege needs the camera on the town: `--preset=siege [--size=village|town|city] [--towers=N] --watch --focus=200,80 --distance=70`)
  - campaign screens: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -- --campaign-shot=build/shots/c [--shot=build/shots/b] [--map=small|medium|large]`
  - the 3D campaign map alone: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_map3d_shot.gd -- --out=build/shots/map3d.png --size=large --seed=5 [--fog]` (prints `MAP3D build_ms=.. draw_calls=..`)
  - menus: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_menu_shot.gd -- --out=build/shots/menu.png [--scene=quick_battle] [--focus=N]`
  - unit models: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_units_shot.gd -- --out=build/shots/units.png [--action]`
  - mouse picking in the real window: see the header of `tests/check_picking.gd`
- After raising `CampaignData.SAVE_VERSION`: `godot --headless --path . -s tests/make_save_fixture.gd` writes
  `tests/saves/v<N>.save`; commit it (`tests/test_save_versions.gd` loads one save per kept version).
- After adding or renaming a script with `class_name`: `godot --headless --path . --import`
- Parse check of one file: `godot --headless --path . --check-only -s file.gd`
- City kit (wall, gate, tower, keep, stair door, buildings): `blender -b -P tools/blender/city.py` writes `assets/models/city/*.glb`.
- Building pictures for the town screen (ink lines, light wash, transparent, 512 px; each building at levels 0 to last):
  `blender -b -P tools/blender/buildings.py -- [--only keep,wall] [--samples N]` writes `assets/ui/buildings/<key>_<level>.png`
  (about 8 s for all 16; contact sheet: `montage` them, see `docs/plans/phase-a-notes.md` Task 9).
- Unit pictures for the cards (`assets/ui/portraits/<key>.png`, 256 px, from the models): `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tools/make_portraits.gd [-- --only=a,b]`, then `godot --headless --path . --import`.
- Unit models: `blender -b -P tools/blender/units.py -- [--only key1,key2] [--samples N] [--no-render]` writes
  `assets/models/<key>.glb` and the single-surface `<key>_ss.glb` the game draws. Look at one: `tools/view_model.sh <key>`.
- GDScript language server for Claude Code: `tools/godot-lsp.sh` (headless editor on port 6005, about 0.65 GB RAM),
  started by the project SessionStart hook. If the editor stops mid-session, the LSP tool fails until Claude Code restarts.
- Format: `gdscript-formatter <files>` (0.24.0). Its output can flip between two layouts on a second run; check the
  diff and revert a flipped hunk by hand.
- Sound effects, voices, music and crowd-animation tools (installed outside the repo): `docs/tools.md`. One music track: `tools/make_music.sh <key> <seconds> "<caption>" [--loop]`; `<key>_2`, `<key>_3` ... files make a playlist (`UiSound.tracks`).

Godot is the official binary in `~/.local/bin/godot`, not a pacman package.
Godot 4.5 to 4.7 came out after the models' training data: before writing Godot API code, read
`docs/engine-reference/godot/` (breaking changes, best practices, per-module notes; see its `SOURCE.md`).

## Files

Layers talk downward only: `game/` drives `campaign/`, `sim/` and `view/`; `campaign/` uses `sim/` types only for the
battle hand-over (`BattleSetup` in, `BattleResult` out); `view/` and `ui/` read the sim and never write to it.

- `data/game_data.gd` (`GameData`): every balance number (unit stats, the troop classes `CLASSES` (name, `place`
  front / back / flank / rear, follow offset, siege `post`, `walls`, `climbs`; `GROUPS`, `GROUP_NAMES`,
  `DEFAULT_POSTS`, `WALL_GROUPS`, `STAIR_GROUPS`, `CLIMB_GROUPS` are built from it, `class_of_place`, `place_of`,
  ), class counters `BEATS` (a list per class), timed effects `EFFECTS` (time, attack_speed, dmg, dmg_taken, armour, speed, reach, morale_loss), spells `SPELLS` (kind heal / buff / area / curse, targets, radius, effect, friendly, morale, colour, `ai_dps`, desc; a mage's unit block names its `spell`, its `dmg` is the power; `SPELL_WAIT`) and hero abilities `ABILITIES` (name, icon, radius, wait, effect, desc; the hero block's `abilities` lists them; `effect_product` / `effect_sum`, `abilities_of`, `hero_abilities`), charge, terrain with its help `desc`, factions, wall-top, towers, siege posts, deployment zones, field arena scale and time limit, unit `recruit` / `upkeep` / `armour` / `pierce`, `armour_factor`; a troop block's `cls`, `sub` (subclass), `tier`, `next` (promotion choices, a list), `up` (one promotion's price), `batch`, traits `brace` / `shield` / `vs`, siege fields `engine` / `breaks_walls` / `gate_mult` / `ladder_work` / `ranged_in`; `FACTIONS[].recruits` lists what each faction hires; `FACTIONS[].town_style` names the faction's town kit folder, `GameData.town_style(kind)`, "" = the Humans' base kit). `data/campaign_data.gd` (`CampaignData`:
  buildings with `place` / `income` / `support` / `armour` lists, upkeep and desertion numbers, the map, start state, the computer's turn `AI`, gate repair, save version) and `data/city_layouts.gd`
  (`CityLayouts`: village, town, city; `places` for the buildings on even metres, `DEFAULT_STANDING`). Change balance only in `data/`.
- Factions (phase 8, `docs/plans/phase-8-factions-design.md`): `CampaignData.buildings_of(kind)` / `building(kind, key)`
  (the base `BUILDINGS` with `FACTION_BUILDINGS[kind]` laid over; `promotes_key`), `CampaignData.ECONOMY` / `economy(kind)`
  (the rules a faction runs: food, bones, ...), `CampaignData.AI_LEVELS` / `ai_level` (difficulty = decision knobs only,
  never resources; `state.difficulty`, carried to battles as the side's `ai_level`, `SideAI.knobs`; Hard's knobs `gather`,
  `defend`, `reserve`, `focus`, `weak_bias`, `flank_engaged`, `clump`, `ability_bands`, `patient`, test `test_hard_ai.gd`;
  auto-resolve counts fear with `CampaignData.AUTO_FEAR`), `Campaign.setup(seed,
  size, plan, difficulty)` (one plan entry per faction: kind, controller human / ai / absent, hero), `game/new_campaign.gd`
  (a row per faction, hero type, difficulty).
- The Dead (phase 8 Part 2, `docs/plans/phase-8-part2-dead.md`): `ECONOMY.dead` switches `bones` and `binding` (no
  food, upkeep or desertion). Bones: `state.factions[i].bones`, a troop's `bones` price beside its gold, the fallen of a
  battle (`CampaignData.BONES_PER_MAN`), the graveyard's `bones_income`; `Campaign.bones` / `bone_price` / `binding`
  (the `binding` lists of the Dead keep and graveyard) / `bound` (men in regiments, heroes not counted); `refill` pays
  bones too. `Campaign._take_city` (every change of owner) tears down buildings the new owner's set lacks. In battle a
  unit's `fear` (morale loss to living foes within `GameData.FEAR_RADIUS`, `_fear_step`; `undead` and `fear_immune` are
  spared) and `raise = {radius, max}` (a man who falls near it rises after `RAISE_DELAY` with `RAISE_CHANCE` as the
  side's `raise_key`, `_raise_fallen`, `raise` events; the winner keeps them as a regiment). Dead tier 3 and a second
  promotion per line, the `bone_catapult` engine.
- The Cult's converts (phase 8 Part 4, `docs/plans/phase-8-part4-cult.md`): `ECONOMY.cult` switches `converts`
  (`convert_unit` zealot). A won battle gives `CONVERT_SHARE` of the beaten living men (`Campaign.convert_worth`: no
  `breaks = "crumble"`, no `summoned`, no `engine`), a taken town `CONVERT_TOWN[size]`; the pool `state.factions[i].converts`,
  `converts_of`, `place_converts({army = id} | {city = i}, n)` (full regiments only, the rest waits; an army only near an own
  town, `own_town_near`, never in foe land or a besieged town). Buildings `FACTION_BUILDINGS.cult` (pyre yard, penitent hall,
  temple, martyr works; town pictures are stand-ins of their role). Heroes' effects `spell_power` / `summon_max`
  (`BattleSim.spawn`, `_cast_summon`; auto-resolve does not read them). Computer: `CampaignAI.place_converts` first every turn.
  Screens: `Converts n` in the top bars, Place converts plates on the map panel and the garrison panel, a help page.
- `data/regiments.gd` (`Regiments`, phase E): a band is a regiment. `size_of(key)` (a troop's full size: `GameData.CLASSES[cls].regiment`, overridden by a unit's `regiment`; the hero and structures count 1), `split`, `from_counts`, `counts`, `men`, `take_losses`, `losses_of`, `fit(regs, cap)` (what takes the field and what waits). Campaign armies and garrisons hold `{id, key, men}` lists.
- The Beasts horde (phase 8 Part 3, `docs/plans/phase-8-part3-beasts.md`): `ECONOMY.beasts` switches `horde` (no towns:
  every army carries its own camp) and `meat` (no food). Camp: an army's `camp` (buildings, growth, level, `encamped`,
  `building`), `Campaign.is_horde` / `camp_of` / `encamp` / `can_build_camp` / `start_build_camp` / `can_recruit_camp` /
  `recruit_camp`, growth `CampaignData.CAMP_GROWTH` / `CAMP_LEVELS`, `camp_core` (the Den). Plunder: `raid` (an army within
  `RAID_REACH` of a foe town: `RAID_GOLD`, `RAID_MEAT`, `RAID_INCOME_CUT`), `in_foe_land`, a beaten town is `_burn`ed to a
  neutral ruin (`BURN_SHARE`, `BURN_MEAT`; `_claim` for town factions), meat `state.factions[i].meat`, `meat`, `_eat`
  (`HORDE_EAT` outside foe land, `HORDE_STARVE` when short). Computer: `CampaignAI._horde_turn` (encamp, build, recruit,
  raid only seen towns, burn, go to foe land when meat is below `HORDE_MEAT_LOW`). Screens: `city_screen.gd` opens on a
  camp (`CampaignScene.show_camp`), the map panel's Encamp / Raid / Open camp plates, tents and a totem on the map. Sieges:
  the Horned Colossus on gates, the `rock_thrower` engine.
- Heroes and camps (phase D Part 2, `docs/plans/phase-d2-notes.md`): data `GameData.HERO_SKILLS`, `GameData.ITEMS`, hero
  type blocks (`cls = "hero"`, the faction's `heroes` list), `CampaignData.HERO_*`, `CAMPS`, `CAMP_*`, `AI.camp_worth` /
  `hire_weights`. `campaign/heroes.gd` (`Heroes`: `new_record`, `effect`, `level_for`, `offer`, `wear`, `value`); an army's
  `champion` record (type, name, xp, level, pending, skills, gear, pack); in `campaign.gd`: `hire_offer`,
  `raise_army(city, type)`, `dismiss_hero`, `hero_escape`, `level_offer` / `choose_skill`, `equip` / `unequip`, camps
  (`state.camps`, `camp_at`, `known_camp` / `camp_seen`, a camp battle and its loot `_camp_loot`, `beaten_by`); camps
  placed by `MapGen` (`_guard_pool`). A side's `bonus` / `abilities` in `BattleSetup` carry the hero into battle and
  `AutoResolve`. The computer: `CampaignAI.pick_hire`, `pick_skill`, `equip`, camps in its targets (`camp_odds`).
  Screens: `ui/hero_panel.gd` (`HeroPanel`: level, xp, skills, gear slots and pack), `ui/level_up_panel.gd`
  (`LevelUpPanel`), the hire choice in `city_screen.gd`, the camp panel in `map_screen.gd`, camps on the 3D map
  (`MapView.set_camps`). Battle controls (Task 9): Alt / Shift / Ctrl + right button orders (`BattleSim.move_route`,
  `face`), groups start empty (Ctrl + N), Space never moves the camera, double click centres it.
- Living map (phase D, `docs/plans/phase-d-notes.md`): `campaign/map_grid.gd` (`MapGrid`: the map as square cells of
  `CampaignData.MAP_CELL`, ground kind and flags road / river / bridge / ford / town per cell, built from the map Dictionary
  every time (never saved); `path` (A*, ground `MAP_TERRAIN` costs, held cells, unknown cells priced as plain for the
  computer), `circle`, `rivers` in order), `campaign/fog.gd` (`Fog.sight`), and in `campaign.gd`: movement points
  (`ARMY_POINTS`), `plan` / `move_army` / `move_to_node` / `take_moves`, held ground round armies (`JOIN_REACH`),
  `attack_army` (an army follows a foe army and attacks; who joins), the battle ground from the cell, `move_log`, and the
  fog: `update_sight`, `in_sight`, `sees_cell`, `has_seen`, `sees_army`, `known_city` / `city_seen` (a town as last seen:
  owner, size, garrison, wall, towers, gate, armour) and `state.last_seen` / `army_seen`. The computer (`campaign_ai.gd`)
  reads foes only through these and explores unseen land (`explore`, `AI_MEMORY`, `AI_EXPLORE_COST`). The 3D map:
  `view/map_view.gd` (`MapView`: terrain mesh, river ribbons, bridges, fords, trees, towns (`set_towns` entries carry the owner's `style`: the keep comes from `assets/models/city/<style>/`), armies, path and reach marks,
  `pick`, `walk`) with `map_terrain.gdshader`, `map_prop.gdshader` and the fog `map_fog.gdshaderinc`.
- `campaign/`: the campaign rules as plain objects, no drawing. `campaign_state.gd` (everything a campaign is, to and
  from a Dictionary; armies' `regiments` and cities' `garrison_regiments` are lists of `{id, key, men}`, `new_regiments`,
  `next_regiment`; `migrate_regiments` converts saves of version 6 and older), `campaign.gd` (upkeep / support / feed / desertion, `free_places` / `place_of` (read only) / `standing_in` / `assign_places`, `armour` (the smithy), city actions incl. `raise_army` (limit `army_limit`, leader names `CampaignData.CAPTAIN_NAMES`), `recruit` (one full regiment), `transfer(army, rid, to_army)` and `promote(city, rid, to)` by regiment id (a target of tier t needs barracks t), `batch` (the army builder's only), `ladder_men`, `can_assault` (ladders, or a ram with men beside it), map movement, turn loop, battle hand-over), `auto_resolve.gd`,
  `campaign_ai.gd` (a computer faction's turn; `economy`: build by `_wanted` / `_needed` from the data fields, then hire; `muster`: the city a faction gathers in, builds its hiring buildings in and hires in first; mage and ram caps, `promote` into the thinnest choice; `best_target`), `save_game.gd` (slots, version check).
- `sim/`: the battle rules on a flat 2D plane, no drawing. `battle_sim.gd` (fixed 30 Hz step, deterministic from
  the seed; morale, rout (it spreads to allies near, `MORALE.ally_rout*`), rally and the end-of-battle rule in field battles without waves (`morale_on`), band shapes
  `set_shape`, the river strip with its crossings, `_ladder_columns`: a Charge sends columns of at most
  `AI_LADDER_COLUMN` to each ladder, waiting in file `LADDER_QUEUE_GAP` apart, the rest to the gate; person and computer alike), `_cast`: a mage's spell every attack_time (`_cast_heal` / `_cast_buff` / `_cast_area` / `_cast_curse`, `spell` events; a healer or support mage under Charge `_follow_fight`s), towers with hit points (`BattleSetup.tower_hp`; a broken one stops shooting, `tower_break` event) and the Mangonel's `_engine_mark` (the nearest tower, then the wall section nearest it, then the gate; under Charge it stands at `STOP_AT` x reach, person and computer alike); wall sections (`BattleSetup.sections`, `CityLayouts.section_rects`) are structure units, a broken one is a breach (`_breach`, `breaches`, `town_shut()`: gate standing and no breach; men on it `_fall`, a ladder on it is `ladder_down`), `sim_unit.gd` (`fx` live effects, cached `fx_*` multipliers from `refresh_fx`), `sim_side.gd` (`plan`: the computer's field plan
  state; `ability_waits`), `combat.gd` (damage rules incl. flank and rear hits, shape protection, armour, effect multipliers; `BattleSim.apply_effect` / `_fx_step` / `_fx_units` / `ability_wait(side, k)`), `formations.gd` (line, shield wall,
  loose, and the figures of `GameData.SHAPES`: hollow square, ring, wedge), `side_ai.gd` (the computer side, standing classes by their `place` (`BattleSim.place_ids`, `_hold_back`; odds `power` count a mage by its spell's `ai_dps`): field plan `_field` with stances hold / advance / engage / charge, the
  riders' wing point `_wing_point`, the river plan `_river` hold / force; a target band per regiment `_aim` (`BattleSim.attack`) in engage, charge,
  the flank charge and a river crossing; spear bands turn to face riders `_brace`; siege plans (the attacker charges, `BattleSim._ladder_columns` splits it)
  and the defender's ladder help), `battle_setup.gd` /
  `battle_result.gd` (what goes into and comes out of a battle; side `smithy`; `add_city` builds a siege, `standing` says which buildings stand on which place, `add_river` a river with a
  bridge and a ford, `holder` the side that waits), `nav_grid.gd` (blocked ground, paths).
- Regiments in the sim (phase E): a band is a regiment, made once at spawn (`BattleSim._new_band`), with an anchor, facing, width, ranks, `morale`, `state` (`enum BattleSim.Morale`: STEADY, WAVERING, ROUTING, SHATTERED, CRUMBLING; `band_state(side, b)`, `band_ids`). Men keep slots (`Formations.lay_bands` sets several bands of one Hold side by side; `Formations.step_up` fills a gap from behind) and march in ranks; a band halts where its men fight (`band.fight`, `_march`), and a melee man of a line or loose band whose slot has a foe within `GameData.MELEE_ENGAGE_R` leaves it to fight him (`SimUnit.brawl`, `_brawl_target`; Total War style, owner 2026-12-22) and walks back when none is near; shapes with `holds_ranks` (shield wall, square, ring, wedge) still strike from their slots. Orders go to whole bands: `attack(side, ids, target_band)`, `aim(side, ids, structure)` (engines), `set_run`. Charge damage grows with speed (`Combat.impact`, `Combat.impact_fraction`, `SimUnit.speed_now`, `GameData.IMPACT_*`). Morale is the band's (`_shake_band`, `_break_band`, `_spread_rout`: one break can spread). A field bigger than `BattleSetup.cap` keeps the rest waiting (`BattleSetup.side_cap` / `fit`, `SimSide.waiting`, `BattleSim.waiting` / `entry_point` / `set_waiting_order`).
- Weather (phase 10 Part 3, `docs/plans/phase-10-part3-weather.md`): `GameData.WEATHER` (clear / rain / fog / storm: battle
  multipliers, `map_cost_mult`, `sight`, `look`, `desc`), `BattleSetup.weather`, `BattleSim.apply_weather` at spawn
  (engines keep their reach), auto-resolve `_weather_dps`; `view/weather_fx.gd` (`WeatherFx`: rain, depth fog, storm
  light and lightning), `BattleAudio.set_weather`, the builder's Weather button, the top bar label. Campaign:
  `CampaignData.SEASONS` / `TURNS_PER_SEASON` / `WEATHER_REGION` / `WEATHER_ODDS`, `state.weather {now, next}` (save 12),
  `Campaign.season` / `weather_at` / `forecast_at` / `pending_weather`, `MapGrid.set_weather` (path costs), `Fog.radius`
  (sight), `MapView.set_weather`, the map's season text and hover line, the pre-battle weather row, help page 8.
  Model building also has `Model.carry(hand)` (everything built inside follows that arm) and `flame` (UV.y flag: flames
  flicker and glow in the shader whatever the clip).
- Animation (phase 10 Part 2, `docs/plans/phase-10-part2-animation.md`): every `_ss.glb` vertex carries a part tag (UV.x:
  `GameData.PARTS`, body, legs, arms with what each hand holds, mount legs and neck, engine arm, wheel) and its joint
  (UV2: pivot height, depth), set by `tools/blender/units.py` (`Model.part`, `@held`). `view/unit_anim.gdshaderinc` turns
  each part about its joint by the clip in `GameData.ANIM` (swings, lean, bob; a table texture from
  `UnitRenderer.anim_tables()`); `team_colour_mm.gdshader` reads clip id and time from INSTANCE_CUSTOM (colour packed in
  one float). `GameData.rig_of` (man, rider, beast, giant, engine, none; a block's `rig`), `attack_clip_of` (a block's
  `attack_clip`, else from its missile, spell or `brace`), `GAITS`, `clip_for`; `UnitRenderer.clip_of(slot)`. Units always
  draw by MultiMesh (`Settings.multimesh_units`, not saved, no Options row): the node path has no clips.
- `view/`: 3D pictures of the sim. `unit_renderer.gd` + `team_colour.gdshader` (approach B, `docs/decisions.md`),
  `battle_view.gd` (ground via `ground.gdshader`, hill/forest/marsh, the river via `water.gdshader` with bridge and ford,
  band banners (`set_banners`: one billboard per band from `BattleSim.band_banners`, troop icon on the side colour,
  amber / red / gold frame; selected bands show gold there, only the Captain keeps a ring), light, effects, ground height incl. wall-tops, spell looks from `spell` events (`_show_spell` -> `view/spell_fx.gd` `SpellFx` by `GameData.SPELLS[k].fx`, the target's banner flashes), missiles (`view/missiles.gd` `Missiles`: one MultiMesh per `GameData.MISSILES` kind, a troop's `missile` field; a man a missile kills falls when it lands, `_held_deaths` / `flush_deaths`), band dust, charge bursts, blood, wall debris and smoke columns (phase 10 Part 1)), `camera_rig.gd`,
  `city_view.gd` (the town from the kit), `battle_audio.gd`.
- Phase 9 Part 1 UI (`docs/plans/phase-9-ui.md`, design `phase-9-ui-design.md`): `game/options_screen.gd` (Display rows; `Settings.apply(window)`, `Settings.file` the settings path, tests point it at a scratch file), `ui/minimap.gd` (`Minimap`: round, drawn from data, `set_world` / `set_ground` / `set_marks` / `set_view`, `jump`; campaign and battle), `ui/hero_card.gd` (`HeroCard`: campaign bottom-left hero, or the battle Captain card with abilities), `ui/army_panel.gd` (`ArmyPanel`: the campaign bottom panel, orders through `action`), `ui/tips.gd` (`Tips.show(parent, key, near)`: one first-time tip at a time, `Settings.tips` / `seen_tips`; the test runner turns tips off), unit pictures `UnitCard.portrait_of(key)` on every card.
- Hero armies (phase 9 Part 2, `docs/plans/phase-9-part2.md`, design `phase-9-part2-design.md`): hero record fields `main` (the starting hero, never dies), `wounded` (turns left), `won`, `took`, `story`, `traits` (summed by `Heroes.effect`; save version 11); `Campaign.can_exchange` / `exchange(a, rid, b)` (own armies side by side or in one town, `CampaignData.ARMY_CAP`), `hero_escape` wounds (`HERO_WOUND_TURNS`) or kills (`HERO_DEATH_CHANCE`; skill `hard_to_kill`, effect `deathless`), `_wound_step` at a faction's turn start, `can_march` refuses a wounded hero; stories `GameData.HERO_STORIES` (3 moments per hero type, trigger level / won / took, two choices: trait, skill, item, gold, xp), `Campaign.story_due` / `choose_story`, `ui/story_panel.gd` (`StoryPanel`), the army panel's Exchange view; computer `CampaignAI._choose_stories` / `_exchange`.
- `ui/`: `battle_hud.gd` (selection, deploy panel and hint, help pages `help_pages()` built from the control tables
  `help_tables()`), `top_bar.gd` (`TopBar`, the battle top bar: sides, balance, time, Captain, his ability, siege line), `command_bar.gd` (the battle
  command bar: unit cards per control group, order and formation plates and the Captain's ability plate from his `abilities`; `Battle.run_order` is the one order path),
  `unit_stats.gd` (`UnitStats`, the hold-Space panel: the Captain's card and one troop card, rows with ink symbols and
  bonus numbers from `GameData.BEATS` / `ADV` / `DISADV`), `unit_card.gd` (`UnitCard`, the troop card used on every screen; `set_loss(n)` adds the "-n" line of the result panel, `set_price(n, ok)` a coin and price; `compact` is the 48 x 64 card of the map panel),
  `map_screen.gd` (phase D: the 3D map `view/map_view.gd` in a SubViewport with a `CameraRig`; clicks pick through `MapView.pick`: left click selects an army or plans a path (green this turn, red after), a second click marches, a click on a seen foe army attacks it, right click deselects; the viewer's fog, towns as `known_city`, foe armies only when `sees_army`; move playback; a pass screen between people; the iron top bar, the side panel with headings Siege / Garrison / Army / Buildings (another faction's town: garrison as last seen, no buildings) and compact unit cards, Assault / Sally out, the Marching on you panel from `Campaign.attack_marks` / `turn_report`),
  `city_screen.gd` (the inked town plan; its X panel is recruit cards on top and garrison and army card strips), `ink_icons.gd` (ink glyphs: one per troop type via `GameData.UNITS[k].icon`,
  food, ladder, banner, ground), `campaign_help.gd` (campaign help, four pages), `ui_theme.gd`
  (iron-and-parchment theme, fonts, `top_bar` the iron top bar of the map and the town, `backdrop` the menu picture
  `assets/ui/backdrop.png` (how it was made: `docs/plans/phase-c-notes.md` Task 12), `hint(action)` key + pad text), `ink.gd` (ink drawing kit: wobble lines,
  mountains, forests, castles, banner pins, buildings) + `parchment.gdshader`, `ui_sound.gd`, `confirm_dialog.gd` (`ConfirmDialog`, the one yes/no dialog: End turn, leave a siege, Build). Fonts in `assets/fonts/`,
  UI textures in `assets/ui/` (made by `tools/make_ui_textures.gd`). The look and why: `docs/plans/look-pass.md`.
- Regiment UI (phase E): `command_bar.gd` is the card bar, one `UnitCard` per regiment (`UnitCard.set_regiment(men, full, morale, state)`: men / full, men bar, morale bar, frame by state) in a box per control group under a heading, plus a "Waiting n" box in entry order (`BattleHud.card_groups()`, `waiting_cards()`; a drag reorders them through `Battle.move_waiting`). `game/battle.gd`: right click on a foe regiment attacks it (`right_click_target`), on a structure with engines selected aims them, a second right click runs (`set_run`, key F12), right drag lays the selected regiments along a line (`line_slots`); box select takes whole regiments. Help has a "REGIMENTS" page (15 pages). Mouse and keyboard only; listed under "Gamepad deferred to phase 11" in `docs/decisions.md`.
- `game/`: `main_menu.tscn` (main scene), `campaign_scene.gd` (owns the campaign, screens, battle hand-over; the pre-battle and result panels with unit cards),
  `quick_battle.tscn` (preset menu and the "Build armies" plate), `army_builder.gd` / `.tscn` (`ArmyBuilder`: the quick battle army builder by gold, any faction incl. those with `campaign = false`; `price`, `siege_price`), `settings.gd` (battle size), `battle.gd` / `battle.tscn` (owns sim, view, HUD; input
  to orders), `controls.gd` (every input action with its key and gamepad binding), `presets.gd` (ready battles; `roster`: every troop type of both sides; `Presets.built` makes the builder's battle).
- `tests/`: `run.gd` runner, `t.gd` assertions, `test_*.gd` (phase 3: `test_morale`, `test_shapes`, `test_river`,
  `test_field_ai`, `test_flank_ai`, `test_river_ai`; phase 4: `test_recruit_buildings`, `test_building_places`, `test_upkeep`, `test_armour`; phase 6: `test_map_clicks`, `test_unit_stats`, `test_deploy_shapes`, `test_ladder_queue`, `test_campaign_ai_map`, `test_attack_marks`, `test_save_versions` with the real save files in `tests/saves/`; phase 7: `test_classes`, `test_effects`, `test_traits`, `test_mages`, `test_siege_class`, `test_promotion`, `test_groups`, `test_unit_models`, `test_beasts`, `test_unit_models_cult`, `test_towers`, `test_breach`, `test_army_builder`), phase E: `test_regiments`, `test_regiments_sim`, `test_regiment_ai`, `test_regiment_orders`, `test_band_morale`, `test_impact`, `test_reinforcements`, `test_campaign_regiments`, `test_save_regiments`, `test_card_bar`, and `exit_test_e.gd` (the phase E exit test: the flank or rear plan against the frontal one, charge from distance against standing, rout spread; `EXIT` lines), `mage_check.gd` (mage balance), `exit_test_p7.gd` (phase 7 exit test, Ruling 22: two 20000-gold Humans armies against the same Dead army, `EXIT` lines), `scripted_battle.gd`, `auto_resolve_check.gd` and its grid search
  `auto_resolve_fit.gd`, and the dev shot scripts (`render_menu_shot.gd`: main menu and quick battle).
- `assets/models/`: unit models built by `tools/blender/units.py`; `assets/models/city/` by `tools/blender/city.py`.
  `assets/sounds/` with `SOURCES.txt` (source and licence of every clip).

## Agents (subagents building a task)

Speed up the work with OpenCode and subagents (owner, 2026-12-10 and 2026-12-13). Every plan task's code is written
first by `oc-agent` (OpenCode on OpenRouter: `oc-agent -d <worktree> -f <brief>`; one run at a time, parallel runs hang;
**Since 2026-12-22 run it local first: `oc-agent --local` (Qwen3.6-35B-A3B on the desktop GPU, free, 2.5-12 min, passed
3/3 bench tasks; `--local=fast` gpt-oss-20b, check its diff); then the free OpenRouter model;** **free models only since 2026-12-16, the paid credit is spent: never pass a paid `--model`; if the free model fails,
the task goes to a Claude `tier-*` agent**),
from a brief that copies the task text verbatim. The main session plans, reviews the diff, fixes what it left and runs
the selfcheck. Reviews, broad searches and finishing work go to the cheapest fitting `tier-*` agent. While one task
runs, prepare the next brief, review the last diff, or write docs: never sit idle on the critical path.

Agents stalled for hours on 2026-11-20 and 2026-11-22 waiting for test runs that had already ended. Every brief follows this:
- **While working, run only your own tests:** `godot --headless --path . -s tests/run.gd -- --only=<file part>` (minutes, fits
  in one Bash call of 600000 ms). Task agents then commit without a full self-check: it runs
  once on the phase branch after the part's tasks are merged, and on `main` only if that merge had a code conflict (owner,
  2026-12-16: fewer self-checks).
- **The full self-check:** `tools/selfcheck_logged.sh build/sc_<task>.log` with `run_in_background`, then
  `tools/wait_log.sh build/sc_<task>.log` in the foreground (repeat it if it times out). Never wait with
  `until ! pgrep -f "<text>"` (the waiting shell's command line contains the text, so it finds itself and never ends), and
  never go idle "waiting for a notification": keep calling `wait_log.sh` until it prints `exit=`, then commit.
  `tools/selfcheck.sh` runs one at a time across all worktrees (a lock; a second run waits) inside a 12 GB memory cap:
  the test suite peaks near 8 GB, and five at once on 2026-11-29 filled RAM and swap until systemd-oomd killed the
  editor with every agent. A run killed at the cap ends with a non-zero `exit=`. Never start test suites past it in parallel.
- **One worktree per agent** when agents run at the same time: `git worktree add .claude/worktrees/<task> -b <task>
  <phase branch>`, then `godot --headless --path .claude/worktrees/<task> --import`; the main session merges the task branch
  into the phase branch. Two agents in one worktree break each other's runs with their half-done tests.
- Commit only named files (`git add <files>`, never `-A` / `-a`), never `git stash`.

## Rules

- The view is 3D with the camera above the battlefield (decided 2026-11-13, built in phase 0). The simulation stays
  on a flat 2D plane with `Vector2` positions and no drawing code; the view turns it into 3D.
- More troop types and hero types will be added (decided 2026-11-13). Keep units data-driven: a new type should
  be a new block in `GameData.UNITS`, not new branches in code. Do not hard-code troops, classes or the single
  hero where a loop over `GameData` works. The Captain's war cry is data (`ABILITIES.war_cry`, `EFFECTS.war_cry`, listed in
  the hero block's `abilities`; `BattleSim.use_ability(side, k)`): a new ability or timed effect is a block, not a branch. (Control groups: `Controls.SELECT` / `GROUP_SET` are nine slots, key N
  selects, Ctrl+N saves, `Battle.group_slots`; they start empty every battle (the cards show as "Ungrouped") and Ctrl+N makes or overwrites one.)
- Setting is medieval grimdark fantasy with Warhammer Fantasy as the mood reference (decided 2026-11-13, see
  `docs/design.md` "Setting and tone"). Names, models and colours follow it. Mood only: invent our own factions,
  names, symbols and unit designs, never reuse theirs.
- All factions are playable and the player picks one (decided 2026-11-13); the Humans are one faction among them.
  Never write "player" and "enemy" as two different kinds of thing in new code: a faction is controlled by a person
  or by the computer as a setting, and the computer must be able to play every faction. Local multiplayer may come
  later, so never assume exactly one human. See `docs/design.md` sections 9 and 18.
- Desktop only (owner, 2026-12-21): no Steam Deck port, no gamepad rule and no 1280x800 rule. Build for mouse and
  keyboard at the owner's desktop resolution; existing pad bindings may stay but need not be kept working, and the
  "Gamepad deferred to phase 11" list in `docs/decisions.md` is closed (add nothing to it).
- Controls follow Bannerlord and Total War conventions by default, because that is how the owner thinks about them.
- The help screen text (`help_text()` in `ui/battle_hud.gd`) and the terrain `desc` strings in `data/game_data.gd`
  describe the rules to the player. Update them in the same change as the rule.
- Before saying a change works: run `tools/selfcheck.sh` (exit 0). For anything visible, take the screenshots and
  look at them.
- The computer side in a field battle without waves forms a line, shoots first, holds good ground and closes when ahead, when the
  foe is broken or after `GameData.AI_STALL` s of waiting (`SideAI._field`, numbers `GameData.AI_*`); wave battles and sieges charge or
  hold their posts as before. Scripted battle results show that a battle runs to its end
  without errors, not that the balance is right. Balance is judged by the owner playing.
- Not yet tested by anyone: a real gamepad, the Steam Deck, frame rate with vsync off. Do not describe them as working.
