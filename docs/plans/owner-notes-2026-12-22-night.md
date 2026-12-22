# Owner notes, 2026-12-22 (night)

- [x] **Cavalry melee does not work** ("the new unit mashing, especially cavalry, is not working"). Picture:
  `docs/refs/owner/2026-12-22_cavalry_mashed_not_fighting.png`. Seen there: the riders stand packed inside one another
  in a clump, one of them fights the skeletons in front, the rest wait behind him.
- [x] **Own mouse cursors** that change over things that can be clicked, on the campaign map and in battle, as in Total
  War: over an enemy regiment the cursor becomes a sword.

## Added the same evening

- [x] Battle UI: take over what works in Warhammer III's battle screen, seen while recording it (reference clips stay
      outside the repo, `/mnt/nvme_storage/tw_reference`). Similar is fine, no copied art.
- [x] The battlefield needs to look better, above all the marshes, the forests and the things standing on the map.
- [x] Arrows in flight do not look like arrows.
- [x] Pointing the mouse at a unit's picture shows the unit's name.
- [x] Much more detailed animation. Default order (the owner may name another): fighting (several strikes, blocks, hit
      reactions, falls), then horses (gallop, rearing, riders striking down), then idle and walking.
- [x] Slingers shoot through the wall (`docs/refs/owner/2026-12-22_slingers_shoot_through_wall.png`).
- [x] The battle's pause menu has too much text: turn it into icons and pictures
      (`docs/refs/owner/2026-12-22_pause_menu_too_much_text.png`).
- [x] The war cry or other battle sounds are treated as music: they belong under the effects volume, not the music volume.
- [x] Bonus damage counts for more: every bonus (class against class, flank and rear, charge impact) 30 % bigger, so x1.5
      becomes x1.65. Penalties below x1 stay.
- [x] The archers' arrows stand upside down in the quiver: the feathers belong on top.
- [x] Centaurs that throw javelins have no quiver to take them from.
- [x] Afterwards: check the quality of every asset (sizes that do not match, parts that reach too far, inconsistencies,
      one part inside another), and upgrade the assets' quality where possible.

All of these are on branch `phase-9c` and go to `main` with Phase 9 Part 3 (owner task 45). Of the last point, the check
is done: loose parts joined, 56 older models rebuilt with the detailed faces and hands. Further upgrades of the models
come from what the playtesters and the owner still find.
