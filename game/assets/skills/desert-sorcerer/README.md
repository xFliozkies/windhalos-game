# Windhalos | Desert Sorcerer
Extract the ZIP at the project root. Paths in manifest.json are relative to assets/skills/desert-sorcerer/. Active-Atlas.png is a 4 by 4 grid of icons 01 through 16 in row order. Icon 17 is separate. The Leviathan clip is embedded in models/leviathan-breach.glb. The animations, sounds and shaders folders are reserved for future files. These are portable visual assets. Gameplay, networking, audio and character rig integration remain in the game.

## Rendering
GLB uses Y up. Spawn spikes at ground level, rotate the lance from +Y toward velocity, spin rocks around their centers. Armor is a rigid shell with a waist pivot. Fit it to your torso socket before use. Materials use flat colors and emissive accents.
Use the 256 px RGBA PNGs as sRGB straight-alpha textures with edge clamp and depth writes off. Dust, tornado, grains, eruption, embers and flare face the camera. Lay rings, cracks, vortex and crater flat slightly above terrain. Use regular alpha blending for earth and additive for light. Use a vertical crossed pair of planes for beam. Tune ring scale to the visible rim, not the square image boundary. Render warnings after fog with a separate high contrast gameplay outline. Pool particles and release them on cancellation.

## Skill cues in icon order
1. Sandstorm — orbit multiple dust billboards and grains for 6s. Fade edges and preserve telegraphs.
2. Shifting Sands — hide caster mesh for 2s, leave a pose copy, trail grains and dissolve copy with dust.
3. Dust Devil — move tornado billboard for 4s, orbit shards and slash streaks.
4. Boulder Hurl — cracks, lift boulder, scale through 2s charge, scatter shards and dust at collision.
5. Sand Spikes — warning 1.5s, raise sand-spikes from below terrain, crumble into grains.
6. Stone Barrage — float five shards in a fan, fire sequentially with slash trails.
7. Quicksand — rotate quicksand decal with soft dust rim for 5s.
8. Sandstone Armor — assemble shell with grains, flash rune on hits, shatter at break or 5s.
9. Burrowing Strike — moving dust ridge, eruption and shockwave at destination.
10. Fissure — chain cracks and short spike clusters along terrain, stagger by distance.
11. Scorching Sands — tint cracks orange, scatter embers over hot ground for 5s.
12. Sand Lance — grow lance from palm, flare on release and grains on penetration.
13. Rockfall — three warning decals with descending boulders, leave temporary craters.
14. Call of the Leviathan — see below.
15. Judgment of the Sun — spin solar-circle overhead for 2s, mark ground for 1.5s, sustain beam and flare for 6s with speed-limited aim. Fade ember trail over 3s.
16. Dominion of the Sands — spiral dust and rune, swap black skin to hooded skin at peak opacity, release shockwave, orbit shards for 12s, reverse on cleanup. Reference PNG only. Supply your own fitted skin.
17. Desert Resonance — add one small shard per stack up to five, flare and clear when consumed.

## Leviathan playback
Use the first embedded clip once per eruption, no loop. The mesh is a rigid arched serpent rotating around a buried pivot. Use opaque ground to hide the underground geometry. At scale 1 set the parent pivot 2.1 units below ground. The head rises near local X = -4 and dives on the opposite side. Center the warning on the pivot's ground projection and allow roughly 6.5 units radius at scale 1. Scale depth and radius together. Rotate the parent around Y for varied angles. Disable automatic mesh colliders. Use the telegraphed disk for one authoritative hit per eruption.
Lock positions at 0, 3, 6, 9 seconds. Show warning for 2 seconds each. At 2, 5, 8, 11 seconds trigger eruption, shockwave and one damage check. Play clip at 1.5x for about 1.33s, then remove instance. Keep last visual alive after last hit. Suggested audio cues are low rumble during warning and rock impact at eruption.
