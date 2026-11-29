# Phase E. Regiments: design

Written 2026-11-29 from the owner's answers in the session (his words and choices in
`docs/plans/regiments-brainstorm.md`). Marks: **(owner)** = he said or chose it; **(proposal)** = Claude's call, he
may correct it; everything else follows from those two. The task plan is written from this file after the owner
approves it.

## 1. Intent

Battles are "too long / boring where there is no proper tactics" (owner). He wants them to play like Medieval and Rome
Total War: an army of regiments, each with a front, a facing and its own morale, so that a planned flank or a fast
charge wins a fight and a broken regiment can drag a line down with it.

Why today's rules are not felt: flank and rear hits, charges, spreading routs and a hill bonus all exist, but every man
picks his own foe and turns to him. `Combat` judges a hit's side by the facing of the man hit (`sim/combat.gd:25`), so
nearly every hit counts as a front hit, and a crowd has no side or rear. The fix is not new numbers but a body with a
front.

## 2. Goals, non-goals, anti-goals

**Goals**
- A regiment of men in rigid ranks with one facing, one target, one morale, one card and one banner (owner).
- Flank and rear hits judged against the regiment's front, so they matter and can be planned (owner).
- A cavalry charge whose damage grows with its speed at contact (owner); braced spears stop it.
- Mass routing: a regiment breaks as a whole and panic spreads to regiments near it; a line can collapse (owner).
- Fighting downhill is stronger (owner; the hill bonus exists, it must count per regiment and be visible).
- Total War controls and a Total War-like battle UI: a card per regiment, layout **B** (cards grouped in boxes by class,
  group number on each box; owner picked B from the phone mockups `build/shots/regi/mock_B.png`).
- Regiments everywhere: the campaign army and garrison are lists of regiments (owner).
- Reinforcements past the 2000-man battle limit (owner).
- A little variety among the men inside a regiment (owner).

**Non-goals (this phase)**
- The living map, hero gear, neutral armies (phase D), new factions playable (phase 8), new troop types.
- Click-to-aim for siege engines: it fits here (regiments get attack orders on targets), so it is in scope as a small
  task (owner note 2026-11-28); new engine types are not.
- Gamepad controls for the new orders (deferred to phase 11; each mouse-only control is listed in `docs/decisions.md`).

**Anti-goals (a failure even if it works)**
- Regiments that are only a selection label while men still mill about one by one: flanks would still not be felt.
- Battles that get longer or more confusing; the target is about 3 minutes for two even armies, a good charge sooner.
- Breaking sieges: ladders, wall-tops, breaches, gates, towers and spells must keep working.
- Frame time over the measured limit (field 13.6 ms a step at the default battle size, phase 7 measure 13.09 ms).

## 3. Constraints

- Sim stays deterministic on a flat 2D plane (`Vector2`), fixed 30 Hz, no drawing code; `view/` and `ui/` only read it.
- Data-driven: regiment size, charge and refill numbers are fields in `GameData` / `CampaignData`, not branches per troop.
- 2000 men in a battle at most (`GameData.MAX_BATTLE_UNITS`, owner 2026-11-15), times the battle-size setting.
- Every faction is played by a person or the computer; the computer must command regiments as well as a person.
- Saves: `CampaignData.SAVE_VERSION` rises; old saves load (converted), with a fixture per kept version.
- Text readable at 1280x800; help pages and terrain `desc` strings updated with each rule.

## 4. Approaches considered

1. **Regiment layer over loose men:** men keep fighting one by one, but a regiment holds a facing, a target and a
   morale, and hits are judged against its front. Least work; sieges untouched; formation loosens in melee.
