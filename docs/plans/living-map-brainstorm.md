# Living map: brainstorm notes (2026-11-27)

Status: **brainstorm, not a design yet.** No approach chosen, nothing approved for building. The owner's words are
quoted; everything else is a proposal he has not yet confirmed unless marked "owner".

## Why (owner)

The current campaign map is "lifeless": the movement mechanics are dull and there is a "lack of variety like neutral
enemies and other possible loot for levelling heroes". He wants a different map, "like Heroes of Might and Magic 3 ...
or like a Total War campaign map with the neutral armies, but not this campaign map which we have now".

His notes in `docs/owner/user_task.md` (2026-11-27), verbatim:

> The map should be more varied, there could / should be distance only 2 between each towns, there should be less
> neutral towns. We should create other things on the map like neutral armies which could be defeated for equipment for
> the hero. This part will be when we create that the hero could have equipment which would boost him and his army; the
> equipment would work like Heroes of Might and Magic 3. Better control for moving units between garrison and army.

Also (2026-11-27, in the session): "maps should be scrollable through mouse, you should be able to scroll up and down
through mouse" (he later removed this from his task list; keep it as a want for the new map's controls).

## What the new map should have (as understood, owner said "ok note it")

1. **Free movement**, as in Heroes 3 or Total War: the army walks across the land, not stop to stop on the road net
   (today: `CampaignData.ARMY_MOVES` = 2 road steps per turn). The reach for this turn is shown (Heroes 3: green /
   red arrow path; Total War: a shaded area). Ground affects movement.
2. **A living, varied map**: colour and landscape instead of black ink on parchment; each campaign different; towns
   about 2 turns apart; fewer neutral towns.
3. **Things to do between towns**: neutral armies guarding places; loot for beating them.
4. **Hero growth**: the hero levels up and wears equipment (Heroes 3 artifacts) that boosts him and his army.
5. **Better control for moving troops between garrison and army.**
6. Mouse-wheel scrolling of the map.

Copying rule (agreed 2026-11-27): genre conventions, mechanics and layouts like Heroes 3 / Total War are fine; their
art, names, icons, exact data tables and one-to-one screens are not. Our own names and look.

## Proposals waiting for the owner

- **Where it fits:** a new phase "Living map" right after phase 7 (Roster) finishes; it pulls phase 9's neutral camps
  and hero gear forward (`docs/plan.md` phase 9, owner note 2026-11-22). Reason: the map rewrite touches movement, the
  computer's turns, map generation, saves and the battle hand-over; finishing phase 7 first avoids building on a
  half-changed base. Owner did not object ("ok note it"); confirm when the plan is written.
- **Look:** painted top-down like Heroes 3, or a 3D landscape like Total War. Not decided; show mockups.
- **Approaches** (not yet laid out): a real free-movement map (tile or nav-mesh movement; big rebuild of `campaign/`,
  `campaign_ai.gd`, `map_gen.gd`, saves) against a Heroes-3-like feel on top of the road net (denser stops, walking
  hero, green / red path, objects on stops). The owner named the movement mechanics as a problem, which points at the
  first.

## Next

The owner wants to talk about the battles next; then come back here for the approaches and the look.
