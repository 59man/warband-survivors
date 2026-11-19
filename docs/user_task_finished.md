

## 21. Play phase C (your notes and the UI pass) on `main` — done 2026-11-19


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

campain map proper unlcicioin of  amry to prevent misslco of army travelilg 
also prper misclisk prtection for upgrading buidling - button upgrade
unitl we can create more armies as player campin is unvinable - enemies can cera na hve several armi
arcehr should have even bigger range - at least twice  also slowwer rat eof fire for balancing there are still overpowerd
hero charactre hsoulb be able to get on the wall through the dooors
ai possibly not propely utiliye siege like ladder during defence quick battle need improved ai in sieges
siegeck in quick baatle no sieges equimpe avaible
note for future [prpely setup qucik baatle menu where you can choose your army and enemies army - based on unuits gold cost also for siege euquimpment - possuble also towers 
also need formatuiion squre wichi hollowe inisde - and circle also hollw inside aslo triangle formation  
![alt text](image.png)  (moved to `docs/reference_screenshots/2026-11-19_group_number_card.png`)
numbere of group hsould be in the icon for knoiwing to use for clieng the gorup
siege equpment like onager and scorpion/ balksita as another ytpe of unit with it you oculd autoamticaly go for siege

**Where it went:** `docs/plans/phase-4-notes-and-city.md` (phase 4 = your notes first, then City depth; your three
answers of 2026-11-19 are at its top):
- Army misclick on the map: right click marches, left click only selects (Ruling 1, Task 1).
- Misclick when building: Build asks first with the price (Ruling 2, Task 1).
- More armies: hire a captain in a city with barracks; same rule and price for the computer (Ruling 3, Task 2).
- Archers: 50-90 m by tier, half the rate of fire, towers 80 m (Ruling 5, Task 3).
- The Captain through the stair doors (Ruling 6, Task 4).
- Siege AI and ladders in the siege quick battles (Rulings 7 and 8, Task 5).
- Quick battle builder (choose both armies by gold, siege equipment, towers): noted for phase 7 in `docs/plan.md`.
- Hollow square, ring, wedge formations (Ruling 9, Task 6).
- Group number on the command bar cards (Ruling 10, Task 7).
