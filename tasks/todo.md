# Warband Survivors - todo

Commands, files and rules: `CLAUDE.md`. Design: `docs/design.md`. Roadmap: `docs/plan.md`. Decisions with numbers:
`docs/decisions.md`. The 2D prototype's history (v1 to v3) is in git before the `phase-0` merge.

## Handoff (updated after every task; owner says just "continue" in a new session)
- **NOW (2026-12-24, noon; stopped for a restart of the computer):** owner said: go on through the list of notes. Notes 36 to 39 (Hexers' shot, cavalry
  goes where it is sent, breaks ranks, breaks off and charges again) are BUILT on branch `notes-36-39`, worktree `.claude/worktrees/step-cost`, NOT merged.
  Left for them: run test_classes, test_effects, test_help_pages, test_field_ai, test_flank_ai, test_regiment_ai (stopped half way; two pins of `last_stand` were
  changed on purpose), look at Hexers shooting in a live shot, one full self-check, merge to main + `--import`, tick the notes, owner task. Then note 35, the town screen, the rest.
  Step timings pass on a quiet machine (siege 14.7 ms, limit 16; 3000 units 15.8 ms, limit 19). At most two test runs at once while RAM is short: `llama-server` held 14 GB of it.
- **NOW (2026-12-24, just after midnight):** `small-fixes` MERGED to main + `--import`: cards stay in place when a regiment dies, the turn list comes back after a load,
  and the five animation faults (lance riders, crossbow, limp, horse's face plate, horse's walk; the mounts that were modelled in mid-gallop too), owner task 49. The table and what is
  left (weapon part) are in `docs/refs/weapon-animation-reference.md`; every clip moving: `tools/anim_page.sh`, `build/animations/index.md`.
  Self-check on the branch: 1954 passed, 3 failed. One was real (the turn list made a fresh game count as unsaved, so Load asked for nothing): fixed, with a test, the 18
  test files that use the campaign screen pass, no second full run. Two are the step timings (17.63 ms, limit 16; 19.12 ms, limit 19) while the owner played another game; `sim/` is untouched on the branch.
  NEXT, small tasks still open: (1) the step timings on a quiet machine, instruction counts say the siege test costs 7 % more since `playtest-3`: count per commit
  (`perf stat -e instructions:u`) and fix the cause; (4) `siege_balance.gd` gate_time together with note 27; (5) old worktrees: the owner has the summary, delete none before he answers.
  Then the town screen (his answers are at the end of `docs/plans/owner-notes-2026-12-23.md`), then notes 16 to 34. Commits after `ac66b45` are not pushed; GitHub needs his OK.
- **WAS (2026-12-23, night):** new main menu (a street of hanging signs), oak buttons on every screen and the pointed panel in rows (owner
  notes 13 and 14) DONE and MERGED to main from `menu-oak` + `--import`; owner task 48, reasons in `docs/decisions.md`. Self-check: 1947
  passed, 2 failed, both step timings (`test_step_cost_siege_2000`, `test_step_cost_at_3000_units`) while the owner played another
  game; the code before the branch fails them the same way at that moment, and the branch changes nothing in `sim/` or `data/`. Run
  the two again on a quiet machine. Also fixed: tests wrote over the owner's autosave; the options screen did not fill the window.
  NEXT: note 12, redesign the town, waits for the owner's answers (four questions: which town first, siege town shape, town screen,
  factions; pick a on all four; a scene must be logical as a place). F1 to F4 stay Hold, Follow, Charge, Halt. PUSHED to GitHub 2026-12-23
  with the owner's OK, without the three screenshots of other games (the unpushed commits were rewritten; the old ones are in the local branch
  `backup/main-with-reference-shots`, never push that one, nor merge `menu-oak`'s old commits). The next push needs his OK again. Merged worktrees `m2`, `p3fix`, `ptfix` can go.
- **WAS (2026-12-23, late):** the owner's eleven notes of the day (`docs/plans/owner-notes-2026-12-23.md`) DONE and MERGED to main from
  `melee-2` + `--import`, owner task 47, numbers in `docs/decisions.md`. Self-check on `melee-2`: 1930 tests passed, 13 failed, one
  test file did not load; all were tests that the new rules outdated (pinned battles, stand-in renderers, the old sound picker), each
  corrected and passing on its own, no second full run; 9 battles and 6 campaigns as before, step timing passes. NOW: note 13, new main menu and buttons, owner picked menu A
  (street) and oak buttons: `docs/plans/menu-and-buttons.md`, branch `menu-oak`. WAITS for the owner's answers: note 12, redesign the town (four questions asked 2026-12-23: which town first, siege town shape, town screen,
  factions; pick a on all four). Not heard by anyone: the new sounds. Not tried on the real desktop: Alt + right
  click. Do not run `gdscript-formatter` on whole old files: it flips them to its other layout and broke `battle_view.gd`. Merged worktrees `m2`, `p3fix`,
  `ptfix` can go. GitHub is at `8d4fbd5`, a push needs the owner's OK.
