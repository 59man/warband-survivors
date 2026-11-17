# Phase C notes

Per task: what differs from `docs/plans/phase-c-fixes-and-ui.md`, measured numbers, what later tasks must know.

## Task 0: baseline (2026-11-17, branch `phase-c` from 882be9f)

`godot --headless --path . -s tests/scripted_battle.gd -- --preset=field --seed=1 --size=1.99 --profile`:

```
BATTLE preset=field winner=0 time=27.3 ... step_avg=9.01 step_max=62.45 peak_units=1988
PROFILE grid=0.82 orders=0.42 think=5.47 move=2.29
```

Budget: a task may add at most 10 % to `step_avg` over the task before it.

## Task 1: morale -35 %, the Dead crumble, rally takes the current order (2026-11-17)

As planned (Rulings 1 to 3), with these details:

- `MORALE.loss_scale = 0.65` is applied in `BattleSim._shake` (so every loss: ally death, flank, rear, charged, hero fall) and to
  the outnumber drain in `_morale_step`; gains unchanged. `_shake` clamps morale at 0.
- `SimUnit.breaks` (`"rout"` default, `"crumble"` on swarm, charger, shooter) and `SimUnit.crumbling`. `BattleSim._break` decides
  at morale 0: rout or crumble (event `crumble`, once). `_crumble` runs on the unit's own think from `_morale_step`: stops above
  `waver_at x max_morale`, else loses `crumble_rate x max_hp` per second and dies through the new `_die` (the death block lifted
  out of `_hit`, unchanged). A crumbling unit is not routed, so the end rule, `fighting`, groups and orders see it as fighting.
  `morale_marks` and `morale_counts` show it as routing (red); `wavers` excludes it. `_update` stops after a think that killed it.
- Rally: `BattleSim._rally`. A routed unit is skipped by `group_ids`, so an order to its group never reached it. On rally it stays
  in its band while another living, un-routed member is in it; otherwise it joins its class band (`_join_class_band`), which holds the
  order the group has now, and takes that band's shape.
- Help page (`BattleHud.help_pages`, the morale paragraph): the rally takes the band's current order, the Dead crumble (numbers from `GameData.MORALE`).
- `AutoResolve` reads `morale` only: no change. It needed a re-fit though (below).
- Existing tests changed: the morale numbers in `tests/test_morale.gd` are multiplied by `loss_scale`; tests that route a "dead" side now
  use spearmen (swarm crumble); `test_river_ai` checks the holder's line at 20 s and 40 s instead of 20 s and 60 s (the Dead no longer
  run, so the crossing battle is over by about 59 s instead of still running at 60 s).

Numbers (same machine, same day; baseline run from `git archive` of 882be9f+docs):

| | before | after |
|---|---|---|
| `--preset=field --seed=1 --size=1.99 --profile` step_avg | 9.01 (9.12 on a rerun) | 10.09 (10.08, 10.31 first run) |
| profile think | 5.46 | 6.58 |
| `--preset=last_stand` (no morale) step_avg | 1.34 | 1.30 |
| field battle time | 27.3 s | 26.1 s |

step_avg is +12 %, over the 10 % budget by 2 points. The code added to the hot path is one `if u.crumbling` per morale think; the
`last_stand` preset, which runs no morale, is unchanged. The rise is the battle itself: fewer units rout, so more of them think (a
routed unit's think is cheap). Reported as a concern; nothing was done about it.

Auto-resolve (12 `--fight` shards, then the report):

    with AUTO_MORALE_POWER 6 (old):  AUTO agree=18/24 loss_err=0.215   AUTO_HOLDOUT agree=23/32 loss_err=0.185   AUTO_SIEGE agree=21/24 loss_err=0.139   AUTO_LOSER loser_err=0.132
    re-fit, AUTO_MORALE_POWER 1:     AUTO agree=22/24 loss_err=0.161   AUTO_HOLDOUT agree=29/32 loss_err=0.160   AUTO_SIEGE agree=21/24 loss_err=0.139   AUTO_LOSER loser_err=0.128

`tests/auto_resolve_fit.gd --weights=6,1 --powers=0,1,2,3,4,5,6,7,8,10`: the best power is 1 (fit 11/12, held 16/16); 2 and 3 give held 14/16; 4 and
up fall to 13/16 and below. Calmer morale makes a troop's morale worth less than its hit points say, so the exponent fell from 6 to 1.
`CampaignData.AUTO_MORALE_POWER = 1.0`; the other `AUTO_*` knobs are unchanged. Sieges run no morale: `siege_balance` not re-run.
