# The loading screen

One arrives. Picture and sound follow one list of moments; `cover.gd` holds it, `main.gd` says with `step()` how far the loading is.

| Part of the loading | Picture | Sound |
|---|---|---|
| begin | night, drifting mist, the name, its ring dark | the wind of the launcher goes on (`sound/loading/wind.ogg`) |
| about 0.2 | the mist grows light | the music of the menu rises |
| 0.3 to 1 | the starting place comes out of the mist, near things first; light runs round the ring | wind and music |
| ready | the mist parts, near things first, into the living world, seen from the same place; the name glides to its place in the menu | a gust (`sound/loading/gust.ogg`), then the wind of the world |

| File | What it is |
|---|---|
| `start.webp` | the view of the start, as the menu shows it |
| `far.webp` | how far off everything in it is |
| `cover.gdshader` | mist, light, parting |
| `halo.gdshader` | the light in the ring of the name |
| `depth.gdshader` | makes `far.webp` |

**Has the land at the start changed?** Then the picture must be made anew, or it jumps at the end:
`uv run play.py --pics DIR --views start --depth 1 --time 0 --size 2560x1080`, then save `start.png` as `start.webp` (2560 x 1080) and `start-depth.png` as `far.webp` (1280 x 540, without loss).

## Rules for the loading in `main.gd`
- The picture must go on moving. Long work is cut in pieces with `await breathe()` between them; work that touches nothing on the screen goes to other cores with `aside()` and `asides()`, large files with `bring()`.
- While it loads, nothing in the world lives yet: no physics, no `_process`, no 3D picture. `end_loading()` starts all of it.
- Outside the loading these helpers return at once, so tests and tools may call the same functions without waiting.

## Test
`--loading 1` prints how long each step took and which pieces of work held up the picture. `--loading DIR` also saves pictures of the whole course and its sound (`sound.f32`: 32-bit, two channels). Both leave the game by themselves, as a player does. When the steps have shifted much, write the new parts into `STEPS`.
On a hidden screen without a direct way to the graphics card each picture costs about 30 ms at 1920 x 1080 only for copying. Measure times there in a small window.
