# Audit fixes (2026-12-20)

Source: `docs/plans/audit-2026-12-20.txt`, an outside audit (static read plus headless probes) of an older checkout
(save version 10, before phase 9 Part 2). It lists 56 bugs (BUG-), 36 optimisations (OPT-), 18 playtest items (PLAY-)
and 10 tooling items (QA-), each with files, root cause, fix and check. Line numbers are approximate: every task reads
the code first, and an item that is already fixed or wrong for the current code is reported as such, not forced.

Owner, 2026-12-20: "implement all the improvements and the bug fixes, everything". Answers to the four questions:

1. BUG-03: a faction loses only when it has no towns left (a horde: no armies). Losing the home town no longer ends the
   campaign.
2. Balance (PLAY-12, PLAY-13): apply the audit's numbers, check them with scripted campaigns of all four factions.
3. Big items: everything. PLAY-05 with new sound files, PLAY-07 with arrow ammunition, OPT-27 MultiMesh units tried.
4. Gamepad parts (BUG-15 pad A, BUG-45, BUG-46 pad glyphs) stay deferred to phase 11; listed in `docs/decisions.md`.
   No key labels beside buttons (owner rule): BUG-46 adds no new key text to plates.

Branch `audit`, one worktree per task under `.claude/worktrees/au-<n>`. Tasks follow the audit's section 7 sessions.
Task agents run only `--only` tests of the files they touch; one full self-check on `audit` after the merge.

| Task | Items | Main files |
|---|---|---|
| 1 | BUG-01..05, BUG-33 | data, campaign.gd, battle.gd, battle_setup.gd |
| 2 | BUG-06..11, 41, 42, 49, QA-03 | battle_audio, battle.gd picking, hero_card, command_bar, ui_theme, battle_view, tips, unit_card |
| 3 | BUG-12..19, 50, 51 | city_screen, map_screen, town_plate, hero_panel, level_up_panel, map_view, campaign_scene |
| 4 | BUG-20..29, 40, 53 | battle_sim, side_ai, game_data, campaign, campaign_ai, auto_resolve |
| 5 | BUG-30..32, 43..46, 52, PLAY-04, PLAY-05 (code) | campaign_scene, options, settings, army_builder, battle, hud, top_bar, ui_sound, audio |
| 6 | OPT-01..17, BUG-34..39 | sim, campaign perf |
| 7 | OPT-18..36, BUG-47, 48, PLAY-14, 15, 17 | view, map and UI redraws |
| 8 | PLAY-01..03, 06..13, 16, 18, QA-01, 02, 04..10, BUG-54..56 | siege AI, balance, tooling |
| 9 | PLAY-05 sound files, PLAY-07 ammo, OPT-27 MultiMesh | assets, sim, unit_renderer |

Checks per task: the `--only` tests the audit names for its session plus a new regression test per bug fix. Visible
changes get xvfb screenshots. Perf items compare `tests/scripted_battle.gd --profile` before and after.
