# How the weapons move: animation reference (2026-12-23)

For owner notes 18 (pole weapons), 19 (flail), 24 (centaur javelins) and 33 (legs). Watched in Total War: Warhammer III in slow motion:
the Empire's halberdiers, spearmen with shields and flagellants, and Chaos marauder horsemen with javelins (Norsca is not owned; these are the
same kind of rider). We take the way a body moves, not their figures, art or files. The clips are on the owner's computer only, in
`/mnt/nvme_storage/tw_reference/` (10 to 18); **no picture or clip of that game goes into this public repository.**

Times are real battle time, worked out from the slow motion (about 0.4 of normal speed), so good to about a fifth.

## What every fighter does

- **Guard is the normal pose.** Most men of a fighting regiment stand in guard; only the front one or two ranks strike, each man at his own moment,
  with a pause of one to several seconds between blows. That is why a blow is readable.
- **Feet in guard:** wide, about a shoulder and a half apart, left foot forward, right foot back and turned out, both knees bent, hips low, trunk
  tipped forward. Nobody stands with the feet together.
- **A blow starts in the feet:** step or shift onto the front leg, then the hips and shoulders turn, the arms come last. The rear leg stretches almost
  straight behind. Afterwards the man steps back into guard.
- **Hands never leave the weapon**, and the elbows bend all the time.

## Weapon by weapon

| | Grip | Guard | Wind-up | Blow | Back to guard | Whole blow |
|---|---|---|---|---|---|---|
| **Halberd** (`16_halberdiers_front_slow`) | Two hands about 0.6 m apart: left in front at chest height, right behind at the hip | Shaft slanted across the body, head up in front at 30 to 40 degrees, butt low behind the right hip | Left hand goes up over head height, right elbow lifts out to the side, weight onto the front leg | Chop: the head comes down in front as the rear foot is thrown far back and the trunk folds; ends with the head below the knee. Second kind: a level push of the point | The head is drawn up again to a level shaft, then to the slant | about 1.2 s, lands at about 45 % |
| **Spear and shield** (`18_spearmen_front_slow`) | Right hand alone, behind the middle of the shaft, low at the hip | Shield upright in front of the trunk, spear beside it with the point forward and up at about 30 degrees, butt low behind | Right hand drawn back past the hip, right shoulder back, shield stays in front | Deep lunge: front knee bent, rear leg straight, body low behind the shield, right arm stretched | Pulls the arm first, then the foot | about 1 s, lands at about 40 % |
| **Pike, long spear** | No pikemen in that game. Two hands like the halberd, right hand at the hip near the butt, left hand forward | Shaft **level** at chest height, all points in a line, the second rank over the first one's shoulder | Both hands back about 0.3 m | Both hands push forward together with a short step; the shaft stays level, never swings | Same way back | about 0.8 s, our choice |
| **Flail** (`13`, `14_flagellants`) | One hand on the handle, the other arm out for balance (theirs carry a stiff mace in each hand, without a chain) | Deep crouch, arms spread, weapon hanging low or held out behind | Whole body turns away, the arm goes round behind and over the head, up on the toes; now and then a leap | Whole body whips round and folds down over the front leg; often a second blow straight out of the first turn | Staggers a step, sinks into the crouch | about 1.4 s, lands at about 50 % |
| **Javelin from the saddle** (`10_javelin_riders_slow`) | One hand at the middle, level with the ear | Javelin upright or slanted beside the rider, shield on the other arm, the mount stands | Both arms spread wide, chest turned to the throwing side, then the hand goes high over the head, the rider rises in the saddle | The arm whips forward, the trunk folds down over the mount's neck; **the hand is empty from here on** | Sits up, hand down to the quiver, next javelin | about 1.4 s, let go at about 35 %, then the reach to the quiver |

The chain of the flail has no model there. Ours: handle in the fist, chain and ball turn about the end of the handle and arrive later than the hand (about a
quarter of the blow), hang straight down in guard, stand straight out in the swing.

