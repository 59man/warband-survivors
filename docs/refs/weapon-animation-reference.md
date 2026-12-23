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
