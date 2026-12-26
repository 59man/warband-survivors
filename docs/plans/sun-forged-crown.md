# The Sun-Forged Crown (owner note 72): design and plan

Started 2026-12-25. What he asked for and answered: `docs/notes.md`, note 72. Lines marked (owner) are his; the rest are proposals and first
numbers, to be tuned by measuring. A step is ticked when it is built, tested and merged.

## Design

**Who they are.** A crown of treasure hunters from across the sea, sign a burning sun (owner). The men look like the 17th century: morions,
cuirasses, slashed sleeves, matchlocks. Steam only in the machines (owner). No priests, no magic, engineers only (owner). An invented people: no
real crown, order, flag or cross.

**How they play.** Few, dear men who kill at a distance and need time and a clear line of fire. Pikes hold the foe off, guns shoot flat, machines
decide. Weak sides (owner): slow reload, machines need coal, rain.

| Place | Troops (key) | Job |
|---|---|---|
| Infantry | Pikeman (`pikeman`), then Swordbearer (`swordbearer`) | long reach and brace; shield and sword against infantry |
| Ranged | Musketeer (`musketeer`), then Grenadier (`grenadier`) | volley by ranks, far and hard; short throw with a burst |
| Cavalry | Pistoleer (`pistoleer`), then Cuirassier (`cuirassier`) | fast reload, short reach, less accurate; heavy charge |
| Engineers | Engineer (`engineer`), Powder Master (`powder_master`) | repair a machine, grenades; faster reload for the guns near him |
| Machines | Ribauldequin (`ribauldequin`), Great Cannon (`great_cannon`) | see below; the cannon breaks walls and towers like a Mangonel |

Four heroes, as every faction: a captain-general (war), a master of engines (machines), a lancer (cavalry), a navigator (sight and march).

**The ribauldequin, the piece he wants most (owner).** A cart that drives by itself on steam and fires all its barrels at once. In the sim it is a
shooter, not an `engine`: engines never aim at troops. New data on a unit: `volley = { barrels, spread }`. One shot sends that many balls into a
fan; each ball hits the first foe in its line, so a deep block suffers and a thin line does not. It turns slowly, cannot shoot over its own men,
and is helpless while it reloads. It has no morale and does not flee; at 0 hit points the boiler bursts and hurts everybody near it.

**Guns.** `powder = true`: a flat shot, strong against armour, long reload, smoke and a crack. In rain and storm a shot can misfire (the reload
is spent, nothing leaves the barrel) and the reload is a little longer, "but not by much" (owner): first numbers 10 % and 1.15 x in rain, 15 %
and 1.25 x in a storm. Powder replaces the bows' rain rule for these troops, not on top of it.

**Volley by ranks (owner).** The front rank shoots, crouches and reloads, the next shoots over it, and so on, so a deep block fires all the time and
a thin one in bursts. A rank shoots only when the ranks before it crouch. Under attack at contact they fight with the butt like every shooter.

**Coal (owner).** A mine (`coal_mine`) in their own towns, with levels, gives coal each round. Machines cost coal to build and burn it on the
march; without coal they still fight but move at half speed. Shown beside the gold, only for this faction, like the Dead's bones.

## Plan

Each step ends with its tests, pictures where something is visible, and an entry in `docs/code-map.md`.

- [x] 1. The ribauldequin in the sim: `volley`, the fan of balls, the burst at its end; the computer keeps it behind its foot. Tests and one battle.
- [x] 2. Its model (skill `blender-asset-check`), the shot in the view: many flashes, smoke, sound.
- [x] 3. `powder`: reload, misfire, weather text; the Musketeer and volley by ranks. Test: deep block against thin one, clear and rain.
- [x] 4. The other troops: Pikeman, Swordbearer, Grenadier, Pistoleer, Cuirassier, with models, clips (skill `unit-animation`) and portraits.
- [x] 5. Engineer and Powder Master: repair, reload, grenades. As mage-class data without magic, so a silencing spell does not touch them.
- [x] 6. Great Cannon: a tower falls in 112 s (`tests/test_volley.gd`). Sieges with it are measured in step 10.
- [x] 7. The faction block, four heroes, two rivals, quick battle and army builder. Playable in battle from here.
- [ ] 8. Campaign: home, start, computer, their buildings, the coal mine and coal, town screen, help pages.
- [ ] 9. Menu picture, victory and defeat scenes, music track, lessons.
- [x] 9b. Carts and musketeers on the same ground: gone since the carts have their `room` (step 6). Measured in the `crown` battle at six moments up to 90 s: no man of one regiment in another beyond two carts that touch while they turn.
- [ ] 10. Balance: against each faction, prices with `tests/price_check.gd`, calculated battles fitted. Full self-check, merge.

- [ ] 11. **Owner, 2026-12-26:** when this faction is finished, everything finished goes to `main` and is pushed to GitHub (this branch, `notes-siege`, `town-screen`), after the full self-check.

Order: 1 to 3 first, so he can try the ribauldequin and the volley in a quick battle before the rest is made.
