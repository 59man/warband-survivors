# Phase E notes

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
