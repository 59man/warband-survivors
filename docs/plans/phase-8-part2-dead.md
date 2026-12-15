# Phase 8 Part 2: the Dead — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** the Dead play by their own rules: bones instead of food and upkeep, a binding cap instead of support, fear
and raising the fallen in battle, a tier-3 troop per line and a bone catapult.

**Architecture:** builds on Part 1 (`CampaignData.ECONOMY[kind]` switches, `buildings_of(kind)`). Each Dead rule is a
switch in the economy block or a field on a unit block, read by shared code; no code names the Dead. Battle rules
(fear, raise) are unit fields read by `BattleSim`, deterministic through the sim's seeded rng.

**Tech Stack:** Godot 4.7, GDScript, no addons; Blender 4 (`tools/blender/units.py`) for the models.

**Spec:** `docs/plans/phase-8-factions-design.md` section C and the Rulings; owner answers
`docs/plans/phase-8-owner-answers.md`. Part 1 plan `docs/plans/phase-8-part1-framework.md` (its Global Constraints
apply here too). Notes: `docs/plans/phase-8-notes.md`, a heading per task "Part 2 Task N".

## Global Constraints

- All of Part 1's Global Constraints (layers, no faction-key branches outside `data/`, fog rule, 1280 x 800, no key
  labels, agents rules).
- A rule is switched on by data: `ECONOMY[kind].bones`, `ECONOMY[kind].binding`, `ECONOMY[kind].upkeep == false`,
  unit fields `fear`, `raise`, `undead`. Another faction gets the rule by setting the same field.
- The sim stays deterministic: raising picks men through the sim's own seeded rng only; same seed, same battle.
- Numbers live in `data/` with a comment saying they are first guesses (design Ruling 6).

## Review Focus

1. A Dead faction with 0 bones cannot recruit a troop that costs bones; the recruit card shows why (bones, not gold).
2. At the binding cap nothing new is raised (recruit, camp recruits, raised-in-battle men beyond the cap still join
   but the next recruit is refused); no desertion ever for the Dead.
