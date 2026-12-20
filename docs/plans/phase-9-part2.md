# Phase 9 Part 2: Hero armies (plan, 2026-12-20)

Design: `docs/plans/phase-9-part2-design.md`. Branch `phase-9b` from `main`, worktree `.claude/worktrees/p9b`; each task
in its own worktree `p9b-tN` from `phase-9b`. Task code first by `oc-agent` (free models), else a `tier-careful` agent.

## Global rules

- Layers talk downward only (CLAUDE.md "Files"). Balance numbers only in `data/`. Every faction can be person or
  computer; the computer gets no information past the fog (`known_city`, `sees_army`).
- Tests with `godot --headless --path . -s tests/run.gd -- --only=<part>`; no full self-check in task agents.
- Mouse and keyboard only; new mouse-only controls go under "Gamepad deferred to phase 11" in `docs/decisions.md`.
- Commit named files only, message ends with the Co-Authored-By line.

### Task 1: hero record fields and save version 11

**Files:** `campaign/heroes.gd`, `campaign/campaign_state.gd`, `data/campaign_data.gd`, `tests/test_hero_record.gd`,
`tests/make_save_fixture.gd` run, `tests/saves/v11.save`.
- [ ] Test: `Heroes.new_record` has `main = false, wounded = 0, won = 0, took = 0, story = 0, traits = []`; a record
  with `traits = [{army_dmg = 0.1}]` adds 0.1 to `Heroes.effect(rec).army_dmg`; a v10 save loads with the defaults
  and each faction's first army (lowest id) `main = true`; a new campaign's starting army per faction has `main = true`,
  an army raised later `main = false`.
- [ ] Code: the fields; `Heroes.effect` merges `traits`; `CampaignData.SAVE_VERSION = 11` and the migration in
  `campaign_state.gd` where older versions are upgraded; the starting armies' records `main = true`.
- [ ] Write `tests/saves/v11.save` with `tests/make_save_fixture.gd`; `--only=save` and `--only=hero` pass. Commit.

### Task 2: exchange between armies

**Files:** `campaign/campaign.gd`, `tests/test_exchange.gd`.
- [ ] Test: `can_exchange(a, b)` is "" for two own armies on neighbouring cells or in one town, a reason otherwise
  (other faction, two cells apart, the target at `ArmyPanel.REGIMENT_CAP` moved to `CampaignData.ARMY_CAP` = 20, the
  giver wounded); `exchange(a, rid, b)` moves the regiment (ids kept), returns false when not allowed and changes
  nothing; moving the last regiment leaves `a` with a hero and no troops.
- [ ] Code: `CampaignData.ARMY_CAP` (the army panel reads it), `can_exchange`, `exchange`. Commit.

### Task 3: wounded and dead heroes

**Files:** `campaign/campaign.gd`, `data/campaign_data.gd`, `data/game_data.gd` (skill `hard_to_kill`, effect key
`deathless`, in every hero type's `skill_weights`), `campaign/heroes.gd` (`EFFECT_KEYS`), `tests/test_wounds.gd`.
- [ ] Test (seeds chosen so the roll is known): a beaten hero is wounded `HERO_WOUND_TURNS` at the nearest own town; at
  his faction's next `HERO_WOUND_TURNS` turn starts the count goes to 0; while > 0 `can_march` gives a reason and
  `can_exchange` refuses to take regiments from him; with the death roll the army is removed and the gear still
  returned; `main` and `deathless` never die; the same seed gives the same result.
- [ ] Code: `HERO_WOUND_TURNS = 3`, `HERO_DEATH_CHANCE = 0.1` in `CampaignData`; the roll in `hero_escape` with the
  campaign generator; the count-down at a faction's turn start; `can_march`. `won` +1 for each winning hero
  (`_battle_xp` place), `took` +1 when his army takes a town (`_take_city`). Commit.

### Task 4: story rules

**Files:** `campaign/campaign.gd` (`story_due(army) -> Dictionary`, `choose_story(army, i) -> bool`), `data/game_data.gd`
(`HERO_STORIES` with ONE placeholder moment per hero type), `tests/test_stories.gd`.
- [ ] Test: no moment before its trigger; due after it (level, won, took); `choose_story` applies the choice's effect
  (trait into `traits`, skill within max, item to the pack, gold to the faction, xp through the level rules) and
  `story` +1; one moment per hero per turn; a dead hero's story ends; every `HERO_STORIES` effect key is known
  (`Heroes.EFFECT_KEYS` or trait/skill/item/gold/xp).
- [ ] Code. Commit.

### Task 5: the 36 moments (writing)

**Files:** `data/game_data.gd` (`HERO_STORIES`). Grimdark, our own world (`docs/design.md` "Setting and tone"), each
hero type's voice from its unit block. 3 per type, triggers spread (level 2-3, a few battles won, a town taken),
choices of about one skill's weight, a real trade-off (gain and cost). `--only=stories` passes. Commit.

### Task 6: screens

**Files:** `ui/army_panel.gd` (Exchange plate and the two-strip view), `ui/story_panel.gd` (new `StoryPanel`),
`ui/map_screen.gd`, `ui/hero_card.gd`, `ui/hero_panel.gd` (traits), `view/map_view.gd` (a wounded mark on the figure),
`ui/campaign_help.gd`, `tests/test_exchange_ui.gd`, `tests/test_story_panel.gd`.
- [ ] Test: Exchange plate shown only when `can_exchange` allows with some own army; a card click moves the regiment
  through `Campaign.exchange`; the story panel shows at turn start when `story_due`, its choice plates show the effect
  in numbers and call `choose_story`; the hero card shows "Wounded n".
- [ ] Code, screenshots at 1280x800 and 1920x1080 (exchange view, story panel, wounded hero card), look at them. Help
  page text for exchange, wounds and stories. Commit.

### Task 7: the computer

**Files:** `campaign/campaign_ai.gd`, `tests/test_campaign_ai_heroes.gd`.
- [ ] Test: two own armies side by side: the weaker's regiments move to the one with the better hero until it is full;
  a due story is chosen (the choice with the higher `Heroes.value` gain); a wounded army stays put.
- [ ] Code. Commit.

### Close-out

- [ ] Merge the task branches into `phase-9b`; full self-check `build/sc_p9b.log` until `exit=0`.
- [ ] Screenshots; docs (`CLAUDE.md` files, `docs/plan.md`, `docs/decisions.md`); owner task (play two armies, a story,
  a lost hero).
- [ ] tier-careful review, one fix round; merge into `main` (no approval needed, owner 2026-12-20).
