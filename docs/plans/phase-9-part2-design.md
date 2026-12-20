# Phase 9 Part 2: Hero armies (design, 2026-12-20)

Owner answers 2026-12-20 (this chat), on top of `phase-9-owner-answers.md` (2026-12-16). Where the two differ, the newer
answer wins; the differences are listed at the end as rulings the owner may veto.

## Intent

Armies work like the newer Total War games: a hero raises an army, regiments move between armies, a beaten hero costs
time and sometimes his life, and each hero type has a short story. Part 1 (UI) made the campaign playable; Part 2 gives
several armies a reason to exist.

## Goals (owner)

1. **Exchange:** two of your armies standing next to each other, or in the same town, swap regiments. Merge = move all;
   split = raise a hero in a town and move regiments to him. Recruits still go to the garrison (owner: B).
2. **Wounded heroes:** a hero whose army is wiped out goes home wounded for `HERO_WOUND_TURNS` (3) turns; he cannot
   march or take regiments out of a town while wounded. With chance `HERO_DEATH_CHANCE` (0.1) he dies instead: the army
   is removed, level and skills lost, gear to the winner as today. The skill **Hard to kill** (every hero type may be
   offered it) makes the chance 0. The **main hero** (the one picked when the campaign starts, one per faction) never
   dies, only wounds.
3. **Stories:** about 3 moments per hero type, shown at the start of its faction's turn when a trigger is met (level
   reached, battles won, towns taken). A moment is 2 or 3 lines in the hero's voice and 2 choices, each with a lasting
   effect. No map quests (owner: A).
4. The computer plays by the same rules: it exchanges regiments, picks story choices, waits out wounds.

## Non-goals

- Recruiting straight into an army (owner chose B).
- Map quests, quest battles.
- Hero types 13-16, a list of the turn's battles, the calculated-siege fix: the 2026-12-16 answers put them in phase 9;
  they become **Part 3**, after this part (models and siege balance are separate work).
- The menu redesign (owner 2026-12-20: own design, later).

## Approach (owner picked way 1)

Build on what exists: the hero record (`Heroes`), `Campaign.transfer`, the army panel's card strips, `HERO_SKILLS`,
`ITEMS`. Rejected: a separate story system with its own effect kinds and flags (twice the code for 3 moments a hero).

## How

- **Exchange:** `Campaign.exchange(from_army, rid, to_army) -> bool` (and `can_exchange(a, b) -> String`, "" when
  allowed): both armies of one faction, cells at Chebyshev distance <= 1 or the same town, the target under
  `REGIMENT_CAP` (20). A wounded hero's army may receive but not give. UI: with an army selected and an own army beside
  it, the army panel shows an Exchange plate; it opens two card strips (selected army above, the other below); a click
  moves a regiment to the other strip, Shift-click every regiment of that type (the town screen's rule).
- **Hero record** gets `main: bool`, `wounded: int` (turns left), `won: int`, `took: int`, `story: int` (moments
  done), `traits: Array` of effect dictionaries (summed by `Heroes.effect` like skills). Save version 11; older saves
  get the defaults (the first army of each faction is its main hero).
- **Wounds:** in `hero_escape`. Roll with the campaign's generator (deterministic). Turn start of a faction: every
  wounded count -1. A wounded army: `can_march` says why not; it is left out of battles (it has no troops anyway).
- **Stories:** `GameData.HERO_STORIES[type]` = list of moments `{trigger: {level|won|took: n}, title, text, choices:
  [{label, effect}]}`. A choice's effect may hold: `trait` (an effect dict from `Heroes.EFFECT_KEYS`, added to
  `traits`), `skill` (a HERO_SKILLS key, within its max), `item` (to the pack), `gold`, `xp`. Moment `story` is shown
  when its trigger is met; one per hero per turn.
- **Screens:** a story panel (title, text, two choice plates with their effect in numbers, e.g. "+10 % troop damage,
  -5 % morale") on the map at turn start; the hero card and map figure show "Wounded n"; the hero panel lists traits.

## Rulings (Claude, open to veto)

- 2026-12-16 said stories change "a skill or trait, a grudge, a debt; not gold or food". Today's A was a format pick,
  so effects are traits, skills, items and xp; **gold only as a small part of a mixed choice**; grudge and debt left out
  (new systems).
- 2026-12-16 said "a plain captain leads until he is back". The army is wiped out when its hero escapes, so there is
  nothing to lead; if a hero is wounded while his army survives (it cannot happen today) this ruling is revisited.
- 2026-12-16 "swap heroes between two armies standing together": covered by exchange (move all regiments to the other
  hero); no separate hero swap.
- Numbers: 3 wound turns, 10 % death, 36 moments (12 types x 3), effects about the size of one skill.
