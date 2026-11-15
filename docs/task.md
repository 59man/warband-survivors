# Your tasks (owner)

Things only you can do: play, listen, decide. Claude keeps this list up to date and never ticks a box here.
When you finish a task, tick it (`- [x]`) and write under **Your comments:** what you found. Claude reads this file
at the start of every session and acts on your comments.

All commands run from the project folder:

```bash
cd ~/Desktop/SCRIPTS_coding/game_create
```

---

## Now

### 1. Play a full campaign (phase 1 exit test)

- [ ] Done

**Ready** since 2026-11-15: phase 1 is fully built on the `phase-1` branch.

**Why:** phase 1 is finished only once you have played it. Your answer also decides which phase comes next.

**Do:**
1. Make sure you are on the phase 1 branch, then start the game:
   ```bash
   git switch phase-1 && godot --path .
   ```
2. Choose **New campaign** and play to a win or a loss (about an hour).
3. Along the way:
   - save and load at least once (Esc / Start, then Save, then Load);
   - fight at least one city defence, one city assault and one field battle;
   - try auto-resolve once, if it is offered.
4. Before you start, you can change **Battle size** in the main menu. The default is x1.0, about 1000 units.
5. Two things nobody has tried yet, worth a glance while you play: in command mode, move the mouse to the screen
   edge (the camera should pan), and press Q and E (note which way the camera turns).

**Write below:**
- What broke (error, freeze, something that does not make sense). Say what you were doing at the time.
- How the big battles felt at your battle size: smooth or choppy, too big or too small.
- Which part should get deeper first: sieges (phase 2), battle depth (3), city (4), research (5), map (6),
  roster (7), more factions (8) or hero armies (9). Phase 2 is already planned, but the order can change.

**Your comments:**

---

### 2. Listen to the sounds

- [ ] Done

**Why:** Claude picked and made the 12 sounds but cannot hear them. Nobody has listened to them yet.

**Do:** play every sound one by one, with its name shown first:
```bash
for f in assets/sounds/*.ogg; do echo "== $f"; ffplay -nodisp -autoexit -loglevel quiet "$f"; done
```
Where each sound came from: `assets/sounds/SOURCES.txt`.

**Write below:** any sound that is bad, too loud, too quiet or wrong for the mood (use the file name). Also say
whether Claude may spend ElevenLabs credits on better sounds (yes or no).

**Your comments:**

---

### 3. Measure the frame rate in a real window

- [ ] Done

**Why:** Claude measured the frame rate inside a hidden virtual display (`docs/decisions.md`, "Battle size
(phase 1)"). The numbers were: 1000 units at 162 fps, 2000 at 101, 3000 at 62 (with stutter). A measurement in a
real window on your desktop confirms or corrects them. Nobody has tested vsync off in a real window yet.

**Do:** close anything heavy (browser with video, games), leave mouse and keyboard alone, and run:
```bash
tools/perf_game.sh
```
Three battles (about 1000, 2000 and 3000 units) open one after another and close themselves. It takes about two
minutes and ends with three `PERF ...` lines.

**Write below:** paste the three `PERF` lines.

**Your comments:**

---

### 4. Decide: allow 3000 units?

- [ ] Done

**Why:** at the moment 2000 units is the hard limit per battle. For 3000 to run smoothly, the battle rules need a
change: units far from any fight would think less often. That can change battle results a little.

**Choose one:** (a) keep 2000 as the limit; (b) change the rules so 3000 runs.

**Your comments:**

---

### 5. Try a gamepad (skipped: you have no gamepad, so this moves into task 8, the Steam Deck test)

- [ ] Done

**Why:** every action has a gamepad button, but no real gamepad has been tried yet. The Steam Deck test comes
last (phase 11). This is only a desktop check with any controller.

**Do:** plug in the gamepad, run `godot --path .`, and use only the pad: menu, campaign map, city screen, one
battle (select troops, give orders, move the camera). While you are at it, also check two things nobody has tested
yet with mouse and keyboard: moving the mouse to the screen edge in command mode (the camera should pan) and
Q / E (which way the camera turns).

**Write below:** anything you could not do with the pad, buttons that feel wrong, and which way Q and E turn the
camera.

**Your comments:**
Skip this dont own gamepad so we wait unitl we start implemetaion for steamd ekc comaptibiliyt
---

### 6. Read the phase 2 plan (optional)

- [ ] Done

**Why:** you said to build phase 2 without waiting, so Claude wrote the plan and is building it. Read it if you
want to change anything before it is finished.

**Do:** open `docs/plans/phase-2-sieges.md`. The task list is in "Task order and routing"; "Not in this phase"
lists what comes later.

**Your comments:**

---

### 7. Phase 2 exit test: sieges

- [ ] Done

**Ready** since 2026-11-15: phase 2 is built on the `phase-2` branch (best after task 1, which is on `phase-1`).

**Do:** switch to the phase 2 branch and play a campaign:
```bash
git switch phase-2 && godot --path .
```
New since phase 1: archers stand on the walls, towers shoot, the gate is much stronger (30000 hit points at wall
level 1), you place your garrison (walls, gate, keep) before a siege you defend, a siege ends after 15 minutes
(the defender wins), gate damage stays on the city and is repaired, and the ruin is now a village and the Dead's
home a city. Old saves do not load on this branch (the save format changed); start a new campaign.

In the campaign:
- defend your city against a larger army and win because of the walls;
- take an enemy city by breaking its gate.

Also try the quick battles: `godot --path .`, then **Quick battle**, then `defence` or `siege`.

**Write below:** did the walls, towers and gate matter? Was it too easy or too hard? What felt wrong?

**Three things Claude found that only you can judge** (details: `docs/decisions.md`, "Siege balance (phase 2)"):
- The computer-played Humans now lose the scripted campaign on turn 10 (the Dead take Harrowgate in the first
  fought battle). Before a fix to which troop types stand in front at the start, they won on turn 42. Does the
  campaign feel too hard for you?
- Auto-resolve rates one spearman about 29 times one Dead swarm unit, but in real battles the Dead win more often
  than that suggests. Do auto-resolved results look wrong to you?
- Towers are strong now (20 damage every 0.55 s); the walls only held in the tests with them. Too strong?

**Your comments:**

---

## Later (do not start yet; Claude will move these up)

### 8. Steam Deck test

- [ ] Done

**When:** phase 11, the very last phase, after version one is complete (your decision, 2026-11-14). Claude will
write the instructions here when it is time.
It includes the gamepad test (task 5): you have no separate gamepad, so the Deck's controls are the first real
pad test (you, 2026-11-15).

**Your comments:**