3. Fear never touches a unit with `undead = true`, a summoned unit or an engine (design Ruling 5).
4. Raised men in a battle the Dead lose do not join any army (the loser's survivors rule), and raised men in an
   auto-resolved battle are estimated, not zero (AutoResolve counts `raise`).
5. Humans' and every other faction's economy are unchanged (scripted campaign on Normal, Humans vs Humans rivals, gives
   the same `CAMPAIGN` line as before this part).

---

### Task 1: Bones and binding (campaign economy)

**Files:** `data/campaign_data.gd`, `data/game_data.gd`, `campaign/campaign.gd`, `campaign/campaign_state.gd`,
`campaign/campaign_ai.gd`, `ui/city_screen.gd`, `ui/top_bar.gd` or the map/city iron top bar, `ui/unit_card.gd`,
`ui/campaign_help.gd`. Test: `tests/test_bones.gd` (new).

**Interfaces:**
- Produces: `CampaignData.ECONOMY.dead = { food = false, upkeep = false, bones = true, binding = true }`;
  `CampaignData.BONES_PER_MAN := 0.5` (bones per fallen man of either side in a battle with the faction in it);
  `CampaignData.START_BONES := 100`; faction state field `bones: int` (default 0 when missing in `from_dict`);
  unit field `bones: int` (bones per man; Dead troops get one, gold `cost` drops to about a third);
  `FACTION_BUILDINGS.dead.graveyard` (new building, place = true, `bones_income` list per level [0, 20, 40, 70]),
  `binding` lists on the Dead's `keep` ([0, 60, 120, 200] by level) and graveyard ([0, 40, 80, 120]);
  `Campaign.bones_income(faction) -> int`, `Campaign.binding(faction) -> int`, `Campaign.bound(faction) -> int`
  (= troops count, heroes not counted), `Campaign.bone_price(key, men) -> int`.
- `can_recruit` returns "Not enough bones" / "Binding full" reasons; `recruit` takes bones.
- `upkeep(f)` is 0 for troops when `ECONOMY.upkeep == false` (heroes still pay `hero_upkeep` gold); `_pay` never calls
  `_desert` for such a faction; `feed`/`support` are skipped when `food == false` (the city screen shows binding
  instead of food / support).
- `apply_result`: every faction with `ECONOMY.bones` among the parts gets `BONES_PER_MAN` x all fallen men of both
  sides (round down); `_new_round` adds `bones_income`.

- [ ] Tests in `tests/test_bones.gd`: recruit takes bones and the reduced gold; 0 bones refuses with "Not enough
  bones"; binding full refuses with "Binding full"; a Dead faction short of gold never deserts; a battle with 40
  fallen gives a Dead part 20 bones and a Humans part none; a graveyard level 1 adds 20 bones a round; Humans upkeep
  unchanged (same number as before for a fixed army).
- [ ] Implement; the top bar and the city screen show bones (an ink bone icon in `InkIcons`) and binding n / cap for a
  faction with those switches; the recruit card shows the bone price next to the coin.
- [ ] `CampaignAI` hires within bones and binding (reads `can_recruit`; its gold reserve logic counts bones for a bones
  faction) and builds the graveyard by its data fields (`_wanted` / `_needed`).
- [ ] Help page text in `ui/campaign_help.gd` for bones and binding.
- [ ] Run `--only=bones`, `--only=upkeep`, `--only=recruit`, `--only=city`, `--only=campaign`, `--only=ai`,
  `--only=help`, `--only=no_key_hints`; all failed=0. One scripted campaign each size with the person playing the Dead
  (`tests/scripted_campaign.gd -- --seed=1 --size=small --faction=dead` if Part 1 added `--faction`, else add it:
  the bot plays faction `kind`) runs without SCRIPT ERROR.
- [ ] Commit.

### Task 2: Fear and raising the fallen (battle)

**Files:** `data/game_data.gd`, `sim/battle_sim.gd`, `sim/battle_setup.gd`, `sim/battle_result.gd`,
`campaign/campaign.gd`, `campaign/auto_resolve.gd`, `ui/battle_hud.gd` (help text), `view/battle_view.gd` (raise
effect). Test: `tests/test_dead_battle.gd` (new).

**Interfaces:**
- Unit fields: `fear: float` (morale per second taken from each living foe band with a man within
  `GameData.FEAR_RADIUS := 12.0` of a man of this band; 0 none), `undead: bool` (immune to fear), `raise:
  { radius, max }` (men of either side dying within `radius` of a living man of this band rise, at most `max` per battle
  per band). All Dead troops get `undead = true`; Dead infantry and the Dead heroes get `fear = 1.5`;
  `rot_cantor` and the Dead heroes get `raise = { radius = 15.0, max = 30 }`. Summoned units and engines are immune
  like `undead`.
- `GameData.FACTIONS.dead.raise_key := "swarm"`; `BattleSetup` side field `raise_key` (from the faction, "" none).
- `BattleSim`: fear applied in the morale step (`_fear_step`, only when `morale_on`); raising in `_die`: the dying man
  (not a structure, not summoned) near a raiser of the other or same side rises after `GameData.RAISE_DELAY := 2.0` s
  as a man of the raiser side's `raise_key`, gathered per raiser into one new band (`_new_band`, like `_spawn_summons`),
  chance `GameData.RAISE_CHANCE := 0.5` through the sim rng; event `{ kind = "raise", id, at }`.
- `BattleResult.raised: Array[int]` per side (living raised men at the end); `Campaign.apply_result` adds them as a new
  regiment of `raise_key` to the winning raiser side's first army (the loser's raised are lost); AutoResolve adds
  `raise` estimate: `min(max, fallen_foe x RAISE_CHANCE x AUTO_RAISE_SHARE)` with `CampaignData.AUTO_RAISE_SHARE := 0.3`.

