# Desert Sorcerer

Phases 1 to 9, the rework and the second round are built and tested on one Windows computer (2026-12-29). Pushed as a draft pull request, not merged into `main`. The parts on Phase 1 and 2 below describe those phases as they were; how it works now: ARCHITECTURE.md.

## Together with the newest `main` (2026-12-29)

`PROTOCOL` is 126. `lands.gd` keeps the land on the card while its player is in an arena, and nobody teleports into one (`dev/others.gd`).

On Windows: rules 618, effects 108, `once,keys,hits` 69, `hurt,hangs,domes` 32, `dome,sky` with pictures 20; host and guest `dome` 20 and 23, `blows` 15 and 17; friends, materials, passages, `check` with 190 walkers: no faults. In an earlier run of `blows` every lance of the guest missed the running figures; the test now says so.

## Cast by a click (2026-12-29)

The owner wished it so after the second round: the key only begins the ritual, then the skill waits, and the left button casts it. `PROTOCOL` is 125. On this code, all without a window: rules 618 and effects 108 checks, `once` 4, `keys` 41, `hits` 24, `hurt` 20, `hangs` 6, `domes` 6, friends: no faults. Host and guest: `blows` 15 and 17, `dome` 20 and 23 checks, 0 faults. In `blows` the guest sometimes misses the running figures; if it strikes one in the last second of the storm no other can rise, so the test allows that.

The tables below are from the code before it.

## The second round, after the owner had played it (2026-12-29)

The shard floats over the open hand. One press was one cast. Dust Devil holds people in the air, Quicksand is 5 m wide, the Leviathan dives straight down. Dominion is an arena of its own with an hourglass. Figures of sand run in the Sandstorm. The light of Judgment stands in the sky. `PROTOCOL` was 124.

Windows, Godot 4.8, Vulkan, RTX 5060 Laptop.

| Test, on the final code | Result |
|---|---|
| rules / effects without the game | 562 and 108 checks, 0 faults |
| `once,keys` / `hits` / `hits` in the desert / `hurt,hangs` / `domes`, all without a window | 41, 24, 24, 26 and 6 checks, 0 faults |
| `dome,dive,clones,sky` with pictures; `sky,clones` at midnight | 27 and 8 checks, 0 faults; looked at |
| host and guest without a window, `blows` | 15 and 16 checks, 0 faults, the same circles on both |
| host and guest without a window, `dome` | 20 and 23 checks, 0 faults |
| friends, materials, remembrance | no faults |
| `check`, 189 walkers | 0 stopped without a reason, 0 through the land |

1920 x 1080, High, vsync off. **Measured before the last changes of the shaders `zone`, `wall` and `ring`:**

| | middle | longest |
|---|---|---|
| nothing | 10.0 ms | 19.2 ms |
| five skills at once, three rounds | 11.5 to 11.9 ms | 20 to 35 ms, single pictures when a skill begins; something else ran on the computer |
| Judgment | 10.7 to 11.4 ms | 20.3 ms |
| Dominion | 9.7 ms | 24.5 ms, the picture in which one steps into the arena, behind the closed sheet of sand (60 to 66 ms before) |

Measured again on the final code the computer itself ran at less than half its speed (nothing: 24 to 28 ms, five skills 25 to 29, Judgment 24 to 26, Dominion 19 to 21). No skill stands out there, but the numbers cannot be compared with those above.

**Not tested:** Linux, two computers, a slow or lossy line, a weak chip, `check --route 1`, the checks of the desert (`check --at`), riding, climbing, sitting or reading while the sand of Dominion closes, two Dominions at once in the running game (only in the rules). Highland, red land and desert were looked at, not compared with older pictures.

## The rework: solid effects, rituals, the God Shard of Memory (2026-12-29)

Every skill is a ritual of Kirren first, works only while the God Shard of Memory is chosen on the mouse wheel, and is drawn with solid, lit shapes. The Leviathan, Judgment, Dominion and Dust Devil have new rules (SKILLS.md). `PROTOCOL` was 123.

Windows, Godot 4.8, Vulkan, RTX 5060 Laptop, one game at a time.

| Test | Result |
|---|---|
| rules / effects without the game | 373 and 98 checks, 0 faults |
| real keys and mouse / every skill strikes / what they do to this player | 36, 23 and 20 checks, 0 faults |
| friends, materials | All good. No faults. |
| `check`, 189 walkers | 0 stopped without a reason, 0 through the land |
| words (limits), rite (absorb), devtest | no faults |
| pictures of all sixteen, by day; the Leviathan and Judgment also at night and on Low, Sandstorm also at night | looked at |

