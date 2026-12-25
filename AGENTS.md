# Windhalos

A new game about exploring endless highlands shaped by the shards of a broken God. It is being built from the asset work in this folder. The old game is irrelevant and was deleted from this computer on 2026-12-25; its commits are on GitHub (repo `Windhalos`, branch `multiplayer/setup`). Do not read, copy or cite it. Two exceptions by the director: the hosting and voice chat code (`artifacts/asset-lab/net-hosting/REUSE.md`) and the song, which is already in `artifacts/asset-lab/music/`.

## Where things are
**Start with `artifacts/asset-lab/README.md`:** the map of all work, the state of every asset, which guide to read for which job.

| Folder | Holds | Saved in |
|---|---|---|
| `game/`, `land/`, `play.py` | **the game**, the scripts that build its land, setup and start for Linux and Windows | this git |
| `artifacts/asset-lab/` | all asset work | its own git: `./save` in that folder |
| `artifacts/upland-walk-v6/`, `-v7/`, `sky-cycle/` | earlier walk tests; v7 has the only working Ringed Dusk | branch `older-walks` of the asset-lab git |
| `.local/` | Godot 4.8 and other local tools | not saved, can be installed again |

This project's own git holds the game; it leaves out `artifacts/` on purpose, because the asset-lab git is several GB. `artifacts/asset-lab/start/scene` and `start/make` are only links to `game/` and `land/`.
**Git here:** `main` always works. Make a branch for every change, run `uv run play.py check`, then merge. No paths of one computer in `game/`, `land/` or `play.py`: everything must also run on Windows (`README.md`).

## Rules
- One worker, one asset, one step. Stop after the step and show the result, faults first.
- **Role memory, for every agent:** before any work read `artifacts/asset-lab/guides/roles/memory/everyone.md` and the page of your role in that folder. End every report with "Lessons", at most three lines: what happened, what to do next time, proof. Only the lead writes these pages.
- **If the director writes in your chat:** do what they ask, and send their exact words to the lead at once: `orca-ide orchestration send --type handoff --subject 'The director wrote to me' --body-file FILE`. The lead cannot see your chat.
- Use only tools and methods that passed a small test for the same use, twice.
- An asset passes only from 1, 2, 5 and 15 m on four sides, in sun and shade, and in its scene. Mark stand-ins as stand-ins.
- Pictures made by Gemini or ChatGPT are references for mood, large shapes and colors. Do not copy them thing by thing (director, 2026-12-25).
- One biome at a time: Vitality. The world is endless and made by rules from a seed; nothing may depend on one fixed place.
- Nothing generated may block the main thread. Level switches crossfade.
- Ground and what grows on it share one color; no swap of a model can be seen. The lowest graphics setting must still look good: a weak chip gets fewer pictures a second, never an ugly picture (director, 2026-12-25).
- Everything that keeps the processor busy (checkers, picture sheets, renders, compilers): `artifacts/asset-lab/cpu <command>`. Everything on the graphics card: `artifacts/asset-lab/gpu pic|time <command>`. The director works on this computer at the same time.
- Write only in your own folder. Workers do not commit; the lead runs `./save "what changed"` after every report and before every merge. Push only when the director asks.
- Never put a final file in a folder named `work`, `cache`, `raw`, `cells`, `frames` or `views`: those are not saved.
- No personal data in requests to outside services. Record the source and license of anything downloaded.