## Running and walking (`11_flagellants_run_slow`, `12_halberdiers_run_slow`)

- Pole weapons are carried in both hands at a slant across the body, butt low at the right, head high at the left; **the arms do not swing**. Only the shoulders turn a little against the hips.
- Legs: the foot lands under the body on a bent knee, pushes off behind with the leg almost straight, then the heel comes up to knee height and the shin
  is about level as the knee swings through. The trunk leans forward about 10 degrees.
- Men of one regiment are not in step: everyone has his own place in the cycle.
- Spearmen under fire lift the shield over the head and run stooped; standing, they kneel behind it.

## Why ours look wrong (looked up in the code, 2026-12-23)

1. **The arm leaves the shoulder.** The clip `thrust` slides the arm 0.95 m forward, and `unit_anim.gdshaderinc` moves the *whole* arm, shoulder included.
2. **The left hand lets go.** A pole weapon is fixed to one arm only (`Model.carry` in `tools/blender/units.py`); the other arm is a part of its own with other angles.
3. **No elbows.** Legs have a knee (`bend`), arms are stiff from shoulder to fist.
4. **One clip for all.** Whoever braces plays `thrust`: halberdiers never chop, long spears are not held level. The flagellant plays the swordsman's `strike`.
5. **Rest pose.** The halberd is modelled almost upright (74 degrees), the spear at 70 degrees; guard only adds a few degrees.
6. **The arms swing in walk and run**, and the weapon with them.
7. **The flail is stiff** (handle, chain and ball in one piece), and the centaur's javelin stays in his hand after the throw.

## Recommended way to build it (its own plan, after the town screen)

1. **The weapon becomes a part of its own**, moved by the clip: where the grip is, which way the shaft points.
2. **The arms follow the weapon.** Each hand has a place on the shaft; the shader works out shoulder, elbow and hand from it. That puts an end to
   points 1, 2 and 3 for every weapon at once, and clips stay short: they describe the weapon, the trunk and the legs.
3. **Clips by weapon** (`halberd`, `spear`, `pike`, `flail`, `javelin`), each with guard, walk, run and one to three blows, chosen by a word in the troop's data block, no longer by "braces or not".
4. **The ball of the flail** gets its own joint and lags; **the javelin** is hidden from the moment it is let go until the next one is drawn.
5. Check: film strips of each clip next to this table, then a live battle at playing distance; frame rate before and after, because the shader does more per vertex.

## Audit of all our clips (2026-12-23)

Asked by the owner: how correct is every animation, and how sure is that judgement. Looked at as film strips of eight moments each
(`tests/render_clip_strip.gd`), not in a live battle, so blending from one clip to the next is not judged. **Correct** is an estimate by eye, not a measurement.
**Sure:** high = a fault anyone can see in the strip, or compared with the recordings; medium = from general knowledge of the movement; low = nothing real to compare with.