- [ ] Tests in `tests/test_dead_battle.gd`: a Swarm band next to a Humans band drains its morale faster than a Humans
  band next to it (fear); a Dead band next to a Dead band takes no fear; a raiser near dying foes adds Swarm men (seed
  fixed, count > 0 and <= max); same seed twice gives the same raised count; a raised band is listed in
  `BattleResult.raised`; the campaign adds a Swarm regiment to the winner's army; the loser gets none.
- [ ] Implement; the view shows a short green-grey rising effect at the event spot (reuse the spell ring code path,
  `_show_spell` style, colour from data).
- [ ] Help text (`ui/battle_hud.gd` help tables / terrain-style desc in data): "The Dead cause fear" and "Raisers bring
  the fallen back as Swarm".
- [ ] Run `--only=dead_battle`, `--only=morale`, `--only=band_morale`, `--only=mages`, `--only=auto`,
  `--only=campaign`, `--only=help`; all failed=0. `tests/scripted_battle.gd -- --preset=roster --seed=1` runs without
  SCRIPT ERROR.
- [ ] Commit.

### Task 3: Tier-3 troops and the bone catapult (content)

**Files:** `data/game_data.gd`, `tools/blender/units.py`, `assets/models/*.glb`, `ui/ink_icons.gd` (icons if a new
glyph is needed), `tests/test_unit_models.gd`, `tests/test_promotion.gd`.

**Interfaces:** new Dead unit blocks (stats first guesses, ink icons reuse existing glyph kinds):
- `deathless_guard` (inf t3, from `ossuary_guard.next`), `wight_archer` (rng t3, from `gravebow.next`),
  `doom_rider` (cav t3, from `barrow_rider.next`): each with `bones`, `undead`, `fear` as Task 2, `breaks = "crumble"`.
- A second t2 choice per Dead line so each line has two like the Humans: `bone_spear` (inf t2, brace),
  `bone_crossbow` (rng t2), `ghoul_hound` (cav t2, fast): added to the t1 troops' `next`.
- `bone_catapult` (siege, engine like the Mangonel: shoots towers then wall sections then the gate, breaks sections;
  recruit `workshop` level 2 of the Dead set); added to `FACTIONS.dead.recruits`.
- Models in `units.py` built from the existing Dead parts (bone, rag, barrow-iron), `_ss.glb` made, a shot with
  `tests/render_units_shot.gd -- --out=build/shots/dead_units.png` looked at.

- [ ] Tests: `test_unit_models` loads every new model; `test_promotion` promotes a Dead t2 to t3 with the promoting
  building at level 3; `test_siege_class` (or the Mangonel test) runs the bone catapult on a section.
- [ ] Implement, render, look at the shot (models readable, bone colours, no missing parts).
- [ ] Run `--only=unit_models`, `--only=promotion`, `--only=siege`, `--only=army_builder`, `--only=icons`; all
  failed=0. `tests/scripted_battle.gd -- --preset=roster --seed=1` (roster has every troop) runs clean.
- [ ] Commit.

### Task 4: Tune and close (main session)

- [ ] Scripted campaigns with every faction computer-played, Dead vs Humans, 3 seeds x 3 sizes: no SCRIPT ERROR, the
  Dead win at least one, the Humans at least one (Ruling 6). Numbers changed are recorded in `docs/decisions.md`
  "Phase 8 Part 2: the Dead" with the measured lines.
- [ ] Auto-resolve check shards and report; `AUTO_ROSTER` must not get worse than before this part.
- [ ] Docs: `CLAUDE.md` files paragraph (bones, binding, fear, raise fields), `docs/design.md` faction section,
  `ui/campaign_help.gd` and battle help done in Tasks 1 and 2.
- [ ] Full selfcheck exit 0; merge into `phase-8`.
