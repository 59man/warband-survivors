# Ashen Banners (Warband Survivors)

A single-player medieval grimdark fantasy strategy game: a turn-based campaign on a 3D map, with real-time battles
and sieges between regiments. Made with Godot 4.7 in GDScript; it uses no addons.

## Requirements

- [Godot 4.7](https://godotengine.org/download) (standard build, not .NET), with `godot` on your `PATH`.
- Linux is the tested platform. The game uses the Compatibility renderer, so integrated graphics are enough.

## Run the game

```sh
git clone https://github.com/59man/warband-survivors.git
cd warband-survivors
tools/play.sh
```

`tools/play.sh` imports the assets first (needed on the first run and after pulling changes), then opens the main
menu, where you can start a new campaign, continue or load one, or play a quick battle.

Without the script (for example on Windows or macOS):

```sh
godot --headless --path . --import
godot --path .
```

Or open `project.godot` in the Godot editor and press F5.

## Controls

During a battle, press Esc (or Start on a gamepad) to see every control. The mouse and keyboard controls follow
Total War and Bannerlord conventions.

## Start a battle at once

```sh
godot --path . -- --preset=siege --seed=1
```

Presets: `skirmish`, `last_stand`, `mirror`, `field`, `siege`, `defence`, `crossing`, `roster`, `starters`.

## Tests

```sh
tools/selfcheck.sh
```

This runs the parse check, the unit tests, scripted battles and scripted campaigns, all headless.
