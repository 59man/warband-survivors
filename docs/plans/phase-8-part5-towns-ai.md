# Phase 8 Part 5: town kits per faction and the smarter computer — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** each faction's towns look like its own (owner 2026-12-15: own 3D kit now), and the Hard difficulty plays
smarter in campaign strategy, battle tactics and hero choices without any extra gold, troops or sight.

**Architecture:** `tools/blender/city.py --style <style>` writes `assets/models/city/<style>/*.glb` with the same piece
names, sizes and collision as today's kit (Humans keep `assets/models/city/*.glb`). `GameData.FACTIONS[k].town_style`
names the style; `CityView` and `MapView` load by the town owner's style. The smarter computer is more `AI_LEVELS`
knobs read in `campaign_ai.gd` and `side_ai.gd`; Normal keeps today's numbers.

**Tech Stack:** Godot 4.7, GDScript, Blender 4 (`tools/blender/city.py`, `buildings.py`).

**Spec:** `docs/plans/phase-8-factions-design.md` sections F and B, owner answers rounds 1 and 3 (town styles approved:
Dead black barrow stone, bone spikes, crypts; Beasts log palisade, totems, hide tents; Cult dark brick, braziers,
pyres, iron spikes).

## Global Constraints

- Everything from Part 1's Global Constraints.
- The sim and the siege code never change for a kit: piece sizes and collision equal today's (checked by a test that
  loads each style's pieces and compares their AABBs to the Humans' within 5 %).
- Difficulty: never gold, income, troops, sight or knowledge; Normal's CAMPAIGN line unchanged for seed 1 medium.
- Battle AI knobs are seeded and deterministic (the sim's replay rule).

## Review Focus

1. A town that changes owner redraws in the new owner's style on the map and in its next battle. Test in Task 2.
2. A neutral town (owner -1) and a ruin keep the base (Humans) style or a burned look; no crash on owner -1. Test in Task 2.
3. Hard's battle tactics on a mirror preset still finish within the time limit with no SCRIPT ERROR, and Hard beats
   Normal in at least 6 of 10 seeded mirror battles (the measure of "smarter"). Test in Task 3.
4. Hard never reads a foe army it does not see (`sees_army`), same as Normal. Test in Task 3.
5. Town building pictures (`assets/ui/buildings/`) per faction building key exist for every level, or the city
   screen falls back to the base picture without an error. Test in Task 2.

---

### Task 1: the three town kits (Blender)

**Files:**
- Modify: `tools/blender/city.py` (`--style humans|dead|beasts|cult`; per style the shapes and materials of the
  approved direction; output dir per style)
- Modify: `tools/blender/buildings.py` (pictures for each faction's building keys from Part 1-4 `FACTION_BUILDINGS`)
- Create: `assets/models/city/dead/*.glb`, `beasts/*.glb`, `cult/*.glb`; `assets/ui/buildings/<key>_<level>.png`
- Create: `tests/test_town_kits.gd` (every style has every piece; AABBs within 5 % of the Humans')

- [ ] **Step 1:** write `test_town_kits.gd`; run, fail (no files).
- [ ] **Step 2:** build the kits: `blender -b -P tools/blender/city.py -- --style dead` (then beasts, cult), the
  pictures with `buildings.py -- --only <keys>`; `godot --headless --path . --import`.
- [ ] **Step 3:** run `--only=town_kits`; pass. Contact sheet of the pictures (`montage`) and a render per style; look.
- [ ] **Step 4: commit** `feat: town kits per faction (phase 8 Part 5 Task 1)`.

### Task 2: the game uses the kits

**Files:**
- Modify: `data/game_data.gd` (`FACTIONS[k].town_style`), `view/city_view.gd` (load by style, base for -1),
  `view/map_view.gd` (towns by owner style, rebuilt on owner change), `ui/city_screen.gd` (pictures by faction
  building key, base fallback)
- Modify: `tests/test_town_kits.gd` (RF 1, 2, 5)

- [ ] **Step 1: tests:** `test_owner_change_redraws`, `test_neutral_and_ruin_use_base`, `test_picture_fallback`.
- [ ] **Step 2: implement. Step 3: run** `--only=town_kits`, `--only=city`, `--only=map_view`, `--only=siege`,
  `--only=battle_view`; pass.
- [ ] **Step 4: shots:** a siege of each style (`render_battle_shot.gd --preset=siege --watch --focus=200,80
  --distance=70` with an owner style flag), the 3D map with towns of all four (`render_map3d_shot.gd`). Look at each.
- [ ] **Step 5: commit** `feat: towns drawn in their owner's style (phase 8 Part 5 Task 2)`.

### Task 3: the smarter computer (Hard)

**Files:**
- Modify: `data/campaign_data.gd` `AI_LEVELS.hard` (campaign: gather before striking `gather_share`, target the
  weakest seen town `weak_bias`, defend a threatened town `defend_reach`, build order by need; hero: skill weights by
  army mix `skill_fit`, keep a high-level hero out of bad odds `hero_care`) and `GameData.AI_LEVELS_BATTLE` (battle:
  keep a reserve share, focus fire on the weakest band in reach, flank with riders earlier, mages cast on clumps,
  ability use when 3+ foe bands near)
- Modify: `campaign/campaign_ai.gd`, `sim/side_ai.gd` (read the knobs; Normal = today's values), `campaign/campaign.gd`
  (pass the level into `BattleSetup` as side `ai_level`), `sim/battle_setup.gd`
- Create: `tests/test_hard_ai.gd`

- [ ] **Step 1: tests:** `test_normal_unchanged` (scripted campaign seed 1 medium CAMPAIGN line equal to the recorded
  one), `test_hard_beats_normal_mirror` (10 seeded mirror battles, Hard side wins >= 6; RF 3),
  `test_hard_respects_fog` (RF 4), `test_hard_gathers_before_striking`.
- [ ] **Step 2: implement. Step 3: run** `--only=hard_ai`, `--only=difficulty`, `--only=field_ai`, `--only=ai`; one
  scripted campaign per difficulty, no SCRIPT ERROR; record the CAMPAIGN lines in `phase-8-notes.md`.
- [ ] **Step 4: commit** `feat: the smarter computer on Hard (phase 8 Part 5 Task 3)`.

### Task 4: phase 8 exit

- [ ] CLAUDE.md, `docs/design.md`, `docs/decisions.md`, `docs/plan.md` row 8, owner task in `docs/owner/user_task.md`
  ("play each faction": a campaign as the Dead, the Beasts, the Cult against computer Humans; try Hard).
- [ ] Full self-check, exit 0; auto-resolve check shards + report (record AUTO lines); merge `phase-8` to `main`,
  `--import`, self-check on main.

### Task (added 2026-12-15): re-fit auto-resolve for the new factions

Auto-resolve drifted: SIEGE 21/24 in phase A, 14/24 after phase D2 and phase 8 Part 2; AUTO_LOSER 0.128 then 0.507;
AUTO_ROSTER 3/8 (numbers in `docs/decisions.md` "Phase 8 Part 2"). It counts neither fear nor raising.
- [ ] Trace when the drift began (auto-resolve report at the phase D Part 1, D2 Task 3 and Part 2 merge commits).
- [ ] `campaign/auto_resolve.gd`: count a side's `fear` (foe morale) and `raise` (fallen kept) from the unit data,
  numbers in `CampaignData.AUTO_*`; re-fit with `tests/auto_resolve_fit.gd` once the Beasts and the Cult are in.
- [ ] Targets: SIEGE back to 18/24 or better, AUTO_LOSER under 0.25, no line worse than phase D2.

