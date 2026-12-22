# Phase 10: look and sound, design

Owner answers 2026-12-22 (questions in this session). Roadmap text: `docs/plan.md` "Phase 10. Look and sound".
Desktop only (RX 9060 XT 16 GB): detail is judged at the owner's resolution, 60 fps with 400 units.

## Order of the parts (owner)

1. **Battle effects** (first).
2. **Animation** (second, owner 2026-12-22: "don't forget about animation, it should be our second task").
3. **Weather with rules** (campaign weather, battle rules).
4. **Battlefield terrain and lighting** (irregular hills, forests, marshes, better assets, light and fog look).
5. **Unit models** (detail and wear, the model fix list in `tasks/todo.md`: archer quiver on the back).
6. **Sound and music** (layered battle noise, music per faction).
7. **Graphics settings menu** (full set).

Each part ends playable and gets one self-check on its branch, then a merge to `main` and an owner task.

## 1. Battle effects

Today: a ranged hit is a 0.25 s dash on an arc, a Mangonel or rock shot a dust burst, a spell a flat ring.

- Every missile is a model flying its real path, sent at the shot (not at the hit): arrows and bolts on their arc,
  javelins, sling stones; volleys read as volleys (a band's shots leave together). Misses land and stick for a while.
- Engine shots: the Mangonel's stone, the rock thrower's rock, the bone catapult's load fly their arc with a hit on
  wall, tower, gate or men (dust, debris, men thrown).
- Towers' arrows fly from the tower.
- Each spell (`GameData.SPELLS`) gets its own missile or effect and hit, chosen by data (a `fx` field per spell),
  not by code branches. Heal, buff, area, curse each have a base look; the colour comes from the spell.
- Combat feel: dust under moving bands and charges, blood on melee hits (small, grim, not gore), fire and smoke on
  burning things (fire spells, broken towers and gates).
- The sim stays as it is: the view reads events. If a shot event at release time is missing, the sim adds one
  (`shot` with from, to, flight time), never changing results.
- Pooled, so 400 units shooting stays at 60 fps.

## 2. Animation

Today: rigid models in a MultiMesh; walk is a bob, a hit a lunge, death a tip and sink.

- Real animation with vertex-animation textures (the form phase 0 chose: MultiMesh plus shader, `docs/decisions.md`
  approach B; tools in `docs/tools.md`). Clips per troop body type: idle, walk, run, attack (melee, shoot, throw,
  cast), hit, death; riders and their mounts; engines (crew pushing, the arm throwing).
- Each instance picks clip and phase through `INSTANCE_CUSTOM`, so one draw call per model stays.
- Men in a band are offset in phase so they do not move in step like robots.
- Data-driven: a troop names its rig and clip set; a new troop reuses a rig.

## 3. Weather (affects rules)

- Weathers: **clear, rain, fog, heavy mud / storm**. No night. No magic weather for now (later as data).
- **Source: campaign weather.** The map has weather per region that changes by turn and is shown on the map, so a
  player can wait or attack. A battle uses the weather of its cell. Quick battle has a weather picker. Saves carry it
  (save version up).
- Rules (numbers in `GameData.WEATHER`, balanced by measurement, judged by the owner playing):
  - Rain: archers and crossbows shoot shorter and miss more, fire spells weaker, ground slightly slower.
  - Fog: ranged units shoot only at close foes; the computer side sees and aims only within the fog's sight.
  - Heavy mud / storm: cavalry speed and charge impact cut hard, engines move slower.
- The computer plans with the same rules (e.g. holds in fog, attacks archers in rain), no extra knowledge.
  Auto-resolve counts weather. Help text and the pre-battle panel show the weather and what it does.
- Looks: rain particles and wet ground, fog volume, dark storm sky; weather sound.

## 4. Terrain and lighting

Hills, forests and marshes in irregular shapes (not circles), better tree, rock and marsh assets, ground detail,
better light and shadows. The sim's terrain areas follow the same shapes.

## 4b. Town design and looks (owner, 2026-12-22)

A part of its own: towns look better and more like towns, on the battlefield (sieges), on the campaign map and on the
town screen, each faction in its own style. Ask the owner what bothers him most before its plan. Order: after terrain and
lighting, since the towns stand on that ground.

## 5. Unit models

More detail and wear; the archer quiver on the back (and the Hunter's checked). Portraits remade after.

## 6. Sound and music

- Layered battle noise: a crowd bed that grows with men fighting, clash, shouts, hooves, by distance from the camera.
- Music per faction: each of Humans, Dead, Beasts, Cult gets about 3 campaign and 3 battle tracks
  (`tools/make_music.sh`, spectrogram-checked). Campaign plays the viewer's faction; a battle the person's side.

## 7. Graphics settings (full set)

Quality presets (low, medium, high, ultra) plus shadows, effects amount, render scale, anti-aliasing, vsync, in the
Options screen; saved in `Settings`. Also: remove the old "Readable at 1280 x 800 (Steam Deck)" line in Options.

## Exit test

The owner says a battle and his city look and sound right.
