# Phase 8 Part 4: the Cult, converts — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** the Cult is playable: won battles and taken towns give converts, converts join as zealot regiments for free,
gold pays for the rest; three Cult heroes; the Cult's own building set.

**Architecture:** `CampaignData.ECONOMY.cult = { converts = true }`; the faction gains a `converts` pool (men).
`Campaign.apply_result` adds converts for a faction whose economy has `converts`; `Campaign.place_converts(where, n)`
turns pool men into regiments of `ECONOMY.cult.convert_unit` (the zealot). The rules read the economy block, not the key.

**Tech Stack:** Godot 4.7, GDScript; Blender for the hero models.

**Spec:** `docs/plans/phase-8-factions-design.md` section E, `docs/plans/phase-8-owner-answers.md` round 2.

## Global Constraints

- Everything from Part 1's Global Constraints. No branch on `"cult"` outside `data/`.
- Converts come only from living foes: a beaten man counts when his unit block has no `breaks = "crumble"`, no
  `summoned`, and is not an `engine` (read the fields).
- New state fields default in `from_dict`.

## Review Focus

1. A battle the Cult loses gives no converts; a draw gives none. Test in Task 1.
2. Converts from a battle against the Dead (all crumble troops) are 0. Test in Task 1.
3. Placing converts in an army in foe land is refused (own land only, design E); in a besieged town refused. Test in Task 1.
4. Placing more converts than fit (`ARMY_LIMIT`, a regiment's full size) leaves the rest in the pool. Test in Task 1.
5. The computer Cult places its converts every turn it can, never leaves the pool growing past one army's worth.
   Test in Task 2.

---

### Task 1: converts

**Files:**
- Modify: `data/campaign_data.gd` (`ECONOMY.cult = { converts = true, convert_unit = "zealot" }`, `CONVERT_SHARE`
  0.15, `CONVERT_TOWN = { village = 40, town = 80, city = 140 }`; `FACTION_BUILDINGS.cult`: `temple` (sanctum role),
  `pyre_yard` (barracks role), `penitent_hall` (range role), `martyr_works` (workshop role); removed: stable; `HOME.cult`,
  `CAPTAIN_NAMES.cult`)
- Modify: `campaign/campaign.gd` (`apply_result` and the town take add converts; `place_converts(army_or_city: Dictionary
  {army = id} or {city = i}, n: int) -> int` returns men placed; `converts_of(faction) -> int`)
- Modify: `campaign/campaign_state.gd` (faction `converts`, default 0)
- Create: `tests/test_converts.gd`

- [x] **Step 1: tests:** `test_won_battle_gives_converts`, `test_lost_or_draw_gives_none` (RF 1),
  `test_dead_foes_give_none` (RF 2), `test_town_gives_converts_by_size`, `test_place_in_own_land_only` (RF 3),
  `test_place_fills_full_regiments_rest_stays` (RF 4), `test_humans_get_no_converts`.
- [x] **Step 2: run** `--only=converts`, fail. **Step 3: implement. Step 4: run** `--only=converts`,
  `--only=campaign`, `--only=save`, `--only=setup`; pass.
- [x] **Step 5: commit** `feat: converts, the Cult economy (phase 8 Part 4 Task 1)`.

### Task 2: heroes, screens, AI, playable

**Files:**
- Modify: `data/game_data.gd` (Cult heroes: `ash_prophet` (mage-support: +spell power), `pyre_marshal` (inf: zealot
  morale), `veil_mother` (summons last longer); `FACTIONS.cult.heroes`, `hero`; remove `campaign = false`)
- Modify: `tools/blender/units.py` (the three heroes; build with `--only`)
- Modify: `ui/map_screen.gd` (converts in the top bar for a converts faction; a "Place converts" button on an army in
  own land and in a town's panel), `ui/city_screen.gd` (same in the X panel), `ui/campaign_help.gd` (a converts page)
- Modify: `campaign/campaign_ai.gd` (place converts first in the muster town or the nearest own-land army; read the
  economy block)
- Create: `tests/test_ai_converts.gd` (RF 5)

- [x] **Step 1: tests** `test_ai_places_converts`, `test_ai_pool_stays_small` (seeded small map, 30 turns).
- [x] **Step 2: implement. Step 3: run** `--only=converts`, `--only=ai`, `--only=map_screen`, `--only=city`,
  `--only=help`, `--only=no_key_hints`, `--only=unit_models`; scripted campaigns with a Cult computer, no SCRIPT ERROR.
- [x] **Step 4: shots:** map top bar with converts, the place-converts panel, the three hero models. Look at each.
- [x] **Step 5: commit** `feat: the Cult playable (phase 8 Part 4 Task 2)`.

### Task 3: docs and the full self-check

- [x] CLAUDE.md, `docs/design.md` §9, `docs/decisions.md` (numbers; the Place converts button needs no pad note if
  it is a plate the pad already reaches, else list it), `phase-8-notes.md`.
- [x] `tools/selfcheck_logged.sh build/sc_p8p4.log`, exit 0 (run as `build/sc_p8p4t2.log`: 1542/0, 2026-12-16). Commit `docs: phase 8 Part 4 (the Cult)`.