| 1920 x 1080, High, vsync off | middle | 99 of 100 below | longest |
|---|---|---|---|
| nothing | 7.9 to 8.8 ms | 9.9 to 10.9 ms | 10.8 to 17.5 ms |
| five skills at once, last three rounds | 10.6 to 10.7 ms | 13.9 to 14.7 ms | 18.0 ms |
| five skills at once, three rounds before | 10.6 ms | 13.7 to 15.4 ms | 28.4 ms, one picture |
| Judgment, two runs | 8.7 to 9.9 ms | 10.7 to 20.3 ms | 24 ms, for a third of a second in one run |
| Dominion | 8.2 to 9.4 ms | 10.9 to 12.1 ms | 18.8 ms |
| in the storm of another | 9.1 ms | 12.1 ms | 12.4 ms |

A game reserves 8591 MB without the skills and 8716 MB with them. On the card it stayed at 4531 MB, and outside of its own store the number of nodes did not grow.

**Not tested then:** host and guest together (`--as host`, `--as guest`). One game reserves 8.7 GB also on Low in a small window, and the second did not fit into the 16 GB of this computer. So over a real line nobody has seen yet: the ritual of the other, the same five circles on both, the refusal without the shard, leaving in Dominion and coming late. The rules of all this and the form of each message are tested without a game. Also not: Linux, two computers, a slow or lossy line, a weak chip, `check --route 1`, the checks of the desert.

**Open:** there is no place in the world yet where one finds the God Shard of Memory: one absorbed shard is enough for now. It comes at the end of the work on the desert (director, 2026-12-29). A fitted Dominion figure. Sounds and hand movements of its own.

## Phases 3 to 9: what was tested before the rework

Windows, Godot 4.8, Vulkan, RTX 5060 Laptop.

| Test | Result |
|---|---|
| rules / effects without the game | 178 and 55 checks, 0 faults |
| real keys and mouse / every skill strikes / what they do to this player | 21, 18 and 11 checks, 0 faults |
| two copies on one computer: Leviathan, blows both ways, leaving in Dominion, coming late | 21 checks, 0 faults; all 8 events of the circles the same on both |
| friends, materials, launcher, remembrance (37 runs) | no faults |
| `check`, 189 walkers; the desert at -106,34, 60 walkers | 0 stopped without a reason, 0 through the land |
| older tests with pictures: life, words (limits, throw), hom, devtest | no faults |

| 1920 x 1080, High, vsync off | middle | 99 of 100 below | longest |
|---|---|---|---|
| nothing | 7.9 ms | 9.7 ms | 11.1 ms |
| five skills at once, three rounds | 9.3 to 9.5 ms | 11.3 to 16.0 ms | 21.1 ms |

Memory on the card stayed at 4539 MB. Outside of its own store the number of nodes did not grow.

**Not tested:** Linux, two computers, a slow or lossy line, a weak graphics chip (only the setting Low on this card), other players, `check --route 1`, the second desert check (`--at 4,4404`). Four leaked objects at the end of the game were there before the skills showed anything.

**Open:** final numbers; sounds, hand movements and a fitted Dominion figure of its own (ASSETS.md).

## Phase 1 · Shared execution

The game creates `main.skills` after the hands, life, crafting and storage systems are available. Starting a world clears the local timeline. No inputs, models or new network messages are enabled in this phase.

| Path | Responsibility |
|---|---|
| `game/main.gd` | Create the service and reset it on world entry |
| `game/skills/catalog.gd` | Definitions for IDs 1–17, manifest keys, Kirren phrases, gesture and release cues, timings and playtest numbers |
| `game/skills/execution.gd` | One timeline per caster, hand ownership, cooldowns, charge, contact windows, expiry and cancellation |
| `game/skills/skills.gd` | Local world adapter for host or solo play, existing aim and collision checks, hand restrictions and cleanup |
| `game/skills/test.gd` | Deterministic rules and adapter tests |

### Integration contract

1. The host owns an Execution instance per caster. Only the local instance is wired today. Bind availability to equipped skills, unlocks and costs before enabling any input. The adapter declines casts by default.
2. Call `begin(id, request)` with an increasing request number per session. Zero means rejected. The returned token identifies this cast within the caster's timeline. Use the ID for dispatch. Fissure shared the words `tak mor` with Rift then; since 2026-12-29 it is `mor vem`.
3. Use the adapter's `confirm(token)` during physics processing. Release charged casts explicitly. Listen for `changed` to start and stop presentation. Animation, voice and glyph playback must never extend a deadline.
4. The host supplies validated targets for scheduled warnings. A missing target skips that slot. Leviathan locks at 0, 3, 6 and 9 seconds and hits at 2, 5, 8 and 11. Keep the last dive alive for another 2/1.5 seconds.
5. During an `effect` callback, the host tests geometry and calls `hit(token, target)` for each contact. Every sweep of one projectile shares a hit record. Ticks and eruptions have independent records. The callback reserves even a blocked contact before invoking the resolver. Never accept a client-provided hit or damage value.
6. Bind `resolve` to the appropriate combat rules before enabling damage. Check space, eligibility, PvP, Guard, Ward and existing shard rules. No resolver means no damage. Route periodic damage separately from knockback and stun.
7. Cancel when interrupted and remove effect resources on terminal signals. Death clears casts and cooldowns while preserving the request sequence. A new session resets that sequence.

