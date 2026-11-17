# Phase 3 notes

What changed against the plan and the measured numbers, per task. Wall-clock numbers (`step_avg`, `step_max`) were taken
on a shared desktop (other sessions run selfchecks at the same time), so read them to about 5 %.

## Baseline (before Task 1)

Commit 6f4f07b (`docs: phase 3 battle depth plan`).

2000-unit step cost, `godot --headless --path . -s tests/scripted_battle.gd -- --preset=field --seed=1 --size=1.99 --profile`
(the flags exist in `tests/scripted_battle.gd`):

```
BATTLE preset=field winner=0 time=24.1 survivors=0{hero:1,archer:238,recruit:159,spearman:309};1{} step_avg=11.95 step_max=78.37 peak_units=1988
PROFILE grid=0.82 orders=0.14 think=8.65 move=2.33
```

The six scripted battles and the campaign (`tools/selfcheck.sh`, seed 1), "before" for the whole phase:

```
BATTLE preset=skirmish winner=0 time=68.5 survivors=0{hero:1,hunter:5,recruit:8};1{} step_avg=0.07 step_max=0.41 peak_units=35
BATTLE preset=last_stand winner=1 time=39.3 survivors=0{};1{swarm:248,shooter:29,charger:42} step_avg=0.48 step_max=4.21 peak_units=328
BATTLE preset=mirror winner=1 time=14.0 survivors=0{};1{archer:14} step_avg=0.29 step_max=2.15 peak_units=120
BATTLE preset=field winner=0 time=17.5 survivors=0{hero:1,archer:120,recruit:80,rider:9,spearman:157};1{} step_avg=5.49 step_max=33.05 peak_units=1001
BATTLE preset=siege winner=0 time=20.2 survivors=0{hero:1,archer:91,recruit:100,rider:50,spearman:148};1{} step_avg=4.49 step_max=32.68 peak_units=761
BATTLE preset=defence winner=0 time=38.2 survivors=0{hero:1,archer:72,recruit:60,spearman:100};1{} step_avg=3.13 step_max=40.39 peak_units=941
CAMPAIGN seed=1 turns=81 result=none battles=9 fought=9 calculated=0 cities=0,1,1,0 winner=-1 changes=10 took=humans:5,dead:5 recruited=humans:730,dead:2890
```

Siege balance (`godot --headless --path . -s tests/siege_balance.gd`, ladders=0, 171 s), the siege baseline for later
tasks. Facing applies in every battle, sieges included (controller ruling), so this is measured before and after Task 1.
Before:

```
SIEGE ladders=0 case=walls_hold wins=5/5 gate_break_s=- time_s=95.2 breaks=0 lost_whole=0 attackers=1117 ratio=1.50 target="defender wins >= 3/5"
SIEGE_WALLCLOCK case=walls_hold s_per_battle=10.5
SIEGE ladders=0 case=gate_time wins=5/5 gate_break_s=- time_s=95.2 breaks=0 lost_whole=0 attackers=1117 ratio=1.50 target="gate_break_s 30 to 120"
SIEGE ladders=0 case=no_walls wins=0/5 gate_break_s=- time_s=9.7 breaks=0 lost_whole=5 attackers=1117 ratio=1.50 target="defender wins >= 2 fewer than walls_hold"
SIEGE_WALLCLOCK case=no_walls s_per_battle=2.5
SIEGE ladders=0 case=assault wins=0/5 gate_break_s=29.5 time_s=51.0 breaks=5 lost_whole=0 attackers=1861 ratio=2.50 target="defender wins <= 1/5, lost_whole=0"
SIEGE_WALLCLOCK case=assault s_per_battle=21.7
SIEGE_RUNTIME s=173.7
```

Of the four targets: `walls_hold` (defender wins >= 3/5) is met, `no_walls` (5 fewer defender wins than with walls) is
met, `assault` (defender wins <= 1/5, lost_whole=0) is met. `gate_time` (gate breaks 30 to 120 s) is **not met on the base
commit already**: the gate never breaks in 95 s with 1117 attackers (`gate_break_s=-`); only the assault case breaks it.
Not changed by this phase.

## Task 1: Facing: flank and rear hits, braced from the front only

Done as the plan says: `GameData.FLANK_COS` 0.5, `REAR_COS` -0.5, `FLANK_DMG` 1.25, `REAR_DMG` 1.5; `Combat.FRONT/FLANK/REAR`,
`Combat.hit_side` (always `FRONT` for a ranged attacker or a structure target), `Combat.damage` multiplies melee hits by
the side's factor, `Combat.charge_applies` braces standing infantry against a front hit only; the `hit` event has `side`;
a unit in a band that has no target and stands at its slot (`SLOT_TOLERANCE`) takes the band's facing; help page 4
`BattleHud._field_help()` ("FIELD RULES", FACING paragraph from `GameData`), the charge line on page 2 now says "stands
still and is hit from the front".

