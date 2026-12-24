# Windhalos

A new game about exploring endless highlands shaped by the shards of a broken God. It is being built from the asset work in this folder. The old game is archived in `~/orca/archive/windhalos-old-game`: do not read, copy, cite or change it.

## Where things are
| Folder | Holds |
|---|---|
| `artifacts/asset-lab/` | all current work, with its own backup repository |
| `artifacts/asset-lab/PLAYBOOK.md` | how we make assets, and what failed |
| `artifacts/asset-lab/roles/README.md` | who does what, and the pass test |
| `artifacts/asset-lab/design/` | approved pictures, lore and decisions (`WORLD-DRAFT.md`) |
| `artifacts/asset-lab/research/` | sources and notes |
| `artifacts/asset-lab/path-01/scene/`, `tree-01/scene/` | walkable test scenes, start with `./launch` |
| `artifacts/upland-walk-v6/`, `-v7/` | earlier walk test; the only place with a working Ringed Dusk |
| `.local/` | Godot 4.8 and other local tools, not in git |

## Rules
- One worker, one asset, one step. Stop after the step and show the result, faults first.
- Use only tools and methods that passed a small test for the same use, twice.
- An asset passes only from 1, 2, 5 and 15 m on four sides, in sun and shade, and in its scene. Mark stand-ins as stand-ins.
- Nothing generated may block the main thread. Level switches crossfade.
- Heavy jobs: `systemd-run --user --scope -p MemoryMax=4G -p MemorySwapMax=0`.
- Write only in your own folder. Commit or push only when the director or the lead asks.
- No personal data in requests to outside services. Record the source and license of anything downloaded.
