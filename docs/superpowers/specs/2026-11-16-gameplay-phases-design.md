# Gameplay phases A and B: design

Approved by the owner 2026-11-16 (conversation, and `docs/user_task_finished.md` task 14). Source of every item: his
playtest notes of 2026-11-15 (`docs/user_task_finished.md` tasks 1, 10, 12, 13) as listed in `tasks/todo.md`.

## Intent

The look pass made the game look like a game. The owner's playtests say it still plays wrong: the campaign is won in
minutes without recruiting, the map and town screens are awkward, armies cannot be set up before a fight, and sieges
do not behave like sieges (archers shoot through walls, the gate stays shut for a sally, defenders stand outside the
walls, a siege is just one battle). These two phases make the game play the way he expects from Total War and
Bannerlord, his reference games. Balance is still judged by him playing.

Success: he plays a campaign after each phase and says it is no longer trivially easy, he can set his army up, and a
siege is a decision over several turns (assault, wait, sally) rather than one battle.

## Goals

**Phase A, fixes** (played by the owner when done):

1. Map side panel: fixed size; it never changes size when an army is selected; the army list scrolls; the bottom
   hint line never runs into it. Checked at 1280x800 and at his desktop window size.
2. No key or pad hints next to buttons or in hint lines anywhere. Controls are explained in help pages only (battle
   already has three; the campaign gets one, reachable from the map and the town). A real tutorial is later.
3. Town screen: every building that can be clicked has its own recognisable picture (barracks, market, keep, wall
   and gate, and the rest of `CampaignData` buildings), growing with its level. The building list becomes an icon
   list in the Total War: Rome manner (mood only): building picture, name, level pips, cost with a coin symbol,
   build time with an hourglass symbol, one short line of effect; details of the selected one below.
4. Difficulty: auto-resolve no longer favours the player's side; the computer faction recruits from its income,
   sends armies, takes weak cities and defends its own. Measured by the scripted campaign and by comparing
   auto-resolve to fought battles on the same setups.
5. Set-up before every battle (field and siege, attacker and defender, for every side a person controls): the
   battle starts paused with that side's deployment zone drawn; select troops with the existing controls and
   right-click a point to put them there; right-drag sets the line's width and facing. A siege defender may put
   any group on any stretch of wall-top or on a tower. A Start button begins the battle. Computer sides deploy as
   today.
6. Right-drag line width and facing also works as a move order during the battle (Total War convention).
7. Archers do not shoot through walls. A shot crosses a wall only when the shooter or the target stands on the
   wall-top or a tower, or the shooter's unit data allows arcing fire over walls (a per-unit stat) and the target is
   within its range.
8. Walls are thicker (one number in the data).
9. The gate opens for its own side: defenders can walk out (sally) and back in; attackers still have to break it.
10. Defenders start inside the walls (the owner saw them outside as the attacker). Root cause first.
11. Sound: a quiet ambient battle bed (distant shouting and metal) that plays during every battle and swells with
    the number of units fighting; a new arrow sound that sounds like an arrow (whoosh, then thud).
12. Small: the battle HUD status line shows the faction name, not its key; the shader instance limit warning at
    about 2000 units in a siege is fixed (needed before Phase B's bigger sieges).

**Phase B, siege rework** (owner's answers of 2026-11-16, plus the calls marked as Claude's):

1. A siege is a state on the campaign map. An army moving onto an enemy city stops outside it and besieges it; no
   battle starts at once.
2. Ladders: each turn the besieger builds ladders; more soldiers build faster (build points per soldier per turn,
   in `CampaignData`). The ladders are a counter on the campaign, not objects pushed in the battle. When enough are
   built the besieger can assault; in the battle the ladders stand at fixed spots on the wall where infantry climb to
   the wall-top.
3. Units with a wall-breaking trait (a flag in `GameData.UNITS`) let their army assault on the first turn. Which
   existing unit gets it is the owner's choice when Phase B starts; the code works for any unit with the flag.
4. Starving out: the city has food (by size, in `CampaignData`); it drops each turn of the siege; when it is gone
   the garrison loses a share of its men each turn.
5. Attrition for both sides: the besieger also loses men each turn, a smaller share.
6. Sally: on its own turn the defender may sally out. That is a field battle on open ground, not the siege map.
7. The computer plays all of it: besieges, chooses to assault or wait, sallies when it is stronger.
8. Auto-resolve knows walls, ladders and starvation.
9. Siege battle map: one thick wall runs straight across the whole map from edge to edge, so nobody walks around it;
   the attacker deploys on the open side, the town is behind it, bigger than today, with the keep at the back.
   Village, town and city differ in the town's depth and the number of gates and towers (Claude's call; the wall
   length is always the full map).
