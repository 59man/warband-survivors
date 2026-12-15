# Phase 8 notes

## Task 3: Difficulty knobs (decisions only)

`CampaignData.AI_LEVELS[level]` now holds the decision knobs (`name` plus `attack_odds`, `camp_raids`, `flank`, `gather`,
`defend`, `reserve`, `focus`, `fit_skills`, `retreat_hero`); Normal reads every knob from the current `AI` constants, so
its code path is unchanged. `CampaignData.ai_level(state_or_level)` gives a level's knobs. `Campaign._base_setup` hands
the state's level to every battle side (`BattleSetup` side field `ai_level`, carried on `SimSide.ai_level`); `SideAI.knobs`
reads it, an absent level reading as normal. No knob names a resource (gold, income, troops, sight, knowledge).

Scripted campaigns, `tests/scripted_campaign.gd -- --seed=1 --size=medium --difficulty=X` (all ran to the turn cap, no
SCRIPT ERROR):

- easy:   `CAMPAIGN seed=1 difficulty=easy turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,-1,2,1,2,2,1 winner=-1 changes=51 took=humans:0,dead:26,dead:25 recruited=humans:16,dead:3776,dead:1924`
- normal: `CAMPAIGN seed=1 difficulty=normal turns=81 result=none battles=2 fought=0 calculated=2 cities=0,1,2,1,1,1,1,1,1 winner=-1 changes=37 took=humans:0,dead:21,dead:16 recruited=humans:16,dead:5872,dead:1020`
- hard:   `CAMPAIGN seed=1 difficulty=hard turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,-1,1,1,1,1,1 winner=-1 changes=14 took=humans:0,dead:9,dead:5 recruited=humans:16,dead:5836,dead:1020`

Easy changes the most and Hard the least in this run (fewer sieges, fewer cities taken); the numbers are first guesses
for Part 5 to tune. Focused tests: `--only=difficulty`, `--only=ai`, `--only=field_ai`, `--only=flank`, `--only=ai_heroes`,
`--only=campaign` (see the task report for the one pre-existing `--only=ai` failure, in `tests/test_raise_army.gd`).
