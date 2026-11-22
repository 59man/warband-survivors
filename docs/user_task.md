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

### 24. Play phase 4 (City depth and your task 23 notes) on `main`

Phase 4 is finished and merged into `main`. Start with `tools/play.sh`. The phase's own test: **play two campaigns and
build differently in each; at the end the cities should look clearly different.** Then say under **Your comments:** what
feels wrong. New since task 23:

1. Your notes: a **Game menu** plate in the campaign map's top bar (same menu as Esc); hunters shoot every 3.3 s and
   archers every 3.0 s (was 2.2 / 2.0); while placing your army before a battle the formation plates (above the cards)
   and F5 to F10 work, and the band stands in that shape at once.
2. Building places: a village has 3, a town 5, a city 7. Every building but the keep, walls, gate and towers takes a free
   place; with none free you cannot start a new one.
3. Range hires ranged troops, the stable (level 2) hires cavalry, barracks level 2 promotes. **Old saves have no range:
   build one before hiring more archers.**
4. Upkeep and farms: you support 400 troops plus what farms add (100 / 250 / 400); troops above that cost 3 x upkeep.
   If gold would go below 0, every army loses 5 % of each troop type (desertion). Tooltips on the upkeep number explain it.
5. Smithy: +1 / +2 armour for all your troops and the Captain. Units have no armour of their own yet, so armour comes only
   from the smithy (your call whether troops should have their own).
6. Captured cities keep their buildings; a siege shows each building in its place (still plain grey blocks until the art
   phase).

**Known, your call:** auto-resolve fits a little worse after the slower bows (it is re-fitted after the battle-length
change); the computer's bot campaign ends with no winner by turn 81; the computer never has two armies out at once by
turn 30; the smithy's label touches the edge of the city plan.

**Also on `main` now:** longer battles (task 25 below); play task 24 with them.

**Your comments:**

### 25. Play the longer battles on `main`

Your note: battles 3 to 5 minutes when the armies are about even. Built with your picks (more health, less damage; fresh
charges; gate x4 for 5-7 min storms). Start with `tools/play.sh`, play a quick battle "mirror" and "field", one siege
and one defence, and say under **Your comments:** how long they felt and what feels wrong.

1. Troops have 9 x health and do 0.2 x damage. Computer-played: even armies (mirror) 3.1 to 3.3 min, a lopsided field 73 s,
   a 2.5 x siege storm about 6 min.
2. A charge counts after a run of 6 m and 3 s without fighting: pull riders out, then charge again. A fresh flank charge
   takes about a fifth of a spearman. One flank charge no longer routs a bigger army on its own.
3. A man fighting in the line keeps his foe (riders hitting a busy line now strike its flank and rear).
4. The gate is 4 x tougher in battle (the screens still show the campaign's numbers). Against a garrison behind walls a
   1.5 x attacker no longer gets in within the 15 minute limit.
5. Known, your call: the defence quick battle now runs to the 15 minute limit (you win on time); a shield wall now cuts a
   charge to about a fifth, not half, and the wedge charges about 1.4 x; the war cry counts for less in a long fight;
   auto-resolve matches fought sieges worse (14 of 24) because it cannot read ladders and hunger.

**Your comments:**

