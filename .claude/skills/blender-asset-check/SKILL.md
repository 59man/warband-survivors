---
name: blender-asset-check
description: Use when making, changing or judging anything built in Blender for this game (troops, heroes, weapons, engines, buildings, towns, menu pictures, end scenes), and before calling such a model or picture good, done or ready to show. Covers floating parts, wrong grips, weapons beside the belt, blocked doors, roads to nowhere.
---

# Check of everything made in Blender

The owner finds these faults at one look. A glance at the whole picture has missed them every time: go part by part.

## Order of work

1. **Say how it holds together, before building.** This is a fantasy world: no photographs, neither searched for nor copied (owner, 2026-12-24). The look comes from `docs/design.md`
   and our own earlier models. Ask of every part: what does it grow from, hang on, stand on or turn on? What is it for, who uses it, how do they reach it?
   If a picture is needed, look at fantasy pictures: screenshots of other games (Total War: Warhammer, Heroes 3, Bannerlord), paintings and book illustrations,
   Warhammer art. See how they solve it; take the idea, not the design, and never put such a picture into git (the repository is public).
2. **Build it in the script** (`tools/blender/*.py`). A change made in a live Blender must go into the script too, or the next build loses it.
3. **Run the checks** below and correct what they find.
4. **Look at each part enlarged**, from the front, side, back and above; a weapon also in its animation.
5. **Write one line for each part** in the reply: the part, what was looked at, right or wrong. A part without a line was not checked, and the thing is not done.

## Checks

| What | Command |
|---|---|
| Troops: build, loose parts, cards | `tools/build_units.sh key1,key2` |
| Loose parts of any .glb | `blender -b -P tools/blender/check_parts.py -- <file.glb>` |
| A whole town: buildings in each other, doors, roads, floating parts | `blender -b --factory-startup -P tools/blender/town.py -- <humans\|dead\|cult\|beasts> --check` |
| Faces in one plane, inside-out faces, sheet of views | the skill `blender-asset-qa` (import the .glb into a .blend first; "no UV map" is normal here) |

Live view through the MCP server `blender`: start `blender --online-mode` (it listens on this computer only while it runs). Unseen by the owner:
`xvfb-run -a -s "-screen 0 1600x900x24" blender --online-mode --gpu-backend opengl`; there the screenshot tool gives a black picture, so
render the view with `bpy.ops.render.opengl(write_still=True, view_context=True)` through `execute_blender_code`. Close it afterwards.

## The owner's corrections: ask each one

**Troops**
- Horns, antlers, spikes and thorns grow out of the body, one pair only, and do not hinder the arms.
- Spikes in several rows: every row starts at the surface of the body at its own height, the lower rows too, none in the air or sunk in.
- A side arm hangs from the belt in a loop or sheath, not on the leg and not in the air beside it.
- The hand closes round the grip; a two-handed weapon has both hands on it; the blade leads with its edge.
- An axe looks like an axe: a real head round the haft, not a cleaver or a flat plate.
- The hand goes into the quiver from above and draws the arrow along it; the bolt comes out of the case.
- Capes and scarves start at the shoulders or neck and fall; no blocks, no plates.
- A belt, strap, sash or bandolier goes all the way round the body: look at the back too, it meets itself at the shoulder and at the hip.
- No loose piece hangs below a hand or belt that nobody can name.
- Men who push or carry something touch it.
- What a hand fetches or loads belongs to that weapon: a gun has a plain ramrod, never an arrow or bolt. Look at the .glb itself too: it shows the parts the game hides.
- Two hands in every weapon state (the shooters' files hold two sets of arms; the game shows one).

**Buildings and places**
- Every door is free, can be walked through and is reached by a road or path. Roads lead somewhere and are as wide as their gate.
- No building or tree stands inside another; roofs of one building meet properly.
- An opening in a wall has an arch or beam above it; a raised grille has its slot and grooves.
- Towers, chimneys and turrets sit on the ridge or wall that carries them, in the material of the building.
- A walled town has walls where the picture shows its edge; through the gate one sees open land, not more town.
- Houses of one row share style and height. Poles and arms are fixed to a post or wall.
- Moving parts (sails, cranes) have room to turn. Torches burn at night, not by day.
- A skull is grim and true to life, never funny: deep eye sockets under a brow, a nose hole, cheekbones, teeth and a jaw, worn and stained bone; no ball or cube with dots for eyes. Animal skulls the same.

A new correction by the owner becomes a new line here at once, in the commit that queues his note, even if the fault itself is corrected later. Word it so that it fits
every model of the kind, not only the one he named. When the fault is corrected, add a check to a script if it can be measured.
