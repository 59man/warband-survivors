# Open owner notes

What the owner asked for and is not built yet, in his numbering (notes of 2026-12-23 and 2026-12-24). A new note gets the next number (42), with
what was looked up about it. When a note is built, its entry and its picture in `docs/refs/` are deleted and its numbers go to `docs/decisions.md`; the notes built
so far are in git: `git show 08fc173:docs/plans/owner-notes-2026-12-23.md`.

## His answers (2026-12-23, evening)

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

Added 2026-12-24 ("do every note, in order"):

- **Siege town (12):** walls all round and several gates, 1 in a village, 2 in a town, 3 in a city. The attacker can split up and attack several sides
  at once. The computer has to learn it, attacking and defending; new balancing.
- **Pictures** (town screens, main menus, end scenes): no waiting for his OK on drafts. Build them all, he looks at the end.
- **Prices (29):** correct what is clearly wrong and show him a table of old and new prices; close calls stay.
- **GitHub:** one push of `main` when all notes are done, not before.

## Notes

- [ ] **12. Redesign the town** (asked again; first noted 2026-12-22 in `phase-10-design.md` "4b", and on 2026-12-18 for the
  town screen's graphics in `phase-9-owner-answers.md`). Part 4b dressed the siege towns; the town itself was not redesigned.
  **Ask him the clarification questions first, before any plan** (owner, 2026-12-23).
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
- [ ] **20. The gate on the start screen (main menu) does not make sense.** Picture: `docs/refs/2026-12-23_menu_gate_grille_makes_no_sense.png`, the raised
  iron grille. Looked up (`gate()` in `tools/blender/menu.py`): it is one row of thin bars with a single crossbar, hung in the open middle of
  the gateway; there is no slot in the stone it was drawn up into, no groove at the sides that would guide it, its ends stop short of the
  walls, and the gateway is a square hole without an arch or a beam that would carry the wall above. Recommendation: an arched gateway of
  cut stones with depth, side grooves, and a heavy grille of wood and iron (several crossbars, thick points) whose lower end shows out of a slot
  under the arch; the two wooden gate leaves stand open against the walls. Look at castle gates in fantasy paintings and other games first, no photographs.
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
- [ ] **26. The bridges on the campaign map are wrong.** Picture: `docs/refs/2026-12-23_campaign_bridges_wrong.png`: three bridges side by side where one road crosses,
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
- [ ] **31. Proper animations for the victory and defeat screens, not these bland ones.** Picture: `docs/refs/2026-12-23_defeat_screen_too_bland.png` (the end of a campaign: a red bar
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
- [ ] **40. The crossbowman must reach into his case of bolts and put the bolt into the crossbow** (owner, 2026-12-24). Looked up: the bolt case is modelled on his hip
  (`quiver` in `crossbowman`, `tools/blender/units.py`), but in the clip `crossbow` (`GameData.ANIM`) the hand only swings past it (`arm_l`, about 0.58 to 0.86 of the clip)
  and the bolt appears by itself near the weapon. Recommendation: the hand goes to the mouth of the case, takes hold of a bolt, lifts it out,
  lays it in the groove, and only then the crossbow comes up; the bolt is seen in the hand all the way. The same for the Bone Crossbow and the third troop with this clip.
- [ ] **41. Archers and centaurs still reach wrongly into their quivers: the hand reaches horizontally, which makes no sense** (owner, 2026-12-24). Looked up: foot archers and riders share
  one set of keys (`BOW_LOOSE`), though their quivers do not stand alike: on the back with the arrows over the right shoulder, or on the
  centaur's flanks with the points up. Recommendation: a quiver on the back is reached over the shoulder with the elbow up, the hand comes down on the arrows and draws them
  up and out along the quiver, then forward to the string; a quiver on the flank is reached downwards and the javelin or arrow drawn upwards. The hand's path follows
  the direction of the quiver of each model, not one path for all.
- [ ] **42. The Zealot must carry a proper axe, not the strange cleaver; it has to look like a weapon** (owner, 2026-12-24). Looked up: `zealot(m)` in `tools/blender/units.py`
  builds a short haft that ends inside a broad blade. Recommendation: a one-handed war axe with a clear haft, an iron head with a curved, flared cutting edge
  and a visible eye where the haft goes through. The Cult's warleader carries the same kind of cleaver, only larger: give that model an axe to match. Done with the weapon work (18 and the others),
  new unit pictures for the cards included.
- [ ] **43. The archer's sword must be pinned to his belt, not to his leg** (owner, 2026-12-24). Looked up: one function, `side_arm` in `tools/blender/units.py`, hangs the
  short sword or axe of nearly every shooter at the hip point (.24, .02, .82), so it sits low against the thigh. Recommendation: hang it from the belt at the waist, in a scabbard or
  belt loop that touches the belt, leaning back, for every troop that uses this function; it stays with the body and does not swing with the leg. Done with 18 and the others.
- [ ] **44. The War-Hound's spikes are not placed properly on its body: they float in the air** (owner, 2026-12-24). Recommendation: root every spike in the back it stands on, following the
  height of the body or the war-coat at that place; check the Ghoul Hound's spine the same way, and every model with loose parts with `tools/blender/check_parts.py`. Done with the other model work (18, 42, 43).
- [ ] **45. The Ghouls (the Dead's swarm) must hold their axe properly; now it looks as if it slips out of the hand** (owner, 2026-12-24). Looked up: `ghoul(m)` in `tools/blender/units.py`
  stands a thin upright hatchet on a small box of a hand, while all three claws point forward past the haft instead of closing round it, and the strike clip is `claw`, made for an
  empty hand. Recommendation: a closed fist round the haft, thumb and claws wrapped over it, the haft thicker and gripped above its end, the axe following the forearm; the left hand keeps its open
  claws. The strike becomes a chop with that axe. Done with 18, 42, 43.
- [ ] **46. The Ash Slinger's axe is not on his body or belt: it floats in the air next to the belt** (owner, 2026-12-24). Looked up: the same cause as note 43, `side_arm` in
  `tools/blender/units.py` hangs every shooter's second weapon at one fixed point, whatever the width of his belt. Recommendation: hang it from the belt of each model, touching it, with a loop; check all
  troops that use the function with `tools/blender/check_parts.py` and by eye from the side and the back.
- [ ] **47. The Sky Reader's antlers are not placed properly on his head, and he has two sets of them** (owner, 2026-12-24, two messages). Looked up: `beast_head` already gives him a
  small pair of horns, and `sky_reader(m)` in `tools/blender/units.py` adds tall antlers on top whose roots stand beside the skull. Recommendation: one pair only, the tall antlers, rooted in the
  top of the skull; new picture for his card. Check the other horned models for the same mistake.
- [ ] **48. The Rock Thrower's horns must come straight out of his head and not be in the way of the stone he throws** (owner, 2026-12-24). Looked up: `rock_thrower(m)` in
  `tools/blender/units.py` gives him horns that curl 0.4 m out and forward, into the path of the throwing arm. Recommendation: horns rooted in the skull that sweep straight back; check the whole throw frame by frame.
- [ ] **49. The Ranger has a strange block sticking out of his neck: look at it and change it** (owner, 2026-12-24). Looked up: it is meant as a scarf over the mouth, a four-sided wedge that
  juts forward from the throat (`ranger(m)` in `tools/blender/units.py`). Recommendation: a scarf wound close round the neck.
- [ ] **50. The soldiers at the ram hold a part that is not connected to the ram** (owner, 2026-12-24). Looked up: the push bar behind the ram hangs 0.3 m above the frame, on the Humans' Ram and
  the Cult's Martyr Ram alike (`ram(m)`, `martyr_ram(m)` in `tools/blender/units.py`). Recommendation: two braced uprights that join the bar to the skids.
- [ ] **51. The Pyre Marshal's axe must be properly remodelled too, and his flag replaced by a shield or a second weapon** (owner, 2026-12-24). `pyre_marshal(m)` in `tools/blender/units.py`.
  Recommendation: the same proper axe as the Zealot's (note 42), larger, and a shield in the Cult's colours in the other hand; new picture for his card.
- [ ] **52. The Penitent Crossbowman's axe floats beside his belt** (owner, 2026-12-24). The same fault as notes 43 and 46, fixed with them on the branch `town-screen` (`side_arm` hangs the weapon in a loop on
  the belt for every shooter); to be seen in the game after the merge.
- [ ] **53. The Outrider's cape is modelled strangely** (owner, 2026-12-24). `outrider(m)` in `tools/blender/units.py`; the loose-part check also finds a group of 8 parts 0.04 m off the body there.
  Recommendation: a cape that starts on the shoulders and falls over the horse's back; look at it from the side and from behind.
- [ ] **54. The Gorehorn's weapon must be updated too** (owner, 2026-12-24). Looked up: a short two-handed axe with a flat bone blade, built by hand in `tools/blender/units.py`. Recommendation: rebuild it in
  the manner of the new `war_axe` (note 42): a real head round the haft, two-handed size, bone and horn instead of iron so that it stays the Beasts' own; new picture for his card.
- [ ] **55. The Brute: remove the part below his hand** (owner, 2026-12-24; he called it "task_brute_8", a name that is nowhere in the project). Looked up: below his left hand hangs a loose piece of bone, the
  "trophy jaw on the belt" in `brute(m)` (`tools/blender/units.py`); the loose-part check finds exactly that piece in the air. Recommendation: delete it, new picture for his card.
- [ ] **56. The Brood Chief's antlers float in the air: set them directly on his head** (owner, 2026-12-24). Looked up: `brood_chief(m)` takes his horns from `beast_head` (`horns=(.20, .18, .24)`), whose roots stand at the
  edge of the skull. Recommendation: root the horns inside the skull in `beast_head` itself, so that every horned beast is right at once; look at all of them afterwards (see 47 and 48).
- [ ] **57. The Bramblehide's antlers float as well** (owner, 2026-12-24: "bramblehide same", right after note 56). Looked up: `bramblehide(m)` uses the same `beast_head`, and the loose-part check finds two pieces
  of 0.18 m in the air beside his shoulders and two of 0.20 m at his back (thorns). Recommendation: with 56; root those thorns in the bark armour too.
- [ ] **58. The Archer's model `archer_v2_ss` has three hands; check whether that comes from the weapon switching** (owner, 2026-12-24). Looked up: every shooter's model holds two sets of arms, one with the bow and one with
  the sword or axe (`Model.gear`), and the game's shader folds away the set not in use, so a model viewer shows both. To check: in the game itself, in both states and on the cards, that no
  hand is left over, for all shooters and their variants.
- [ ] **59. The new town pictures have the same kind of faults as the main menu: things that make no sense as a real place** (owner, 2026-12-24, on `docs/refs/2026-12-24_town_screen_humans_day.jpg`). Looked up, seen in the
  enlarged picture: the spear rack stands in front of the archery range's door; the market hall's little tower is a plain orange block on the front slope of the roof; the roofs on the left are pushed into each other; the
  paved roads end in the grass and reach hardly any door; there is a town wall only at the back; the windmill's sail reaches over the barn's roof; torches burn by day. No script checks a whole town, only single models
  (`tools/blender/check_parts.py`). Recommendation: check the scene itself before drawing it (nothing floats, no building inside another, every door free and on a road, roads lead somewhere), then view every building
  enlarged and from above; do it for all four towns, and use the same check for the main menus and end scenes (20, 31, 32).

- [ ] **60. Check every asset made in Blender again, with the new skills and the MCP server** (owner, 2026-12-24). Looked up: made in Blender are the troops, heroes and mages with their variants (`units.py`), the city kit
  with walls, towers and engines (`city.py`), the building pictures (`buildings.py`), the four towns (`town_*.py`), the townsfolk (`folk.py`) and the main menu (`menu.py`). Recommendation: every asset through the checks of
  the skill pack and our own list of mistakes, each one viewed enlarged from all sides, faults corrected in the scripts, and one table for the owner with what was found and changed.
- [ ] **61. A skill like the one for Blender, for the mistakes on the campaign map and the battle map; first mistake: a road can come out as several road tiles next to each other** (owner, 2026-12-24). Looked up: no skill and no
  test looks at the shape of a road; the tests only check that it connects. Roads are cells, laid link by link in `campaign/map_grid.gd` (`_roads`). Likely cause, read in the code and not tested: `_settle_roads` marks further
  cells as road when a cheaper way appears and never takes the old ones away, so two ways can lie side by side. Recommendation: (1) a project skill `map-check` built like `blender-asset-check`: order of work, one command
  that makes many maps of every size and battlefields of every ground and counts the faults, pictures to look at, and the list of his corrections, a new one added at once; (2) first line of the list: a road is one cell
  wide, roads meet only at a junction, a town or a bridge; (3) the road fault corrected in `map_grid.gd`, faults counted before and after over many seeds.
- [ ] **62. Keys and buttons to select many at once, like Ctrl + A for all units** (owner, 2026-12-24, on the battle). Looked up: no key or button selects the whole army (`game/controls.gd`); there are only the nine
  groups, the box and the cards. A alone moves the camera left, so Ctrl + A must not move it. Recommendation, as in Total War: Ctrl + A all regiments, and one for each kind (infantry, shooters, cavalry), each with a small
  icon button beside the orders; the kinds from the data, Shift adds to the selection; in the key settings, the help and the battle lesson. To decide when it is built: whether "all" takes the Captain and engines too
  (recommended: yes), and the keys of the kinds.
- [ ] **63. A click on the Captain's portrait in a battle moves the camera to him** (owner, 2026-12-24, "if it was not already done"; asked before as note 17). Looked up: half done on `town-screen`, not on `main` yet: one click
  selects him, only a second click brings the camera. He asked twice for the click itself. Recommendation: one click selects him and brings the camera, the zoom stays; Shift + click only adds him to the selection. Change
  `Battle.select_captain`, its test in `tests/test_groups.gd`, the help line and the note 17 entry in `docs/decisions.md`.
- [ ] **64. A button Clear in the quick battle** (owner, 2026-12-24: "button clear in quick battle"). Taken to mean: in the army builder, empty an army with one click. Looked up: each side has a button Random
  (`game/army_builder.gd`), troops are sold only one regiment at a time with the minus or a right click. Recommendation: a button Clear beside Random for each side; it takes away the troops and the hero of that side and
  gives the gold back, faction and ground stay, and it asks first like Random does when the army is not empty (`_ask_wipe`).
- [ ] **65. "Charge attack bonus damage"** (owner, 2026-12-24, these words only; ask him what he means before building). Looked up: the rule exists. A melee troop that has run 6 m (`CHARGE_RUN`) and hit nothing for 3 s hits harder with
  its first blow, by its own `charge` number in `GameData.UNITS` (1.2 to 3.3); riders add an impact on top (`IMPACT_DMG`), braced spears, woods, marsh and fords take it away. The stat panel
  already has a line "Charge x..." (`ui/unit_stats.gd`), but that number is not what a man really does: the first hit is 1 + (charge - 1) x `BATTLE_PACE` times his damage. Possible meanings: (a) show the real extra damage as a
  number, "+N on the first hit"; (b) make it stronger or give it to more troops; (c) show it in the battle when it lands. Recommendation: (a), as the owner likes numbers with symbols.
  **His answers, 2026-12-25:** all three: show the real number ("+34 on the first hit"), show in the battle when a charge lands (mark, dust, a heavy sound), and make charges a little stronger, about 15 %.
- [ ] **66. Regiments with a formation switched on want to stay in it always, also while they fight other units** (owner, 2026-12-24, seen while playing `main`). Looked up: built so on purpose (`docs/decisions.md`, 2026-12-22): the men
  of a line or a loose block break out at contact and fight man against man, but shield wall, hollow square, ring and wedge keep their slots (`holds_ranks` in `GameData.SHAPES`, `BattleSim._rank_target`), so only the front
  rank strikes and the rest stand behind it, also when the regiment itself was sent to attack. Recommendation: the shape counts while the regiment holds or walks; when it attacks or charges, its men break out at contact like a
  line, and it forms up again when the foe is gone and it is told to hold. A shield wall, square or ring that holds its place and is attacked keeps its ranks, that is what it is for. Look first in the game whether an attack order
  shows a second fault (men walking back to their slots in the middle of the fight). Measure the shapes' battles before and after.
  **Added by him the same day, with a picture** (`docs/refs/2026-12-24_ranks_stand_idle_in_melee.jpg`): during a battle the men stay inside the formation and only part of them fight. In the picture whole blocks of
  both sides stand in neat ranks a few metres behind the melee, spaced like an ordinary line, not a shield wall. So the fault is not only the four shapes above. Likely cause, read in the code and not yet measured: a man of
  a line leaves his place only for a foe within 6 m of that place (`MELEE_ENGAGE_R`, `BattleSim._brawl_target`), so the rear ranks and the files beside the fight have nobody and stand still. The measurement of 2026-12-23 said
  over 90 % fight; find out why his battle differs (regiment size, width, a fight at one corner). Only raising the number is no way: at 9 m the blocks walked through each other. Recommendation: once a regiment is in
  a melee, every man without a foe comes up, into the gaps and round the sides of the fight, until all have one or no room is left; the ranks form again afterwards. Test: his case rebuilt, the share of men fighting before and after.
- [ ] **67. With the right button on the battlefield he only sees a line; he also wants to see the shape of the formation as it will stand there, like in Total War: Warhammer** (owner, 2026-12-24). Looked up: a right drag draws the line, a
  row of dots for the front rank only and an arrow for each regiment (`Battle.drag_blocks`, `BattleView._blocks_node`): no depth, no other shape than a row, nothing at all while deploying, and a plain right click shows
  nothing before the order. Recommendation: one mark on the ground for every man at the place he will take, in the regiment's own formation (line, wall, square, ring, wedge) and at its real depth, from the same
  computation the order uses (`Formations`), so that the picture and the result cannot differ; for the drag, while deploying, and while the button is held on a plain click; the marks fade out once the men stand there.
- [ ] **68. The hills must be part of the land, and the battlefields more varied, with proper slopes** (owner, 2026-12-24). Looked up: the simulation is flat; a hill is one patch of ground (`GameData.TERRAIN.hill`) with the same effect
  all over it, and the view lays a separate mound mesh on a flat plane there (`BattleView._hill_height`, `_dome_point`), so it looks set on top. The rules know only on or off a hill (15 % slower, 30 % more range, 25 % more damage to anyone below), not the way up or down. Recommendation: one height map for
  the whole battlefield, made from the seed and the campaign cell's ground (rolling land, ridges, valleys, a slope on one side), one terrain mesh as on the campaign map, and everything drawn stands on it. Rules read the
  slope from the same map: slower uphill, faster and a stronger charge downhill, arrows further from above, the hill's present numbers as the guide. Positions stay flat 2D (design rule), only a height is looked up. This is a big
  piece: its own design and plan first, with the computer's choice of ground, sieges, rivers and the balance; belongs together with note 61. To ask him: only the look first, or the look and the rules for slopes at once
  (recommended: both, in that order).
- [ ] **69. More units for the Briarhorn Kin and the Sallow Covenant; they have fewer than the Humans and the Hollow Host** (owner, 2026-12-24). Looked up (`GameData.UNITS`, without heroes): Humans 16, Hollow Host 16, Covenant 14 (with the
  ash fiend and the bound horror), Briarhorn Kin 11. The Kin have no third rank on foot, one engine and no foot shooters but the rock thrower; the Covenant have no third rank of shooters and one engine. Recommendation: bring
  both to about 16 with kinds of their own, never copies of the Humans' tree: the Kin stay without mages, the Covenant without cavalry (his rule). First a list of proposed units with their role for him to choose from, then models
  (skill `blender-asset-check`), animations, cards, prices (with note 29) and a balance measurement.
  **His answers, 2026-12-25:** the Kin get a Horned Axe-lord (third rank on foot, two-handed axe, breaks shield walls), Thorn Thrower (foot shooter, short range, heavy javelins), Boar Rider pack (boars without riders, strong
  charge, weak afterwards), Tusk Ram beast (second engine, breaks gates) and one more foot unit of our choice. The Covenant get an Ash Arbalest (third-rank shooter, burning bolts), Ember Censer (second engine, burning
  coals over walls), Chained Penitents (cannot flee) and two sea-horror units with tentacles, "Cthulhu-like" (our own beings and names). Some of the cultists should look as if they slowly change into strange creatures.
- [ ] **70. Better graphics and more detail on the battle map and the campaign map, and the two should look alike** (owner, 2026-12-25). Looked up on `main`: the two share almost nothing. The battle has a pale warm sun, shadows and
  filmic tone mapping; the map a cold blue sun, no shadows (`sun.shadow_enabled = false` in `view/map_view.gd`, a limit from the integrated GPU that is gone) and no tone mapping. The ground colours differ (`view/ground.gdshader`
  brown mud and olive grass, `view/map_terrain.gdshader` brighter green) and the map's trees are plain cones. A battle takes only the ground type, river yes or no and the weather from the map, never a road, a town near by or
  the slope. Steps, in this order: (1) one look: the same sun, tone mapping, ground colours and tree shapes on both, shadows on the map, soft contact shadows (SSAO; Godot's docs list it for the present renderer, not tried
  here); (2) more detail: thicker grass in clumps, pebbles and worn ground in battle; mixed forests, rocks on hills, fields round towns and a softer edge on the map; (3) the battlefield matches its place on the map: its road,
  a town or hills on the horizon, the same kind of forest; (4) perhaps the Forward+ renderer: both scenes draw with it on the RX 9060 XT, but all lights need setting again and the frame rate is not measured. No photo
  textures (`docs/design.md`: low-poly, readable from above). Step 1 can go before note 68; the battlefield's ground in steps 2 and 3 comes after 68, which replaces that ground. Build after the notes round is merged, its
  branches change both view files. Start step 1 with before and after pictures for him. Skills for it: `godot-3d-essentials`, `godot-shaders`.
- [ ] **71. New faction: a cannibal people from the depths of the jungle** (owner, 2026-12-25). His words: they ride spiders, and have jungle creatures, fantastic and mysterious, "like big snakes or snake hybrids", Amazon-like.
  Looked up: a faction is a block in `GameData.FACTIONS` with its troops in `UNITS`, four heroes, `recruits` for the four recruit buildings, a town look (`town_style`), two rival names, `CampaignData.HOME` / `START` / `AI`, a menu
  picture and victory and defeat scenes. The rigs of `GameData.GAITS` are man, rider, beast, giant and engine: a spider (eight legs) and a snake each need a new rig and new clips. An invented people, not a real one (`docs/design.md`, setting).
  **His answers, 2026-12-25:** the people are mostly snake hybrids. Being cannibals does three things: they heal in battle by eating the fallen (needs note 74), captives are their food on the campaign map, and they cause fear.
  To settle in the design: how their fear differs from the Hollow Host's (`fear` in a unit block).
  Bodies are mixed: common troops and spider riders have legs, with a snake head, scales and a tail (the present animations fit); elites and heroes have a snake's lower body instead of legs (new rig). They live in real towns that look
  like Mayan pyramids. Creatures besides the spider riders: a giant snake, poison spitters, big hunting cats; big gorillas are possible too.
- [ ] **72. New faction: Spanish conquistadors with steam, about 17th century** (owner, 2026-12-25). His words: guns, muskets, pistols, carbines, big cannons and the ribauldequin (a cart with many small barrels side by side);
  **the ribauldequin is what he wants most.** Looked up: no troop has gunpowder today; shooters are bows, crossbows and slings, engines are the Mangonel, Bone Catapult and Rock Thrower. New: straight shots with smoke and noise,
  reloading in ranks, a cart that fires a whole volley. The same list of parts as note 71. Our own names and signs, no real crown or order.
  **His answer, 2026-12-25:** the ribauldequin is a mix of the war wagon and the volley cart: it drives by itself on steam, then shoots all its barrels at once.
  Steam is for the machines only (ribauldequin, big cannons, a few engines); the men look like the 17th century. Weak sides: slow reload; machines need coal; rain raises the chance of a misfire and slows the reload, but not by much.
  Volley fire by ranks: the first rank shoots and crouches, then the second shoots over it, and so on. Pistols and small carbines reload faster, but are less accurate and reach less far.
  No priests and no magic: engineers only (repair of machines, faster reload, grenades). Coal comes from a mine built in their own towns, with levels.
  **Order (his choice, 2026-12-25), after the notes round:** 72 first, then the land and the graphics (73, 68, 70), then 74, then 71.
  **Name (his choice, 2026-12-25): The Sun-Forged Crown.** Sign: a burning sun.
- [ ] **73. More varied land on the generated campaign map: deep forest, jungle (a new kind), mountains, plains; a map need not have all of them** (owner, 2026-12-25). Looked up: the land kinds are plain, hills, forest, marsh, road and ford
  (`CampaignData.MAP_TERRAIN`), laid from noise over the whole map (`campaign/map_grid.gd`), so every map looks like the same mix. New: large areas drawn by lot per map, with jungle, deep forest and mountains as kinds of their own,
  and a battle ground for each (`CampaignData.GROUND`). Belongs with notes 68 and 70. Before 71, whose people live in the jungle.
  **His answers, 2026-12-25:** mountains block the way (armies go through passes); jungle is slow and hides armies; each kind has its own battlefield; a map may be mixed or have one main kind of land, drawn at random.
- [ ] **74. Dead bodies stay on the battlefield** (owner, 2026-12-25). Looked up: a fallen man tips over and sinks into the ground within 1 s (`DEATH_TIME`, `DEATH_SINK` in `view/unit_renderer.gd`), and the simulation keeps no place
  for him. For note 71 the simulation must know where bodies lie and how much is left to eat. To measure first: up to 3000 bodies drawn at once. Before 71.
- [ ] **75. Skeleton animation for animals: snakes and spiders, and the mounts and beasts there are now** (owner, 2026-12-25: "for the beast ones also, probably for Briarhorn Kin and horses"). Looked up: every unit is moved as stiff parts by the
  vertex shader (`GameData.ANIM`, `view/unit_anim.gdshaderinc`); a horse's leg has one joint below the hip, its back and neck do not bend. Four-legged today: horses of the riders (Squire, Rider, Outrider, Knight, Barrow Rider, Doom Rider),
  the beasts (Charger, Ghoul Hound, War Hound) and the centaurs of the Kin with the Brood Chief. The Kin on two legs (Brute, Gorehorn, Bramblehide, Horn Caller) and the men stay with stiff parts; the giants (Colossus,
  Rock Thrower, Bound Horror) only if the test is good. Way: bones in Blender, their positions baked into a texture, still one MultiMesh per look; no `Skeleton3D` per unit. **Test before anything is rebuilt:** one horse and one giant
  snake, each with stiff parts (the snake as a wave in the shader) and with baked bones, 300 of them on the field; frame rate and pictures, then he chooses. Before 71. The rider on a horse and armour on the horse must follow its back.
- [ ] **76. The new campaign screen: a properly drawn map, and a proper place to pick your faction** (owner, 2026-12-25). His words: the map "should be drawn, not how it is created today"; picking a faction should tell about the faction, its
  advantages and disadvantages and its playstyle. Looked up: `ui/map_preview.gd` draws only rivers, dashed roads, small rings for towns and a coloured disc for each home on plain paper, no land at all. A faction is one button,
  "The Lantern Holds: Person", that steps through Person / Computer / Absent, with a hero button beside it; nothing says what a faction is like (`game/new_campaign.gd`). Recommendation: (1) the map as an old hand-drawn one: woods,
  hills, marshes and later the kinds of note 73 as small ink drawings at their true places on the generated map, towns as little houses, homes with the faction's banner; (2) a picture card for each faction; the chosen one opens a panel with a
  picture, a few lines of story, strong and weak sides, playstyle, its special troops and its heroes to choose from; who plays the others stays a small setting. Room for six factions (notes 71, 72). Strong and weak sides
  must be true to the rules and numbers in `data/`. Show him a picture of the layout before building.
- [ ] **77. The skulls look funny and odd; they should be more realistic, grimmer and more detailed** (owner, 2026-12-25, after looking at the pictures of the finished towns). Looked up: three simple shapes make them all: `skull` in
  `tools/blender/town_kit.py` (the towns of the Dead, the menu's boards and posts), `beast_skull` in `tools/blender/town_beasts.py` (the Kin's camp and its menu picture) and `skull` in `tools/blender/city.py` (a cube, on the walls and
  buildings in battle). Correcting these three corrects every place. Then draw the towns of the Dead and the Kin and the menu pictures with skulls again.
- [ ] **78. Repair the music** (owner, 2026-12-25: later, only noted). **Installed the same day:** the project skills `game-music` (how to order, several takes, how to judge) and `acestep-songwriting` (ACE-Step's own guide), the listening
  check `tools/listen_music.py`, and the MCP server `audio-analyzer`; `tools/make_music.sh` now makes four takes and keeps the best. **Left to do:** 19 of the 27 tracks sound too little like medieval or orchestral music by that check (`fits` under
  0.70 of 1.00), worst the Beasts' tracks, `battle_music_2`, `campaign_music_dead`, `victory_music`. Two were remade as a trial, neither good enough yet: `battle_music` 0.69 (before 0.61), `battle_music_2` 0.68 (before 0.15) with four gaps;
  they lie in `build/music` of the worktree `select`, not in the game. The check cannot judge drums alone or choirs, so the owner's ears decide. First thing to try: more takes, and orders with fewer drums; old orders are lists of words, which
  gave 0.00 in the test.
- [ ] **79. The Rock Thrower's lower row of spikes on the back sits wrong** (owner, 2026-12-26: "incorrectly placed, the second row, the lower ones"). Looked up: `rock_thrower` in `tools/blender/units.py`, the `thorns`
  line: both rows (heights 1.18 and 1.40 m) start at the same depth, 0.16 m behind the middle, though the back is not equally deep at both heights. Likely cause, not yet looked at in a picture. Look at the other troops with rows of thorns too.
- [ ] **80. The Musketeer has an arrow under his musket** (owner, 2026-12-26, seen in `musketeer.glb`). Looked up: it is his ramrod, built with `spare()` in `tools/blender/units.py`, which makes an arrow with a steel
  head and feathers. The game hides it except while he loads, but there it is an arrow too. Corrected on the branch `sun-forged-crown` while the Musketeer is built (note 72, step 3).
- [ ] **81. A belt across the Musketeer's chest is there only in front, not on the back** (owner, 2026-12-26). Looked up: the bandolier with the powder charges in `musketeer` (`tools/blender/units.py`) was built on the chest
  only; the sash goes all the way round. Corrected on the branch `sun-forged-crown` with note 80. The other troops' straps across the chest are looked at too.
- [ ] **82. The unit models sorted into folders by faction** (owner, 2026-12-26: easier to search and to look through the models). His sentence was garbled ("please not to split the asset models of units by factions
  for on main"); read as "please note: split them", on `main`. Looked up: 254 `.glb` files lie side by side in `assets/models/`, each troop twice or more (`<key>.glb` to look at, `<key>_ss.glb` and its variants `_v1`, `_v2` for the game);
  only `city/` has a folder. The path is written out in about 25 places (`view/unit_renderer.gd`, `view/map_view.gd`, the tools and the tests), so first one function `GameData.model_path(key)`, then the move with `git mv` together
  with the `.import` files; `units.py`, `tools/build_units.sh` and `tools/view_model.sh` must write and find the same folders. Models that several factions share go into a folder `shared`. Best done after the Crown is merged, or its new models clash with the move.
