# Phase E notes

## Task 0: baselines (main fa1e701, 2026-11-29)

- Profiles, size 1.99 seed 1: field step_avg 13.04 ms (peak 1988 units), roster 12.42 ms (peak 1973). Task limits (+10 %):
  field 14.34, roster 13.66; the phase ends at 13.6 or under on field.
- Durations, size 1, seeds 1 to 3 (s): mirror 139.1, 74.6, 118.8; field 69.2, 64.6, 70.7; siege 151.3, 151.2, 149.8;
  defence 900, 900, 900 (time limit). Mirror is already under Ruling 12's 150 to 210 s (and the 150 to 200 s noted in the
  brainstorm): Task 11 must lengthen it.
- Auto-resolve: AUTO 23/24 (0.168), AUTO_HOLDOUT 29/32 (0.185), AUTO_SIEGE 14/24 (0.226), AUTO_ROSTER 4/8 (0.171),
  AUTO_MANGONEL 4/4 (0.163), AUTO_LOSER loser_err 0.157.
- Phase 7 exit test: shield_shot plain 2/3, forest 3/3 (5/6); horse_bow plain 0/3, forest 0/3 (0/6, about 2 % left).
- Siege balance: walls_hold 5/5, gate_time 5/5 (no gate break in 900 s without rams), no_walls 0/5, assault 0/5 (gate broken
  at 316 s); runtime 704 s.
- Scripted campaign seed 1: 7 turns, loss for the Humans (dead win), 1 battle fought, 1 siege assault.

## Task 1: regiment sizes and `Regiments`

- `GameData.CLASSES[cls]` gained `regiment` (inf 60, rng 60, cav 40, mage 4, siege 1) and `impact` (cav 1.0, inf 0.25, others 0).
- Unit `regiment` overrides: `halberdier`, `longbowman`, `pyre_warden` 40 (tier-3 foot and shooters); `knight`, `stampede_lord` 30
  (tier-3 riders); `swarm` 120; `colossus`, `bound_horror` 1 (single-figure monsters).
- Differs from the plan: `ash_fiend` (a 30 hp summoned demon, called several per cast) keeps the infantry 60, not 1, since its
  model is a normal-size figure; Task 2 or the summon rule may revisit. The hero and structures give `size_of` 1 (no `regiment`).
- Constants added as named: `WHEEL_RATE`, `WHEEL_WIDTH`, `RANK_SLACK_MAX`, `SLOT_SLACK`, `SECOND_RANK_REACH`, `CONTACT_GAP`,
  `IMPACT_DMG`, `IMPACT_MIN`, `MORALE.impact_shock`. No `RUN_MULT` exists in GameData; none added (Task 2 decides).
- `split` spreads evenly, so 90 recruits are 45 + 45 (not 60 + 30).
- Nothing uses any of it yet; the state hashes are unchanged.
