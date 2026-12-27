# The launcher
What opens when a player double-clicks `Windhalos.exe`: Play, and what is new. **The player decides** (director, 2026-12-27): nothing is downloaded without a click on Update, and one can always play what one has.

It is a small Godot project of its own. In the zip it lies beside the engine, the game in `game/`; the engine starts whatever `project.godot` lies beside it.

| File | Holds |
|---|---|
| `ui/main.gd` | the window: words, buttons, pictures. `SCENES`: the pictures and the color of their shade |
| `ui/updater.gd` | everything about updates, draws nothing |
| `ui/plate.gd`, `ui/corner.gd`, `ui/backdrop.gdshader` | the buttons; put away and close; the picture behind |
| `ui/sounds.gd`, `ui/sound/` | wind, hover, click, Play, updated. Chosen on 2026-12-27; how they were made: `game/CREDITS.md`. Silent while the window is not in front; the player can switch it off for good |
| `ui/check.gd`, `../tools/launcher.py` | the test |

## How an update comes to the players
1. Something is merged into `main`. GitHub checks it on Windows and Linux.
2. Only if all is good, the job `publish` runs `play.py publish`: it puts `latest.json` into the release "live". That is a list of all files with their SHA-256. The files themselves are fetched from Git at exactly that commit, the land from the release "land", the engine and the like from "live".
3. The launcher compares the list with its own (`version.json`) and offers what differs. "What is new" are the titles of the pull requests: **write them for players.**

If `land/` has changed and nobody ran `play.py share`, publishing stops with a message, and players keep the version before.
All files go into `.update/` first and are checked. Then they take their places; a power cut in between is mended at the next start. Only files that came with the game are ever deleted. Settings lie elsewhere (`user://`).

## After every change here
- `uv run play.py launcher` must say "All good."
- Try it: `GODOT --path launcher` in this folder. Play starts the game of the project then.
- Pictures of every state: `GODOT --path launcher -- --pics DIR --home FOLDER/`, with a file `FOLDER/game/project.godot`. DIR must exist. Then look at them.
- Rules for interfaces: `../game/dev/README.md`.
