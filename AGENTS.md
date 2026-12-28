# Windhalos

A game about exploring endless highlands shaped by the shards of a broken God. Godot 4.8, GDScript; Python builds the land. Several people work here, each with their own AI agents.

## Before you change anything
`main` is the real world. It always works, and nobody edits it directly. Look first where you are: `git branch --show-current` and the folder.

| You are | Do |
|---|---|
| asked to change **the world** (land, plants, stones, light, colors, weather) | `uv run play.py world NAME` (Windows: `play.bat world NAME`; NAME in small letters, for example `red-canyon`). It makes a full copy in `worlds/NAME` on the branch `world/NAME`. **From then on edit, run and commit only in that folder** |
| already in a folder `worlds/NAME` | go on there. One copy for one idea |
| asked to change **something else** (menu, network, sound, tools) | also a copy, or a branch: `git switch -c NAME` |
| in a cloud session (claude.ai/code), where the whole checkout is yours alone | the checkout is the copy. Only make sure that you are not on `main` |

- Windows without `uv`: `play.bat` stands for `uv run play.py` everywhere, for example `play.bat check`.
- If the user asks for a change and you stand on `main`, make the copy yourself and say so. Do not ask them to do it.
- Several agents at once: each gets its own copy. Never two in one folder.
- Never switch off or go around `tools/hooks`, never force-push, never delete a copy or branch that you did not make in this task.
- The way back: commit, push your branch, open a pull request to `main`. Merge only when the owner of the repository says so. **A merge is a release: see the first rule.** If `land/` has changed, first `uv run play.py share` in the copy (owner only): then nobody else has to build the land.

## Where things are
| Path | Holds | Read first |
|---|---|---|
| `land/` | scripts that build the land: here the highland and the one map of everything outside, in `land/red/` the red land, in `land/dune/` the desert | **`land/README.md`: what to change where**, `land/red/README.md`, `land/dune/README.md` |
| `game/` | the Godot project | `game/README.md`: every file and every test |
| `game/materials/` | **what everything people made is made of, where that comes from, and how players make it** | `game/materials/README.md`, **`game/materials/CRAFTING.md`** |
| `game/data/` | the built land; never edit by hand, not in Git | |
| `launcher/` | the window players see first: Play, and updates if they want them. **Every merge into `main` that passes the checks is offered to all players**, with the title of the pull request | `launcher/README.md` |
| `kirren/` | Kirren, the language of the ruins: grammar, dictionary, and the script that makes its font and the carved words | `kirren/README.md` |
| `play.py`, `play.bat` | setup, start, tests, copies | the top of `play.py` |
| `services/signaling/` | the online service for invite codes. **Live:** changes only with the owner's yes | its `README.md` |

## Checks
| After a change of | Run | Must say |
|---|---|---|
| anything in `game/assets/` or `game/materials/`, any new model | `uv run play.py materials` | No faults. |
| land, stones, walker | `uv run play.py check` | 0 without a reason, 0 falls through the land |
| the desert or its arches | also `check --at -106,34 --turn 90` and `check --at 4,4404 --turn 180`; pictures `dune_main@157,dune_square@220` | everybody goes through, 0 and 0 |
| the way or the red land | also `uv run play.py check --route 1 --many 4 --seconds 800` (five minutes) | 4 of 4 come to the end of the path |
| `game/net/` | `uv run play.py friends` | All good. |
| `launcher/`, `package` or `publish` in `play.py` | `uv run play.py launcher` | All good. |
| anything one can see | `uv run play.py --pics DIR --views start,pond,high,red_way,red_climb`; then look at the pictures | |

Without a graphics chip (cloud) there are no pictures. Say then that nobody has seen the change yet.
Report faults first. Say what you did not test.

## Rules
- **Every merge into `main` goes out to the players** (since 2026-12-28). When GitHub's checks have passed, the launcher offers it to everybody who has the game; each player decides whether to take it. So:
  - Merge only what is finished and may be played by strangers today. Half-done work stays on its branch.
  - The title of the pull request is what players read under "What is new". Write it for them: "Ven Tur, the dragon", not "Fix visits.gd".
  - If `land/` has changed, `play.py share` comes before the merge. Without it nothing is published and players keep the old version.
  - After the merge, see that the job `publish` on GitHub is green. How it all works: `launcher/README.md`.
- One world: highland, red land, the island behind the crack and the desert behind the arch hang together (`game/README.md`). A change for one region must not change how the other looks: compare pictures of all.
- **Everything people made must be reproducible** (director, 2026-12-26). Players build this world, so every made thing they see says in `made_of` what it is made of and how much; every material stands in `game/materials/materials.json` with its source in the land. If the source has no model yet, it is listed as `missing`, never left out. New models go into `game/materials/assets.json` in the same commit. The hook before each commit and GitHub refuse anything else.
- **Everything people made must be craftable by hands one can see** (director, 2026-12-27). Before you make or order any model of a tool, a workplace, furniture, a house part, food or clothes, read `game/materials/CRAFTING.md`: the thing says in `craft` at which place and by which work it is made, tools and moving parts stay separate, and the model is built from the parts it is put together from. The same check refuses a thing without it.
- One step at a time: something one can walk through, shown early.
- Everything must run on Linux and Windows. No paths of one computer.
- The same land on every computer: random numbers only from a fixed seed. Raise `PROTOCOL` in `game/net/session.gd` when the network messages change.
- Ground and what grows on it share one color; no swap of a model can be seen. Nothing ugly from 5 m.
- The lowest graphics setting must still look good: a weak chip gets fewer FPS, never an ugly picture. Goal: 144 FPS at 1920 x 1080 on an RTX 4050 Laptop.
- Open land, not crowded with plants. No forest until the director starts it again. The world will be endless and made from a seed.
- Nothing generated may block the main thread.
- One statement on each line, so that two people can change the same file. Layout: `uv tool run ruff format --line-length 140 land play.py tools` for Python, `uv tool run --from gdtoolkit gdformat -l 140 FILE` for GDScript.
- Record source and license of everything downloaded in `game/CREDITS.md`. No personal data in requests to outside services.

## Only on the director's computer
Skip this part if there is no folder `artifacts/`. It is the workshop with all asset work, in its own git (`./save` there); start with `artifacts/asset-lab/README.md`.
- The old game is irrelevant: do not read, copy or cite it. Exceptions by the director: the hosting and voice chat code (`artifacts/asset-lab/net-hosting/REUSE.md`) and the song in `artifacts/asset-lab/music/`.
- One worker, one asset, one step. Before any work read `artifacts/asset-lab/guides/roles/memory/everyone.md` and the page of your role. End every report with "Lessons", at most three lines. Only the lead writes these pages.
- If the director writes in your chat: do what they ask, and send their exact words to the lead at once: `orca-ide orchestration send --type handoff --subject 'The director wrote to me' --body-file FILE`.
- Use only tools and methods that passed a small test for the same use, twice.
- An asset passes only from 1, 2, 5 and 15 m on four sides, in sun and shade, and in its scene. Mark stand-ins as stand-ins.
- Pictures made by Gemini or ChatGPT are references for mood, large shapes and colors. Do not copy them thing by thing (director, 2026-12-25).
- One biome at a time: Vitality. Level switches crossfade.
- Everything that keeps the processor busy: `artifacts/asset-lab/cpu <command>`. Everything on the graphics card: `artifacts/asset-lab/gpu pic|time <command>`.
- Write only in your own folder. Workers do not commit; the lead saves after every report. Push only when the director asks.
- Never put a final file in a folder named `work`, `cache`, `raw`, `cells`, `frames` or `views`: those are not saved.
