# Plan: all open notes (started 2026-12-24)

What each note asks for and what was looked up: `docs/notes.md`. This is only the order and the state. Each step ends merged on `main`
with its focused tests passing; one full self-check for each part, and one at the very end before the push to GitHub.

The notes go in his order, with two moved to the end because they depend on the others: the tutorial (21) teaches the final controls, and
prices (29) are measured once no other note changes how troops fight.

Notes he sends while the round runs are queued in the part they belong to and built when their turn comes (owner, 2026-12-24). A tick means
built on the branch `town-screen`; the merge to `main` follows the self-check of the part.

## Part 1: the town

- [x] 12a. Town screen: a painted, moving picture over the whole screen for each faction (the Beasts: a war camp), click a building to open its panel.
- [x] 12b. Siege town: walls all round, 1 / 2 / 3 gates, dense streets, main square. Navigation, wall orders, ladders and engines on any side.
  Owner, 2026-12-24: check that pathing works with walls on all sides; the siege map must be more square and larger, so that all units fit and do not crowd into the town.
- [x] 25. The square's ring and flag, on the field and on the minimap.
- [ ] 12c. The computer attacks and defends several sides.
- [ ] F. Three men on a ladder, faster climbing, defenders on the wall push ladders off by themselves.
- [ ] 27. Engines stronger, gates and walls weaker; `gate_time` target. Measured after 12b, 12c and F, because all four move the same balance.
- [ ] O. A beaten army keeps 50 % after a calculated battle; calculated sieges fitted again.

## Part 2: the battle

- [x] 16. "Split by type" removed.
- [x] 17. Click on the Captain's portrait selects him, double click brings the camera.
- [x] 42, 43, 46. The Zealot's axe, the side arms on the belt.
- [x] 18, 19, 24, 40, 41, 45. The weapon as a part of its own, both hands on it, quivers and bolt cases reached properly.
- [x] 33, 34. The weapon as a part of its own, both hands on it, clips by weapon, legs, climbing (`docs/refs/weapon-animation-reference.md`).
- [x] 44. The War-Hound's spikes on its body, not in the air.
- [x] 47. The Sky Reader: one pair of antlers, rooted in his head.
- [x] 48. The Rock Thrower's horns out of the way of his stone.
- [x] 49. The Ranger's scarf round his neck, no block.
- [x] 50. The rams' push bar joined to the frame.
- [x] 51. The Pyre Marshal: a proper axe, a shield instead of the flag.
- [x] 52. The Penitent Crossbowman's axe on his belt.
- [x] 53. The Outrider's cape.
- [x] 54. The Gorehorn's axe.
- [x] 55. The Brute's loose bone below the hand removed.
- [x] 56. The Brood Chief's antlers on his head; all horned beasts checked.
- [x] 57. The Bramblehide's antlers and thorns, with 56.
- [x] 58. Shooters: no third hand in the game, in both weapon states and on the cards.
- [x] 22. Bow or blade: key R and a button; the computer uses it too.
- [x] 23. Signs of their own shape for wavering and routing, on flags and cards.
- [ ] 62. Ctrl + A selects all regiments, more keys and icon buttons for each kind of troop.
- [ ] 63. One click on the Captain's portrait selects him and brings the camera (17 did it with the second click).
- [ ] 64. A button Clear beside Random in the quick battle's army builder, for each side.
- [ ] 65. The charge's bonus damage; asked what he means (show it on the cards, make it stronger, or show it when it lands).
- [ ] 66. In a melee the whole regiment fights: idle men of a line come up too, and a regiment in a formation breaks out when it attacks; only one that holds its place in a formation keeps its ranks.
- [ ] 67. The right button shows every man's place in the formation as it will stand, not only a line.
- [ ] 68. One height map for the battlefield: hills as part of the land, varied fields, slopes with rules. Big: its own design and plan first.
- [ ] 69. More units for the Briarhorn Kin (11) and the Covenant (14), about 16 like the other two; first a list for him to choose from.

## Part 3: the campaign

- [x] 26. One bridge for each road crossing, along the road, bank to bank.
- [x] 28. The Beasts refill in camp; a sign on each card with the men it gets next turn.
- [x] 30. Raiding reach 5 cells with its own number, the area shown on the map, nearest town counts.
- [ ] 61. A skill `map-check` for the faults of the campaign map and the battle map, with a command that counts them over many maps; first fault: roads several cells wide. (Roads fixed and counted on `notes-mapcheck`; the skill and the battle map part are open.)

## Part 4: pictures

- [x] 59. A check of whole scenes, then the four town pictures corrected. Built 2026-12-24, pictures in `docs/refs/2026-12-24_town_screen_*.jpg`. First in this part, because 20, 32 and 31 use the same check.
- [x] 60 (built 2026-12-24, table `docs/refs/2026-12-24_asset_check.md` on `town-screen`). Every asset made in Blender checked again with the skill pack, the MCP server and our own list of mistakes; faults corrected, a table for the owner. After 59, with the same check.
- [x] 20. The menu's gate.
- [x] 32. A main menu picture for each faction, one drawn by lot at each start.
- [ ] 31. Victory and defeat: eight scenes, two music tracks, a short ending on the battlefield.
- [ ] 70. The battle map and the campaign map look alike and get more detail. After the merge of this round; step 1 (one look) first, with before and after pictures for him; the battlefield's ground after 68.
- [ ] 76. The new campaign screen: a hand-drawn map with its land, and faction cards with story, strong and weak sides, playstyle and heroes. A picture of the layout for him first.
- [ ] 77. Realistic, grim, detailed skulls (three shared shapes in `tools/blender/`), then the pictures that show them drawn again.
- [x] 78, first half. Skills `game-music` and `acestep-songwriting`, the listening check and the MCP server `audio-analyzer` are installed. Remaking the tracks is put off by the owner (`docs/notes.md`).

## Part 5: last

- [ ] 29. Prices measured at equal cost; clear cases corrected; table for the owner.
- [ ] 21. Two playable lessons, battle and campaign.
- [ ] Full self-check, handoff, push to GitHub (his OK given for this one push).
- [ ] 79. The Rock Thrower's lower row of back spikes grows out of the back where it should; the other troops with rows of thorns checked too.
- [ ] 82. Unit models in folders by faction (`assets/models/<faction>/`), one function for the path; after the Crown is merged to `main`.

## After this round

Each is too big for a note task: a short design with his answers (in `docs/notes.md`) first, then its own plan. Order chosen by him, 2026-12-25.

- [ ] 72. New faction: conquistadors with steam machines and guns; the ribauldequin first of all.
- [ ] 73. More varied land on the generated map: jungle, deep forest, mountains, plains. Together with 68 and 70.
- [ ] 74. Dead bodies stay on the battlefield. Before 71, whose people eat them.
- [ ] 75. Baked skeletons for animals: first a test with one horse and one snake, he chooses from the result. Before 71.
- [ ] 71. New faction: the cannibal snake people of the jungle, with spider riders.