**Fixed the same evening** (the numbers in the table are from before): the lance riders thrust (the Brood Chief holds his spear level now, and the rider's
arm no longer slides out to the horse's muzzle), the crossbow has its own clip `crossbow` (down to the foot, two pulls, a bolt, up), walk, run and the giants' walk
take equal steps, the horse walks in four beats, and what a horse wears on its head moves with it. While fixing the limp its cause turned up in the mounts too: Outrider, Charger,
all centaurs and both hounds were modelled in mid-gallop; they are modelled standing now. The floating thing in `rider_die` was the horse's neck plate, not the rider's shield.
Look at every clip moving: `tools/anim_page.sh`, then `build/animations/index.md`.

| Clip | Correct | Sure | What is wrong |
|---|---|---|---|
| Crossbow `shoot` (Crossbowman, Bone Crossbow, Penitent) | 15 % | high | Plays the archer's clip: the crossbow is swung up over the head to the quiver. Needs its own: bow down, foot in the stirrup, span, bolt in, aim |
| Lance as a sword, `rider_strike` (Rider, Squire, Barrow Rider, Doom Rider, Brood Chief) | 15 % | high | The lance goes up on end, then is stabbed into the ground beside the horse; `rider_strike_2` swings it backwards. They need the lance clip |
| `thrust`, `thrust_2` on foot (Spearman, Halberdier, Bone Spear, Bramblehide) | 20 % | high | Arm flies off the shoulder, left hand lets go, `thrust_2` (and the Bramblehide always) stabs the ground |
| `strike` with a flail | 25 % | high | Stiff chain, swordsman's movement |
| `guard` with a pole weapon | 35 % | high | Shaft upright instead of slanted at the enemy |
| `rider_die` | 40 % | high | The horse's face plate comes off and floats, as does the rider's shield |
| `walk` | 45 % | high | Limps: the models stand with the left foot forward and the swing is added to that, so one step is long and the next short; also far too long a step |
| `run` | 50 % | high | The same limp; pole weapons swing with the arm |
| `rider_throw` | 50 % | high | Good wind-up; the javelin never leaves the hand |
| `strike` with a two-handed weapon (Pyre Warden, Gravedigger, Gorehorn) | 50 % | high | Right arm does it all, the left hand lets go |
| `giant_throw` | 50 % | medium | Only the arm moves, the body hardly joins in |
| `climb` | 50 % | medium | Hands do not reach for rungs, sword and shield stay in them |
| `throw` (sling) | 55 % | medium | One jerk, the sling is not whirled first |
| `strike_2`, `strike_3` (sword) | 55 % | high | The blade stays upright through the cut instead of leading with its edge |
| `rider_thrust`, `rider_thrust_2` | 60 % | high | First one fine but the arm slides out of the shoulder; the second points at the ground |
| `cast` | 60 % | low | Readable, nothing real to compare with |
| `switch`, `rider_switch` | 60 % | medium | Hand does not quite reach the belt; short enough to pass |
| `mount_walk` | 60 % | high | Legs move in diagonal pairs, which is a trot; a walking horse sets down four feet one after another |
| `block_2` | 65 % | medium | Small, hard to read from the camera |
| `shoot` (bow), `rider_shoot` | 65 % | medium | Draw, loose, quiver are there; the string does not move and the bow dips far down |
| `giant_walk` | 65 % | medium | Same limp as the men |
| `beast_strike`, `beast_flinch` | 65 % | medium | Fine; the hound's hind feet do not seem to reach the ground |
| `die`, `die_2`, `giant_die`, `beast_die` | 70 % | medium | Good poses; the fall itself is done by the renderer and was not judged |
| `flinch`, `rider_flinch`, `giant_flinch` | 70 % | medium | Fine; a lance flies up very high |
| `giant_strike`, `giant_strike_2` | 70 % | medium | Heavy and readable |
| `strike` (sword), `guard` (sword), `idle`, `block` | 75 % | high | Good |
| `gallop` | 75 % | medium | Good gather and stretch |
| `engine_push`, `engine_wind`, `engine_ram` | 75 % | medium | Machines right; the crew hardly works |
| `flinch_2`, `trot`, `rider_rear` | 80 % | medium | Good |
| `giant_idle` | 75 % | medium | Slow sway, good |
| `mount_idle`, `engine_fire` | 85 % | medium | Good |

`engine_idle` was not drawn (almost no movement: arms by 2 degrees).

**Fixed 2026-12-23, without the new weapon part:** the five lance troops, the crossbow, the limp, the horse's face plate, the four-beat walk. **Need the weapon part of the plan above:** everything about pole weapons, flail and two-handed weapons.

**Fixed 2026-12-24 (owner note 35):** bows draw their string, the crossbow's string is hauled back, the javelin leaves the hand, the sling is whirled, the giant throws with his whole body, the
Mangonel's stone is gone after the throw. The rows of these clips in the table are from before. In the air the javelin is still a plain shaft without its bone head (note 24).
