# Phase C notes

Per task: what differs from `docs/plans/phase-c-fixes-and-ui.md`, measured numbers, what later tasks must know.

## Task 0: baseline (2026-11-17, branch `phase-c` from 882be9f)

`godot --headless --path . -s tests/scripted_battle.gd -- --preset=field --seed=1 --size=1.99 --profile`:

```
BATTLE preset=field winner=0 time=27.3 ... step_avg=9.01 step_max=62.45 peak_units=1988
PROFILE grid=0.82 orders=0.42 think=5.47 move=2.29
```

Budget: a task may add at most 10 % to `step_avg` over the task before it.
