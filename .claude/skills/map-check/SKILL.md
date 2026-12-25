---
name: map-check
description: Use when changing or judging the generated campaign map or a battlefield in this game (roads, rivers, bridges, towns' places, woods, hills, marshes, new kinds of land, deployment ground), and before calling a map good, done or ready to show. Not for models (blender-asset-check).
---

# Check of the campaign map and the battlefields

Maps are made by code from a seed, so one good map proves nothing. Count faults over many seeds, then look at pictures.

## Order of work

1. **Count before the change:** the two commands below. Keep the lines.
2. **Change the generator**, never one map. The cause, not a repair afterwards, unless the repair is the rule (then it has a test).
3. **Count again** over the same seeds, and over all sizes. A new kind of fault gets its own count first, seen above zero, then the correction.
4. **Look at pictures** of at least three seeds and go through the list at the end.
5. **Say in the reply** the counts before and after, which pictures were looked at, and what was not checked.

| What | Command |
|---|---|
| Campaign map | `godot --headless --path . -s tests/map_check.gd [-- --seeds=20] [--size=large] [--show]` (double roads, road cells of no link, dead ends) |
| Battlefield | `godot --headless --path . -s tests/battlefield_check.gd [-- --seeds=20] [--ground=forest] [--men=600]` (overlap, land in a deploy strip or the river, no land of its own kind, too bare or too full, no way across) |
| Tests of the same faults | `tests/run.gd -- --only=test_map_grid`, `--only=test_battlefields` |
| Picture of a campaign map | `tests/render_map3d_shot.gd -- --out=build/shots/map.png --size=medium --seed=7` (`--town=N` goes close) |
| Picture of a battlefield | `tests/render_battle_shot.gd -- --out=build/shots/f.png --preset=field --seconds=2 --ground=forest` (`--river`, `--focus=x,y`, `--distance=m`) |

Start pictures one after the other: two `xvfb-run -a` at the same moment can take the same screen, and one picture is missing without a word.

## Ask of a campaign map

- **Roads:** one cell wide; they meet only at a junction, a town or a bridge; none ends in nothing; two do not run side by side; the way is one a traveller would take.
- **Rivers and crossings:** each road over water has one bridge, from bank to bank, in the direction of the road.
- **Towns:** on dry, open ground, reachable by road, not on top of each other; no home cut off or much worse placed than the others.
- **Land:** woods, hills and marshes are areas with a shape, not single spots; water lies low, hills are high.
- **Does it make sense as a real place?** If not, it is a fault, also when nothing counts it.

## Ask of a battlefield

- **The ground matches the name:** in a forest battle there is a wood where the armies meet.
- **Both armies start on open, dry ground** with room for their lines, and both can reach the other. A river has a bridge and a ford.
- **What is seen is what counts:** the drawn edge of a wood, marsh or hill is the edge the rules use.
- **Nothing in the wrong place:** no trees in water or on a road, no rocks inside a wall or gate.

## The owner's corrections: ask each one

- A road came out as several road tiles next to each other (note 61, 2026-12-24). Counted by `map_check.gd`.
- One stone bridge for each road crossing, bank to bank along the road (note 26).
- Battlefields had only small round patches of land: few, large, longer than wide, with bays (phase 10, 2026-12).
- Hills look laid on top of the land instead of being part of it, and all fields look alike (note 68, 2026-12-24). Open: do not add to it, build no new separate mounds.
- The battle map and the campaign map should look like the same land (note 70, 2026-12-25). Open.

Each new correction of his becomes a line here at once, in the commit that queues his note, and a count in one of the two checks where a fault can be counted.
