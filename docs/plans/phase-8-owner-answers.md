# Phase 8 (playable factions): the owner's answers, 2026-12-15

Asked before the design (AskUserQuestion, one round). The design (`phase-8-factions-design.md`) builds on these.

- **Scope:** all three in one go. The Dead, the Beasts and the Cult are all made fully playable in this phase, before
  the owner plays it.
- **Economy and towns:** fully own economy. Each faction gets its own resources and building tree, not the Humans'
  buildings renamed.
- **Dead in battle:** all three of: never rout, crumble instead (this exists: `breaks = "crumble"` on every Dead troop);
  cause fear (living foes near Dead regiments lose morale faster); raise fallen (some fallen men, of either side, rise
  as Dead troops during the battle).
- **Campaign start screen:** pick the map size, who is person / computer / absent per faction, the difficulty, and the
  starting hero. His words on difficulty: "the difficulty should not affect how much resources the AI gets, it should
  just be smarter". So difficulty changes how the computer decides, never its gold, troops or income.

Survey of the state before the design (Claude, 2026-12-15): the Dead can already be picked in New Campaign and the
computer already plays the Humans; the AI has no faction-key branches. Buildings and the city look are shared by all
factions. The Beasts and the Cult have `campaign = false`, no heroes, no `CampaignData.HOME` entry. There is no
research system (phase 5 dropped), so the plan's "research names" has nothing to hook into.

Second round (2026-12-15, after "so every clarification question was answered?"):

- **Dead economy:** bones from the dead. A second resource, bones, comes from battles (the fallen of both sides) and
  from graveyard buildings. Troops cost bones and a little gold; no food limit; the army size is capped by binding
  buildings.
- **Beasts economy:** raid and plunder. Little town income; gold and meat come mostly from raiding foe land, burning
  towns and beating camps. Armies feed themselves in foe land and starve at home.
- **Cult economy:** converts from foes. Beaten foes and taken towns give converts, who become zealots for free; gold
  pays for the rest.
- **Town look:** each faction gets its own 3D town kit now (walls, gate, towers, houses, made in Blender), in this
  phase, not in phase 10.

Third round (2026-12-15, after he asked again "so every clarification question was answered?"):

- **Beasts are a horde (his words):** "do it as a horde faction as in Total War games like Attila: every army has its
  own camp / town which expands". So the Beasts hold no towns the usual way: each army carries its own camp that grows
  (buildings, recruits) as it goes. Taken towns are raided and burned (the plunder economy above).
- **Beast sieges (his words):** "colossus breaks gates, plus minotaurs or beasts which can throw big stones / rocks;
  can break walls with them, which would also damage / kill the units on walls". A new stone-throwing beast troop that
  breaks wall sections and hurts the men standing on them; the Colossus batters gates.
- **Difficulty makes the computer smarter in all three:** campaign strategy (gathers before striking, picks weak
  targets, defends threatened towns, builds better), battle tactics (flanks, reserves, focus, mages and abilities),
  hero choices (skills and gear that suit its army, protects strong heroes). Never more gold or troops.
- **Town style approved:** Humans stone walls as now; Dead black barrow stone, bone spikes, crypts; Beasts log
  palisade, totems, hide tents (their army camps); Cult dark brick, braziers, pyres, iron spikes.
