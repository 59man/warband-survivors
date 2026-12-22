# Phase 9 Part 3: calculated sieges, the turn's battles, a fourth hero type each

The owner answered these on 2026-12-16 (`phase-9-owner-answers.md`, answers 7, 8 and 9) and auto-approved plans on
2026-12-22. Branch `phase-9c`, cut from `main` after phase 10 is merged.

## Task 1: calculated sieges

Today a calculated siege agrees with the fought one in 14 of 24 cases (target 18): the walls are one factor on the
defender's strength, so ladders, the time spent under the walls and the towers' damage do not count for themselves.

- [ ] Rule in `campaign/auto_resolve.gd`: the attacker first pays for the approach. Time under the walls = the shorter of
  breaking in (gate or wall health against the engines' damage) and climbing (fewer ladders, longer); the towers and the
  defending shooters deal their damage for that long; what is left fights the garrison without a wall factor.
- [ ] Numbers in `CampaignData.AUTO_SIEGE_*`, fitted on the saved fights of `tests/auto_resolve_check.gd`.
- [ ] Done when AUTO_SIEGE is 18 of 24 or better and AUTO, AUTO_HOLDOUT and AUTO_ROSTER are no worse than before.
- [ ] Tests: more ladders never lower the attacker's odds; a higher tower level never raises them.

## Task 2: the turn's battles

- [ ] When several battles wait in one turn, a list shows each with its place, both armies' men, the odds and the ground;
  Fight or Calculate for each, in any order. A single battle keeps the panel it has now.
- [ ] Model test: resolving them in any order leaves no battle over, and a battle whose army is gone drops off the list.
- [ ] Screenshots at 1280 x 800 and 2560 x 1440.

## Task 3: a fourth hero type per faction

Each is a block in `GameData.UNITS`, one new ability in `ABILITIES` with its effect, a model in `tools/blender/units.py`,
a portrait and a personal story moment. No new branches in code.

| Faction | Hero | What he is for |
|---|---|---|
| Humans | Castellan | sieges: holds and storms walls |
| The Dead | Bone Reeve | raises more of the fallen, weak in his own blows |
| The Beasts | Sky Reader | speed on the map and in the charge |
| The Cult | Chain Warden | keeps converts and summons in line |

- [ ] `test_every_faction_has_three_hero_types` becomes four; saves with three still load.
- [ ] The computer factions hire them from the same offer.
- [ ] Balance check: with equal armies no new hero wins more than 60 % against the older ones of his faction.

## Task 4: cheaper melee

- [ ] Profile the step of a big melee (field preset, 1000 men), cut the largest cost, results unchanged (same state hash).

## Task 5: three playtester agents (owner, 2026-12-22)

After tasks 1 to 4 are on `main`: three agents play the real game on virtual displays and write notes with issues and
improvements, each with a screenshot or a seed that shows it. One plays the campaign, one battles and sieges, one plays as
a newcomer who knows only what the game tells him. They change no code. Claude merges the notes into one ranked list in
`docs/plans/playtest-2026-12.md`, fixes clear bugs and leaves matters of taste to the owner.

## Order

1, 2, 3, 4; one full self-check on the merged branch, then `main`; then 5.
