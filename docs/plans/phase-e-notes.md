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

## Task 9b: a unique icon per troop type

- `GameData.UNITS[k].icon` is now `"<base>_<detail>"`, every key its own. `UnitIcons` (`ui/unit_icons.gd`) holds the table
  `BASES` and the drawing; `InkIcons.draw` / `has` hand any such id over to it and `InkIcons.base_of(icon)` names the base, so
  every card, banner and panel that draws `UNITS[k].icon` shows the new picture with no change. Old glyphs stay in
  `InkIcons.KINDS` (damage rows, orders, abilities, buildings). The hero keeps the crown. Structures have no icon.
- Rule: a promotion shares the base of the troop it comes from (`tests/test_icons.gd`, `test_line_shares_base`); the detail
  says what this step adds. Shield troops carry a shield, riders a horse head, shooters a bow, every mage a staff.
- Contact sheet: `tests/render_icons_shot.gd` writes `build/shots/e_icons_sheet_<faction>.png` (64, 44 and 28 px).

| Faction | Line (base) | Steps (detail) |
|---|---|---|
| Humans | foot (`helm`, a helmed head) | Recruit `cap` leather cap + club; Spearman `spear` spear behind; Swordsman `sword` blade + round shield; Halberdier `halberd` axe blade + gold plume |
| Humans | shooters (`bow`) | Hunter `short`; Archer `quiver` + quiver; Longbowman `long` tall bow, gold head; Crossbowman `cross` stock and bolt |
| Humans | riders (`horse`, head in profile) | Squire `plain`; Rider `lance` lance + pennant; Outrider `javelin` two darts; Knight `barded` steel barding, gold plume, lance |
| Humans | mages / siege | Lamp Sister `staff_lamp`; Chaplain `staff_candle`; Ram `engine_ram`; Mangonel `engine_catapult` |
| Dead | foot (`skull`) | Ghoul `ghoul` claws, green eyes; Ossuary Guard `shield` iron brow + round shield |
| Dead | riders (`bonehorse`) | Charger `bare`; Barrow Rider `lance` half-helm + lance with green pennant |
| Dead | shooters (`ribbow`, bone bow) | Hexer `hex` bolt with an eye head; Gravebow `tall` tall bow, skull on the limb |
| Dead | mages / sappers | Corpse-Candle `staff_grave` green flame on a bone fork; Rot Cantor `staff_rot` violet eye in claws; Gravedigger `spade_grave` spade in a grave mound |
| Beasts | foot (`boar`, front face, tusks) | Tusk Brute `plain`; Gorehorn `horned` great horns, red eyes; Bramblehide `thorn` ring of bramble spikes |
| Beasts | riders (`centaur`, side view) | Skirmisher `javelin`; Lancer `lance`; Bowman `bow`; Stampede Lord `banner` standard + gold crest |
| Beasts | singles | War-Hound `hound_war` snarling head, spiked collar; Horn-Caller `horn_blast`; Horned Colossus `giant_horned` |
| Cult | foot and shooters (`cowl`, a hooded figure with ember eyes) | Zealot `torch`; Flagellant `scourge`; Ashguard `shield` round shield with flame; Pyre Warden `pyre` brazier pole + gold hood edge; Ash Slinger `sling`; Penitent Crossbow `cross` |
| Cult | mages (`staff`) | Pyre Priest `brazier`; Veiled Seer `veil`; Ember Mother `ember` heart of embers; Fiend-Caller `fiend` imp head; Horror-Binder `binder` iron ring |
| Cult | summoned / siege | Ash Fiend `imp_ash`; Bound Horror `imp_bound`; Martyr Ram `engine_martyr` burning ram with a keg |

- Mages of every faction share the `staff` base (one kind, own topper); the three engines share `engine`; the Cult's foot
  and shooters share `cowl` because Slinger to Penitent Crossbow is one line and the Cult draws as one hooded people.
