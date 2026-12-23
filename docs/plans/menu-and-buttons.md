# New main menu and buttons (owner note 13)

Owner's choice, 2026-12-23: menu **A**, the street where every choice is a thing hanging in it (Age of Empires II way), and buttons
**2**, the oak board with iron straps, on every screen. Mockups: `docs/refs/menus/mockups/`, references: `docs/refs/menus/`.
Branch `menu-oak`.

## What stays as it is

All that the menu does today: Continue only with a save that loads, the load list and its messages, Options, Quit, the dev arguments, focus
by keyboard, music. Panels stay parchment and the top bars stay iron: only things that can be clicked become oak.

## Tasks

- [ ] **1. Pictures** (`tools/blender/menu.py`, from the mockup scene): `assets/ui/menu/street.png` (2560 x 1440, no signs, no flames), one
  transparent picture for each sign with what hangs under it (`new`, `continue`, `load`, `quick`, `options`, `quit`), and
  `places.json` with where they go. Better swords, book, shield and windows than in the draft. The name on a board is live text, not
  part of the picture. Signs keep clear of the outer 5 % at each side, which a 16:10 window cuts off.
- [ ] **2. Oak plates** (`tools/blender/oak.py`): `assets/ui/oak_{normal,hover,pressed,disabled}.png` and a `_tall` set of several planks for
  cards. Drawn at 2.5 times the size in units, so they stay sharp at 2560 x 1440 (the iron plates were drawn 1:1 and blurred there).
- [ ] **3. `UiTheme`**: buttons take the oak plates through a small StyleBox (`ui/oak_plate.gd`: nine-slice with its own pixel density, the tall
  picture for high buttons). Gold letters, lighter when pointed at. The flat dark buttons made by hand (map event buttons, End turn, realm
  ribbon, help tabs) are looked at one by one: what is a plain rectangle gets the oak too.
- [ ] **4. `game/main_menu.gd`**: the street over the whole window, signs as real buttons. Pointing at a sign lights it and it swings on its chains;
  braziers burn, embers and ash drift, the glow behind the gate flickers. Load list and messages on a parchment panel over the dimmed street.
- [ ] **5. Checks**: tests for the plate, the sign places (inside 1280 x 800, no overlap), the present menu tests; pictures of every screen before
  and after at 2560 x 1440 and the menu at 1280 x 800 and 1920 x 1080; one played round with the mouse on a hidden screen
  (`tools/playtest.sh`); one full self-check on the branch; merge; code map, decisions, owner task, handoff.

## How it is judged

Side by side with the mockup and the before pictures: nothing cut off, every label readable, no button that looks like a different set.
The owner says whether it still looks bland.
