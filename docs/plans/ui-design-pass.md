# UI design pass: style guide and ranked fixes (proposal, not approved)

Asked by the owner on 2026-11-17: "the design is now a pretty weak point of the game". This is a review, not a build.
Nothing in the game changed. The owner picks which fixes to build (task 20 in `docs/owner/user_task.md`).

**How it was made:** every screen photographed at 1280x800 on a virtual display (commands below), each one checked
against the rules of the two UI skills now installed in `.claude/skills/` (`game-ui-ux`, `godot-ui-control`, from
gamedev-skills/awesome-gamedev-agent-skills, Apache-2.0) and against the owner's reference, Total War: Rome
(`docs/plans/look-pass.md`, memory "Game UI: no key hints"). The style guide follows the UI-relevant sections of the
"art bible" method (claude-code-game-studios); that skill itself was not installed because it needs that studio's own
scripts and agents.

Screenshots (in `build/shots/dp/`, not in git; make them again with):

```
xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -- --campaign-shot=build/shots/dp/c
xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -- --preset=field --shot=build/shots/dp/b
```

The FPS 1-6 in the battle shots comes from software rendering on the virtual display, not from the game.

## Style guide

### 1. Visual identity (one rule)

**A war council at night: the world is planned in ink on parchment, orders are struck in iron, and red means blood.**

- Parchment carries information: maps, plans, lists, numbers. If you can read it, it is on parchment.
- Iron carries actions: anything you press is an iron plate. Nothing else looks like iron.
- Red is spent sparingly: danger, enemy, loss, the selected thing on the map. Gold marks focus only.

### 2. Mood by screen

| Screen | Feeling | How it shows |
|---|---|---|
| Main menu | A grim war about to start | a dark backdrop picture behind the parchment (now it is plain black) |
| Campaign map | Planning by candlelight | warm parchment, dark vignette, ink symbols |
| Town | A steward's ledger | the same parchment, building drawings, small numbers |
| Battle | Cold mud and steel | cold light; the HUD in small iron-and-parchment pieces that do not cover the field |
| Victory / defeat | Relief / dread | a full result panel: gold heading for victory, blood-red for defeat |

### 3. Shapes

- Panels: rectangles with an iron frame and corner rivets (already built). No rounded "app" corners.
- Buttons: iron plates. Main actions are wide; small actions are square icon plates (new, see fix 1).
- Troops in the UI: a **unit card**, a small upright card with the troop's ink icon, its count and a thin
  strength bar. The same card everywhere: battle bar, garrison screen, battle preview, results.
- Map symbols: ink drawings with wobble (already built).

### 4. Colours (tokens already in `ui/ui_theme.gd`)

| Token | Use |
|---|---|
| `INK` #2a1c10 | text on parchment |
| `TEXT` #e8e4d4 | text on iron and on the battle field |
| `GOLD` #e0b84a | focus and selection only (not decoration) |
| `BLOOD` #74120f | headings, enemy, danger |
| `WARN` #8c2208 | blocked ("Needs keep 2") |
| `DIM` / `INK_DIM` | second-order text |
| faction colour | banners, map castles, troop rings; never the only signal (colour-blind players): add the icon or a label |

### 7. UI and HUD rules

- Text at least 18 px at 1280x800 (already met); numbers players compare (counts, gold) at 20 px or more.
- Text over the 3D battle always sits on a dark plate. Plain text on the ground fails contrast (4.5:1 needed).
- An icon without a label gets a tooltip on hover, and its meaning is shown once in the help page.
- No key labels beside buttons (owner, 2026-11-15). Keys live in the help pages; a tooltip may name the key.
- One look for the same thing everywhere: a troop is always a unit card, an action always an iron plate.
- Every screen fills 1280x800: no dead black strips. The Steam Deck screen is small; space is precious.

## What each screen looks like now

