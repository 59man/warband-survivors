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

### 17. Play Phase A (your playtest fixes) on `main`

**Owner 2026-11-16: playtest after Phase B (or the phase after), not now.** The list stays for that playtest.

Phase A is merged into `main`. Start the game with `tools/play.sh` (it imports first), play a campaign and a few quick
battles, and say under **Your comments:** how each of these feels:

1. Set-up before every battle: the camera now starts behind your army. Select troops (click, Shift-click, drag a box),
   right-click to place them, or right-drag to draw a line: the drag sets how wide the line is and which way it faces
   (Total War style). Start the battle with the button at the bottom. The same right-drag also works as an order during
   the battle.
2. Sieges: defenders start inside the walls (now 4 m thick); your own gate opens for your troops (sally out and back);
   archers no longer shoot through walls, only hunters and archers arc over them; as a defender you can put your ranged
   troops on the wall-tops and tower decks. (Answered 2026-11-16: infantry may stand on the walls too, built in Phase B.)
3. The field battle map is twice as big and the camera zooms out to 140 m. Is it big enough for tactics now? Hills,
   forests and marshes cover about a fifth of it (same share as before): too cluttered?
4. Campaign: the computer now builds, picks the city it has the best odds against, keeps a garrison home when you come
   near, and auto-resolve follows real fought battles (bigger armies count much more than before). Still too easy?
5. The town screen's building list (pictures, pips, coin and hourglass) and the map side panel with many armies.
6. Sound: the quiet battle background under every battle, and the new arrow (whoosh, then thud). Picked by Claude
   without listening, so tell what is wrong.
7. The Ghoul now carries an axe.
8. Frame rate: run `tools/perf_game.sh` once (the camera zooms out further now, so more units are on screen).

**Your comments:**
(Your first notes of 2026-11-16 are answered in `docs/user_task_finished.md` task 17a. Add the rest here when you
play after Phase B.)

### 18. Ladders: how should they help the attacker? (question, answer any time)

Phase B gives the besieger ladders (built over turns on the map). Measured in fought battles: men climbing two at a
time onto a wall-top held by defenders die on the way up, so ladders used while the gate stands made the attack
weaker. Today's rule: the computer's infantry batters the gate while it stands and uses the ladders only after it
falls; your own troops climb whenever you send them to a ladder. So ladders open the assault on the map, but in the
battle they barely matter yet. Which change do you want (or your own idea)?

1. Climbers who get over the wall and down into the town open the gate from inside (Total War style).
2. More men at once per ladder and shields while climbing, so a ladder can take a stretch of wall.
3. Fewer defenders posted at each ladder (today 4 infantry).
4. Leave it: ladders are mainly what lets you assault at all.

**Your comments:**


