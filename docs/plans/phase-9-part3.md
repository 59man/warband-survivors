# Phase 9 Part 3: calculated sieges, the turn's battles, a fourth hero type each

The owner answered these on 2026-12-16 (`phase-9-owner-answers.md`, answers 7, 8 and 9) and auto-approved plans on
2026-12-22. Branch `phase-9c`, cut from `main` after phase 10 is merged.

## Task 1: calculated sieges

Today a calculated siege agrees with the fought one in 14 of 24 cases (target 18): the walls are one factor on the
defender's strength, so ladders, the time spent under the walls and the towers' damage do not count for themselves.

- [x] Rule in `campaign/auto_resolve.gd`: the attacker first pays for the approach. Time under the walls = the shorter of
  breaking in (gate or wall health against the engines' damage) and climbing (fewer ladders, longer); the towers and the
  defending shooters deal their damage for that long; what is left fights the garrison without a wall factor.
- [x] Numbers in `CampaignData.AUTO_SIEGE_*`, fitted on the saved fights of `tests/auto_resolve_check.gd`.
- [x] Done when AUTO_SIEGE is 18 of 24 or better and AUTO, AUTO_HOLDOUT and AUTO_ROSTER are no worse than before.
- [x] Tests: more ladders never lower the attacker's odds; a higher tower level never raises them.

## Task 2: the turn's battles

- [x] Battles never wait in a row (each starts at contact), so the strip lists the ones the player can start this turn, with
  men and odds; a click asks, then the usual panel offers Fight or Auto-resolve.
- [x] Model tests (`test_campaign_contact.gd`), strip test (`test_map_clicks.gd`), screenshot at 1280 x 800.

## Task 3: a fourth hero type per faction

Each is a block in `GameData.UNITS`, one new ability in `ABILITIES` with its effect, a model in `tools/blender/units.py`,
a portrait and a personal story moment. No new branches in code.

| Faction | Hero | What he is for |
|---|---|---|
| Humans | Castellan | sieges: holds and storms walls |
| The Dead | Bone Reeve | raises more of the fallen, weak in his own blows |
| The Beasts | Sky Reader | speed on the map and in the charge |
| The Cult | Chain Warden | keeps converts and summons in line |

- [x] `test_every_faction_has_three_hero_types` becomes four; saves with three still load.
- [x] The computer factions hire them from the same offer.
- [x] Balance check: with equal armies no new hero wins more than 60 % against the older ones of his faction.

## Task 4: cheaper melee

- [x] Profile the step of a big melee (field preset, 1000 men), cut the largest cost, results unchanged (same state hash).
  Measured: no single large cost, two trims without gain, nothing changed (`docs/decisions.md`).

## Task 5: three playtester agents (owner, 2026-12-22)

After tasks 1 to 4 are on `main`: three agents play the real game on virtual displays and write notes with issues and
improvements, each with a screenshot or a seed that shows it. One plays the campaign, one battles and sieges, one plays as
a newcomer who knows only what the game tells him. They change no code. Claude merges the notes into one ranked list in
`docs/plans/playtest-2026-12.md`, fixes clear bugs and leaves matters of taste to the owner.

## Order

1, 2, 3, 4; one full self-check on the merged branch, then `main`; then 5.
