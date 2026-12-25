# Check of every Blender asset (note 60), 2026-12-24

Checked with `tools/blender/asset_check.py` (faces in one plane, inside-out faces, loose parts; four views of each) and the list in the skill `blender-asset-check`, every picture opened. Weapons in motion looked at on film strips for a part of the troops (swordsman, spearman, halberdier, hero, flagellant, pyre warden, ashguard, gorehorn, archer, crossbowman, slinger, centaur, centaur bow, veil mother); the other animations were not filmed. Variants v1 and v2 were checked with the same script and viewed. "Right" means nothing found that shows in the game.

Not covered here: the painted towns and the main menu (checked by others). The building pictures of `buildings.py` no longer exist (script and pictures deleted with note 12), so there is nothing to check.

Shared parts, rebuilt in every model that uses them: nose and mouth seated on the face, belt buckle out of the tabard's plane, shield rim proud of the board, horse muzzle and mane seated, arrow and bolt feathers clear of the shaft, sword grip turned to the blade, spare head of pole weapons thickened, barrel cloth ends, inside-out notched plates (pennons, banners) turned, variant crest follows the helmet dome, variant scarf wound round the neck.

Left as they are: small same-plane overlaps under about 110 cm2 between near colours (charger, gravedigger, centaur lancer, stampede lord, brood chief, bound horror and some variants), none visible at play distance. Shooters' two sets of arms are on purpose.

## Humans

| asset | found and changed |
|---|---|
| recruit | cap sat over the eyes; cap raised |
| spearman | right |
| swordsman | right |
| halberdier | right |
| archer | right |
| crossbowman | right |
| longbowman | cap over the eyes; cap and feather raised |
| hunter | right |
| squire | cap over the eyes; cap raised |
| rider | saddle cantle and saddle faces in one plane; widths changed |
| knight | right |
| outrider | right |
| hero | eye slit stood off the helm; pulled onto it |
| marshal | right |
| ranger | right |
| castellan | right |
| chaplain | knees broke through the cassock; straighter legs, narrower stance |

## Dead

| asset | found and changed |
|---|---|
| bone_spear | right |
| grave_warden | right |
| ossuary_guard | right |
| deathless_guard | eye slit off the helm; pulled onto it |
| gravebow | right |
| wight_archer | right |
| bone_crossbow | right |
| ghoul_hound | right |
| barrow_rider | saddle faces in one plane; widened |
| doom_rider | saddle faces in one plane, eye slit off the helm; widened, pulled on |
| gravedigger | right |
| cairn_lord | eye slit off the helm; pulled onto it |
| pale_herald | mouth floated before the face; pulled back |
| bone_reeve | right |
| corpse_candle | skull on the belt stood off it; moved onto the belt |
| rot_cantor | mouth and brow floated before the face, mantle face in one plane; pulled back, raised 1 cm |
| veiled_seer | right |

## Cult

| asset | found and changed |
|---|---|
| zealot | right |
| flagellant | chains read as rods, chest chains in one plane with the scars, loose chain was a bare bar; real links |
| penitent_xbow | right |
| slinger | right |
| ashguard | right |
| pyre_warden | right |
| pyre_marshal | right |
| pyre_priest | flame floated over the hand, mantle face in one plane; seated, raised 1 cm |
| lamp_sister | beads stood off the robe; pulled onto it |
| ember_mother | upper sleeves showed through the shawl; sleeves in the shawl's colour, narrower |
| fiend_caller | right |
| horror_binder | crown spikes floated around the head; seated |
| veil_mother | horns did not grow out of the head; seated |
| ash_prophet | right |
| ash_fiend | right |
| bound_horror | right |
| chain_warden | right |

## Beasts

| asset | found and changed |
|---|---|
| swarm | head, jaw and shoulders badly seated; moved back onto the body |
| brute | right |
| gorehorn | right |
| bramblehide | right |
| centaur | right |
| centaur_lancer | right |
| centaur_bow | right |
| stampede_lord | right |
| brood_chief | right |
| horn_caller | right |
| howl_mother | right |
| stone_seer | stone on its cord hung in front of the body; hangs down the hip |
| sky_reader | feather rows in one plane (flicker); each row set back |
| war_hound | right |
| rock_thrower | right |
| colossus | right |

## Wave enemies

| asset | found and changed |
|---|---|
| swarm | head, jaw and shoulders badly seated; moved back onto the body |
| charger | rider's head floated (no neck), spine spikes started outside the back; neck added, spikes seated |
| shooter | mantle face in one plane; raised 1 cm |

## Engines

| asset | found and changed |
|---|---|
| ram | ridge beam ended in the plane of the roof; 2 cm longer |
| mangonel | crew did not touch the engine; handspikes through the windlass, both hands on them |
| bone_catapult | crew did not touch the engine; handspikes through the windlass, both hands on them |
| martyr_ram | ridge beam ended in the plane of the roof; 2 cm longer |

## City kit (walls and buildings)

Where a style row says nothing else, it is the Humans' piece in other colours and was fixed with it. Totem posts beside Beasts buildings got the same core as the keep's; the Cult's braziers had faces in one plane, fixed in every Cult piece that has them.