2. **Rigid ranks (owner's choice, 2026-11-29):** men hold a slot (rank and file) in their regiment; the block moves and
   wheels as one; only the men in contact fight; when a front man falls, the man behind steps up. The most orderly,
   the most Total War-like; movement and melee are rewritten, sieges need a rule for where ranks cannot hold.
3. **Regiment as one block:** the sim fights blocks with a men count; men are only drawn. Simple rules, but nearly the
   whole battle code, its tests and the siege rules are rebuilt, and man-to-man fights disappear. Dropped.

The owner chose 2.

## 5. The battle

### 5.1 Regiment (owner: rigid ranks)
- A regiment is a fixed group of men of one troop type, made at battle start from the campaign regiment (or the quick
  battle builder). It replaces today's band (`SimSide.bands`, `BattleSim.band_ids`, `band_banners`): it has an id, its
  men, an anchor, a facing, a width (files), an order, a formation shape, a target regiment, a morale and a state
  (steady, wavering, routing, rallied, gone).
- Each man has a slot: rank r, file f, relative to anchor and facing, spacing from the troop's formation data.
- **Moving:** the regiment walks its anchor along a path; men walk to their moving slots. Turning in place is a wheel
  (slower for long lines); a regiment cannot turn on the spot instantly. Running and walking speeds from the troop.
- **Melee (owner: rigid ranks):** a man fights only foes within reach of his slot (a small slack, about half a slot,
  lets the front line close up). The first rank fights; a second rank with a long weapon (spears, halberds: troop
  `reach`) fights over it. When a front man dies, the man behind him steps up; the regiment loses depth before width.
- **Contact (Claude's call):** men still collide with foes and friends one by one (today's separation), so two
  regiments meet front to front and stop each other; a regiment's advance halts when its front rank is in contact.
- **Who strikes whom (Claude's call):** the regiment picks its target regiment (where it moves and faces); each man in
  reach strikes the nearest foe within reach of his slot, of any regiment, in unit-id order as today (deterministic).
- **Flank and rear:** a hit's side is judged against the regiment's facing, not the man's. Men on an attacked side
  file may turn to fight back, but hits still count as flank or rear. Flank and rear charges hit morale hard.
- **Ranged:** a shooting regiment shoots at its target regiment (or the nearest in range); its men stay in ranks.
- **Where ranks cannot hold (proposal):** on a wall-top, on a ladder, in a breach, in a gate and while routing, men go
  loose as today; they re-form when the regiment is on open ground again and not routing. A defender's wall regiment
  stands as a line along the wall-top. Today's per-man movement code stays for these loose cases (sieges and routs need
  it); only the open-field movement and fighting move to slots (Claude's call).
- **Single figures:** the Captain and monsters (for example the Horned Colossus) are regiments of one.
- **Mages and siege engines (proposal):** a regiment of a few figures, in loose order. Each mage still casts its own
  spell (as today, so `ai_dps` odds stay per figure); the regiment chooses the target. A siege-engine regiment is one
  engine (and its crew drawn), with one target.
- **Shapes:** today's shapes (line, shield wall, loose, hollow square, ring, wedge; `GameData.SHAPES`) become regiment
  formations, as available per class.

### 5.2 Charge (owner: damage grows with speed)
- A charging regiment hits on contact with an impact: extra damage and a morale shock, scaled by its speed at contact
  over its full charge speed. A charge that starts too close does little; one from a distance hits hard. Numbers in
  `GameData` per troop (cavalry high, infantry low).
- Braced spears (`brace` trait) facing the charge take little of it and hit back.
- Today's `CHARGE_RUN` / `CHARGE_REST` (fresh charges) stay as the rule for when a charge counts as fresh.

### 5.3 Morale and routing (owner: mass routing)
- Morale belongs to the regiment (today it is per man, `GameData.MORALE`). Losses, flank and rear hits, a charge,
  being outnumbered, the Captain falling and nearby regiments routing lower it; the Captain's aura and calm raise it.
- A regiment that breaks routs as a whole, runs for its own edge, and lowers the morale of friendly regiments near it,
  so one break can spread along a line. A routing regiment can rally once safe, as today.
- The Dead keep their trait (they crumble instead of running), as data.

### 5.4 Hills (owner)
- The existing hill rule stays and counts by the height difference between attacker and target: fighting downhill is
  stronger, uphill weaker. The stat card shows it.

### 5.5 Reinforcements (owner)
- Regiments keep their real size. At deployment each side fields regiments until its share of the 2000-man limit is
  full; the person picks which regiments start, the computer picks by its plan. The rest wait off the field.
- When men die or flee, waiting regiments march in from their own side's edge, one at a time in the order the person
  set (the computer: its plan's order), as soon as the free room under the limit holds the next one's men (Claude's call) (in a siege the attacker from its edge,
  the defender from the keep side of the town, proposal). The top bar shows how many wait.
- The battle-size setting keeps its meaning (men drawn = real men x size, losses scaled back after the battle), so a
  slow machine can still play big armies (proposal): it scales the men in each regiment (60 men at 0.5 are drawn as
  30), never the number of regiments, so the cards always match the army.

### 5.6 Controls (owner: Total War conventions)
- Left click a regiment or its card selects it; Shift adds; a dragged box selects several.
- Right click on ground: move there in the current facing; right drag: set the line's position, width and facing for
  all selected regiments, split side by side. Double right click (or the run toggle): run.
- Right click on a foe regiment: attack it (melee regiments close, shooters shoot it, siege engines aim at a tower,
  wall section or gate clicked).
- Keys 1 to 9 keep selecting groups (defaults by class, Ctrl+N saves), as today.
- Order and formation plates work on the selected regiments. Hold Space shows the stat card of the selected regiment.

### 5.7 Battle UI (owner: layout B)
- Command bar: the regiment cards in boxes by class (Captain, 1 Infantry, 2 Ranged, 3 Cavalry, 5 Mages, 6 Siege),
  the group number above each box. Card: troop icon, name, men left / full, a men bar, a morale bar (green, amber,
  red), routing shown on the card; gold frame when selected. When the cards do not fit one row, the cards in each box
  shrink and wrap into a second row (Claude's call, owner picked B).
- One banner per regiment on the field (today's band banners, one per regiment).

### 5.8 Variety inside a regiment (owner)
- Small differences per man drawn by the view: a few model variants per troop where the model script can give them
  (head, helmet, weapon), plus slight colour and size jitter. No sim effect.

### 5.9 The computer
- The computer commands regiments with the same orders as a person: forms a line by class place, picks a target per
  regiment, holds spears against cavalry, sends cavalry to a flank (`SideAI._wing_point`) and charges into flanks and
  rears when it can, brings reinforcements in; siege plans as today.

### 5.10 Battle length
- Set after the rules exist: about 3 minutes for two even armies as the starting target (owner 2026-11-21: 3 to 5
  minutes; 2026-11-27: today's battles feel long without tactics), measured with scripted battles; a good charge or
  flank ends a fight sooner.

## 6. The campaign (owner: regiments everywhere)

- An army and a garrison are lists of regiments `{key, men}` (plus what a regiment needs to keep, such as an id for
  the card), instead of `{unit key: count}`. A troop's full regiment size is a field of its `GameData.UNITS` block
  (proposal: about 60 foot and shooters, 30 to 40 riders, fewer for elites, a few for mages, 1 for engines and monsters;
  the Dead's swarm larger).
- **Recruit:** a whole regiment at once, full size, price = the troop's hire price x its size (replaces the batch of
  10). No cap on regiments in an army or a garrison (owner).
- **Losses** shrink a regiment; a regiment at 0 men is gone.
- **Refill:** a regiment below full that stands in an own city with the building that hires its troop gains men each
  turn (a share of its full size, `CampaignData`), paying the hire price per man added (proposal).
- **Merge (proposal):** two regiments of one type in one place can be merged into one up to full size.
- **Promotion:** promotes a whole regiment to one of its `next` choices (owner, played back); price per man as today.
- **Moving between garrison and army:** by regiment (a card each), which also answers the owner's "better control
  for moving units between garrison and army" (phase D note).
- Upkeep, food, desertion, auto-resolve and strength stay counted per man (sum of regiments); losses from
  auto-resolve and desertion are spread over the regiments.
- Battle hand-over: `BattleSetup` sides carry regiments; `BattleResult` gives men lost per regiment.
- The computer's turn hires, refills, merges and promotes regiments.
- The quick battle builder buys regiments.
- Saves: an old `{key: count}` converts to the fewest regiments that hold it, the men spread evenly (75 spearmen with a
  full size of 60 become 38 and 37), so no tiny leftover regiments (Claude's call).

## 7. Exit test (from `docs/plan.md`)

The owner wins a battle by a flank or a charge he planned and sees a line break and run. Claude's stand-in before he
plays: scripted battles where the same army wins clearly more often with a flank or rear charge than with a frontal
attack, a charge from distance kills more than one from standing, a routing regiment sets off a neighbour, plus
screenshots of a line in ranks, a flank charge and the card bar. Thresholds (Claude's call): over 12 seeds the flank or
rear plan wins at least 9 while the frontal plan with the same troops wins at most 6; a charge from at least 30 m kills
at least 1.5 times what one from 5 m kills.

## 8. Left to the builder

Slot spacing and step-up order, the wheel speed, the slack in melee, how men leave and re-form ranks at walls and
gates, the impact formula's shape, morale numbers, refill share and price, regiment sizes per troop, the reinforcement
entry points, how today's per-man code is retired, and the task order. Balance numbers are measured, then tuned by the
owner's play.
