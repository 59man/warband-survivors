# Phase 9 (Hero armies): owner answers (2026-12-16)

Questions asked after phase 8 merged. Answers verbatim in meaning, owner's words where quoted.

1. **Finished picture / blocker (owner):** "it's almost impossible to play the campaign because I don't know how to move
   the hero and how clicks work, so there should be a proper UI for the campaign." Also: a proper display setting for
   resolution, so the game accepts most resolutions and wide screens without manual setup each time. "The UI of the
   battles and the campaign still does not feel great, so it possibly needs a full redesign / check." The owner offered
   pointers on what to overhaul if asked. He asked to look at UI examples from games and to search for skills/plugins.
2. **Hero stories:** C, a shared pool of general events plus one personal moment per hero type.
3. **What a story can change:** a skill or trait for the hero; a foe faction's attitude (a grudge); a debt that comes due
   some turns later. (Not: a troop only he leads, not gold/food.)
4. **A beaten hero:** A, wounded for a few turns, a plain captain leads until he is back.
5. **Heroes apart from armies:** A, one hero per army; add swapping heroes between two armies standing together.
6. **Split and merge armies:** A, merge two armies on one spot; split regiments off into a new army (hero from the town or
   a plain captain).
7. **Choosing which battle to fight:** A, a list of the turn's battles with odds, fight or auto-resolve each.
8. **More hero types:** B, one more per faction (16 in all).
9. **Calculated sieges:** A, fix in phase 9: a siege rule counting ladders, wall time and tower damage.

Consequence (Claude): the UI and resolution work comes FIRST, as its own design (campaign controls, battle HUD,
display settings), because the campaign cannot be played well without it.

## UI round (2026-12-16, after the screenshot review)

- **What he tried:** clicked the town's flag, thinking it was the hero, expecting that to select him. Wants selection and
  picking done the way Total War handles it on the campaign map (check Game UI Database).
- **Panel layout:** A, a Total War-style bottom panel for the selected army; the town opens as its own screen.
- **Minimap:** both, campaign map and battle.
- **Other annoyances:** the tutorial / help is long text; the town screen's graphics. The town's look goes to phase 10
  (the looks pass), not to the UI overhaul.

## UI round 2 (2026-12-16, after the Total War Troy references)

1. Clicks: switch to Total War's: left click selects, right click moves or attacks.
2. Armies on the map: a big hero figure with a banner and a men-count shield, beside the town, leaving it to march.
3. Battle references: search other sites or YouTube; download Total War: Warhammer videos and extract UI and battle frames.
4. Tutorial: short first-time tips and hover names on every button; the full help stays behind Help.
5. Order of work: Claude decides.
6. Docs: no more cleanup needed.

## UI round 3 (2026-12-17, on the mockups in `docs/mockups/ui_overhaul_2026-12-17/`)

1. Settings: OK as drawn.
2. Campaign map: each army's figure is its hero's own model, so every hero type looks different (three per faction,
   `FACTIONS[].heroes`). The town label ("Ashmoor ~200" and its hover box) must not be plain boxed text: use the UI's
   icons (banner, garrison, wall, towers).
3. Battle: no card groups by kind (Line / Bows / Riders); one card bar. The unit pictures on the cards must be more
   detailed than the ink glyphs.
4. Hero figure size on the map (asked: real size or mockup only): 25 % smaller than in round 2 of the mockup, i.e.
   somewhat under a town keep's height; it is a 3D model, so it scales with zoom, with a minimum size on screen when
   zoomed far out (Claude's proposal, not objected to); banner and men count stay readable.
5. Top bar: every value (turn, gold, food, ...) sits in its own sunken slot with the icon in its own square, so the
   bar's colour never hides them; numbers only, the name comes on hover, income in green beside the amount.
