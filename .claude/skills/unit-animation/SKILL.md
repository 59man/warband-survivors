---
name: unit-animation
description: Use when making, changing or judging how a troop, mount, monster or engine moves in this game (clips in GameData.ANIM, gaits, blows, shots, falls, reloads, a new rig such as spider or snake), and before calling a motion good, done or ready to show. Not for the shape of a model (blender-asset-check).
---

# How units move in this game

Units have no Godot skeleton. A model's vertices carry a part id and a joint, and the vertex shader turns each stiff part round its joint, from clips
in `GameData.ANIM`. That is what lets one MultiMesh draw a whole troop type.

| What | Where |
|---|---|
| Format of a clip, the part ids, arms with an elbow | the comments above `PARTS`, `ARMS` and `ANIM` in `data/game_data.gd`; read them first, they are the truth |
| Which gait at which speed | `GameData.GAITS` |
| Which clip a unit plays | `GameData.rig_of`, `attack_clip_of`, `clip_for`; a block's `rig` and `attack_clip` |
| Playing and blending | `view/unit_renderer.gd`, `view/unit_anim.gdshaderinc` |
| Parts and joints of the models | `tools/blender/units.py` |

## Order of work

1. **Say the motion in words first:** what moves first, where the weight is, what follows, where it ends. A blow starts from the feet: step, hips, trunk, arm, weapon.
2. **Set the main poses** as `keys`: rest, wind-up, strike, end. Then the times. Only then small movements.
3. **Look at it moving**, at the distance of play. Correct the poses before adding more keys.
4. **Prove it in a battle** (below). A posed picture proves nothing about the game.

## Rules

- **Readable from 10 to 25 m up** (owner, 2026-12-22): the weapon must visibly move. Make poses larger than life; what only shows close up is not worth a key.
- **A blow has three parts:** a wind-up the eye can follow, a fast strike, a slower return. The wind-up goes against the strike. Heavy weapons and giants take longer in all
  three. `land` stands where the weapon strikes home, because the sound is timed to it.
- **Never every part at the same moment:** trunk before arm, arm before weapon.
- **Feet do not skate:** a gait's `stride` is the ground covered in one loop. One foot of a walking man always carries him.
- **A gait takes out the stance the model is built in** (men and giants: left foot about 8 degrees forward), or the man limps.
- **A loop closes:** the pose at the end is the pose at the start. A one-shot starts and ends at rest or runs into `then`.
- **Nobody moves in step with his neighbour** unless they do it on command, such as a volley. Give a common blow `alts`.
- **Looks never change a rule:** a clip changes no damage, no reload and no time in `sim/`. It fits the time the sim gives it.
- **Few clips:** at most `ANIM_MAX_CLIPS` ids. Use an existing clip where it fits.

## Checks

| What | Command |
|---|---|
| Tests of clips and parts | `godot --headless --path . -s tests/run.gd -- --only=test_unit_anim` and `--only=test_unit_parts` |
| One clip as a film strip | `xvfb-run -a -s "-screen 0 1600x1200x24" godot --path . --resolution 1600x1200 -s tests/render_clip_strip.gd -- --out=build/shots/clips.png --rows=swordsman:strike` |
| All clips moving, for the owner | `tools/anim_page.sh`, then `build/animations/index.md` |
| In a battle, frame by frame | `tests/render_battle_shot.gd` with `--live=S` (see its header) |

A new clip also needs one test that sends the event of the simulation through `view.sync` and finds the clip in the renderer. In 2026-12 archers stood
frozen in battle while every posed picture was right.

## New bodies

- **Parts first.** Can it be done with stiff parts and the present clips? Men, conquistadors and engines: yes.
- **Baked bones** (bones in Blender, their positions saved in a texture, read by the shader, still one MultiMesh) are an idea for animals and snakes, not built and not
  measured: note 75 in `docs/notes.md`. Do not start them for one troop alone. No `Skeleton3D` per unit: battles have 500 to 3000 men.
- **Spider:** eight legs in two groups of four that take turns, neighbours on a side never in the same group; the body stays level.
- **Snake:** a wave that runs from head to tail and grows towards the tail; the body follows the path of the head.
- **Volley by ranks:** the front rank shoots, crouches and reloads low; the rank behind shoots over it.

## The owner's corrections: ask each one

- The weapon visibly moves when seen from the battle camera (2026-12-22).
- A shooter really moves when he shoots in a battle (2026-12-22).
- The movement starts from the feet: a step, weight on the front leg; walking and running have knees and feet that meet the ground (note 29).

Each new correction of his becomes a line here at once, in the commit that queues his note.
