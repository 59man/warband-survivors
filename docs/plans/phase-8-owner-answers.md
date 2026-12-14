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
