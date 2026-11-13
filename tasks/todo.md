# Warband Survivors - todo

Run: `godot --path .`
Self-check (bot plays all waves, prints result): `godot --headless --fixed-fps 30 --path . -- --autotest`
Screenshots without touching the desktop: `xvfb-run -a godot --path . -- --shot=/tmp/prefix`

## Done
- [x] First playable: hero, 3 troop lines to tier 2, 3 enemy kinds, 10 waves, camp (hire, promote, leadership), orders, war cry, gamepad + keyboard

## Next (battle core)
- [ ] User playtest on desktop: is commanding fun? difficulty? (bot with no orders dies on wave 7)
- [ ] Test on Steam Deck with real gamepad (never tested with a pad connected)
- [ ] Hero level-ups (pick 1 of 3), relics, tier 3 troops, brute enemy, bosses on wave 10 and 20
- [ ] Sound, real art (CC0 pack)
- [ ] Deck build: export templates + Linux export preset

## Later (campaign layer, user asked 2026-11-13)
- [ ] Node map with towns, siege battles using the same arena code, town buildings, rival lord, save game
- Keep battle code free of fixed "10 waves" assumptions (wave list comes from Data.wave_mix)
