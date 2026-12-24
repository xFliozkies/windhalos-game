# Windhalos

A new game about exploring endless highlands shaped by the shards of a broken God. It is being built from the asset work in this folder. The old game is archived in `~/orca/archive/windhalos-old-game`: do not read, copy, cite or change it.

## Where things are
**Start with `artifacts/asset-lab/README.md`:** the map of all work, the state of every asset, which guide to read for which job.

| Folder | Holds | Saved in |
|---|---|---|
| `artifacts/asset-lab/` | all current work | its own git: `./save` in that folder |
| `artifacts/upland-walk-v6/`, `-v7/`, `sky-cycle/` | earlier walk tests; v7 has the only working Ringed Dusk | branch `older-walks` of the asset-lab git |
| `.local/` | Godot 4.8 and other local tools | not saved, can be installed again |

This project's own git holds only `AGENTS.md`, `README.md` and later the game; it leaves out `artifacts/` on purpose, because the asset-lab git is several GB.

## Rules
- One worker, one asset, one step. Stop after the step and show the result, faults first.
- Use only tools and methods that passed a small test for the same use, twice.
- An asset passes only from 1, 2, 5 and 15 m on four sides, in sun and shade, and in its scene. Mark stand-ins as stand-ins.
- Nothing generated may block the main thread. Level switches crossfade.
- Heavy jobs: `systemd-run --user --scope -p MemoryMax=4G -p MemorySwapMax=0`.
- Write only in your own folder. Workers do not commit; the lead runs `./save "what changed"` after every report and before every merge. Push only when the director asks.
- Never put a final file in a folder named `work`, `cache`, `raw`, `cells`, `frames` or `views`: those are not saved.
- No personal data in requests to outside services. Record the source and license of anything downloaded.
