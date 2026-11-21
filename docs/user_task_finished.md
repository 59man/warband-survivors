## 23. Play phase 4 Part 1 (your notes of task 21) on `main` — done 2026-11-21

Part 1 is merged into `main`; Part 2 (City depth) is being built meanwhile. Start with `tools/play.sh`, play a
campaign and a few quick battles (a siege and the defence), and say under **Your comments:** what feels wrong.
New since your last playtest:

1. Map: a left click only selects; a right click on a place marches the selected army (its path shows under the
   pointer). Building in the town asks first ("Build ... ?").
2. Raise an army: a town with barracks has a "Raise an army" plate (200 gold), at most 1 + cities held armies. A new
   army is empty; move troops in with the cards; an empty army with no Captain is gone at the end of the turn. Many
   armies on one place spread round it.
3. Bows: hunter 50 m, Hexer 60 m, archer 75 m, and they shoot half as fast; towers 80 m. Auto-resolve was re-fitted to
   it. Your start army now beats the Dead town next to you, and archers count for much more in sieges.
4. The Captain on the stairs: in captain mode stop him in a stair door's spot (on the wall-top: at the door's top) for
   half a second and he climbs up or down; a right click on the wall-top also takes him up with the selection. My
   choice, because he cannot be selected: tell me if that is wrong.
5. Siege and defence quick battles bring 2 ladders. The computer sends ladder columns (at most 8 men each, refilled)
   and the rest at the gate; its archers stay at the gate. A computer defender sends wall infantry to a ladder that is
   attacked. **Known:** in the defence quick battle at normal size your 80 wall archers kill all the Dead before any
   reaches a ladder, so you will not see much climbing there (at a small battle size you do). Fewer archers or another
   Dead mix would change that: your call.
6. New formations on F8, F9, F10 and their plates: hollow square and ring (no flank or rear hits, slow, steady against a
   charge) and wedge (charge hits x1.25, takes x1.2 flank hits; it keeps its shape when you order Charge).
7. Each card on the battle command bar shows its group number.

**Your comments:**
buttin for menu in campain map 
archer should take longer betwen shoots
formation avaiblilay in pre battle stage

**Later the same day (in the session):** "aslo add note that the bettles are over way to fast so we should somewhat
extend the duration of battle possibly by increase health of each units  current battle are almsot alwasy under 1 min we
should at elast for naormily siyed battle rach cca 3 to 5 minus simmliaryy like otatl war or bannelord" and "the 3-5 min
is when the the balance of borh army is simmilar to identaicl so of courcenot when there is overhelming advatnage".

**Where it went:** the three notes were built on `phase-4` before its merge (`docs/plans/phase-4-notes.md` "Owner notes of
task 23"): the Game menu plate, bows x1.5 slower (hunter 3.3 s, archer 3.0 s), formations while placing the army.
Battle length: the next task (handoff in `tasks/todo.md`), measured on even armies.



## 22. Approve the phase 4 plan — done 2026-11-19


Your notes from task 21 and City depth are one plan: `docs/plans/phase-4-notes-and-city.md`. Part 1 (Tasks 1-7) is
your notes; after it you can play while Part 2 (City depth, Tasks 9-14) is built. Read the "Rulings" list (16 short
decisions; the ones that are my guesses: right click to march, the army limit `1 + cities`, 200 gold per captain, the
bow numbers per unit, what the three formations do, the smithy counting for the whole faction, upkeep numbers) and say
"approved" or what to change.

**Your comments:**

**Your answer (in the session):** "approved, continue with auto approve".

**Where it went:** phase 4 is being built without approval stops (`tasks/todo.md` handoff).