- **WAS (2026-12-23, night):** PLAYTEST ROUND 3 (siege defence, Beasts, mages, Cult campaign, a quick battle against a town with Rock
  Throwers) DONE and MERGED to main + `--import`; list under "Round 3" in `docs/plans/playtest-2026-12.md`. Last two faults: the front
  of a wall could hardly be aimed at by an engine, and the side of one's own wall meant the ground (`Battle.structure_at`,
  `_point_at`, both by `BattleView.block_box`). Self-check on the final code: exit 0, 182 jobs, 1936 tests, 9 battles, 6 campaigns.
  NEXT: the owner plays (tasks 30 to 46; F and O of task 46 are his to decide). Small, not built: the turn list is lost after a load
  (needs a new save version); cards shift when a regiment dies. Not seen by a tester: the result panel at the end of a quick battle.
  Known: `siege_balance.gd` gate_time. Worktrees `p3fix` and `ptfix` are merged and can go. Pushed to GitHub up to `8d4fbd5` (owner's OK, 2026-12-23).
- **WAS (2026-12-23, evening):** branch `choices-2` MERGED to main + `--import`: playtest choices B, G, I, J, K, L, N, P (14 of 16 now
  built). F (more men on a ladder) measured and NOT built: the defender falls from 2 wins of 4 to 0 of 4. F and O (auto-resolve losses)
  wait for the owner in task 46. Self-check: 1917 passed, 2 failed, both fingerprints of walled battles that L changed on purpose
  (they pass on the commit before L); set to the new values, both files pass, no second full run. NEXT: what the testers did not reach
  (defending a siege, Beast giant, rock thrower and mages, a fought campaign battle, the Cult's campaign). Known: `siege_balance.gd`
  gate_time misses its 30 to 120 s target without engines or ladders (the gate never falls at 1.5 to 1), before and after L. Not
  pushed (owner's OK).
- **WAS (2026-12-23, later):** PLAYTEST ROUND 2 fixed and MERGED to main (`c62c82b`) + `--import`; self-check 1911 passed, the 2 step-time
  tests failed under the testers' load and pass on a quiet machine (15.00 and 15.84 ms). Then MERGED too, from branch
  `turn-report` (self-check exit 0, 1915 passed): turn report (choice D), forecast before a battle (E), battles start in Command mode (H), "Fights by
  himself" (M), trees thin out round the Captain. NEXT: the open choices F, G, I, J, K, L, N,
  O, P of `docs/plans/playtest-2026-12.md` (owner task 46), recommendation first. Testers did not reach: defending a siege, Beast giant,
  rock thrower and mages, a fought campaign battle, the Cult's campaign. Not pushed (owner's OK).
- **WAS (2026-12-23):** PLAYTEST ROUND 1 fixed and MERGED to main + `--import`: all 21 clear faults of
  `docs/plans/playtest-2026-12.md` (branch `playtest-fixes`); choices A to N wait for the owner (task 46). Self-check: 1895 passed, 1 failed,
  `test_step_cost_siege_2000` (16.58 ms, limit 16) under load from another program; main does the same work (61.65 against 61.67 billion
  instructions). NEXT: playtest round 2 with `tools/playtest.sh` (later turns, Beasts, river crossing, Beasts and Cult in
  battle, mages); look at unclaimed troops in a melee. Not pushed (owner's OK).
- **WAS (2026-12-22, late night):** PHASE 9 PART 3 and the owner's notes of the evening (`docs/plans/owner-notes-2026-12-22-night.md`) MERGED to main + `--import` (self-check on `phase-9c`: 1876 tests passed, 7 outdated ones corrected and passing, 9 battles, 6 campaigns), owner task 45: calculated sieges (22 of 24 right, was 13), the turn's battle list, a fourth hero each, battle screen marks, cursors, animation, arrows, quivers, pause menu pictures. Playtest round 1 is done: 70 notes ranked in `docs/plans/playtest-2026-12.md`. RUNNING: its list of clear faults, top down, on branch `playtest-fixes`, worktree `ptfix` (tick each there). NEXT: one self-check, main, then round 2 (the testers' unplayed parts), and the owner's choices A to N. Not judged by anyone: feel in play, sound by ear, frame rate (`tools/perf_game.sh`, owner). Not pushed (owner's OK).
- **WAS (2026-12-22, night):** PHASE 10 BUILT AND MERGED to main: parts 4b (towns), 5 (unit models), 6 (crowd beds, 18 faction music tracks) and 7 (Graphics tab), owner task 44; its exit test is the owner playing. The self-check now runs its jobs five at a time (about 10 min; logs in `build/selfcheck/`): 179 jobs, 1859 tests, 0 failed, exit=0 on `phase-10f`. Not measured: frame rate (`tools/perf_game.sh`, owner). Nobody has listened to the new sound. Not pushed (owner's OK). NEXT: phase 9 Part 3, plan `docs/plans/phase-9-part3.md` (auto-approved), Task 1 calculated sieges: re-fight the shards of `tests/auto_resolve_check.gd` FIRST, the saved fights predate the new melee, weather and terrain.
- **WAS (2026-12-22, end of evening):** Phase 10 part 4 MERGED to main + `--import` (owner task 43). Full check on `phase-10d`: 9 battles, 6 campaigns, parse check pass; test failures were two pinned morale hashes (recorded again, file passes) and the two step-timing tests, which pass on an idle desktop (15.2 ms and 14.2 to 14.6 ms). Not pushed (owner's OK). NEXT: 4b town design: ASK the owner first. Small follow-up: three old tests take 10 to 13 minutes each and set the length of every full check: `test_city_layouts::test_a_battle_ends`, `test_ladders::test_ladders_do_not_cost_the_attacker_the_siege`, `test_battle_panel::test_the_panel_fits_with_every_type_on_both_sides` (a layout test that auto-resolves 12345 men of every type).
- **WAS (2026-12-22, late):** Weather, melee and the fix round MERGED to main 16c39c6 + `--import` (results and open items: `docs/plans/fix-round-2026-12-22.md`; owner task 42). Not pushed (owner's OK). Phase 10 part 4 (terrain and lighting) is built on `phase-10d` (worktree `p10d`): uneven outlines `sim/terrain_shape.gd` used by sim and view, mixed woods, stones, grass, new light. Open there: full check, code map and decisions entry, then main. NEXT: 4b town design, ASK the owner what bothers them most first. The two step-timing tests fail on main too: decide limits or speed.
- **WAS (2026-12-22, night):** Weather (part 3, `phase-10c`) and Total War melee (`melee`) are both merged into branch `melee`, not on main yet: full test run and pinned hashes open. Owner notes of the evening are ONE fix round with a checklist: `docs/plans/fix-round-2026-12-22.md` (branch `hero-auto`, from `melee`; add new notes there). Then: one self-check, main, push is the owner's OK, next part 4 terrain and lighting.
- **WAS (2026-12-22, evening):** PHASE 10 PART 2 (animation) MERGED to main 3406328 + `--import`: part tags in every model (`units.py` `Model.part`), clips in `view/unit_anim.gdshaderinc` from `GameData.ANIM` for man / rider / beast / giant / engine rigs, units always by MultiMesh (Options row removed). Self-check on phase-10b exit=0: 1792 tests, 9 battles, 6 campaigns, AND the two step-timing tests pass on the idle desktop (they failed only while the owner's Wine game ran). Owner tasks 39 (effects) and 40 (animation) open. Known: ram chains slide with the beam; motion numbers are first guesses. NEXT: phase 10 part 3 weather (rules: rain, fog, mud/storm; campaign weather by region): ASK the owner's detail questions before its plan if any remain, then plan `docs/plans/phase-10-part3-weather.md`. llama-server stopped while the owner uses the GPU.
- **WAS (2026-12-22, afternoon):** PHASE 10 PART 1 (battle effects) MERGED to main 9707049 + `--import` (missiles `view/missiles.gd`, held deaths, engine debris + smoke, spell looks `view/spell_fx.gd`, band dust, blood; owner task 39). Self-check on phase-10: 1772 tests pass, 9 battles + 6 campaigns exit=0 (`build/sc_p10a_rest.log` in p10); only the 2 step-timing tests fail (siege 20.90 ms / limit 16, 3000 units / 19): the owner's Wine game used 4 cores all day, main fails them the same; re-run when he is not playing. Free OpenRouter model failed with provider errors every time today: tasks went to tier-careful agents. Owner uses the GPU: llama-server STOPPED, start it again when he says. NEXT: part 2 animation, plan `docs/plans/phase-10-part2-animation.md` (decision: part tags swung in the shader, not VAT), branch `phase-10b`. Effects not yet seen on screen: dust, blood, fire burst (screens via `render_battle_shot.gd --live=S`); arrows too thin from the play distance (tuning for the owner).
- **WAS (2026-12-22 morning):** PHASE 10 (look and sound). Design from the owner's answers `docs/plans/phase-10-design.md` (order: effects, animation (owner: second), weather with rules (rain, fog, mud/storm; campaign weather by region; no night, no magic weather), terrain, models, sound and music per faction, full graphics menu). Part 1 plan `docs/plans/phase-10-part1-effects.md` (6 tasks), branch `phase-10`, worktree `.claude/worktrees/p10`, task worktrees `p10-tN`. Code by `oc-agent --local` first. Local coding agent WORKING (llama-server.service; stop it before playing). Still open from before: full self-check on main after quick battle/music/sounds, the 2 step-timing tests on an idle desktop, push to GitHub (owner OK), owner listens to the new music and sounds.
- **WAS (2026-12-21 late):** AUDIT MERGED to main d8fd22c + `--import`. Leak fix 58aa258 (test_map_panel left two UnitCards unfreed; QA-02 made the exit leak lines fatal). Self-check `build/sc_audit3.log` + `sc_audit3_rest.log` (au-main): 1744 tests pass, no leak lines, 9 battles + 6 campaigns exit=0; only the 2 step-cost timing tests fail (test_siege 19.35 ms limit 16, test_sim_core 3000 units limit 19), and main fails them the same under the same load (main 18.84 vs audit 18.45 ms siege): the desktop was busy (owner's games, about 2 cores). Re-measure on an idle desktop; if still over, the limits need a look (CPU governor powersave, EXPO off). Not pushed to GitHub (main ahead 75). Then (main 4527472..72cb703): quick battle = army builder from the menu, Random per side, builder keeps the last armies; presets dev-only (`--preset`). Music regenerated (first takes were noise), 145 s loops. Focused tests pass; no full self-check since. NEXT: owner chose phase 10 (look and feel): ask clarification questions, then plan. Also asked: a local coding agent on OpenCode (Ollama or llama-server + Qwen3-Coder-30B-A3B, not installed yet).
- **Was (2026-12-21 evening):** all 9 audit tasks MERGED into `audit` (Task 8 at 865d0ad, follow-ups 195d32d, 8d131ca, 5d582ac). The 13:15 self-check on `audit` died mid-run (reboot for the new RX 9060 XT); re-run `build/sc_audit2.log` (au-main) exit=1: 1744 pass, 2 timing fails (test_siege step 19.4 ms, test_sim_core 3000 units; load noise: owner's Wine game on ~3 cores, interleaved A/B main vs audit both 18-25 ms) AND QA-02 (task 8, `10bdee4`) now fails the run on the exit leak lines (6 lines: CanvasItem RIDs, 88 ObjectDB, fonts) that every main self-check since phase 9 printed. No single test file leaks alone; finding the source with `--verbose --fast`. Then fix leaks, re-run when the machine is idle, merge `audit` to main + `--import`. Docs 2026-12-21: no integrated-GPU limits, no Steam Deck frame-rate target, Deck port probably dropped (owner).
- **Was (2026-12-20):** AUDIT FIXES. Owner: implement every item of `docs/plans/audit-2026-12-20.txt`. Plan + owner answers `docs/plans/audit-fixes.md` (9 tasks), branch `audit`, worktrees `.claude/worktrees/au-<n>` (branch au-<n>). Merged into `audit` (worktree `.claude/worktrees/au-main`): Tasks 1-7 and 9 (2026-12-21). Running (tier-careful, resumed 2026-12-21): Task 8 (left: rest of BUG-56, PLAY-18, QA-04 gaps; brief8 has a RESUME NOTE). Left by task 6: OPT-03 (changes results), OPT-08 SideAI snapshot (big refactor), OPT-17 (audit numbers did not reproduce here). Task 7 left: foe banner click, heap Dijkstra. New numbers to judge: AI_RESERVE_WAIT 20 s (task 6), ARMOUR_MIN_FACTOR 0.2 (task 1). Mirror preset winner flipped to side 1 after the u.run fix (task 6). Then 8 (after 6) and 9 (after 5, 6, 7). Note: worktrees commit generated .uid files; remove identical untracked ones before merging. Open notes: task 4 left BUG-28 item 3 (promote: no failure case) and BUG-29 item 4 (fear weighting, refit later); `_horde_recruit` now hires several per turn. Briefs in the session scratchpad (`brief<n>.md` = `t<n>.md` + `common.md`; rebuild from the plan if lost). Next: merge 1-4 into `audit`, then Tasks 5-9, then one full self-check on `audit`, then main.
- **NOW (2026-12-18):** phase 9 Part 1 (UI overhaul) design APPROVED; plan `docs/plans/phase-9-ui.md` (7 tasks), branch `phase-9`, worktree `.claude/worktrees/p9`. Task 1 (display settings, options screen) MERGED (0701b80). Task 2 (campaign clicks) MERGED (56597ba). Task 3 (campaign layout: bottom hero card, army panel, round minimap, End turn) MERGED (c2c3bf9; follow-up fixes c6e84c6: map clicks were swallowed by the marks layer, army upkeep was the faction's, never-seen towns leaked owner; full test suite 1563 pass before the last one-line test fix). Task 4 (hero figures, men shields, town plates, siege hover hint) MERGED (231cd0e, tier-careful; GLM free failed). Task 5 (unit portraits, 69 PNGs from the models, `tools/make_portraits.gd`) MERGED (4e3c2d9; agent stalled uncommitted, finished by main session; `--only=portrait` 3 pass). `test_battle_panel` hangs with no output, also on phase-9 before Task 5: check in the part self-check. Map figures render pale white in xvfb shots, same before Task 4. Task 6 (battle HUD) MERGED (p9-t6, tier-careful, took over an earlier half). Task 7 (tips, hover names) MERGED (ed2ef48; oc-agent Nemotron free after GLM provider errors; follow-up 2d852c9: deploy/siege tips wired, battle tips top-left (they took the tests' clicks), `Settings.file` so tests never write the owner's settings.cfg). Close-out DONE except the main merge: review fix round 89e61c4 (minimap fog leak, view box, Captain card) and ed682a7 (siege hint across refresh, gamepad-deferred list). Final self-check exit=0 (1583 tests, `build/sc_p9ui2.log` in p9). Open: hover-names toggle unproven at runtime (owner checks in task 36); minimap rebuild not timed on a large map. MERGED to main 7ee8f96 + `--import`. NOW: phase 9 Part 2 (owner: start what is answered, menus later): design `docs/plans/phase-9-part2-design.md`, plan `docs/plans/phase-9-part2.md` (7 tasks), branch `phase-9b`, worktree `.claude/worktrees/p9b`. Tasks 1 (hero record, save v11) and 2 (exchange) MERGED into phase-9b (fa3438f). Tasks 3 (wounds; fix 4f3b2d7 death roll syncs rng), 4 (story rules), 5 (36 moments) MERGED (7665b0f). Tasks 6 (screens; fix 846b783 exchange view off-screen) and 7 (computer; fix: weighs traits) MERGED (ce6d199). MERGED to main 71a00f5 after self-check exit=0 (1634 tests, `build/sc_p9b2.log`). Review (8 bugs) fixed and MERGED to main fec8f74 (self-check exit=0, 1643 tests; also: main hero off a taken town cell, a horde with only its troop-less hero is out). Parked: menu redesign (owner refs `docs/refs/owner/`, question: quick battle = ready scenarios or own setup?). Next phase after that: phase 9 Part 3 (hero types 13-16, turn's battle list, calculated sieges) or phase 10; ask the owner. Briefs `brief_p9b_t*.md` in the session scratchpad (rebuild from the plan if lost). Menu redesign: owner answered 2026-12-21: quick battle = build your own army by gold (the army builder), with a Random option that fills an army for the gold. Earlier note: FIRST a menu UI redesign (main menu, quick battle, game menu: too much text and clutter, refs `docs/refs/owner/`), THEN phase 9 Part 2. Part 2 answers so far: TW-style hero armies; recruits stay in the garrison; regiments move between two own armies side by side (drag between card strips); a beaten hero is wounded ~3 turns, ~1 in 10 dies, a skill makes it 0, the main (starting) hero never dies; stories = 3 turn-start text moments per hero type with 2 choices and lasting effects (no map quests); Fight / Auto-resolve stays as is; build way 1 (on the existing hero record and data). Not yet approved: the design doc. Was: phase 9 Part 2 (hero armies): ASK the owner's clarification questions before its plan. Briefs for 5-7 in the session scratchpad, rebuild them from the plan text if lost.
- **NOW (2026-12-16, latest):** PHASE 8 (playable factions) MERGED to `main` (`61eeaba`). Combined self-check on
  `phase-8` exit 0 (1554 tests, 8 battles, 5 campaigns); main's code identical to it, `--import` clean. Owner task 35
  (play each faction, try Hard). **OpenRouter: free models only** (credit spent; `oc-agent`/`or-agent` default
  `z-ai/glm-5.3:free`, fallback `--model nvidia/nemotron-3.5-super-vl:free`, then a Claude tier agent). One full
  self-check per merged part, not per task (owner 2026-12-16).
  Part 5: town kits (Task 1), towns in owner's style (Task 2), Hard AI (Task 3, 7/10 mirror), auto-resolve re-fit
  (fear counted, `AUTO_ROUT_KEEP` 0.85; AUTO 23/24, HOLDOUT 29/32, ROSTER 5/8, LOSER 0.122; **SIEGE still 14/24, target
  18 missed**: the grid only reaches 18-20 with gate/tower weight 0, which breaks HOLDOUT; needs a structural siege term
  (ladders, wall time, tower damage) = open decision for the owner). `AUTO_RAISE_SHARE` 0.3 unchecked (no raised counts
  in the saved fights). Notes `docs/plans/phase-8-notes.md`, decisions "Phase 8 Part 5".
  Open from Part 3/4 reviews, not fixed (AI tuning or owner rule): AI horde hovers near a strong town without
    raiding (`_horde_order`); `_horde_recruit` keeps no gold reserve; a person whose home town is burned loses at once
    (`_check_over`, ruin held by nobody) - ask owner; camp rows show no building picture.
  Also open from Part 4: the scripted Cult/Beasts person bot barely hires (Cult 6 men, Beasts 100); medium/large Humans
  scripted runs fight no battles (old).
  NEXT: phase 9 (Hero armies) is "not planned": ASK the owner's clarification questions before its plan (rule since
  2026-11-27). Old worktrees p8-* and phase-8 can be removed after the owner plays.
- Owner's own tasks (play, listen, decide) live in `docs/owner/user_task.md`: he ticks them and writes comments there. Read
  it first every session; add a new owner task there, never tick one for him. Once his comments are clear, move the
  task (comments verbatim + where they went) to `docs/owner/user_task_finished.md` and keep only open tasks.
- Design and 12-phase roadmap APPROVED by the owner 2026-11-13 (`docs/design.md`, `docs/plan.md`).
- How work runs, owner's choice: subagent per task (superpowers:subagent-driven-development) with model-router tiers;
  main session plans, briefs, checks evidence. Owner said 2026-11-13: work on without asking until the session limit;
  only owner steps and destructive actions stop the work. A new phase plan is approved by the owner before building.
- **Phase 0 DONE 2026-11-14**, merged to `main`. Plan: `docs/plans/phase-0-foundations.md`. Final whole-branch review
  and its fix wave are in git (battle ends when one side is left, units stand on hills, legacy 2D game and `spikes/`
  deleted, `last_stand` wave gap 6 s so it still loads 340-490 units).
- Owner 2026-11-14: "phase 1 plan approved, continue" (approved the phase 1 scope in `docs/plan.md`; the detailed
  task plan is being written to `docs/plans/phase-1-thin-slice.md`).
- Phase 1 plan written (`docs/plans/phase-1-thin-slice.md`, routing table in "Task order and routing"). Task 10
  (names, screens) DONE: owner's picks in `docs/decisions.md` "Names and screens (phase 1)".
- **Owner 2026-11-15: offline for the session; finish phase 1, then write the phase 2 plan and build it, without
  asking.** OWNER STEPs get the best automatic stand-in and stay listed for the owner.
- Phase 1 progress (branch `phase-1`; what each task changed against the plan: `docs/plans/phase-1-notes.md`):
  done 1, 2 (25 -> 15 ms, 5 ms goal missed), 3 (measured on the real GPU in headless gamescope: ceiling 2000,
  default 1.0; `docs/decisions.md` "Battle size (phase 1)"), 4 skipped (slow frames are sim spikes), 5, 6, 7, 8, 10,
  9 (merged 73ad660), 11, 12, 13 (f37439f), 14 (435010b), 15, 16, 17 (merged), 18. **Phase 1 is built**;
  the owner played it 2026-11-15 (`docs/owner/user_task_finished.md` task 1). Selfcheck 272 tests, six scripted battles,
  one scripted campaign, exit 0 (2026-11-15).
  Agent worktrees live in `.claude/worktrees/` (gitignored, `.gdignore`).
- **Phase 2 BUILT 2026-11-15** on branch `phase-2` (Tasks 1-9, then two fixes: placement order from text keys,
  riders batter a gate nobody else can). Selfcheck 359 tests, exit 0; `tests/siege_balance.gd` meets its targets
  (`docs/decisions.md` "Siege balance (phase 2)"). CLAUDE.md, plan.md status, design.md 16 updated.
- **NEXT ACTION:** owner played phase 1 and phase 2 (2026-11-15); his feedback is in "Owner feedback 2026-11-15"
  below, open questions in `docs/owner/user_task.md`. `phase-1` and `phase-2` MERGED into `main` 2026-11-15 (selfcheck
  359 tests, exit 0). Next: write the next phase plan in his order (proper assets, campaign map and town UI, map
  actions, the siege rework, then test again); get it approved before building. Work in worktrees
  (`.claude/worktrees/`), never in the main checkout: the owner plays there (it was on `phase-2` at the merge).
- Owner 2026-11-15: no gamepad; pad testing waits for the Steam Deck phase.
- Open (found in phase A, Task 7): many army banners on one map node run in a row across the map, past its edge.
- Small open items from Task 17: the battle HUD status line shows the faction key ("Humans", "Dead") instead of the
  faction name; a fresh campaign offers auto-resolve on the first siege (odds about 3.2, the hero is 13 % of it).
- Open (Phase A final review): about 20 army banner pins stacked on one map node run off the map (`ui/map_screen.gd`); needs a
  fan-out or a count badge. Also Phase B list: Hexer-style flat shooters can stand in the gate cells (`docs/plans/phase-a-notes.md`).
- Scripted campaign: the Humans' bot wins every seed by turn 42 (only 2 fought battles); balance is the owner's call.
- Owner 2026-11-15: keep 2000 as the unit cap (no sim rule change for 3000).
- A sleep inhibitor (`systemd-inhibit ... sleep 43200`) keeps the desktop awake for this work, started 2026-11-15.

## Owner feedback 2026-11-15 (phase 1 and phase 2 playtests; his words in `docs/owner/user_task_finished.md`)
Next phase order (owner): build proper assets, the campaign map and proper map actions, then test again.
Owner 2026-11-15 (answer to "what felt unfinished"): **how it looks**: UI, design, art and models first; gameplay
later. So the next phase is a look pass (phase 10 pulled forward in part). Brainstorming it with him now (asked if he
wants browser mockups); no design doc or plan yet. Current look, shot 2026-11-15: `build/shots/look/` (flat box map,
grey-rectangle town plan, plain battle ground).
  Look decisions so far (browser mockups, `.superpowers/brainstorm/`): **campaign map = B, an old hand-drawn war map
  on parchment with a grimdark, harsh tone** (owner 2026-11-15; battles stay 3D); **town screen = A, an inked town plan
  on the same parchment**, building drawings grow with level; **menus = A, parchment panels in dark iron
  frames, iron-plate buttons, blood-red serif headings, key + pad button beside every action, Back = Esc + button**.
  **Unit models = A, grim and real** (real proportions, worn armour, muddy cloth, team-coloured tabard and shield;
  the Dead as rotting corpses in rusted gear). Owner then said "you decide, continue": design + plan written,
  `docs/plans/look-pass.md` (branch `look-pass`, worktree `.claude/worktrees/look`). Building it task by task;
  progress notes in `docs/plans/look-pass-notes.md`. Gameplay fixes are the phase after.
  **Look pass BUILT and MERGED into `main` 2026-11-15** (b5871f0): all 9 tasks, whole-branch review fixed, selfcheck
  386 tests exit 0, battle/campaign results unchanged, frame rate in `docs/decisions.md` "Look pass frame rate".
  Notes per task: `docs/plans/look-pass-notes.md` (small open items listed under Task 9).
- **NEXT ACTION (2026-11-16, evening):** **Phase A BUILT and MERGED into `main`** (170011c): all 16 tasks (14 planned
  + owner notes of 2026-11-16: field arena x2 with camera zoom-out 140 m, Ghoul axe), whole-branch review and its fix
  wave (campaign panel key hints, walled-off shooters 90 -> 26 ms/step, deploy camera faces the enemy, right-drag stuck
  over HUD, computer builds its keep). Selfcheck on `main` 443 tests exit 0, `--import` 0 errors. Notes per task:
  `docs/plans/phase-a-notes.md`; numbers in `docs/decisions.md` ("Auto-resolve (phase A)", "Campaign difficulty
  (phase A)"). Owner playtest task in `docs/owner/user_task.md` (task 17): **owner plays after Phase B** (2026-11-16).
- **Owner 2026-11-16 night: "going to sleep, work on auto-approve; when you finish phase B move to the next phase."**
  So: finish Phase B (incl. Task 10 close and merge to `main`), then write the next phase plan (`docs/plan.md` order:
  phase 3 "Battle depth": formations, morale, computer tactics, rivers) and build it without an approval stop; the
  plan goes on `main` at once (cherry-pick). Only destructive actions stop the work. A sleep inhibitor (12 h) started
  2026-11-16 ~22:30.
- **Phase B BUILT and MERGED into `main` 2026-11-17** (c019838): Tasks 1-12 + ladder fix + whole-branch review
  fixes; selfcheck on `main` 570 tests exit 0, `--import` no errors. Notes `docs/plans/phase-b-notes.md` ("Close"
  section lists what waits for the owner). Owner playtest = task 17 (items 9-13 added). Owner question: task 18.
  **NEXT ACTION:** phase 3 "Battle depth" BUILDING (owner: auto-approve, no approval stop). Plan
  `docs/plans/phase-3-battle-depth.md` (12 tasks, on `main` too, 6f4f07b), branch `phase-3`, worktree
  `.claude/worktrees/phase-3`, notes `docs/plans/phase-3-notes.md`, ledger
  `.claude/worktrees/phase-3/.superpowers/sdd/phase-3-battle-depth/progress.md` (gitignored; resume from it).
  Done and reviewed: Task 1 facing (f21d532), Task 2 morale and routing (71779d1), Task 3 markers (06b5fa9), Task 4 shapes (31f0f29), Task 5 rivers in the sim (97e9bf8), Task 6 rivers drawn (bec4685), Task 7 computer field plan (51d0b61; rulings: an outshot weak side and a strong non-holder advance), Task 8 flanks and chase (ee3b79f + notes beadc80), Task 9 river hold and force (edacf4e + review fix b8c77cd). Task 10 river grounds on the map (9b551da + review fix 07c5c7c), Task 11 retreat + auto-resolve re-fit (0f9f18a + fix f37a3ae; AUTO 22/24, HOLDOUT 28/32 with AUTO_MORALE_POWER 6). Next: Task 12 close (whole-branch review, docs, merge to main, owner playtest task), then STOP.
  **Phase 3 BUILT and MERGED into `main` 2026-11-17**: Tasks 1-12, whole-branch review + fix wave (6526487); selfcheck 725 tests exit 0;
  AUTO 22/24, HOLDOUT 28/32; notes `docs/plans/phase-3-notes.md` ("Task 12: close"). Owner playtest: `docs/owner/user_task.md` tasks 17 + 19
  (questions 19a-e) and 18. **NEXT ACTION: wait for the owner's playtest comments; do not start phase 4.**
  **Owner 2026-11-17: after phase 3 he playtests it together with the earlier phases on `main`.** So Task 12 merges `phase-3` into `main`
  (import + selfcheck there) and adds the phase 3 items to the owner playtest; then STOP and wait for his playtest: do not start phase 4.
  **2026-11-17 later:** owner wrote playtest notes in `docs/owner/user_task.md` task 17 (ladder count per turn, doors under the
  walls, how ladders work on Charge, confirm before leaving a siege, longer archer range + a minimum range with weak
  melee, formation hotkeys, morale effect -30..40 %) and answered 18 (climbers open the gate from inside). Not acted on
  yet. He also asked for a UI design pass first: done as a proposal, `docs/plans/ui-design-pass.md` (f4b0083), owner
  task 20 asks which fixes to build. UI skills `game-ui-ux` + `godot-ui-control` installed in `.claude/skills/`.
  Owner answered 19 (a crumble, b yes, c no, d auto-resolve in sieges, e current order) and 20 ("all in proposed order").
  Phase C plan written: `docs/plans/phase-c-fixes-and-ui.md` (0757dd2, 13 tasks + close).
  Owner approved the phase C plan (882be9f) and said "continue, use auto approve": build without approval stops.
  Phase C built on branch `phase-c`, worktree `.claude/worktrees/phase-c`, notes `docs/plans/phase-c-notes.md`,
  ledger `.superpowers/sdd/phase-c-fixes-and-ui/progress.md` in that worktree (gitignored; resume from it).
  **Phase C BUILT and MERGED into `main` 2026-11-18** (1968d32): Tasks 1-12, whole-branch review + fix wave (14677ec);
  selfcheck on `main` 804 tests exit 0, `--import` no errors; AUTO 22/24, HOLDOUT 29/32, siege targets as before
  (gate_time missed since phase 3); numbers `docs/decisions.md` "Phase C", notes `docs/plans/phase-c-notes.md`.
  Owner tasks 17-20 moved to `docs/owner/user_task_finished.md`; new owner playtest task 21.
  Deferred minors to tell the owner or fix later (ledger in the phase-c worktree): a ground order to a group with
  wall troops brings them down; the computer's crumbling side never reads as broken (`side_ai._broken`); ladders cost
  the computer attacker men; banners of class bands overlap near the Captain; pad cannot scroll the map panel.
  Owner played phase C (task 21, 2026-11-19) and asked to fold his notes into the next phase; answers: hire captains
  now, bows 50-90 m by tier, notes first then City depth in one phase. Plan `docs/plans/phase-4-notes-and-city.md`.
  Owner 2026-11-19: "approved, continue with auto approve": build phase 4 without approval stops; Part 1 merges to
  `main` at Task 8 so he can play it. Worktree `.claude/worktrees/phase-4`, notes `docs/plans/phase-4-notes.md`, ledger
  `.claude/worktrees/phase-4/.superpowers/sdd/phase-4-notes-and-city/progress.md` (gitignored; resume from it).
  **Phase 4 Part 1 BUILT and MERGED into `main` 2026-11-20** (2b54c2f): Tasks 1-7, whole-Part-1 review + fix wave
  (5f33c2e); selfcheck on `main` 860 tests exit 0, `--import` no errors. Numbers `docs/decisions.md` "Phase 4 part 1";
  owner playtest task 23. Misses told the owner: AUTO_HOLDOUT 27/32 (target 28), AUTO_SIEGE loss_err 0.168 (0.15);
  defence quick battle at size 1 shows no climbing (80 wall archers kill the Dead first: balance call); bot campaign
  seeds 1-2 no winner by turn 81 (Task 14 re-judges). `phase-4` fast-forwarded to `main`.
  **Phase 4 BUILT and MERGED into `main` 2026-11-21** (23fc870): Part 2 Tasks 9-14, whole-Part-2 review + fix wave
  (0987529), and the owner's task 23 notes (adc1fca: Game menu plate, bows 3.3 / 3.0 s, formations while placing the
  army, river riders no longer chase across). Numbers `docs/decisions.md` "Phase 4 (2026-11-21, close)". Owner playtest
  task 24 (exit test: two campaigns, visibly different cities). Misses told the owner: AUTO_HOLDOUT 25/32, AUTO_SIEGE
  0.179, two armies at once by turn 30, bot campaign no winner by turn 81.
  **NEXT ACTION (owner 2026-11-21): longer battles.** "3 to 5 min" for a normal-size battle between about EVEN armies
  (mirror-like), like Total War / Bannerlord; lopsided battles may stay short. Today: mirror 13.6 s, field 16.6 s, siege
  20 s, defence 39 s (scripted, size 1). His idea: more health per unit. Then re-fight and re-fit auto-resolve (the
  slower bows already moved it), re-check siege_balance, gate times, morale, the scripted campaign; tell him the numbers.
  Owner's pick (2026-11-21, asked in session): "Health + less damage mix", speeds unchanged. IN PROGRESS on branch
  `battle-pace` (worktree `.claude/worktrees/phase-4`): `GameData.TROOP_HP_SCALE` / `TROOP_DMG_SCALE` (troops and Captain,
  not gates or towers; read through `hp_of` / `dmg_of` in `SimUnit.from_data` and `AutoResolve._totals`), `BATTLE_PACE` =
  their ratio divides morale's in-combat costs and rates (flank, rear, charged, outnumbered, aura, crumble). Measured, all
  sides computer: pace 10 -> mirror 45-54 s (whole armies get into contact, so time grows less than the pace); pace 40 ->
  186-189 s; pace 50 (hp x10, dmg x0.2, chosen) -> mirror 199-215 s, field (lopsided) 91 s. Next: tests, sieges (gate
  ~5x slower, towers relatively stronger, SIEGE_TIME_LIMIT 900 s), auto-resolve re-fight + re-fit, campaign, docs, merge.
  2026-11-21 evening: tests re-timed (ce531d6, 934/936); stall rule now "deaths in the window < AI_STALL_SHARE 3 % of
  living troops" (bd18045; a trickle of arrow deaths kept two waiting sides waiting, 2347 s). OPEN: cavalry charges decide
  nothing at the new pace (one first-hit multiplier is ~1/300 of a kill); pace-scaling the bonus makes every 6 m melee
  re-run a x21 hit. A tier-deep agent is designing a "fresh charge" rule (targets: test_flank_ai as written, mirror
  180-300 s). Reference old-pace flank duel: side 1 routs 0.38 at 22 s. Then: auto-resolve re-fit (shards re-fought at
  pace 50: AUTO 22/24 0.246, HOLDOUT 22/32, SIEGE 17/24 0.250; field fit found rng 2, cav 0.5, loss 2.0, jitter 0.3:
  12/12 + 15/16; siege knobs need a hand grid), siege_balance, scripted campaign, docs, merge, owner task.
  Owner 2026-11-21 (asked in session): "Accept, fresh charges": in long battles a flank charge hurts but no longer
  decides alone. Built 72f2776: pace 45 (hp x9, dmg x0.2; mirror 204-236 s, field 73 s), CHARGE_REST 3 s (a charge's extra
  x BATTLE_PACE only after a run and 3 s without hitting), stall per side ("few of MY foes died in the window", AI_STALL
  60 s), test_flank_ai rout test rewritten as "a flank charge does real damage". OPEN: riders' first ten hits are flank or
  rear 11 of 33 (test wants half; passes with AI_STALL 30, but then the Dead flood the bridge at 32 s). Next: one
  coherent pass of the AI timing numbers at the new pace (AI_STALL, AI_FLANK_ENGAGED, AI_COVER_TIME, AI_FORM_TIME) by a
  tier-deep agent against all AI tests, then the auto-resolve re-fit (re-fight shards again: the pace moved to 45).
  Later: 045685e (agent) "a man fighting in the line keeps his foe" (the riders' front hits came from line men re-picking
  the nearest foe every 0.2 s; 31/31 flank or rear now), suite 936/0; dff215b auto-resolve re-fit (AUTO 23/24, HOLDOUT
  28/32 met, SIEGE 19/24 0.241). Then siege_balance showed walls_hold 0/5 (gate breaks at 256 s) and the scripted campaign
  lost at turn 8: gates and towers were unscaled. UNCOMMITTED fix in the worktree: hp_of/dmg_of scale structures too, the
  gate's hp is x TROOP_HP_SCALE inside BattleSim (r.gate_hp scaled back; HUD shows campaign units). Measuring siege_balance;
  then re-fight shards + siege grid again ($CLAUDE_JOB_DIR/tmp/siege_grid.sh), selfcheck, docs, merge, owner task.
  **BATTLE PACE MERGED into `main` 2026-11-22** (0827cde): gate x4 (owner picked x3; x3 let 1.5 x attackers in at 733 s),
  structures scale too, auto-resolve gate weight 2.0 (AUTO 23/24, HOLDOUT 29/32, SIEGE 14/24 missed). Numbers
  `docs/decisions.md` "Battle pace (2026-11-22)". Owner playtest task 25 (plus 24). **NEXT ACTION: wait for the owner's
  comments on tasks 24 and 25.**
  **Owner 2026-11-22: wrote task 25 notes, "continue with the next phase".** Plan `docs/plans/phase-6-notes-and-map.md`
  (Part 1 = his six notes, Tasks 1-7, merge to `main` at Task 7; Part 2 = roadmap phase 6 Map depth, Tasks 8-15), built
  without an approval stop; rulings open to his veto in owner task 26. Branch `phase-6`, worktree
  `.claude/worktrees/phase-6`, notes `docs/plans/phase-6-notes.md`. Tasks 1-4 (+ 3b stat panel, review fix round) committed on
  `phase-6` (5d94169). 2026-11-22 late: Task 5 (pace 8.5, rout spread, gate x3.75) resumed by an agent in the `phase-6`
  worktree; Task 6 (ladder columns) by an agent in `.claude/worktrees/p6-t6` (branch `p6-t6`, merge into `phase-6` after).
  **Phase 6 Part 1 MERGED into `main` 2026-11-23** (492b48b): Tasks 1-6, whole-Part-1 review + fix round (495219a: ladder
  columns kept on other Charges, refill 11 -> 2.4 ms, map Shift+click into own city); selfcheck on `main` 981 tests exit 0,
  `--import` 0 errors. siege_balance --ladders=2: walls_hold 0/5 (as before the phase). Owner playtest task 27.
  (done) Part 2 (Map depth), Task 8 on branch `phase-6` (worktree `.claude/worktrees/phase-6`).
  Tasks 8 and 9 merged into `phase-6` (244b66e). 2026-11-24: Tasks 10 (draw generated maps) and 11 (generated start,
  new campaign screen) resumed by agents in worktrees `p6-t10` / `p6-t11` (the 2026-11-23 agents stopped after 5 min,
  their uncommitted work kept). Task 11 MERGED into `phase-6` (f28d630; selfcheck
  1003 tests exit 0 on `p6-t11`). Task 12 (computer on the map) building in worktree `p6-t12`. Task 10 MERGED (e5a669f); selfcheck on
  `phase-6` with 10 + 11: 1011 tests exit 0 (2026-11-24). Task 12 MERGED (ad9b134); selfcheck on `phase-6`
  1017 tests exit 0. Generated campaigns stalled (8/9 runs reach turn 81, neutrals left): Task 12b ("generated campaigns
  keep moving", targets in its brief / decisions.md) building in worktree `p6-t12b`; Task 13 building in `p6-t13`.
  2026-11-24 evening: owner said "stop for now"; both agents stopped mid-task, their uncommitted work kept in the
  worktrees (`p6-t12b`: campaign.gd, campaign_ai.gd, campaign_data.gd, scripted_campaign.gd; `p6-t13`: map_screen,
  campaign.gd, campaign_help, test_attack_marks.gd, notes). **NEXT ACTION:** resume Task 12b and Task 13 with agents in
  those worktrees (review the diff first, keep what is right), merge both, then Task 14 (saves), then Task 15 (close);
  then phase 7 (Roster) without an approval stop; then ONE owner play task for phases 6 + 7.
  2026-11-26: Tasks 12b (de801b1: muster city, the muster -1 bug fixed, 6 AI tests updated, 8 of 9 generated campaigns end
  with a winner), 13 (ae0aa4d: pips, arrows, report) and 14 (da4f0e6: real save files v3-v6 in `tests/saves`, no migrate
  step needed) committed and MERGED into `phase-6` (944ac4f). Coding jobs now go partly to cheap OpenRouter models via
  `or-agent` (model-router skill, section "OpenRouter workers"). For the owner's play task: on the FIXED map the bot's
  Humans now lose their home at turn 8 (was: no winner at turn 81), most likely the bigger sorties (`AI.keep_home` 0.25);
  a balance call for him.
  **Phase 6 BUILT and MERGED into `main` 2026-11-26**: Tasks 8-14 + 12b, whole-Part-2 review (tier-deep) and one fix round
  (p6-fix2: stranded conquering armies, attack warning for marches home, help zoom/pan, victory text; p6-fix3: rival names
  and colours in battle, map marks computed once, map view kept, unknown ground kinds). Selfcheck on `phase-6` 1046 tests
  exit 0. All 9 generated scripted campaigns end with a winner (turns 26-61); the fixed map: the Dead take the bot's home
  at turn 7 (balance question for the owner's 6 + 7 play task). Numbers `docs/decisions.md` "Muster, attack marks and
  saves".
  **Phase 7 (Roster) BUILDING 2026-11-26**: plan `docs/plans/phase-7-roster.md` (f680c89, 17 tasks, Part 1 Tasks 0-12, Part 2
  13-16), owner veto task 28. Branch `phase-7`, worktree `.claude/worktrees/phase-7`, notes `docs/plans/phase-7-notes.md`.
  Task 0 done (3bf4ea2; baselines in `docs/plans/phase-7-notes.md`: field profile step_avg 12.4 ms alone, limit 13.6).
  Tasks 7 (8a31a9a) and 8 (a379303) MERGED into `phase-7` (10e17bf). Task 1 MERGED (9c9199f: GameData.CLASSES, BEATS lists;
  hashes equal, 1059 tests exit 0, step_avg 12.5). Task 2 MERGED (8e7b941: EFFECTS, ABILITIES, war cry as data, a
  tower war-cry bug fixed; 1071 tests exit 0, hashes equal; or-agent wrote the data blocks). Task 3 MERGED (c9ddab5: brace, shield, vs; Spearman
  brace + x1.25 vs cavalry; last_stand / mirror hashes moved, winners unchanged; 1080 tests exit 0; AUTO 23/24 HOLDOUT
  29/32). Task 4 (mages in the sim + `roster` preset, tier-deep) building in worktree `p7-t4`. **NEXT ACTION:** merge
  Task 4 when it reports, then Tasks 5, 6 in order, then 9, 10 + 11 side by side, 12 close (merge to `main`).
  Use `or-agent` for the plan's "Delegation: yes" pieces.
  **2026-11-27: PAUSED by the owner** for a war-map design pass (brainstorming with him). Task 4 saved as WIP commit
  a470462 on `p7-t4`: 20 mage tests green, mage_check each spell 3-4/5 wins (target met); left: write the measured
  `ai_dps` into `SPELLS` (measured mend 11.8, rot 3.3, grave_fire 43 incl. the swarm match; data has 6 / 1 / 3), rerun
  mage_check, profile, spell screenshots, selfcheck, notes, squash into `feat: mages heal, steady, burn and curse`.
  Owner wants a new campaign map ("lifeless"; free movement like Heroes 3 / Total War, neutral armies, loot, hero levels
  and gear): notes `docs/plans/living-map-brainstorm.md`, proposed as a new phase after phase 7. Battles: regiments like Total War, notes `docs/plans/regiments-brainstorm.md`.
  **Owner 2026-11-27: order = phase 7, then D Living map, then E Regiments (`docs/plan.md`), then 8, 9, 10 (5 Research and 11 Steam Deck deferred, dropped for now). He playtests
  properly after phase 10 (Look and sound); before each new phase plan, ask him clarification questions first.**
  **2026-11-27 later:** Task 4 FINISHED on `p7-t4` (42134fd, squashed; selfcheck 1101 tests exit 0; mage_check mend 4/5,
  steadfast 3/5, grave_fire 4/5, rot 4/5; ai_dps measured, mend counts half; roster baseline 12.20 ms). Review fix
  37459e5 (mage casts before it stabs; no spell through a wall; steadfast 9 m, grave_fire 3.25 m; selfcheck 1103 exit 0).
  **Task 4 MERGED into `phase-7` (1e77ca8).**
  **2026-11-28:** Task 5 (siege class) built on `p7-t5` (565c792; selfcheck 1118 exit 0; one ram vs level 1 gate 193.6 s;
  siege_balance walls_hold 5/5, no_walls 0/5, rams 5/5; field 13.26-13.45 ms, roster 12.07 ms). Review fix 488690c (ram
  count kept and its blow x battle size; a ram alone may not assault; ram ladder_work 0; tests made real; selfcheck 1121
  exit 0). **Task 5 MERGED into `phase-7` (0bde2d3).** Task 9 (eight groups, Split) built beside it on `p7-t9`
  (91b00ce, selfcheck 1133 exit 0), review fix 001b62b (Split of a saved group with the Captain), **MERGED into `phase-7`
  (70c1fbd).** Task 6 built on `p7-t6` (2a30ed0, selfcheck 1146 exit 0), review fix 696bd36 (sanctum
  and workshop kit models; the computer builds barracks 2 to promote; help batches per type; selfcheck 1148 exit 0;
  medium map seed 1 runs to turn 50), **MERGED into `phase-7` (5e337fb).** Frame time on phase-7 alone: field 13.18 /
  13.22 ms, roster 12.12 ms. Task 10 built (81ee707, selfcheck 1169 exit 0), review fix (Ram roof row x0.25),
  **MERGED into `phase-7` (05f0432).** Task 11 built (f0a7a62, selfcheck 1166 exit 0; AUTO 23/24, HOLDOUT 29/32,
  AUTO_ROSTER 4/8 target 6/8 missed, explained in decisions; setup 85 zero losses probed: balance, not a bug),
  **MERGED (cc9874a).** Task 12 started: close docs on `phase-7` (b1a12dd); whole Part 1 review (tier-deep) running.
  Part 1 review done (1 High: mages pull the computer's siege archers to the wall; 1 Medium: war cry buffs engines; 6
  Low). Fix round running in worktree `p7-fix` (tier-careful). Part 2 models started beside it: 13b Beasts (`p7-t13b`),
  13c Cult (`p7-t13c`), both tier-careful, code in separate end-of-file blocks of units.py.
  13c Cult models MERGED (aab36ac), 13b Beasts models MERGED (2b0770f): 49 `_ss.glb` models in all. Fix 248ea7b: the
  Dead's `censer` hid the Chaplain's in units.py (rebuild TypeError), renamed `rot_censer`.
  Part 1 review fixes MERGED (441b4da; field 12.99/13.26 ms alone, roster 11.98 ms). **Phase 7 Part 1 MERGED into
  `main` (54bc10a)**; owner answered user_task 28: towers reach 90 m like the Longbowman (e8e5e8d, merged 506de98), every
  other ruling OK; owner played task 27; tasks 26, 27, 28 moved to finished. Main: --import 0 ERROR, selfcheck 1183 tests
  exit 0 (2026-11-28).
  Open: `tests/siege_balance.gd` (all cases) gave no SIEGE line in 21 min (CLAUDE.md says about 2.5 min); the rams case
  alone ran fine. Find out why in Task 14 (it re-measures sieges, now also with 90 m towers) and re-run auto_resolve_check.
  Owner 2026-11-28: lower mend's rate, no cap: Lamp Sister heals 20 a target (was 40), mage_check mend 4/5, on `phase-7`
  (bdc4ae2), reaches main with Part 2. Task 13 Beasts built (d438ad3, selfcheck 1192 exit 0, war_horn 3/5, field
  13.0 ms) **MERGED into `phase-7` (47d319d)**. Open from 13: a mixed Humans roster loses to any same-gold melee army
  (computer holds shooters/mages back): look at it in Task 16. Now 13d (Cult, worktree `p7-t13d`) and 14 (Mangonel,
  `p7-t14`, also finds why full siege_balance prints nothing) run SIDE BY SIDE (both tier-deep; 15 needs the Cult, so it
  follows 13d).
  **Owner 2026-11-28: "stop right now".** Agents 13d and 14 STOPPED mid-task (nothing committed); their half-done work is
  UNCOMMITTED in worktrees `p7-t13d` and `p7-t14` (both from 47d319d), with notes in each worktree's
  docs/plans/phase-7-notes.md if written. To resume: read each `git diff`, then restart the task in the same worktree
  (brief: continue from the diff) or reset it. Do not start 15 until the owner says.
  **Owner 2026-11-28 later: "continue".** 13d's diff was complete (notes written): main session runs its selfcheck and
  commits it. 14 resumed by a tier-deep agent in `p7-t14` (continue from the diff; also the siege_balance hang).
  **Task 13d MERGED into `phase-7` (a595ff1)**: selfcheck first found 2 help faults (Cult in campaign help, "Sallow
  Covenant do not run"), fixed in the same commit; selfcheck 1202 tests exit 0. No per-task review: Task 16's Part 2
  review covers it. 14 told to merge `phase-7` into `p7-t14` before reporting.
  **Owner 2026-11-28 evening: "continue until you finish this phase", then start the next one (D Living map) by asking
  him the clarification questions first.** Task 15 started (tier-careful, worktree `p7-t15` from a595ff1) beside 14.
  Owner asked if AniCraft (2D vector animation, Adobe Animate clone, Rust) helps animate map/UI: answer given, Godot
  tweens/shaders first; AniCraft only for hand-drawn frame effects later.
  Owner asked how animations will be done: answered (units = scripted Blender skeletons baked to vertex-animation
  textures via OpenVAT in phase 10, design.md 12.2; map/UI = Godot tweens and shaders; effects = particles). Ask him
  in the phase D questions: map animations (marching pins, banners, smoke) in D, and an early unit-animation test?
  Owner 2026-11-28: no parry / block mechanic for now; shields stay a stat bonus (rule unchanged: front arrows reduced).
  Animations (phase 10): timed hit reactions, no physics collision, no shield-facing block animations for now.
  **Task 15 MERGED into `phase-7` (788c1a9)**: quick battle army builder (14 tests, selfcheck 1216 exit 0; shots
  `build/shots/t15/` in `p7-t15`, looked at). Differs: info line instead of tooltips; a built siege is always the
  town layout, right side holds. 14 still finishing in `p7-t14` (told to merge phase-7 788c1a9 before reporting).
  **Owner 2026-11-28: mangonels break walls too.** New Task 14b in `docs/plans/phase-7-roster.md` (breach gap, only
  shooting siege units break walls, order tower -> section -> gate until phase E brings click-to-target, noted in
  `docs/plans/regiments-brainstorm.md`). Order now: 14 merge, 14b (tier-deep, worktree from phase-7), then 16.
  **Task 14 MERGED into `phase-7` (1c1d324)**: f3338d8 + merge 702f439 + test fix 6503a90; selfcheck 1226 exit 0; one
  mangonel breaks a level 1 tower in 120.5 s; mangonels=2 SIEGE: towers all down, defender 1/5; AUTO 23/24, HOLDOUT
  29/32, AUTO_MANGONEL_TOWER 0.5 (4 setups only); field 13.03 ms, roster 12.08 ms. siege_balance never hung: walls_hold
  battles run to 900 s, now one process per battle (--jobs=6), ~15-37 min. Open for 16: roster preset has no mangonel.
  **Task 14b MERGED into `phase-7` (c02d9c7, fast-forward)**: the agent stopped mid-task, the main session finished it
  from its diff. Sections are structure units, a broken one is a breach; one mangonel breaks a level 1 section in 216.9 s;
  2 mangonels vs wall 2: breaches 5/5 at 634.7 s, defender 0/5; AUTO_MANGONEL_WALL 0.5; selfcheck 1241 exit 0; shot
  `build/shots/t14b/breach.png` in `p7-t14b`. Open for the owner: engines in a line each hit their nearest section (fire
  split until phase E click-to-target). Task 16 close done below.
  **PHASE 7 BUILT and MERGED into `main` 2026-11-29** (427974a): exit test `tests/exit_test_p7.gd` (Shield and shot wins 5/6,
  Horse and bow 0/6), Part 2 review (tier-deep) + fix round 5e3efc9 (mangonels keep their section, wall-top summons into
  the town, builder start rules), docs (CLAUDE.md, design 9/10.3/10.4/16, decisions "Roster (phase 7 Part 2)", plan.md),
  selfcheck on `main` 1245 tests exit 0, `--import` 0 errors. Owner play task 29 (phases 6 + 7, questions a-c).
  **NEXT ACTION: wait for the owner's task 29 comments**; then ask clarification questions before the next phase plan
  (feedback memory: ask before each new phase plan).
  **NEXT ACTION:** check + merge 13d and 14 into `phase-7`; then 15 quick battle builder (tier-careful); then 16 close
  (Part 2 review, merge, owner play task for phase 7).
  **Owner 2026-11-24: feedback for phases 6 and 7 together.** After phase 6 merges, write the phase 7 (Roster) plan and
  build it without an approval stop (rulings open to veto in an owner task); then ONE owner play task for 6 + 7.
- (history) Phase B building (2026-11-16): owner said continue with the next phase (no approval stop). Plan
  `docs/plans/phase-b-siege-rework.md` (10 tasks), branch `phase-b`, worktree `.claude/worktrees/phase-b`, notes
  `docs/plans/phase-b-notes.md`, ledger `.claude/worktrees/phase-b/.superpowers/sdd/phase-b-siege-rework/progress.md`
  (gitignored; resume from it). Owner answers: Charger breaks walls; infantry may stand on walls.
  **Owner notes 2026-11-16 evening** (`docs/owner/user_task_finished.md` 17a) added to the Phase B plan: camera stuck in
  deployment (fixed on branch `phase-b-camfix`, worktree `.claude/worktrees/camfix`, merge into `phase-b` once Task 2
  is committed), wall 8 m (Task 9), own control groups (new Task 11), hold Space for ranges (new Task 12), map panel
  icons (Task 6), empty town taken without battle (Task 3). Heroes stay in phase 9 (owner).
  **Task 2 DONE** (30abc84; camera fix merged db9756c; 454 tests). **Task 3 DONE** (0f8551e + review fix 1453ab7, 481 tests;
  scripted campaign now ends at turn 81 with no winner, re-judge after Task 7). **NEXT:** Task 4 (sally) running. Opus subagents hit the weekly limit
  (resets 2026-11-20 22:00): route to tier-careful (Sonnet) or work in the main session until then.
  Phase B list from the Phase A review (small, deferred): ranged units held in the standing gate's cells cannot be hit
  by melee or flat fire (bounded: the gate still falls); a near-even computer-vs-computer auto-resolve can leave the
  winner with no troops (a taken city ends up empty); the battle bed jumps -26 -> -60 dB on pause/end (may click); spec
  says any group may stand on walls, code allows ranged only (`GameData.WALL_GROUPS`) - asked the owner in task 17.
  Unit models are still built
  from simple shapes; "really realistic" (sculpted / AI-generated meshes) is his call after the look test.
- [x] Menus: key / pad button beside each action; campaign map and town reworked (look pass, 2026-11-15).
- [x] Back = Esc plus an on-screen Back button; Enter never goes back (look pass). Pad B: closes menus and the pause panel; decide the rest in phase 11.
- [ ] Campaign map army control is hard to use; needs a better UI. He did not know how to start a siege.
- [x] (Phase A) Siege bug: as attacker, the defending soldiers stood outside the walls.
- [x] (Phase A) Phase 1 campaign: won in about 5 min, the computer opponent seemed to do nothing; units felt weak but he won
      every battle almost without recruiting. Check campaign AI activity and balance.
- [x] Sounds replaced (look pass): arrow, clash1-3, order horn. Owner still to listen (look test).
      ElevenLabs: allowed, all free-account credits may be spent.
- [ ] Siege rework (Total War Warhammer style): siege equipment (ram, tower, ladders) built over turns, faster with
      more soldiers; units with a siege trait (break walls) can assault at once; defenders can sally out; attrition
      during a siege.
- [x] (Phase A) Gate does not open when the defender wants to sally out.
- [x] (Phase A) Walls too thin, make them thicker.
- [x] (Phase A) Garrison placement: almost impossible to set a formation, e.g. put troops properly on the walls or on towers.
- [x] Campaign map: army banner pins are selectable, the panel says what to do next (look pass). Owner to confirm.
- [x] (Phase A) Auto-resolve too generous: he won a whole `phase-2` campaign with auto-resolve only. Rebalance
      (`AutoResolve.strength`; it rates a spearman about 29 swarm units).
- Towers: keep their strength for now, rebalance later (owner). 
- Frame rate in his real window matches the hidden-display numbers (`docs/decisions.md` "Battle size (phase 1)").

## Owner feedback after the look test (2026-11-15; his words in `docs/owner/user_task_finished.md` task 13)
Screenshots: `docs/screenshots/owner/2026-11-15_*.png`.
- [x] (Phase A) Map side panel: text overflows the screen (End turn button pushed off the bottom with a long army list) and the
      panel changes size when an army is selected; the bottom hint line runs into the panel. Fixed-size panel,
      scroll or shorten the army list. (His window was the real 1280x800-ish desktop window, not xvfb.)
- [x] (Phase A) Remove the key / pad hints next to buttons and in the hint lines; show controls only in a tutorial / help.
      (Reverses the 2026-11-15 "show keys next to titles" item: hints belong in a tutorial, not always on screen.)
- [x] (Phase A) Town screen: interactive buildings need real, recognisable art (not ink boxes); the building list panel is
      "terrible": make it like other strategy games, with icons/symbols, easy to read. Reference: Total War: Rome
      (Remastered) menus, mood only.
- [x] (Phase A) Too easy: he won with one manual battle (only a charge order) and two auto-resolves, without recruiting.
      (Auto-resolve already listed as too generous.)
- [x] (Phase A) Pre-battle setup for every battle: place and form up the army before it starts (today only the siege garrison).
- [x] (Phase A) Archers must not shoot through walls; only over walls when their stats allow (range / arc).
- [ ] Battlefield variety: different maps / terrain per battle.
- [ ] Owner 2026-11-18: terrain areas (forests, marshes, hills) are all circles; give them varied, irregular shapes
      (blobs, long strips, clusters), and better assets for them (trees, marsh water and reeds, hill ground). Shapes touch
      the sim too: `BattleSetup` places terrain as circles (`radius`, `TERRAIN_*` in `sim/battle_setup.gd`) and every
      terrain test is a distance check, so a new shape needs a point-in-shape test there, in the nav grid and in the view
      (`view/battle_view.gd`, `ground.gdshader`). Not in phase C; candidate for phase 10 (look) or a light pass earlier.
- [x] (Phase A) Sound: an ambient battle noise bed even when no units are clashing; music later. Arrow still does not sound
      like an arrow.
- Units "look fine"; he waits for animations (phase 10).

## Open, owner-requested (2026-11-14, after the phase 0 playtest)
- [x] Battle size (Tasks 1-3, 2026-11-15: ceiling 2000 measured, 3000 needs a sim rule change): 500 to 3000 units per battle on the desktop at 60 fps, fallback about 1000. Battle size setting
      (one multiplier in the game data), measure `last_stand` at about 1000 / 2000 / 3000 with vsync off; approach C
      (`MultiMesh`) and lighter distant units if B falls short. Phase 1, first task.
- [ ] Command UI: in command mode select specific troops with the mouse (click, shift-click, drag a box) and order
      them, Total War style, beside the four group keys; gamepad way included. Phase 1.
- [ ] Graphics settings menu (resolution, window mode, vsync and frame cap, quality, render scale, presets). Phase 10.
- [ ] Steam Deck test: LAST, phase 11, after version one is complete (owner decision). Never earlier.

## Found by agents, to fix
- [x] (Phase A) About 2000 units in a siege log "Too many instances using shader instance variables" (Godot limit 4096): the
      `instance uniform float flash` in `view/team_colour.gdshader`. Fix before big sieges (phase 2). Found in Task 9.

## Owner playtest of phase 0 (2026-11-14)
- Nothing broken. WASD and the camera in captain (follow) mode are fine. FPS 60 at the `last_stand` peak (vsync cap).
- Map and unit detail come later (art phase, plan phase 10), as planned.
- Not tested by anyone: real gamepad, Steam Deck, edge-pan, Q/E turn direction, frame rate with vsync off.

## Model fixes noted by the owner (do in the art phase, not before)
- [ ] Archer: quiver is in the wrong place (on the hip). It should be on his back. Noted 2026-11-13, owner said not to fix now.
      Where: `tools/blender/units.py`, the archer builder and the shared `quiver` part. Check the Hunter's quiver at the same time.
- **Owner 2026-11-29: "next phase" = E. Regiments.** Answers (regiments everywhere, reinforcements past 2000, card layout B,
  rigid ranks) in `docs/plans/regiments-brainstorm.md`; design `docs/plans/phase-e-regiments-design.md` (builder check
  answered, 9805950) APPROVED by the owner 2026-11-29. Task plan `docs/plans/phase-e-regiments.md` (86891a4) sent to him. Owner OK'd the plan 2026-11-29. **BUILDING**: worktree `.claude/worktrees/phase-e` (branch `phase-e`), subagent-driven; ledger `.claude/worktrees/phase-e/.superpowers/sdd/phase-e-regiments/progress.md` (read it first after a break, trust it + `git log phase-e`). Plan written
  (superpowers:writing-plans, mark Delegation per task for or-agent), get it approved, build. Task 29 still unanswered.
- **Resumed 2026-12-02** (owner: "continue", use model-router + OpenRouter workers): Task 2 DONE (4e6ebbe), e-pure + e-stampede + e-t9b
  merged into `phase-e` (f6f9e35); Task 3 in worktree `e-t3`, Task 13 in `e-t13`, both tier-deep; ledger has the live state.
- **Resumed 2026-12-04** (owner: "continue, use openrouter - opencode"): the 2026-12-02 session died mid-run. Task 14 (oc-agent,
  e-t14 2a93a9f) reviewed OK; phase-e selfcheck rerun; Task 3 finisher in `e-t3`, Task 15 in `e-t15`, oc-agent builder piece in
  `e-t16`. Live state: the phase E ledger.
- **STOPPED by the owner 2026-11-29 ~18:10 ("stop all work and note everything"). NEXT SESSION START HERE.**
  Read the phase E ledger first: `.claude/worktrees/phase-e/.superpowers/sdd/phase-e-regiments/progress.md` (bottom lines).
  - Crash 14:15 explained: systemd-oomd killed the VSCodium scope (Claude Code + all agents + OpenCode) because 4-5 full
    selfchecks ran at once; one `tests/run.gd` alone peaks ~7.6 GB. Guard on main 21dde6d (also on phase-e, e-t10, e-t9b):
    `tools/selfcheck.sh` takes a global flock and runs in a `systemd-run --scope` with MemoryMax=12G (verified: 2nd run
    waits; a 16 GB writer is OOM-killed inside its scope, editor survives). OPEN: why the suite needs ~8 GB (my per-file
    RSS run under `systemd-run --pipe` hung at test_battle_scene; try `--scope` and print VmRSS per file).
  - Branch state (all in `.claude/worktrees/<name>`, none merged into `phase-e` yet; no process left running):
    - `phase-e` f6705ce: Task 2 WIP 0bb88a1 (built + notes written by the dead agent, unreviewed). Open:
      `test_deploy.gd::test_defender_line_on_wall_fills_spots` fails ("just behind the wall"); then selfcheck, field
      screenshot, final commit `feat: regiments in the sim, ranks and march`. A finisher agent was stopped before any edit.
    - `e-t10` 9542046: Task 10 WIP 59d265d (variants, 54 glb). Selfcheck never completed (stopped). Needs selfcheck + review.
    - `e-stampede` 3037444 (= e-t10 + owner model fixes 4636a15 Stampede Lord spikes + mace, 19a8d9b Zealot cleaver,
      3037444 Outrider shield). Owner saw the pictures: "they look better now". Merge e-stampede instead of e-t10.
    - `e-t9b` 28bcfd5: Task 9b WIP dff2b18 (icon per troop). Full selfcheck: 1252 passed, 1 failed = timing test
      test_sim_core step_cost_at_3000 under load 11 (passes alone 19/19); rerun was stopped. Icon sheets sent to the owner's
      phone, no answer yet. Needs selfcheck + review.
    - `e-pure` c3de930: or-agent pieces Battle.line_slots + CommandBar.layout (for Tasks 8/9), done.
    - `e-oc4` 57637ab: oc-agent piece Combat.impact + SimUnit.speed_now + tests/test_impact.gd (2/2 green, diff reviewed
      OK). For Task 4.
    - `e-oc13` 25f3019: oc-agent piece CampaignState.migrate_regiments + tests/test_save_regiments.gd (5/5 green, diff
      reviewed OK). For Task 13.
    - `e-bench-oc` / `e-bench-or` / `e-bench`: benchmark leftovers, can be removed (result in memory + model-router skill).
  - Order next: finish Task 2 (tier-deep) -> merge into phase-e; merge e-pure, e-stampede (Task 10), e-t9b; ONE selfcheck
    on phase-e; then Task 3, 4 (+ e-oc4), 5, ... per the plan. Selfchecks one at a time (the lock enforces it).
  - OpenCode (`oc-agent`) rules learned today: run jobs ONE AT A TIME (two started together hung at init 27 min); it
    beat or-agent/Aider on a whole task (Task 1 bench). Owner wants OpenRouter/OpenCode used for every fitting piece:
    next ones are Task 14 (whole), Task 16 `ArmyBuilder.price`; briefs must say never run the full suite.
  - Owner notes 2026-11-29 in `docs/owner/user_task.md` task 29 (Stampede Lord, Zealot, Outrider) are answered there.

- **Resumed 2026-12-05 evening** (superseded by the 2026-12-06 entry below). Ledger:
  `.claude/worktrees/phase-e/.superpowers/sdd/phase-e-regiments/progress.md` (bottom lines). `phase-e` 35a629d has Tasks 0-8,
  9b, 10, 13-16; full selfcheck 1332/0 exit 0 (2026-12-06 00:35). Siege 2000-unit step guard raised 15 -> 16 ms (Task 3 rigid
  ranks, field measure 8.0 ms vs limit 13.6; phase-e notes). Running: Task 9 in `e-t9` (from 9ce6c8e, needs phase-e merged in),
  Task 11 in `e-t11` (from 35a629d). Then merge both, Task 12, Task 17. Free OpenRouter models first (owner 2026-12-05).
- **2026-12-14: PHASE D Part 2 (heroes and neutral camps): all tasks built, NOT merged to main. Owner said stop.
  NEXT SESSION START HERE.** Plan `docs/plans/phase-d2-heroes-camps.md`, notes `docs/plans/phase-d2-notes.md`.
  Branch `phase-d2` (worktree `.claude/worktrees/phase-d2`) holds Tasks 1-7, 9, 10 merged. Branch `d2-t8` (worktree
  `.claude/worktrees/d2-t8`, based on phase-d2) adds Task 8: camp tuning (weaker guards by hiring level, camp_worth x3),
  xp per beaten man (`HERO_XP_PER_MAN` 0.6), scripted-campaign camp counter via `beaten_by`, docs (CLAUDE.md, design,
  plan, decisions). Last full selfcheck green: d2-t2 (Tasks 1, 2, 6) 1397/0. The d2-t4 run (Tasks 3, 4, 9) had 5
  failures from Task 9's empty groups; three tests ported (`3838322`), focused runs green. The full selfcheck of the
  merged branch was stopped mid-run by the owner's stop.
  To finish: (1) merge d2-t8 into phase-d2; (2) `tools/selfcheck_logged.sh` on phase-d2 under
  `systemd-inhibit --what=sleep:idle` (the desktop suspends after 30 min idle); (3) whole-branch review (tier-careful,
  read-only; it was stopped before reporting); (4) merge phase-d2 to main, `--import`, selfcheck on main; (5) owner
  task 34 "play heroes and camps" in `docs/owner/user_task.md`, plan.md row D done. Open: auto-resolve loss_err up (AUTO
  0.220 vs 0.168, ROSTER 0.304 vs 0.171), not traced.
- **2026-12-13: PHASE D Part 1 (living map) DONE on `main`** (merge a26e46a, selfcheck on main 1375/0 exit 0). Owner
  playtest task 31.
- **2026-12-09: PHASE E DONE on `main`.** Selfcheck on `main` after the 12-06 merge: 1339/0,
  exit 0. Summons settled (00131b9, worktree e-summon): a called troop's blow costs no morale, `SideAI._aim` skips called
  troops, call_fiends 2 per cast / 3 alive; full mage_check: all 10 spells 3/5 or 4/5; selfcheck 1340/0 exit 0. Branch
  e-t11s (WIP hit-weight idea) dropped. Still open, owner's call in task 30: mirror seed 3 at 139 s (7/10 seeds in
  150-210), exit_test_p7 Shield and shot loses to the Dead. Next: owner plays task 30; then the next phase is his pick
  (D living map, or 8). Phase E worktrees (e-*, phase-e, e-fix, e-t11, e-t11s, e-summon) can be removed.
- **2026-12-06: PHASE E MERGED into `main` (00f66c0).** Owner: "yes finish phase E and merge it
  to main". Selfcheck on `phase-e` 1419475: 1339 passed, 0 failed, exit 0. Selfcheck on `main` after the merge was
  STOPPED by the owner ("stop all work", 2026-12-06) before it finished: no failure seen, run it first next session. Task 11 numbers and the "more regiments win" ruling: `docs/decisions.md` "Regiments (phase E
  Task 11)"; notes `docs/plans/phase-e-notes.md` Task 11; review round a21d890 (7 findings, all fixed). Owner task 30
  (play regiments) is open in `docs/owner/user_task.md`; task 29 moved to finished.
  - Open: the summon spells (call_fiends, bind_horror) win 5/5 in `tests/mage_check.gd` (target 3 or 4); not their
    strength, flank/rear morale, outnumber morale, ai_dps or charge impact (all tried). A tier-deep agent was looking in
    worktree `e-t11s` (branch e-t11s); stopped by the owner, its unfinished, unverified edits are the WIP commit on e-t11s.
  - Open: mirror seed 3 runs 139 s (Ruling 12 wants 150 to 210; 7 of 10 seeds inside); `exit_test_p7` Shield and shot
    now loses to the Dead (routs with about 75 % alive), told to the owner in task 30.
  - Worktrees of phase E (e-*, phase-e, e-fix, e-t11, e-t11s) can be removed once e-t11s is settled.
