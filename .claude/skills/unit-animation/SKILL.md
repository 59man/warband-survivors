---
name: unit-animation
description: Use when making, changing or judging how a troop, mount, monster or engine moves in this game (clips in GameData.ANIM, gaits, blows, shots, falls, reloads, a new rig such as spider or snake), and before calling a motion good, done or ready to show. Not for the shape of a model (blender-asset-check).
---

# How units move in this game

**First read [mistakes.md](mistakes.md), all of it.** It lists what went wrong before. Go through it again at the end.

Units have no Godot skeleton. A model's vertices carry a part id and a joint, and the vertex shader turns each stiff part round its joint, from clips
in `GameData.ANIM`. That is what lets one MultiMesh draw a whole troop type.

| What | Where |
|---|---|
| Format of a clip, the part ids, arms with an elbow | the comments above `PARTS`, `ARMS` and `ANIM` in `data/game_data.gd`; read them first, they are the truth |
| Which gait at which speed | `GameData.GAITS` |
| Which clip a unit plays | `GameData.rig_of`, `attack_clip_of`, `clip_for`; a block's `rig` and `attack_clip` |
| Playing and blending | `view/unit_renderer.gd`, `view/unit_anim.gdshaderinc` |
| Parts and joints of the models | `tools/blender/units.py` |
| How each weapon is really used, and how good each clip was on 2026-12-23 | `docs/refs/weapon-animation-reference.md` |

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

## What makes a motion good

- **Weight is time.** Small and light: short and quick. Big and heavy: slow to start, slow to stop, and the whole body takes part.
- **Contrast.** A strike looks fast because the wind-up before it was slow. Hold the wind-up for a moment.
- **Speed changes.** Slow out of a pose, fast through the middle, slow into the next.
- **Arcs.** Hands, weapon tips and heads travel in curves; only a thrust is straight.
- **What hangs comes late:** cloak, tail, chain and plume start after the body and stop after it.
- **Alive when idle:** breathing, weight from foot to foot, a look aside. Small and slow, so it does not draw the eye.
- **Guard is the normal pose in a fight:** feet wide, left foot forward, knees bent, hips low, both hands on the weapon, a pause between blows.
- **Quick test when it feels wrong:** play it a third faster and a third slower (`tools/anim_page.sh 1.3`, then `0.7`). Often only the time is wrong.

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
- **Spider:** eight legs in two groups of four that take turns, neighbours on a side never in the same group; the body stays level. A planted foot stays on its spot until its next step.
- **Snake:** a wave that runs from head to tail and grows towards the tail; the body follows the path of the head.
- **Volley by ranks:** the front rank shoots, crouches and reloads low; the rank behind shoots over it.

## Before saying it is done

1. Go through `mistakes.md` line by line for this motion.
2. Say in the reply what was looked at (film strip, page, battle) and what was not.
3. A correction from the owner goes into `mistakes.md` at once, in the commit that queues his note.

The section "What makes a motion good" and some of the known traps are put in our own words from dylantarre/animation-principles (MIT) and
linegel/threejs-complete-set-of-skill, `threejs-procedural-creatures` (ISC), read 2026-12-25.