Differences from the brief:
- A FOLLOW band faces `side.facing` (the follow formation's heading), not `band.facing`: a FOLLOW band's own `facing` is
  only a copy made when it was created and goes stale as the Captain turns the formation. A HOLD band uses `band.facing`.
- `tests/test_sim_core.gd::test_field_hash_unchanged` changed on purpose: 3875844776 -> 2354434292 (the rule changes the
  field battle, as intended).
- `CLAUDE.md` says "four help pages", and the `--shot` doc comment in `game/battle.gd` lists `_help4.png`.

Measured after the change (same commands, same machine):

```
BATTLE preset=field winner=0 time=23.0 survivors=0{hero:1,archer:238,recruit:159,spearman:303};1{} step_avg=12.46 step_max=79.27 peak_units=1988
PROFILE grid=0.84 orders=0.15 think=9.06 move=2.41
```

2000-unit field `step_avg` 11.95 -> 12.46 ms (+4.3 %, limit +10 % per task); `think` 8.65 -> 9.06 ms (the new slot
test in `_think` and `hit_side` in `_hit` are the cost).

The six scripted battles and the campaign, after (selfcheck exit 0, TESTS passed=582 failed=0):

```
BATTLE preset=skirmish winner=0 time=68.9 survivors=0{hero:1,hunter:4,recruit:7};1{} step_avg=0.07 step_max=0.43 peak_units=34
BATTLE preset=last_stand winner=1 time=39.4 survivors=0{};1{shooter:33,swarm:266,charger:31} step_avg=0.53 step_max=4.68 peak_units=330
BATTLE preset=mirror winner=1 time=14.0 survivors=0{};1{archer:14} step_avg=0.29 step_max=2.16 peak_units=120
BATTLE preset=field winner=0 time=17.2 survivors=0{hero:1,archer:120,recruit:80,rider:1,spearman:156};1{} step_avg=5.65 step_max=33.42 peak_units=1001
BATTLE preset=siege winner=0 time=20.2 survivors=0{hero:1,archer:93,recruit:100,rider:50,spearman:148};1{} step_avg=4.49 step_max=32.51 peak_units=761
BATTLE preset=defence winner=0 time=38.2 survivors=0{hero:1,archer:72,recruit:60,spearman:100};1{} step_avg=3.18 step_max=39.87 peak_units=941
CAMPAIGN seed=1 turns=81 result=none battles=8 fought=8 calculated=0 cities=0,1,1,1 winner=-1 changes=9 took=humans:4,dead:5 recruited=humans:740,dead:2830
```

Moved: `skirmish` (14 -> 12 of ours left, hero included), `last_stand` (the ghoul side wins with 248/29/42 -> 266/33/31 left), `field`
(same winner, riders left 9 -> 1: riders charge into the sides and backs of standing infantry now, and are hit from
behind themselves). `mirror`, `siege` (archers 91 -> 93 only) and `defence` hardly moved. The scripted campaign went
from 9 to 8 fought battles and different recruits (a different course, still ends without error).

Siege balance after (ladders=0, 171 s):

```
SIEGE ladders=0 case=walls_hold wins=5/5 gate_break_s=- time_s=95.2 breaks=0 lost_whole=0 attackers=1117 ratio=1.50 target="defender wins >= 3/5"
SIEGE_WALLCLOCK case=walls_hold s_per_battle=10.4
SIEGE ladders=0 case=gate_time wins=5/5 gate_break_s=- time_s=95.2 breaks=0 lost_whole=0 attackers=1117 ratio=1.50 target="gate_break_s 30 to 120"
SIEGE ladders=0 case=no_walls wins=0/5 gate_break_s=- time_s=9.0 breaks=0 lost_whole=5 attackers=1117 ratio=1.50 target="defender wins >= 2 fewer than walls_hold"
SIEGE_WALLCLOCK case=no_walls s_per_battle=2.2
SIEGE ladders=0 case=assault wins=0/5 gate_break_s=29.5 time_s=50.6 breaks=5 lost_whole=0 attackers=1861 ratio=2.50 target="defender wins <= 1/5, lost_whole=0"
SIEGE_WALLCLOCK case=assault s_per_battle=21.6
SIEGE_RUNTIME s=171.2
```

Results are the same as before to the printed digit (`time_s` 95.2, 9.7 -> 9.0 for `no_walls`, 51.0 -> 50.6 for
`assault`); the same three targets are met, `gate_time` is still not met, as before. No siege was retuned.

Look: `--shot=build/shots/t1`, `t1_help4.png` (FIELD RULES, five lines, fits the panel, 18 px text) and `t1_help2.png`
(the longer charge line still fits the panel width) read fine at 1280x800.
