# Documentation

| File | What is in it |
|---|---|
| `notes.md` | What the owner asked for and is not built yet, with his answers. |
| `plan.md` | What is built, what comes next, how a session runs. |
| `plans/` | Plans of the work going on now; the folder is missing when there is none. |
| `design.md` | The approved design: what the game is and why. |
| `decisions.md` | Dated decisions with their measured numbers. Search it before changing a number. |
| `code-map.md` | What each file and class does and how the systems work. |
| `tools.md` | Tools for sound, voices, music and animation, installed outside the repository. |
| `refs/` | How weapons are really used, and the owner's pictures for open notes. Never pictures of other games: the repository is public. |
| `engine-reference/` | What changed in Godot 4.5 to 4.7. |

The handoff to the next session is `tasks/todo.md`.

**Keep it small.** When a plan is built, its numbers go to `decisions.md`, how it works goes to `code-map.md`, and the plan is deleted. The
plans and work notes of phases 0 to 10, the owner's task lists, the mockups and the older references were removed on 2026-12-24. List them with
`git ls-tree -r --name-only 08fc173 docs`, read one with `git show 08fc173:docs/<file>`.
