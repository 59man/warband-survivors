# Source of this folder

Copied unchanged on 2026-11-14 from Claude Code Game Studios (MIT licence, see `LICENSE` in this folder):
https://github.com/donchitos/claude-code-game-studios, commit `abc0de79d6ceb0b5d7aa693945849b3937afbe6a`,
path `docs/engine-reference/godot/`.

Local facts that override the copied text:
- Installed engine: Godot 4.7.2 (`godot --version` = `4.7.2.stable.official.ed1daf0bf`), so `VERSION.md`'s
  "Installed at pin time: NOT DETERMINED" is 4.7.2 here.
- References to `/setup-engine`, other skills and `.claude/scripts/...` belong to that framework and do not exist in
  this project. Our parse check and tests are in `CLAUDE.md` (`tools/selfcheck.sh`, `tests/run.gd`).
- These notes are a second source, not the truth: when a claim matters, check it against the engine itself
  (`godot --headless --doctool <dir>` dumps the class reference of the installed 4.7.2) and say which you used.

Use: read `breaking-changes.md` and the matching `modules/*.md` before writing Godot API code for rendering,
input, UI or animation (phase 0 tasks 7, 8, 10 and later phases).
