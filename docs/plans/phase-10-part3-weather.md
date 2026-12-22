# Phase 10 Part 3: weather (plan, 2026-12-22)

Design: `docs/plans/phase-10-design.md` section 3, plus the owner's answers of 2026-12-22: weathers rain, fog and
storm (heavy mud), no night, no magic weather; **light** effects (about 10 to 15 %); campaign weather from **seasons and
regions** with a one-turn forecast; mud and storm **slow armies on the map**. Branch `phase-10c` from `main`, worktree
`.claude/worktrees/p10c`, tasks in `p10c-tN`. Code first by `oc-agent --local` when the GPU is free, else the free
OpenRouter model, else a `tier-careful` agent.

## Global rules

- Every number in data: `GameData.WEATHER` (battle rules, looks, help text) and `CampaignData.SEASONS` /
  `WEATHER_ODDS` / `WEATHER_REGION` (campaign). Never `if weather == "rain"` in rule code: a weather is a block of
  multipliers read the same way for every kind.
- The same rules for every side and every controller; the computer plans with them (map costs, odds, auto-resolve).
- Help text and the pre-battle panel say what the weather does, in the same change as the rule.
- Save version 12: `state.weather` (region -> kind, and the forecast); a save of version 11 loads with clear weather
  everywhere (migration in `campaign_state.gd`, fixture `tests/saves/v12.save` via `tests/make_save_fixture.gd`).
- Tests with `--only=<part>`; no full self-check in task agents; commit named files only.

## Numbers (light, owner 2026-12-22)

| Weather | Battle | Map |
|---|---|---|
| clear | none | cost x1 |
| rain | shooters' reach x0.88 and damage x0.88; fire spells (`harm` area) x0.85 | cost x1.1 |
| fog | shooters' and towers' reach capped at 55 m (engines keep theirs); the computer side waits `AI_STALL` x1.25 | sight -1 cell |
| storm | rain's rules, plus riders' and engines' speed x0.85 and charge impact x0.85 | cost x1.3 |

## Review focus

1. A battle without a campaign (quick battle, presets, scripted tests) is clear unless asked: no test result changes.
2. Reach changes must not break ammunition, `_hold_back`, tower ranges or the Space range rings (they read the
   unit's effective reach).
3. Auto-resolve and the computer's odds use the same weather multipliers as the fought battle.
4. A siege takes the weather of the town's region; a battle across two regions takes the defender's cell.
5. Loading a version 11 save: clear weather, forecast rolled at the next turn, no error.

### Task 1: battle rules

**Files:** `data/game_data.gd`, `sim/battle_setup.gd`, `sim/battle_sim.gd` (spawn multipliers), `sim/side_ai.gd`,
`campaign/auto_resolve.gd`, `ui/battle_hud.gd` (help page lines), new `tests/test_weather.gd`.
- [ ] `GameData.WEATHER` = kind -> `{ name, desc, reach_mult, reach_cap, ranged_dmg_mult, harm_mult, mount_speed_mult,
  engine_speed_mult, impact_mult, ai_stall_mult, map_cost_mult, sight }` with the table's values; `BattleSetup.weather`
  (default `"clear"`). Applied once at spawn to each unit's own fields (reach, speed, a new `fx`-free multiplier on
  impact and ranged damage), so the step cost does not grow.
- [ ] Tests: an archer in rain has reach x0.88 and deals x0.88; in fog a longbowman's reach is 55, a Mangonel's is
  unchanged; in storm a rider is x0.85 speed and impact; clear changes nothing (a seeded battle's result equals the
  same battle without the field); auto-resolve odds shift the same way. Help page lists the weathers from data. Commit.

### Task 2: battle looks and sound

**Files:** `view/battle_view.gd` (weather node), new `view/weather_fx.gd`, `view/battle_audio.gd`,
`game/army_builder.gd` (weather picker), `assets/sounds/rain_loop.ogg`, `wind_loop.ogg` (+ `SOURCES.txt`),
`tests/test_battle_view.gd`, `tests/test_army_builder.gd`.
- [ ] `WeatherFx`: rain streaks round the camera (GPU-light `CPUParticles3D` following the camera rig), fog as
  `Environment` fog density and a paler sky, storm = rain + darker light + a lightning flash every 8-20 s.
- [ ] Rain and wind loops (ElevenLabs sound effects, spectrogram-checked before commit) play under the battle.
- [ ] Quick battle builder: a weather row (Clear, Rain, Fog, Storm), kept in `ArmyBuilder.last`. Tests: setting each
  weather builds its nodes and loops; the builder passes it to the setup. Screenshot each weather. Commit.

### Task 3: campaign weather

**Files:** `data/campaign_data.gd`, `campaign/campaign_state.gd` (save 12), `campaign/campaign.gd`,
`campaign/map_grid.gd`, `campaign/fog.gd`, `campaign/campaign_ai.gd` (only if it caches costs),
`tests/test_campaign_weather.gd`, `tests/saves/v12.save`.
- [ ] `CampaignData.SEASONS` (spring, summer, autumn, winter; `TURNS_PER_SEASON` 6), `WEATHER_ODDS[season][ground]`
  (marsh foggier, hills stormier, autumn rain and mud, winter storms, spring fog, summer clear), `WEATHER_REGION` (a
  region = a square of that many map cells). At each round's start every region's weather becomes its forecast and a
  new forecast is rolled from the campaign rng.
- [ ] `Campaign.weather_at(cell)`, `forecast_at(cell)`, `season()`; `MapGrid.cost` multiplies by the cell's weather
  `map_cost_mult` (the grid gets the weather when built); fog's `sight` lowers sight; the battle hand-over sets
  `BattleSetup.weather` (field: the battle cell; siege: the town's cell); auto-resolve uses it.
- [ ] Tests: seasons follow turns; odds respected over many rolls (seeded); a storm cell costs x1.3 on a path; the
  forecast becomes the weather next round; a v11 save loads clear; the computer's path avoids a storm when a clear way
  is barely longer. Commit.

### Task 4: campaign screens

**Files:** `view/map_view.gd` (+ shader if needed), `ui/map_screen.gd`, `game/campaign_scene.gd` (pre-battle panel),
`ui/campaign_help.gd`, `ui/ink_icons.gd` (rain, fog, storm, sun glyphs), tests of those screens.
- [ ] The 3D map shows weather per region (rain streaks, fog banks, dark storm clouds) and the season in the top bar;
  hover on a region (or a toggle plate) shows today's weather and the forecast; the pre-battle panel names the weather
  and its effects from `GameData.WEATHER.desc`; a help page explains seasons, weather and map costs. Screenshots. Commit.

### Task 5: close-out

- [ ] Screenshots (battle in each weather, the map with weather), part self-check on `phase-10c`, merge to `main`,
  `--import`. Owner task: play a campaign through a season change and a battle in rain and in fog; judge the strength.
  Update `CLAUDE.md`, `docs/plan.md`, `tasks/todo.md`.
