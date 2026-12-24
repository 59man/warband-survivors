# Owner notes, 2026-12-23 (midday)

One round, one branch: `melee-2`, merged to main 2026-12-23 (numbers in `docs/decisions.md`, owner task 47). Open: note 12.

- [x] **1. Men break ranks more in a melee**, so that most of a regiment attacks. Picture:
  `docs/refs/owner/2026-12-23_halberdiers_stand_while_giant_fights.png`: a Horned Colossus fights the end of a Halberdier
  regiment, two or three men strike back, the other thirty stand in their ranks.
- [x] **2. More and finer battle sounds**, not only clashing: a sword's swing, a club's smash, a bow's shot and so on, and they
  follow the animation (the sound comes with the stroke that is seen).
- [x] **3. Shooters change to a hand weapon in a melee**: the animation, and a small sword, axe or knife in the hand.
- [x] **4. Icons in the small panel over a regiment's card**, instead of only words. Picture:
  `docs/refs/owner/2026-12-23_card_panel_words_to_icons.png` ("41 of 60 men, morale 40%; Fighting, winning; wavering; charges;
  Steadfast on 25: +2 armour, x0.5 morale lost").
- [x] **5. Nobody can tell what a Horned Colossus counts as** (cavalry? a beast?), so nobody knows which bonuses apply to it.
- [x] **6. A selection takes whole regiments.** A box over a part of a regiment selected only the men inside it; it should
  select all of them. Picture: `docs/refs/owner/2026-12-23_box_selects_part_of_a_regiment.png`.
- [x] **7. Forests, marshes and hills much bigger, and not circles any more:** more varied outlines. Look first at how Total War:
  Warhammer lays out its battlefields. Picture: `docs/refs/owner/2026-12-23_small_round_woods.png`.
- [x] **8. A cavalry charge breaks ranks and falls on the whole foe regiment.** In the picture the riders reach the end of a
  crossbow line, two or three fight and the rest stand in their block. Picture:
  `docs/refs/owner/2026-12-23_cavalry_charge_stays_in_ranks.png`.
- [x] **9. Alt + right click in battle** (keep the formation): check whether it works.
- [x] **10. A more detailed, clear campaign map:** "now it looks like few pixelated mess".
- [x] **11. A menu in the settings to change the key bindings.**
- [ ] **12. Redesign the town** (asked again; first noted 2026-12-22 in `phase-10-design.md` "4b", and on 2026-12-18 for the
  town screen's graphics in `phase-9-owner-answers.md`). Part 4b dressed the siege towns; the town itself was not redesigned.
  **Ask him the clarification questions first, before any plan** (owner, 2026-12-23).
- [x] **13. New buttons and a new main menu:** "now it just bland standard rectangles"; look at Age of Empires II's menu of the early 2000s and
  at similar games. References: `docs/refs/menus/`. Mockups first, the owner picks one, then the plan.
  Picked 2026-12-23: menu A (street with hanging signs), buttons 2 (oak board). Plan: `docs/plans/menu-and-buttons.md`.
  While it was built (evening): the picture must make sense as a place: through the town gate lies an open road, not more town.
  Then: a sign's iron pole came out of a window and the houses had different heights; make the houses identical, and the road behind
  the gate as wide as the gate. Pictures: `docs/refs/owner/2026-12-23_menu_pole_out_of_window.png`, `2026-12-23_menu_houses_differ.png`.
- [x] **14. The panel beside a pointed-at regiment is one long line across the screen:** its items should stand in rows, one under the other. Picture:
  `docs/refs/owner/2026-12-23_pointed_regiment_panel_too_wide.png`.
- [x] **15. F1, F2 and F3 for the speed in a battle: taken back by the owner** the same evening. They are Hold, Follow me and Charge and stay so; the
  speed keeps P (stop) and T (double).

## Notes given while the small fixes were built (evening): only written down, built after

- [ ] **16. Is the "Split by type" button in a battle still needed?** Looked up: it (and F11) only acts on a control group saved with Ctrl + number that
  holds several troop types, and puts each type into its own number. Since every regiment has its own card it is hardly needed.
  Recommendation: remove the button, the key and the help line.
- [ ] **17. A click on the hero's portrait in a battle does not move the camera to him.** Looked up: the portrait on the Captain card (`ui/hero_card.gd`)
  takes no clicks at all; a double click on a regiment's card or its men does move the camera. Recommendation: one click selects him, a
  double click brings the camera, the same as for a regiment.
- [ ] **18. Pole weapons are animated wrong: pikes, halberds, long spears.** Get references first of how each weapon is really used. Looked up: every troop
  that braces, halberdiers too, plays the one `thrust` clip (`GameData.attack_clip_of`), in which the whole right arm slides forward and the
  left hand is not on the shaft; there is no clip of its own for the halberd's chop and hook, nor for a pike held level in two hands.
  Recommendation: references (historical fencing for the movements, Total War for how ranks look), then a short table weapon by
  weapon for the owner to look at, then clips by weapon instead of by "braces or not".
- [ ] **19. The Flagellant does not move as with a flail.** Looked up: he plays the same `strike` as a swordsman, and the chain and spiked ball are one stiff
  piece with his arm. Recommendation: with note 18; a clip that whirls overhead and lashes down, and the ball on a joint of its own that lags
  behind the hand.
- [ ] **20. The gate on the start screen (main menu) does not make sense.** Picture: `docs/refs/owner/2026-12-23_menu_gate_grille_makes_no_sense.png`, the raised
  iron grille. Looked up (`gate()` in `tools/blender/menu.py`): it is one row of thin bars with a single crossbar, hung in the open middle of
  the gateway; there is no slot in the stone it was drawn up into, no groove at the sides that would guide it, its ends stop short of the
  walls, and the gateway is a square hole without an arch or a beam that would carry the wall above. Recommendation: an arched gateway of
  cut stones with depth, side grooves, and a heavy grille of wood and iron (several crossbars, thick points) whose lower end shows out of a slot
  under the arch; the two wooden gate leaves stand open against the walls. Look at photographs of real castle gates first.
- [ ] **21. A proper tutorial for the battle and for the campaign:** how to move and so on. Looked up: today there are only eleven small first-time tip
  boxes (`ui/tips.gd`) and the help pages; both are read, nothing is practised. A real tutorial was put off as "later" in the design of 2026-11-16.
  Recommendation: two short playable lessons, started from the main menu and offered at the first start. Each step names one action, lights up
  where to do it and goes on only when the player has done it. Battle: camera, select, move, draw a line, attack, formation, charge, a
  shooter's range, win a small fight. Campaign: pick the army, march, take a town, build, hire, end the turn, fight or calculate, a siege.
  Little text (owner's answer in phase 9: long help text annoys him); skippable at any time.
  To ask before the plan: separate lessons or guided first turns of a real campaign; which faction; with a spoken voice or text only.
- [ ] **22. Let the player switch shooting regiments to melee by hand.** Looked up: a shooter draws his short sword or axe only by himself, when a foe
  stands too near to be shot at (within about 4 m, `BattleSim._close_foe`) or his shots are used up; there is no order for it. A blow does about 0.4
  of a shot's damage (`melee_dmg`). Recommendation: one button beside the orders, shown only
  while shooters are selected, bow or blade, for each regiment on its own, with a mark on its card (Total War has the same switch). With blades
  chosen, an attack order closes in and fights; with bows chosen all stays as now. It needs a key of its own: ask the owner which, no key that has a job
  is moved. The computer side must be able to use it too, and the melee damage of the eleven troops has to be looked at, it was never meant to be chosen.
- [ ] **23. The regiments' icons on the battlefield must show more clearly that a regiment is routing.** Looked up: on the flag only the colour of the frame
  changes (amber when it wavers, red when it runs, `BattleView.ROUT_COLOUR`), and red is also the Dead's own colour. The gold frame of a selected
  regiment also hides the amber one, so a wavering regiment the player has picked shows no warning on its flag. Recommendation: a sign of its
  own shape instead of a colour: a routing regiment's flag turns into a torn white flag that flashes, a wavering one gets a small crack or
  an exclamation mark; the same signs on the regiment cards.
- [ ] **24. The Centaur Skirmisher's javelins are not properly modelled when they are thrown.** Looked up: in his hand is a spear with a long bone
  head (`centaur` in `tools/blender/units.py`), in the air flies another thing, a thin plain shaft with a small iron head (`Missiles._shaft_mesh`, the shape
  arrows and bolts share), and the one in his hand never leaves it: the hand is not empty after the throw. Recommendation: the same bone-tipped
  javelin in the hand, in the quivers, in the air and stuck in the ground; the hand empty from the moment it is let go until he has drawn the
  next one from the quiver (the clip `rider_throw` already reaches back for it). Goes well with notes 18 and 19.
- [ ] **25. In a siege, mark the place where one must stand to take the fort: a circle or square on the ground, made as a flag.** Looked up: the place exists and is
  a circle, the yard before the keep (`BattleSim.keep`, position and radius). Attackers of one side who stand in it alone for 10 s
  (`GameData.KEEP_TAKE_TIME`) take the town; one defender in it sets the clock back to 0. Nothing on the field shows it: the player only reads
  it in the help, and in a line of small text at the top once the clock runs. Recommendation: a ring on the ground exactly as wide as the yard with a tall
  flagpole in its middle, in the defender's colour; while attackers hold it alone the defender's flag sinks and theirs rises over the 10 s, and
  the ring fills; when both sides stand in it, it flashes as contested. The flag also on the minimap, and seen from outside the wall.
  Belongs to the town redesign (note 12): plan the square and its flag together.
- [ ] **26. The bridges on the campaign map are wrong.** Picture: `docs/refs/owner/2026-12-23_campaign_bridges_wrong.png`: three bridges side by side where one road crosses,
  two of them lead nowhere, their ends are sunk in the banks, and none lies in line with the road. Looked up: where a road crosses a river, all
  river cells round that point (1.5 cells, sometimes 2.5) are marked as bridge so that an army gets over (`MapGrid._bridge_crossings`), and `MapView._add_bridge` draws one whole bridge for each such cell; it turns the bridge
  square to the river, not along the road, and lays it flat at the water's height, so rising banks swallow its ends; it is two plain boxes
  and a slab. Recommendation: one bridge for each crossing of a road, drawn from bank to bank along the road, its ends on the ground of both banks, a stone or
  timber bridge with an arch or piers; the road and the march line run over the deck, not through it. The cells one may cross can stay as
  they are, so saves still load. Look at pictures of real medieval bridges first.
- [ ] **27. Make siege engines stronger against walls and gates, and give gates and walls fewer hit points** (two messages: "make sieges stronger against
  the walls and gates", then "make gates and walls weaker, having less hit points"). Looked up, one engine against a level 1 town:
  a Ram breaks the gate in about 195 s with the march, a Mangonel a tower in about 120 s and a wall section in about 215 s; two Mangonels against a level 2
  wall with four towers open the first breach only after 631 s, of the 900 s a siege lasts (`docs/decisions.md`). Gate, wall sections and towers share one factor, `GameData.GATE_HP_SCALE`
  (3.75; gate 30000 / 60000, section 6000 / 9000 by wall level). The two changes multiply: double damage and half the hit points would be four times as
  fast. Fewer hit points also let soldiers break a gate faster by hand, so that question is answered by the second message. Careful: in phase 6 a factor
  of 3.5 let the walls hold 4 of 5 against 1.5 times the men and 3 let them hold 0 of 5; troops and gates have changed since, today such an attacker without engines
  or ladders never breaks the gate (small task 4), so there is room, but it can tip suddenly. Recommendation: a third fewer hit points (3.75 to 2.5) and
  half as much damage again for the engines, together about 2.25 times as fast; towers were not named, so their own hit points go up to stay as they
  are. Numbers only in `data/`. Measure 3, 2.75 and 2.5 with `tests/siege_balance.gd`, keep `walls_hold` at 3 of 5 or more, fit the calculated sieges again, and
  do it together with small task 4.
- [ ] **28. The Beasts' regiments refill too, while their army is encamped; and a small icon shows how fast a regiment refills.** Looked up: `Campaign.refill` gives a regiment below full
  25 % of its full size each turn (`CampaignData.REFILL_SHARE`) at the hire price a man, but only in an own town with the building that hires it; the
  Beasts hold no towns, so their regiments never refill, and no document says that this was meant. No icon or number shows the rate on any
  regiment: the 25 % stands only in the help and in the tooltip of the button "Refill: on". Recommendation: the same rule in a camp: the army is
  encamped, the camp has the building (`_hires_in` with the camp's buildings), same share and price, the computer's Beasts too. On the regiment cards of the
  town, the camp and the army panel a small sign with the men it gets next turn (for example "+30"); pointing at it tells the price and the
  turns until it is full; when it gets none, the sign is grey and tells why (no building, siege, no gold, refill off, foreign troop, not encamped). The
  sign and the rule must read one function, so that the number shown is the number that comes. Change the help text with it.
- [ ] **29. Check the balance of the gold cost per unit for every faction.** Not checked yet, only the prices in `data/game_data.gd` were read (gold a man, promotions included): first
  tier Humans 20 to 30, Beasts 12 to 45, Cult 18 to 25, the Dead 3 to 10 plus 1 to 3 bones; second tier for example Spearman 50 (130 hit points, damage 15),
  Bone Spear 15 plus bones (90, 13), Rider 70 (100, 17), Barrow Rider 50 plus bones (110, 18, with armour). The Dead's low gold prices are meant (they
  also pay bones and have a cap on their men), but nobody has measured whether the whole price is fair. To do: fights at equal price, every
  troop against the same few opponents, both sides swapped; a price for a bone in gold; upkeep and regiment size beside it; then a table by faction with
  the troops that are too cheap or too dear, shown to the owner before a price changes. Prices only in `data/`.
- [ ] **30. Raiding by the Beasts: a bigger area round the towns, and the map marks it when a Beasts army is selected.** Looked up: an army may raid within 3 map cells
  of a foe or neutral town, diagonals too (`CampaignData.RAID_REACH`), and eats free there; the map does not show the area. Recommendation: 5 cells instead
  of 3, with a border on the ground round each town that can be raided. Two things to mind: the same number also serves the Cult's converts
  (`own_town_near`) and the supply of a besieger, so raiding needs a number of its own; and towns may lie only 5.5 cells apart, so the areas will
  overlap, and `foe_town_near` takes the first town of the list: it must take the nearest. The computer's Beasts use the same number. Change the help text with it.
- [ ] **31. Proper animations for the victory and defeat screens, not these bland ones.** Picture: `docs/refs/owner/2026-12-23_defeat_screen_too_bland.png` (the end of a campaign: a red bar
  "DEFEAT", one sentence, one button on a dark map). Looked up: three places show it, all plain panels that appear at once: the end of a campaign and the
  result of a battle on the campaign (`game/campaign_scene.gd`), and the end of a battle (`BattleHud.show_result`); only a sound differs. Recommendation: the end of a
  campaign as a full moving scene, victory: the player's banner is raised over a town, soldiers cheer, fires and sparks; defeat: the town burns, the
  banner falls, ash and crows; then the sentence and what was reached (turns, towns, battles won). The end of a battle short, about 3 seconds: the winners cheer on
  the field, a banner with VICTORY or DEFEAT unrolls, then the losses; a click skips it. Look at references first. To ask: one scene for all
  factions with their own banner and soldiers, or a scene of its own for each faction.
  **Music too** (second message: no defeat and probably no victory music in the campaign). True for both: at the end of a campaign (`"over"` in
  `game/campaign_scene.gd`) nothing changes the music, the map's music simply plays on; only the end of a battle has a short sound for each
  (`BattleAudio.victory` / `defeat`). Recommendation: one victory and one defeat track, made with `tools/make_music.sh`, starting with the scene; the
  spectrogram checked before they go in, and the owner listens to them.
- [ ] **32. More pictures for the main menu, like the present street, one for the town of each faction; which one is shown is random at each start of the game.** Looked up: the
  present picture is a street of the Lantern Holds (`tools/blender/menu.py` writes `assets/ui/menu/street.png`, the hanging signs and `places.json`; about 6 minutes to
  draw, 6.5 MB), and `game/main_menu.gd` takes the places of signs and fires from `places.json`, so a second picture needs its own places and little code.
  Recommendation: four pictures of the same kind, the same six choices on signs in the style of each faction: the Lantern Holds the present street;
  the Hollow Host a dead town of crypts and leaning houses in green corpse-light; the Briarhorn Kin a war camp of hide tents, bone and totems, as
  they hold no towns; the Sallow Covenant a street of shrines, ash and pyres. The signs hang at about the same places in all four, so
  that a choice is found at once. The picture is drawn by lot when the game starts and stays until it is closed, also behind the options and the
  other menu screens (`UiTheme.BACKDROP` is fixed to the street today). Repair the gate first (note 20), look at references for each, show the owner a
  draft of each before the full drawing, and let the looks follow the town redesign (note 12, question 4).
- [ ] **33. The legs must be animated properly too** ("we should also properly animate the legs on skeleton"). To do with the weapon clips of notes 18, 19 and 24: a blow
  starts from the feet (step, weight on the front leg, the rear foot stays or follows), and walking and running need knees and feet that meet the ground.
  Looked up: a man has two leg parts with a knee bend (`GameData.PARTS`, a key's `bend`), arms without elbows. Reference: recordings of Total War: Warhammer III (the Empire
  and Norsca), outside the repository in `/mnt/nvme_storage/tw_reference`.
  **Reference done (2026-12-23, evening):** the table weapon by weapon, the causes in our code and the recommended way to build it are in
  `docs/refs/weapon-animation-reference.md`; it covers notes 18, 19, 24 and 33 together.
- [ ] **34. Check all the other animations too, with a level of confidence.** Checked 2026-12-23: the table of all clips is in `docs/refs/weapon-animation-reference.md`
  ("Audit of all our clips"). Worst: crossbows are swung overhead, five lance riders use the lance as a sword, thrusts tear the arm off, walk and run limp.
  The five cheap ones are fixed (2026-12-23: lance riders, crossbow, limp, horse's face plate, horse's walk; the mounts that were modelled in mid-gallop too).
  Open: everything that needs the new weapon part (pole weapons, flail, two-handed weapons, javelin), climbing and the sling.

- [ ] **35. Shots: string, arrow, javelin, stone** (from the page of animations, `tools/anim_page.sh`; asked to be fixed at once). His words, item by item:
  - `shoot`, 1 s: the archer does not use the string of his bow. `rider_shoot` (Centaur Bowman): the same.
  - `crossbow`: the crossbow shows no string.
  - `rider_throw` (Centaur Skirmisher): the javelin should leave the hand.
  - `throw` (Ash Slinger): wrong; look up how a real sling is used.
  - `engine_wind` (Mangonel): the stone still lies in the cup after the throw; it should be gone and then be loaded again.
  Also asked: are these all the animations, or do the other factions have their own? All of them: every faction shares the same skeletons (`rig`).

- [ ] **36. The mages shoot arrows** (2026-12-24). Picture: `docs/refs/owner/2026-12-24_hexers_shoot_arrows.png`: Hexers of the Dead (`shooter`:
  hood, staff with a glowing green head) stand in a line, and feathered arrows fly from them and stick in the ground.
  Seen in the data, not fixed yet: the Hexer's block has `missile = "bolt"`, the crossbow's bolt, so it also gets the crossbow's sound (`loose`) and,
  through `GameData.attack_clip_of`, the `crossbow` clip. It needs a shot of its own in `GameData.MISSILES` (a hex in the staff's green that does not
  stick in the ground), with its own sound and a casting move. The real mages (`cls = "mage"`) have no `missile`. Fits with note 35.

- [ ] **37. Cavalry does not go where it is sent** (2026-12-24). Riders sometimes do not move to, or do not attack, the regiment they were
  ordered at. He suspects the pathfinding, possibly for cavalry only. No picture; not reproduced yet, cause unknown.
- [ ] **38. Cavalry still stands in formation while it attacks** (2026-12-24; note 8 was closed too early). When riders attack, the formation should
  break and all of them fight; now the regiment stands in its ranks and only one rider strikes. Known so far: since note 8 the ranks break only
  once a rider in the ranks is in reach of the regiment the band was sent at (`burst` in `BattleSim._update`, used by `_brawl_target`). To check first:
  attacks without such a target, attacks on another regiment than the one ordered, and attacks without a run-up.
- [ ] **39. Cavalry gets out of a melee more easily, to charge again** (2026-12-24). Riders should disengage without much trouble, ride off and attack again,
  and the new charge should give its bonus damage. Today a charge counts again after a run of `GameData.CHARGE_RUN` (6 m) and `CHARGE_REST` (3 s)
  without a hit; there is no rule of its own for disengaging. To check: what holds riders back when they are ordered out, and that the second charge does get its bonus.

## The owner's answers to the open questions (2026-12-23, evening)

- **Order of work:** small tasks 1 to 5, then the town screen, then the other notes.
- **Town (12):** the town screen first; the siege town after it, with walls on several sides, dense streets and a main square (with the flag of note 25).
  - Town screen: a painted, animated view with bigger details, over the whole screen; a click on a building opens its panel over the picture. Style like the street
    of the main menu, not the ink drawings. What moves: fire, smoke and flags; people and animals; buildings going up behind scaffolding; weather and time of day.
  - Each faction has its own town shape and its own buildings (the Beasts a war camp).
- **Split by type (16):** remove the button, F11 and the help line.
- **Tutorial (21):** two short lessons from the main menu, with the Lantern Holds, text only.
- **Bow or blade (22):** key R, and a button beside the orders.
- **End of a campaign (31):** a victory and a defeat scene of its own for each faction (eight scenes).
- **Owner task 46 F, ladders:** more than two men on a ladder and faster climbing, and the defenders get something against it: they can push ladders off the wall. Needs
  new balancing (with three or four men and no such defence the defender lost every siege).
- **Owner task 46 O, a calculated battle:** the loser keeps 50 % of his men, not 75 % (`CampaignData.AUTO_ROUT_KEEP`).
