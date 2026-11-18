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

### 21. Play phase C (your notes and the UI pass) on `main`

Phase C is merged into `main`. Start with `tools/play.sh`, play a campaign with a siege (attack and defend) and a few
quick battles, and say under **Your comments:** what feels wrong. New since your last playtest:

1. Morale counts 35 % less. The Dead never run: at broken morale they keep fighting and slowly lose health.
   A unit that rallies joins its group's current order.
2. Bows reach 1.5 x further. A shooter with a foe within 4 m fights in melee, weakly.
3. Sieges: Charge sends your infantry to the gate or a free ladder. Climbers who get down into the town and stand at the
   inner gate for 5 s open it. Stair doors on the town side take defenders up and down the wall: select troops and right
   click on the wall-top. Note: giving a ground order to a group that includes troops on the wall brings them down.
4. Campaign: the ladder chip says how many are built per turn and when the next one is ready; leaving a siege asks
   first; Auto-resolve is offered before every battle, sieges too.
5. Battle screen: the command bar at the bottom (a card per group, order and formation plates; the key is in each
   plate's tooltip), the top bar, banners over each band instead of rings, the deploy hint.
6. Before and after a battle: unit cards in the battle panel and the result. Town: garrison and recruits as cards
   (click moves a batch, Shift + click all of a type). Map: the side panel with words and a top bar.
7. Help (Esc in a battle, H on the map) is tables now; the main menu and the quick battle have a battle picture behind
   them, and the quick battle shows each preset's text.

**Your comments:**

