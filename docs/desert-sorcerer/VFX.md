# Effects

No effect is a picture that turns to the camera; only the trembling of hot air still is one. Everything is made by code in `solids.gd`, nothing was downloaded.

| What | How |
|---|---|
| Dust, smoke (`puff.gdshader`) | spheres dented by noise, lit by the sun, eaten away as they grow old |
| Grains, embers (`grit.gdshader`) | sixteen small stones in one mesh that fly apart and turn |
| Whirlwinds, columns of sand (`whirl.gdshader`) | tubes one in the other, shaped and bent in the shader |
| Blows (`wave.gdshader`), rock round a hole (`rim()`) | a raised wave that follows the land; slabs that rise and sink again |
| Beam, glow (`ray.gdshader`), sun (`sun.gdshader`) | tubes and spheres, brightest where one looks through most of them |
| Shard, circle, glyphs, rings (`memory.gdshader`) | gold; the glyphs are letters of Kirren with a depth. The shard is solid: each facet has its own brightness from a lamp beside the eyes, and shows the fire inside at another place |
| Aura (`aura.gdshader`) | two shells of flames |
| Leviathan (`serpent.gdshader`) | the stiff model of the pack, laid in the vertex shader along a way that goes 10 m straight up, over in a half circle of 6.5 m radius and straight down (`LEAP` in `show.gd`). It leaves the sand 0.45 s after the warning and meets the ground exactly at the blow; then the body follows until the tail is gone |
| Arena (`arena*.gdshader`) | a floor with rings, curtains of sand under a glowing crest, dunes and dusk on a dome; the sheet of sand that covers the picture |
| Hourglass (`hourglass*.gdshader`) | its sand is measured by volume: so much leaves the upper glass as arrives in the lower |
| Light of Judgment (`skylight.gdshader`) | pillar, circle and rays, seen from far. It lights nothing; "Flashes: Reduced" softens it |

- **The land becomes sand** without a change of the land: `zone.gdshader` draws a box, asks the depth what lies behind each pixel, and gives ground and grass there the color, ripples and light of sand. The same shader makes quicksand, craters, hot sand, footsteps and cracks (`kind`). The storm in a desert is counted along the way of the eye (`looks`, fewer on lower levels). Outside the circle nothing changes, neither light nor sky nor weather.
- Nothing that is laid over the land colors the people on it: `ground.gdshaderinc` knows the sixteen nearest bodies. The rim of a mark also leaves out what is even and upright, like a chest.
- The storm turns as one. When its middle turned quicker than its rim, the pattern was wound up more with every minute of play, until it was streaks.
- The sky is not in the picture such a shader can read, because `main.gd` draws it among the transparent things. So the storm only lies over it.
- **The storm of another in the own eyes** is `veil.gdshader`. It lies over the whole picture but belongs to the world: the eye looks through eight layers of dust (five on Low), and in each streaks of sand race round the middle of the storm. Whoever turns their head sees another part of it. Near things stay clear, warnings are drawn after it.
- The lamp of the beam of Judgment is lit once behind the loading picture. Without that the first beam stopped the picture for 48 ms.
- Order (`render_priority`): sky -128, desert -40, other marks on the land -36 to -31, hot air -20, everything else 0, the veil in the eyes 100, warnings 120.
- `heat.gdshader` shows the land as it was. Inside a desert that would be a hole, so there it is hidden.
- Own rings are whole and blue-green, those of others red and broken: shape and color both tell them apart. They lie on the earth behind the grass, are not hidden by fog, and are drawn after the storm.
- Colors above 1 are cut off in this game (no glow), so gold must stay below or it turns white.
- What stands fades within 2.2 m of the eyes, and where it meets the land.
- Names of uniforms in `figure.gdshaderinc` must not be used as local names in `air.gdshaderinc`: `sand` broke the figure, hence `sanded`.
- Lower quality makes less dust, never fewer warnings. Setting **Flashes: Reduced** calms the sun, the aura and the light; the existing calm setting stops the shaking.
- At most 256 idle shapes are kept, and 60 footsteps of Dominion lie there at once. Stones are kept for the next cast, as many as were ever needed at once.
