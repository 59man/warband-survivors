# Your tasks (owner)

Things only you can do: play, listen, decide. Claude keeps this list up to date and never ticks a box here.
When you finish a task, tick it (`- [x]`) and write under **Your comments:** what you found. Claude reads this file
at the start of every session, acts on your comments, and moves finished tasks to `docs/user_task_finished.md`.

All commands run from the project folder:

```bash
cd ~/Desktop/SCRIPTS_coding/game_create
```

---

## Now

### 1. Look test: the new look on `main`

- [ ] Done

**Why:** you asked to fix how the game looks first (2026-11-15). Claude built it from your picks: drawn war map,
inked town plan, iron-and-parchment menus, grim and real units, plus a muddy battlefield and five new sounds.

**Do:**
1. When you are not playing on `phase-2` any more, switch to `main` and start the game:
   ```bash
   tools/play.sh
   ```
   (Always start the game this way now: it updates Godot's import cache first. Plain `godot --path .` after a
   branch switch gave the "Failed loading resource ... IMFeENsc28P.ttf" errors you saw.)
2. Start a **New campaign**. On the map, click your army's blue banner (or press A / Enter on it), then right click
   a place to march. Open your city (C / Y). Fight one battle and one siege where you defend (the garrison panel
   shows a small plan now).
3. Listen to the new sounds in a battle (sword clashes, arrows, the order horn when you give an order), or play
   them one by one:
   ```bash
   for f in assets/sounds/{clash_1,clash_2,clash_3,arrow,order_horn}.ogg; do echo "== $f"; ffplay -nodisp -autoexit -loglevel quiet "$f"; done
   ```

**Write below:**
- Map, town, menus, battle: what looks right, what looks wrong or cheap.
- Can you now select and move an army without help?
- Units: are they "grim and real" enough? They are still built from simple shapes. A big step up would be
  sculpted or AI-generated 3D models (more work, a new phase). Say if you want that.
- Sounds: good or still wrong (file name).

**Your comments:**