| asset | found and changed |
|---|---|
| barracks | windows sat on the timber posts; moved between them (the banner pole stands free beside the house: kept) |
| corner | corner merlon tops in one plane (flicker); one row 1 cm lower |
| door | right |
| farm | barn footing in one plane with the field; fixed |
| gate | piers and lintel shared whole faces (flicker over metres); piers end under the lintel |
| gate_broken | same as the gate |
| gate_open | same as the gate |
| house | right |
| keep | merlon tops and roof slab in one plane; fixed |
| market | right |
| range | bow rack hung in the air, a post in one plane; legs, post moved |
| sanctum | nave end in one plane with the tower, door and lamp set off the wall; fixed (banner 2 cm before the bell tower, not visible) |
| smithy | right |
| stable | faces in one plane; fixed |
| tower | merlon tops in one plane; fixed |
| tower_broken | right |
| wall | right (a few cm of gap under the style's braziers and crest, not visible) |
| wall_broken | right |
| workshop | faces in one plane; fixed |
| dead barracks | windows sat on the timber posts; moved between them (the banner pole stands free beside the house: kept) |
| dead corner | corner merlon tops in one plane (flicker); one row 1 cm lower |
| dead door | right |
| dead farm | barn footing in one plane with the field; fixed |
| dead gate | piers and lintel shared whole faces (flicker over metres); piers end under the lintel |
| dead gate_broken | same as the gate |
| dead gate_open | same as the gate |
| dead graveyard | right |
| dead house | right |
| dead keep | skulls and lamps at the door buried in the plinth; stand on it |
| dead market | right |
| dead range | bow rack hung in the air, a post in one plane; legs, post moved |
| dead sanctum | nave end in one plane with the tower, door and lamp set off the wall; fixed (banner 2 cm before the bell tower, not visible) |
| dead smithy | right |
| dead stable | faces in one plane; fixed |
| dead tower | merlon tops in one plane; fixed |
| dead tower_broken | right |
| dead wall | right (a few cm of gap under the style's braziers and crest, not visible) |
| dead wall_broken | right |
| dead workshop | faces in one plane; fixed |
| beasts barracks | windows sat on the timber posts; moved between them (the banner pole stands free beside the house: kept) |
| beasts corner | corner merlon tops in one plane (flicker); one row 1 cm lower |
| beasts door | right |
| beasts farm | barn footing in one plane with the field; fixed |
| beasts gate | piers and lintel shared whole faces (flicker over metres); piers end under the lintel |
| beasts gate_broken | same as the gate |
| beasts gate_open | same as the gate |
| beasts house | hide patches stood out as blocks, door flap and skull hung before the tent, poles stood parallel; patches flat, flap and skull on the hide, poles cross |
| beasts keep | totem blocks hung over each other; core added |
| beasts market | right |
| beasts range | bow rack hung in the air, a post in one plane; legs, post moved |
| beasts sanctum | nave end in one plane with the tower, door and lamp set off the wall; fixed (banner 2 cm before the bell tower, not visible) |
| beasts smithy | right |
| beasts stable | faces in one plane; fixed |
| beasts tower | two posts in one place at each corner of the crown; one removed |
| beasts tower_broken | right |
| beasts wall | right (a few cm of gap under the style's braziers and crest, not visible) |
| beasts wall_broken | right |
| beasts workshop | faces in one plane; fixed |
| cult barracks | windows sat on the timber posts; moved between them (the banner pole stands free beside the house: kept) |
| cult corner | corner merlon tops in one plane (flicker); one row 1 cm lower |
| cult door | right |
| cult farm | barn footing in one plane with the field; fixed |
| cult gate | piers and lintel shared whole faces (flicker over metres); piers end under the lintel |
| cult gate_broken | same as the gate |
| cult gate_open | same as the gate |
| cult house | right |
| cult keep | braziers buried in the plinth, door spikes pointed into the wall; fixed |
| cult market | right |
| cult range | bow rack hung in the air, a post in one plane; legs, post moved |
| cult sanctum | nave end in one plane with the tower, door and lamp set off the wall; fixed (banner 2 cm before the bell tower, not visible) |
| cult smithy | right |
| cult stable | faces in one plane; fixed |
| cult tower | merlon tops in one plane; fixed |
| cult tower_broken | right |
| cult wall | right (a few cm of gap under the style's braziers and crest, not visible) |
| cult wall_broken | right |
| cult workshop | faces in one plane; fixed |

## Townsfolk (walking strips)

| asset | found and changed |
|---|---|
| townsman | head floated (no neck), sack held by no hand, hand holding nothing; neck, sack in the near hand |
| townswoman | thighs cut through the dress; coat follows the legs, neck, wicker basket |
| guard | head without a neck (hidden by the hood), belt half sunk; fixed |
| bones | skull floated over the shoulders, wore shoes; neck, bare feet |
| shroud | thighs cut through the robe; fixed |
| gravedigger | as the townsman |
| penitent | thighs cut through the robe, torch read as a white ball; fixed, flame shape |
| zealot | thighs cut through the coat; fixed |
| pilgrim | thighs cut through the coat, sack not held; fixed |
| goatman | head without a neck, belt; fixed |
| goatling | sack not held, no neck; fixed |
| dog | right |
| sheep | right |
| rat | right |
| boar | right |
