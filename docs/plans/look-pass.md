# Look pass — design and implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

Part of roadmap phase 10 ("Look and sound"), pulled forward by the owner on 2026-11-15 after the phase 1 and 2
playtests: "it was how it looks, the UI and the design; also later the gameplay, but first focus on graphic design,
the art and models". The gameplay fixes from the same playtests are the next phase (list in `tasks/todo.md`, "Owner
feedback 2026-11-15").

## Design (owner's picks 2026-11-15 from browser mockups; the rest are Claude's calls, owner said "you decide")

**Why:** the game must look like a grim world, not a tool, before more playtesting; the owner could not tell how to
do things on the campaign map.

| Screen | Look | Whose call |
|---|---|---|
| Campaign map | An old hand-drawn war map on stained, darkened parchment, grim and harsh: ink mountains and forests, dotted roads, castle symbols growing with the keep level in faction colour, armies as banner pins with their count, the selected army outlined in red, its path as fresh ink. Seen flat from above. | owner (B) |
| Town screen | An inked town plan on the same parchment: walls, gate and buildings drawn in ink; a building's drawing grows with its level; the focused place gets a red outline. | owner (A) |
| Menus and panels | Parchment panels in dark iron frames, iron-plate buttons, blood-red serif headings. Every action shows its key and its pad button beside it. Back = Esc plus an on-screen Back button; Enter never goes back. | owner (A) |
| Battle units | Grim and real: real proportions, worn and dented armour, muddy cloth, team-coloured tabard and shield; the Dead as rotting corpses and bones in rusted gear. Every troop type keeps its own silhouette (long spear, bow and quiver, big shield, rider) so types read from the high camera. | owner (A); silhouettes Claude |
| Battlefield | Muddy, trampled ground with grass patches instead of flat green, a lower and colder sun, haze. | Claude |
| Sounds | Replace arrow, clash 1-3 and the order horn. | owner (which); Claude (how) |

**Goals:** every screen the owner sees in a campaign has the new look; selecting and moving an army on the map is
obvious without reading the help; each troop type is recognisable in a 1000-unit battle from the default camera.

**Non-goals (later):** gameplay fixes and the siege rework (next phase); placing troops on towers or per wall
section (needs new siege rules: next phase); spells, blood, fire, weather, music, animation; the graphics settings
menu; more factions' art.

**Anti-goals (a failure even if it works):** text under 18 px or unreadable on parchment at 1280x800; a focus cursor
that is hard to see (the D-pad must stay usable); a drop below the measured frame rate (1000 units >= 120 fps,
2000 >= 60 avg in `tools/perf_game.sh`); art that only works for the four hand-made cities (the map generator of
phase 6 must reuse it); look of other franchises (mood only, see `docs/design.md` "Setting and tone").

**Constraints:** Godot 4.7, no addons; Steam Deck (the performance floor); every look element must be testable by a
screenshot under `xvfb-run`; data-driven (new troop types, buildings and factions must not need new drawing code).

### Approaches considered (Claude's call)

1. **Drawn in code (picked).** The map and town are drawn by `_draw` with a shared "ink kit": seeded wobble on lines,
   ink symbols (mountain, tree, castle per level, banner pin, building per level), over a parchment shader. Fonts are
   two OFL fonts. Pros: works for any generated map, no art pipeline, deterministic, tiny files, testable.
   Cons: the drawings are simpler than a painted illustration.
2. **AI-generated or hand-painted map images.** Richest look, but one picture per map cannot follow a generated map,
   and per-building images multiply by level and faction. Rejected.
3. **Blender-rendered ink (Freestyle) sprites.** Real 3D shapes rendered as line art, stamped by code. Kept as an
   upgrade path for the symbols if the code-drawn ones look too plain; not needed to start.

Unit models stay in `tools/blender/units.py` (the approach B pipeline from phase 0: single-surface models, team colour
by shader). Sounds: real recordings from the Sonniss GDC bundle first (it already holds UI and bell sounds), ElevenLabs
(`text_to_sound_effects`, owner allowed all free credits) for what the bundle does not cover.