| Screen | Good | Weak |
|---|---|---|
| Main menu | clear, readable, focus visible | plain black around it; nothing says "grim war" |
| Quick battle menu | readable | a long column of identical plates; the description of the focused battle is small and comes last |
| Campaign map | the ink map looks good; the banner pins read well | side panel: rows of icons with numbers and no words (flag, crown, sword 60, bow 40...) that you must hover to understand; building pips are tiny blobs; top bar is plain text on black; a lone Help button at the bottom; black strip under the map |
| Town | the building list with icons, costs and locks is the best screen in the game | the town plan has overlapping labels ("Towers Level 0" over "Wall and gate Level 1") and a lot of empty parchment |
| Garrison and recruits | works | a spreadsheet: 15 plates saying "To army >" / "< To garrison"; no troop pictures, no stats; the right third is empty |
| Battle preview ("City assault") | | a large empty panel with two lines of text and one Fight button; no picture of the two armies, no odds |
| Battle HUD | the control-group chips bottom right | the status line is plain text on the ground; the order list is a column of words, not buttons; formations ("Line / Shield wall / Loose") show no way to use them; the selected troops show only as yellow rings, which turn into a sea of circles |
| Battle help (Esc) | complete | a wall of 15 dense lines mixing keyboard and gamepad; hard to find one key |
| Deploy | clear single action | nothing says what you can do (drag, place groups) |

## Ranked fixes

Ranked by how much the owner will feel it per hour of play. Size: S = a few hours, M = a day, L = several days.

| # | Fix | Screen | Size | Why first |
|---|---|---|---|---|
| 1 | **Battle command bar (Total War style).** Bottom centre: one unit card per control group (icon, count, strength bar, waver/rout colour), click to select, Shift adds. Above it a row of square iron icon plates for the orders (Hold, Follow, Charge, Halt, Line, Shield wall, Loose, War cry), each with a tooltip naming its key. Replaces the text list on the left and the group chips. | Battle | L | Battles are most of the play time; answers the owner's "buttons for formations, what are their hotkeys" |
| 2 | **Status line on a plate, as a top bar.** Faction names with their colour swatch and living count, a strength-balance bar between them, time, Captain health, war cry as an icon with a cooldown fill. | Battle | S | Readable on any ground; one glance tells who is winning |
| 3 | **Group banners over the bands.** A small banner over each band in the 3D view: troop icon and the faction colour, amber when it wavers, red when it runs (the existing markers become this). Selected bands get a gold banner instead of a ring under every soldier. | Battle | M | Tells types and states apart in a 1000-unit fight; no more sea of rings |
| 4 | **Battle preview and result panels with unit cards.** Both armies as rows of unit cards, a strength-balance bar, the ground; the Fight and Auto-resolve buttons as now (Auto-resolve before every battle, phase C Ruling 9; a Retreat button
would be a new rule, not part of this). The result panel shows losses per card. | Campaign | M | Every campaign battle goes through it; now it is an empty box |
| 5 | **Garrison and recruits as two card strips.** Garrison strip on the left, army strip on the right, recruit cards with their price on top; click a card to move 10, Shift for all; promote is a small plate on the card. | Town | M | Removes the spreadsheet; same cards as 1 and 4 |
| 6 | **Map side panel with words.** Group the icon rows under small headings (Army, Garrison, Buildings, Siege), show the troop counts as unit cards, the building level as "2 / 3" next to its drawing. Top bar on an iron plate with gold, income and turn as icons. Help moves into the top bar; the map grows into the freed space. | Campaign | M | The owner said he could not tell how to do things on the map |
| 7 | **Help pages as a table.** Two columns (action, key) in groups (Camera, Select, Orders, Formations, Captain), one page per group; gamepad keys in their own column. | Battle | S | Cheap, finds a key in seconds |
| 8 | **Main menu backdrop.** A dark render of a battle (taken once with `tests/render_battle_shot.gd`) behind the menu panel, with a vignette. Same backdrop for the quick battle menu; the focused battle's description moves to a side panel with the preset's picture. | Menus | S | First thing seen; cheap |
| 9 | **Town plan labels.** Labels placed so they never overlap; buildings drawn larger to fill the plan. | Town | S | Small, visible bug |
| 10 | **Deploy hint.** One short line on the deploy panel ("Drag to place a group; Start when ready") until the first drag. | Battle | S | Owner asked how things work; this is the place it is asked |

Not proposed now: a new battlefield ground and unit art (art, not UI; on the roadmap in phase 10), gamepad paths for
any of these (phase 11, listed in `docs/decisions.md` as each is built), music and UI animation.

## Proposed order if approved

1 and 2 together (they share the bottom and top of the battle screen), then 3, then 4 and 5 (they share the unit card
from 1), then 6, then the small ones 7 to 10 in one go. The unit card is built once in `ui/` and reused; troop icons
come from `GameData.UNITS[k].icon` so a new troop type needs no new UI code.

Each fix: screenshots before and after at 1280x800, `tools/selfcheck.sh` exit 0, no change to the `BATTLE` and
`CAMPAIGN` result lines (UI only reads the sim).