10. Battlefield variety: a field battle's ground (hills, forests, marsh, their size and place) comes from the
    campaign map node's terrain and the battle seed, so no two battles look the same.

11. Owner note 2026-11-16 (after playing `main`), wording to confirm with him: "there should be in the keep / tower
    units that can only go on walls". Proposal: wall-only units (a flag in `GameData.UNITS`, for example tower
    archers) that a town gets from its keep and towers; at deployment they may stand only on wall-tops and tower decks.
    Settled when the Phase B plan is written.

## Non-goals

- Gamepad paths for anything new: deferred to phase 11 (owner, 2026-11-16, `docs/decisions.md` "Gamepad deferred to
  phase 11"). Existing pad bindings keep working.
- Siege towers and rams as moving objects in the battle (owner chose the counter).
- Morale, routing, flanks, formation shapes (phase 3), rivers (phase 3), music (later), unit animations (phase 10),
  a full tutorial (later), new unit types (phase 7).

## Anti-goals

- A setup screen that is slower than just fighting: deployment must take seconds for a field battle (defaults
  already placed, Start right away is fine).
- Difficulty by cheating: the computer gets the same rules and income as every faction; it gets better by playing
  better and by balance numbers in `data/`.
- Hard-coding the Dead as the computer or the Humans as the player anywhere (project rule).

## Constraints

- Layers: `sim/` stays drawing-free and deterministic on a 2D plane; balance only in `data/`; `view/` and `ui/` never
  write the sim. Help text and terrain `desc` change with their rule.
- `tools/selfcheck.sh` exit 0 before anything is called working; screenshots looked at for anything visible.
- 2000 units stay the cap; frame rate not worse than the look pass numbers by more than a few per cent.
- Save version bumps when the campaign state changes (Phase B); old saves are refused cleanly, not crashed on.
- Work in worktrees under `.claude/worktrees/`, never in the main checkout (the owner plays there).

## Approaches

**Siege equipment** (owner picked): (a) campaign counter that unlocks ladder spots in the battle, picked; (b) real
ram, tower and ladders pushed and climbed in battle, the Total War Warhammer way: the biggest single piece of work so
far (pathing, carrying, climbing animation), rejected by the owner for now.

**Set-up before battle** (Claude's call, owner approved): (a) reuse the battle's own selection and orders while the
sim is paused, picked: no new screen, the same controls he learns for battle; (b) a separate deployment screen with
slots per group: simpler to build, but placement is coarse, which is exactly his complaint about today's garrison
panel (it only offers a post per group, `game/battle.gd` `_deploy_rows`).

**Building pictures** (Claude's call): (a) render each building (and level) from Blender models with Freestyle ink
lines on transparent ground, sepia, so it matches the parchment, picked: recognisable shapes, same look as the map,
the models can serve the 3D city later; (b) more code-drawn ink in `ui/ink.gd`: cheap, but it is what he called
unrecognisable; (c) AI-generated images: inconsistent style, licence questions.

**Siege map wall** (owner): one straight wall across the whole map, replacing the ring layouts in
`data/city_layouts.gd`.

## Left to the builder (the phase plans)

Exact numbers (wall thickness, food per size, ladder points, attrition shares, deployment zone depth), how the gate
lets one side through in `sim/nav_grid.gd`, the ambient sound source (ElevenLabs credits are allowed), the auto-resolve
formula, and the computer's turn rules. Each is a number in `data/` or a choice written into the phase notes.