Fonts (Claude's call): **IM Fell English SC** for headings and map labels (old print, fits the map), **Alegreya** for
body text and buttons (sturdy, readable at 18-20 px). Both SIL OFL, files and licences in `assets/fonts/`.

## Global Constraints

- All of phase 1's Global Constraints hold (`docs/plans/phase-1-thin-slice.md`): no "player"/"enemy" kinds, every
  number in `data/` (look constants may live in `ui/ui_theme.gd` / `ui/ink.gd`), gamepad binding for every action,
  text >= 18 px inside 1280x800, never a window on the desktop (`xvfb-run -a -s "-screen 0 1280x800x24"`),
  `--import` after a new `class_name`.
- The view and UI only read the campaign and sim; no rule changes in this pass. Battle results and the scripted
  campaign must stay identical (the `BATTLE ...` and `CAMPAIGN ...` lines of `tools/selfcheck.sh` unchanged).
- Branch `look-pass` from `main`. Every task ends with `tools/selfcheck.sh` exit 0, one commit, screenshots looked at,
  and a short section in `docs/plans/look-pass-notes.md` (what differs from this plan, what later tasks must know).
- Work in worktrees under `.claude/worktrees/`, never in the main checkout (the owner plays there).

## Review Focus

1. **Focus visibility on parchment:** the gamepad focus outline must stand out on light parchment and on iron.
2. **Long names and big numbers:** "Saint Orrin's Ruin", "about 1900", a 4-digit gold count: nothing overflows.
3. **Same results:** selfcheck `BATTLE` / `CAMPAIGN` lines equal to `main`'s.
4. **Frame rate:** `tools/perf_game.sh` under gamescope headless within 10 % of the numbers in `docs/decisions.md`.
5. **Mouse-free:** every new control reachable by D-pad focus or a bound action.

## Task order and routing

| Task | Depends on | Tier |
|---|---|---|
| 1. Fonts, iron-and-parchment theme, key hints, Back | – | tier-careful |
| 2. Ink kit and parchment | 1 | tier-careful |
| 3. Campaign map redrawn, army selection made obvious | 2 | tier-deep |
| 4. Town screen as an inked plan | 2 | tier-careful |
| 5. Battle HUD and the garrison panel in the new style | 1 | tier-standard |
| 6. Grim and real unit models | – | tier-deep |
| 7. Battlefield ground, light and haze | – | tier-careful |
| 8. Five sounds replaced | – | main session (credits, listening by owner) |
| 9. Close: whole-branch review, perf, owner task | all | main session |

Tasks 6, 7 and 8 do not touch `ui/` and can run beside 1-5 in their own worktrees. Tasks 3 and 4 both use the ink
kit; run them one after another or merge carefully.

---

### Task 1: Fonts, iron-and-parchment theme, key hints, Back

**Files:** `ui/ui_theme.gd`, new `assets/fonts/` (two fonts + `OFL.txt` each + `SOURCES.txt`), new
`assets/ui/` textures if needed (generated by a script kept in `tools/`), `game/main_menu.gd`, `game/quick_battle.gd`,
`game/campaign_scene.gd` (pause menu), `game/controls.gd` (hint text only). Test: `tests/test_ui_theme.gd`.

- `UiTheme.make()` gives: panels = parchment (light, stained) inside a dark iron border; buttons = iron plates with
  light text; focus = a thick bright outline that is visible on both (Review Focus 1); headings = IM Fell English SC
  in blood red on parchment; body = Alegreya. Sizes stay `FONT` 20 / `TITLE` 26.
- `UiTheme.hint(action: StringName) -> String`: the keyboard key and the pad button for an action from
  `Controls` / `InputMap` (e.g. `"C · Y"`), so labels never hard-code keys. Buttons that do an action show it on the
  right side (a `UiTheme.action_button(parent, text, action)` helper).
- Back: every menu and screen that can go back shows a Back button with `Esc` as hint and closes on `ui_cancel`;
  Enter (`ui_accept`) only presses the focused button. Fix any place where focus lands on Back by default (owner:
  "back button should definitely not be Enter").
- [ ] Tests: theme fonts load; `hint()` returns both a key and a pad name for every action in `Controls`; on the main
  menu the first focused button is not Back; every Label and Button >= 18 px inside 1280x800.
- [ ] Screenshots: main menu, quick battle menu, campaign pause menu (`--campaign-shot`); look at them.
- [ ] Commit `feat: iron and parchment UI theme with key hints`.

### Task 2: Ink kit and parchment

**Files:** new `ui/ink.gd` (`class_name Ink`, static drawing helpers on a `CanvasItem`), new
`ui/parchment.gdshader` (stains, darker burnt edges, paper grain; uniforms for tint and seed). Test: `tests/test_ink.gd`.

- `Ink.line(ci, points, width, colour, seed)`: a polyline with a small seeded wobble and width variation (hand drawn);
  `Ink.dotted(...)` for roads; `Ink.mountain`, `Ink.tree`, `Ink.castle(ci, centre, level, colour)` (bigger and more
  towers per level), `Ink.banner_pin(ci, pos, colour, text)`, `Ink.building(ci, rect, kind, level)` for the town.
  Same seed, same drawing (deterministic, so screenshots compare).
- Palette constants: ink brown-black, faded red, dried-blood red, parchment tints.
- [ ] Tests: deterministic output for a seed (compare the point lists); `castle` grows with level.
- [ ] A dev scene or test that draws every symbol on parchment into `build/shots/ink_kit.png`; look at it.
- [ ] Commit `feat: ink drawing kit and parchment shader`.

### Task 3: Campaign map redrawn, army selection made obvious

**Files:** `ui/map_screen.gd`, `data/campaign_data.gd` only if map decoration needs seeded data. Test:
`tests/test_map_screen.gd` (extend).

- Map area = parchment; roads = ink dotted lines; cities = `Ink.castle` by keep level in owner colour with the name in
  IM Fell; seeded decoration (mountains, forests) placed away from roads and cities, from the map's own seed, so a
  generated map gets it too; the panel uses the Task 1 theme.
- Armies are banner pins. **Selection made obvious:** every own army pin is itself focusable and clickable (A / left
  click selects it); the selected army gets a red ring and the panel says what to do next with key hints ("Choose a
  place to march: A / right click"); reachable places are marked; B / Esc clears. Today an army is selected through
  its node, which the owner could not work out.
- [ ] Tests: a click / A on an own army pin selects it; B clears; the path is drawn for the selected army only;
  decoration never overlaps a road or city plate; all text >= 18 px.
- [ ] Screenshots: `--campaign-shot` map and path; look at them.
- [ ] Commit `feat: drawn campaign map and clear army selection`.

### Task 4: Town screen as an inked plan

**Files:** `ui/city_screen.gd`. Test: `tests/test_city_screen.gd` (extend).

- Plan on parchment; walls, towers and gate in ink (dashed outline before they are built, as now); buildings drawn by
  `Ink.building` by kind and level; the focused place gets a red ink outline; side panel in the Task 1 theme with key
  hints on its actions.
- [ ] Tests: existing city screen tests pass; focus outline drawn for the focused place; text >= 18 px.
- [ ] Screenshots: `--campaign-shot` city and city panel; look at them.
- [ ] Commit `feat: inked town plan`.

### Task 5: Battle HUD and the garrison panel in the new style

**Files:** `ui/battle_hud.gd`. Test: existing HUD and deploy tests.

- HUD panels (status, order menu, help pages, pause, deploy) use the Task 1 theme; the order menu shows key and pad
  hints from `UiTheme.hint`; the deploy (garrison) panel shows a small inked plan of the town with each group's post
  marked, so the owner sees where troops will stand before the fight. Placing on towers or per wall section is next
  phase (rule change).
- [ ] Tests: existing HUD/deploy tests pass; hints present on the order menu; text >= 18 px.
- [ ] Screenshots: `--shot` on `field` and `defence`; look at them.
- [ ] Commit `feat: battle HUD and garrison panel in the iron and parchment style`.

### Task 6: Grim and real unit models

**Files:** `tools/blender/units.py`, regenerated `assets/models/*.glb` and `*_ss.glb`. Test:
`tests/test_unit_renderer.gd` (model loads, single surface, team faces present).

- Real proportions (about 1.8 m men), dented plate and mail on the better troops, padded cloth on recruits, a
  team-coloured tabard and shield face (the "team" faces), dirt and wear as darker vertex colour near the ground and
  on edges. The Dead: bone-white and grey-green rotting bodies, torn cloth in the team colour, rusted gear.
- Silhouettes stay distinct: spearman long spear and big shield, recruit short weapon no shield, archer bow and a
  quiver **on the back** (owner's fix list; also the hunter), rider and squire mounted, hero bigger with a banner.
- Triangle budget per model no higher than today's +30 % (they are drawn up to 2000 times).
- [ ] `blender -b -P tools/blender/units.py`; `render_units_shot.gd` (normal and `--action`); look at them; one
  `render_battle_shot.gd` at the default camera with 1000 units: types must be tellable apart.
- [ ] Commit `art: grim and real unit models`.

### Task 7: Battlefield ground, light and haze

**Files:** `view/battle_view.gd`, new `view/ground.gdshader`. Test: existing battle view tests.

- Ground shader: mud and trampled earth with grass patches (world-space noise, no textures needed), hill, forest and
  marsh keep their own tint; lower, colder sun; light haze/fog toward the edges; the outer ground darker.
- [ ] Screenshots: `render_battle_shot.gd` on `field`, `defence` (`--hill`); look at them.
- [ ] `tools/perf_game.sh` under `gamescope --backend headless` (as in `docs/decisions.md`): within 10 %.
- [ ] Commit `art: grim battlefield ground and light`.

### Task 8: Five sounds replaced (main session)

- Search the Sonniss bundle (`docs/tools.md`) for sword-on-shield hits, an arrow flight + impact, and a war horn;
  fall back to ElevenLabs `text_to_sound_effects`. Same file names, update `assets/sounds/SOURCES.txt`.
- [ ] Loudness close to the other sounds (ffmpeg loudnorm); selfcheck; owner listens (owner task).
- [ ] Commit `audio: new arrow, clash and horn sounds`.

### Task 9: Close (main session)

- Whole-branch review (fresh reviewer agent), Review Focus 1-5, perf check, merge `look-pass` into `main`.
- Owner task in `docs/owner/user_task.md`: play a campaign and a battle on `main`, judge map, town, menus, units, sounds.
- Update `docs/plan.md` status, `tasks/todo.md` handoff, `CLAUDE.md` file list (new `ui/ink.gd`, fonts).

## Not in this pass

Gameplay fixes, siege rework, troops on towers, spells and effects, weather, music, animation, graphics settings
menu: see `tasks/todo.md` and `docs/plan.md` phase 10.
