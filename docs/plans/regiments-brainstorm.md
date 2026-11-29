# Regiments and battle tactics: brainstorm notes (2026-11-27)

Status: **brainstorm, not a design yet.** Nothing approved for building. Owner's words quoted; the rest is marked as
owner-confirmed or as a proposal.

## Why (owner)

"Battles ... before I wanted them to be longer, because now they are too long / boring where there is no proper tactics,
so I think if we should not go more like Total War and do units instead of individual troops to command."

History: on 2026-11-21 he asked for 3 to 5 minute battles; `BATTLE_PACE` (health x9, damage x0.2) made them so; on
2026-11-22 they were cut 20 to 40 % (pace 42.5, morale decides more). Even mirrors now run about 150 to 200 s. A full
revert would bring back 13 to 18 s battles (his first complaint), so the length follows from the tactics, decided later.

## What he wants (owner)

1. **Flanking**: hitting a regiment's side or rear hurts it badly.
2. **Cavalry charge bonus**, and **charge damage grows with charge speed** (a faster charge hits harder).
3. **Mass routing** like Medieval Total War: one regiment breaks, panic spreads, the line can collapse.
4. **Hill advantage** like Rome Total War: fighting downhill is stronger.
5. **Regiments instead of single troops**: the army is a set of units; some units are a single figure (the hero, a
   special troop such as an ogre).
6. **No army cap for now**: field armies and town garrisons hold any number of regiments.
7. **Battle UI redone, similar to Total War's**: a card per regiment that can be clicked to select it, a proper regiment
   icon on each card.
8. **A little variety among the troops inside a regiment** (not all men look the same).

## What exists today (why he does not feel it)

Flank and rear hits (`Combat`, `FLANK_DMG` / `REAR_DMG`, morale `flank_hit` / `rear_hit`), fresh charges (`CHARGE_RUN`,
`CHARGE_REST`), spreading routs (`MORALE.ally_rout`), a hill bonus (`GameData` terrain `hill`) all exist. But every man
picks his own foe and turns to him, so a crowd has no real side or rear; control is by class group (keys 1 to 4) or a
dragged band. Regiments with a front, a facing and their own morale are what make the rules visible and usable.

## Proposals waiting for the owner (not objected to so far)

- A regiment is about 40 to 80 men with its own card, banner, formation, facing and morale; single figures are a
  regiment of one. The man-by-man sim may stay underneath.
- Campaign, as Total War: recruit whole regiments; losses shrink a regiment; it refills slowly in own towns.
- Battle length: set after regiments exist (about 3 minutes as a start; a good charge ends a fight sooner).

## Open

- Order against the living map (`docs/plans/living-map-brainstorm.md`) and phase 7.
- The look of the new battle UI (mockups).
- Approaches (how to build regiments on top of the current sim) not yet laid out.

## Owner 2026-11-28: siege engines aim where you click
With regiments, control should be Total War style: the person clicks a tower, a wall section or the gate and the
selected siege engines (Mangonel and later shooting engines) aim to destroy it. Until then (phase 7 Task 14b) they use a
fixed order: nearest tower, then the nearest wall section, then the gate.

## Owner 2026-11-29: Regiments is the next phase (after phase 7)
Answers in the session (clarification questions before the plan):
- **Next phase: E. Regiments** (picked over D. Living map and 8. Playable factions; reason given: regiments change what an
  army is made of, so the map's armies are built on them once, and neutral armies are worth fighting only once battles
  have tactics).
- **Regiments everywhere**, not battle-only: the campaign army is a list of regiments; recruit a whole regiment; losses
  shrink it; it refills slowly in own towns; promotion upgrades the whole regiment.
- **Over the 2000-man battle limit: reinforcements** (Total War): regiments keep their real size, the first ones fill the
  field, the rest wait off it and march in from the edge as regiments die or flee; the person picks who starts at deployment.
- Proposals played back, not objected to ("Ok continue"): a regiment fights as a block, engages one foe regiment and keeps
  its front to it; Total War controls (click card or regiment, right-click move or attack, right-drag width and facing);
  sizes per troop type in data (about 60 foot, 30 to 40 riders, fewer elites, a few mage figures, 1 for a monster).
- Battle card layout mockups sent to his phone (`build/shots/regi/mock_A|B|C.png`, not in git): A one row, B grouped by
  class, C small cards in two rows for big armies; Claude's pick B turning into C past about 12 regiments. **Owner picked B.**
- **Approach: 2, rigid ranks** (owner, over Claude's pick 1, a regiment layer over loose men; 3, regiments as single
  blocks, also offered). Claude's call: ranks go loose on wall-tops, ladders, breaches, gates and while routing.
- Design draft: `docs/plans/phase-e-regiments-design.md` (builder check running, then owner approval).