### Evidence and limits

Godot 4.8 on Windows. Run from the repository root with the local engine in place of GODOT.

- `GODOT --headless --path game --script res://skills/test.gd` passed 115 checks. Includes simulated authority, replay, duplicate and reentrant hits, interrupted windup and channel, projectile travel, buff expiry, timed damage, both full and skipped Leviathan schedules and lifecycle cleanup.
- `GODOT --path game -- --words DIR --part limits` passed 20 existing Words checks under Vulkan with a temporary output directory. The game loading screen requires rendered frames. Headless mode is suitable for the isolated suite.
- Vulkan shutdown reported four leaked objects. A verbose rerun identified two AudioStreamPlayer nodes and two AudioStreamPlayerInternal objects, with two errors querying detached node paths. The skills code creates no audio players. The source of the leak remains unverified.
- Damage, ranges and unspecified timings are provisional. Audio names and animations are cue identifiers. There is no fitted Dominion skin, skill audio, custom shader or dedicated cast clip in the supplied pack.
- No two-client, latency, live skill damage, fitted animation, visual or performance sign-off. The new service is idle until an availability policy is supplied. Test the actual authority path and bump the protocol with the first message change before making Boulder Hurl playable.

## Phase 2 · Assets and effects

All 45 files in `game/assets/skills/desert-sorcerer/` matched their supplied originals byte for byte. All 43 manifest entries resolved. The 8 model files represent temporary magical manifestations. They are registered as wonders in `game/materials/assets.json`. No permanent or craftable equipment was added. `game/CREDITS.md` records the pack source and the missing redistribution terms.

| Path under `game/skills/` | Responsibility |
|---|---|
| `assets.gd` | Worker loading, cached packed GLB scenes with shared meshes, 16 texture materials, missing resource reporting and analytic warning fallback |
| `effects.gd` | Cast ownership, sprite reuse, expiry, cancellation, crossed beam planes, shared projection grid and per-terrain materials |
| `skills.gd` | Connect local warnings and termination signals, supply region height maps |
| `earth.gdshader`, `light.gdshader`, `sprite.gdshaderinc` | Alpha and additive blending, billboards, texture clamping and edge fade |
| `ground.gdshaderinc`, `ring.gdshader` | Height sampling, fog-independent warning outlines, dashed hostile and solid friendly markings |
| `preview.gd` | Standalone test scene and screenshot checks |

The host timeline supplies the center, radius and remaining warning time. The outer edge is one radius in horizontal world coordinates. The projection samples the loaded regional height texture on the GPU. Rooms without a terrain sheet use a flat marker at the supplied height. Walkable roofs, interior stairs, abrupt cliffs and actual cast collisions still need gameplay testing. No changes to weather, global lights, input or protocol.

### Verification on Windows, Godot 4.8

- `GODOT --headless --path game --script res://skills/preview.gd` passed 55 checks. Coverage includes fallback, shared meshes and materials, embedded Leviathan animation, independent cancellation, expiry, idle pool cap of 128, repeated reuse and cache release.
- `GODOT --path game --resolution 960x540 --script res://skills/preview.gd -- DIR` passed 82 checks including the headless cases. Use an existing output directory. Inspected nine images on an RTX 5060 Laptop GPU. Both edges of the hostile rim passed pixel checks on a 24% slope in daylight, darkness and fog using low, medium and high viewport settings. The first preview showed square edges on pale textures. The shader now fades those edges.
- `uv run play.py materials` reported no faults. The Phase 1 suite passed 115 checks and the existing Words limits suite passed 20. The game still reported four leaked objects at shutdown. The isolated effects preview exited cleanly.
- Inspected all five images from `uv run play.py --pics DIR --views start,pond,high,red_way,red_climb`. These are environment views without skill casts. The isolated scene supplies the effect images.
- The Words test reported 15 FPS during its burst. It ran without Desert Sorcerer casts and is not a controlled GPU benchmark. No performance sign-off, Linux run or two-client test yet.
