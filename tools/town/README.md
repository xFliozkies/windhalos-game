# The town kit: houses for the Vitality land
Medieval houses that look as if they had grown out of the land. One set of pieces, houses are plain data (`game/town/houses/*.json`).
The scripts here build the pieces into `game/assets/town/`; `game/town/kit.gd` joins them to houses while the game runs, `game/town/town.gd` puts houses into the land.

| Command | Does |
|---|---|
| `uv run play.py town` | walk round and through three houses on the highland. **E** opens and shuts what one looks at: doors, windows, shutters, cupboards, chests, curtains |
| `uv run play.py town --pics DIR --views cottage,two@176` | pictures; views: `SPOTS` in `game/town/test.gd`, or `HOUSE:x:y:z:from:far:eye`. `@176`: sunset, `@230`: night. `--open 1`: all doors, cupboards and chests open. `--shutters 0`: all of them shut. `--only 1`: one level at every distance |
| `uv run --no-project --with numpy --with scipy --with pillow python tools/town/layout.py --map FILE.png` | sets up the town of the game anew: streets by hand, houses by their true outlines, always the same. Writes `game/town/towns.json`. Afterwards the check: `--places 1` alone tells in a moment whether two houses touch, in the town or in the rows of the test place |
| `uv run play.py town --check 1` | **after every change of pieces or plans:** for each place where one can sleep, cook, sit ... a walker goes in, up the stairs, there and out again, also in houses on a slope; then others run against shut houses; then E is tried at everything with a hinge, and somebody stands in its way. Last, from every place one can stand nothing of the outside may be seen (`eyes.gd`; `--eyes 1`: only this). Each house runs in an engine of its own, two at a time, up to 6 GB together. Must say "All good." `--houses 0,3`: only these, in one engine. `--map 1` prints the floors: `.` one can stand there, `o` free but cut off. **Look at it first when you move furniture** |
| `uv run play.py town --measure 1 --many 40 --views many,over,lane,room` | milliseconds with 40 houses, from outside and in a room |

## Grid and heights: `game/town/measure.json`
**All sizes stand there and nowhere else**; the scripts here and the game read the same file. Change a number, then build the pieces and the houses anew. The houses are larger than real ones on purpose (director, 2026-12-26: "made for a human").
| | Metres |
|---|---|
| cell along a wall | 2.4. Walls stand on the lines of the grid; a house is 2, 3 or 4 cells deep and any number of cells long |
| storey | 3.6, floor to floor. The floor of a house is y = 0 |
| foot | 1.3 below the floor, widens by 0.18 downward. Set two on top of each other on a steep slope |
| stone wall | 0.5 thick, outside 0.25 from the line. Timber wall: outside 0.30, inside 0.05 |
| door opening | 1.80 x 3.00, its leaf 1.50 x 2.86; inner doors 1.30 x 2.70 (the player is 0.64 wide, 1.78 high) |
| window opening | 1.20 x 1.40, its foot 1.10 over the floor. `pair`: two windows of a gable stand so far beside its middle, the chimney goes up between them |
| stairs | 1.30 wide, 18 steps, 41 degrees |
| ways | 1.5 from the door to the hearth and the stairs, 1.2 between furniture |
| roof | 45 degrees; the underside meets the outside of the wall at its top |

## Where the middle of a piece is
Metres, y up, **+z is outside**. `turn` counts quarter turns to the left, seen from above.
- Wall, foot: middle of the cell, on the line, at the height of its floor. It reaches half a cell to both sides.
- Corner, post: the crossing of two lines. A corner looks out to +x and +z.
- Door leaf: **its hinge**, so opening is one turn round y. Plan where the open leaf stands: `ways.gd` counts it as something in the way. Frames, windows, shutters: the middle of the wall cell, like the wall: same place, same turn.
- Roof: x as the wall below, z = 0 at the ridge line, y = top of the wall; one piece covers one side from ridge to eaves.
- Loose things: their foot.

## On a slope
`place_for()` in `game/town/settle.gd` lays the floor just over the highest ground below the house. What stands before the house follows the ground (`yard()` in `kit.gd`), so the same plan fits every slope:
- the foot goes on down, row by row, until it is in the ground;
- the ground lies high before the door: `steps`. Low: `stoop`, a small terrace with a wall (`parapet`), and from there one or more `flight` along the house to the side where the ground is nearer;
- bench and firewood (`yard` in the data) stand on the ground, or stay away where stairs need the room.

## Why the joints do not show
- Stone walls are toothed: every course ends at the same place on every piece (`TEETH` in `pieces.py`), as masons do it. Any wall follows any other.
- Corners and posts are pieces of their own and stand over the ends of the walls. No wall is ever doubled.
- `kit.gd` bends the finished house a little (`settle`): the ridge sinks, walls lean by some centimetres. All pieces bend together, so no joint opens. How far a point moves depends only on its place in the house and on the two numbers `settle` and `luck`: **what stands already does not move when something is built on.**

## The pieces
| Pieces | Why |
|---|---|
| `stone_a` `_b` `_c`, `stone_door`, `stone_window` | walls of slate; three plain ones, so that no two neighbours are the same |
| `foot_a` `_b`, `corner_foot` | the wall below the floor: a house can stand on a slope, and the wall comes out of the ground |
| `corner`, `corner_b` | large corner stones, they cover where two walls meet |
| `frame_a` `_b`, `frame_door`, `frame_window` | oak and plaster for upper floors. The plaster takes the color of the house (`wash`) |
| `post`, `post_corner` | the oak between two timber walls and at the corners |
| `gable_N`, `gable_N_window`, `gable_4_pair` | the triangle below the roof; N: how many cells the house is deep. `_pair`: two windows, one on each side of the chimney |
| `turf_N_*` | living turf on slabs, with real blades that move in the wind like the meadow |
| `slate_N_*`, `ridge_a` `_b` `_end` | rough slate slabs. `_a`, `_b`: along the house; `_end`: over the gable, `_end_l` the same for the left end (mirrored by `kit.gd`) |
| `lining`, `lining_door`, `lining_gable` | what an outer wall wears where a later part of the house was built against it: there its outside is the wall of a room |
| fronts: `door_*`, `hood_*`, `window_*`, `inner_sill*`, `shutter_*` | sculpted elsewhere, from the set `house-fronts` (`bring.py`). Same place and turn as the wall of their cell. `window_hole` has no glass |
| `hearth`, `flue`, `chimney_square` `_round` | the hearth stands on the floor, flues of half a storey carry it up to the chimney on the roof, which stands in the set `house-fronts`. `houses.py: chimney()` |
| `dormer_brow` (turf), `dormer_cruck` (slate) | a window in the roof. It stands in the hole of `turf_open` or `slate_open`; both are made for the slope of a roof 4 cells deep, in a roof 3 cells deep they stand half a cell further in. `houses.py: dormer()` |
| `porch_turf`, `porch_cruck` | in front of a door, 1.80 deep, with a floor of their own. No `hood_*` over the same door. `porch_turf` only below eaves of 3.60 at 45 degrees: its turf runs into the great roof, which leaves out its own blades there (`kit.gd`). `porch_cruck` at two storeys and gables |
| `steps_narrow`, `steps_wide` | in front of a door. `yard()` in `kit.gd` puts them there, before a porch 1.80 further out and as many as the slope takes |
| `ridge_curl`, `ridge_cross` | at the ends of the ridge |
| `floor_stone`, `floor_wood` | one cell of floor. `floor_half`: half as deep, `floor_slim`: half as long |
| `stair`, `floor_stair`, `rail_long`, `rail_short` | rises along -x; the floor with the opening above it, and what keeps one from falling in |
| `inner_a` `_b`, `inner_door`, `door_in` | walls between rooms, thin, on the lines of the grid; the leaf has its origin on the hinge |
| `girder`, `prop`, `tie_2` | what carries a floor in a deep house; beams across a room that is open to the roof |
| `lean_a` `_b` `_end`, `shed_wall`, `shed_side`, `shed_open`, `shed_post` | a shed that leans on the house |
| `stoop`, `stoop_foot`, `flight`, `parapet`, `parapet_2` | see "On a slope" |
| `lantern`, `bench`, `wood_pile` | what makes a house lived in. The lantern lights walls and ground by the formula of the villages (`lamps.gdshaderinc`) |

## A house as data
`{"name", "wash": color of the plaster, "settle", "luck": how it leans, "home": {word: color or piece}, "doors", "pieces", "things", "yard": each [[name, x, y, z, turn, color], ...]}`
- `pieces`: the house itself. `things`: what stands in it and can be taken away. `yard`: what stands on the grass. The color only where cloth, yarn or clay takes one.
- A color or a name that begins with `=` is a word of the household: `"=blanket"` is looked up in `home`. `town.put(name, place, number, wash, home)` gives another family in the same house its own things.
- Nothing says "outline": what is indoors, where a corner is dark, how light spreads follows from the pieces (`rooms.gd`). A house may have any shape. `houses.py` puts them together from parts (one box with a roof): `cottage` one part, `two_floors` two storeys and a loft, `cutter` an L with a shed.
Anything else that writes such a list, a seed or a player, gets a house as well. The shell is joined in a thread into one shape per level; houses with the same plan share it. The things stay single and are drawn as many copies of one shape.

## What the game knows of a piece (`kit.json`, written from `kit_list.py`)
Places are measured in the piece itself: x, y, z as above. `look`: degrees, 0 looks to +z, 90 to +x.
| Fact | What |
|---|---|
| `use` | `[{"do", "at", "look", "stand"}]`. `do`: sleep, sit, eat, cook, work, store, open, light. `at`: where the body or the hand is then. `stand`: where one stands before and after |
| `walk` | `floor`: rectangles x0, x1, z0, z1 one can walk on. `ways`: from here to there, over a stair or through a door. `gap`: the opening of a stair |
| `solid` | what one bumps into: a few convex shapes |
| `light` | an opening: middle, area, the way the light goes in; `door`: only while it stands open. `flames`: place and strength, hearth 1.0, candle 0.16 |
| `hang` | leaves: `[{"leaf", "at": the hinge, "swing": how far it opens in radians, "turn": degrees it is turned when shut, "axis": y or x, "flip": upside down, "rest": 1 stands open at first}]`. A leaf is a piece of its own and lies shut, with its origin on the hinge. `gate`: a frame in a wall whose leaf one walks through |
| `wall`, `roof` | what stops light, and where its opening is |
| `shade` | the rectangle on the floor that it darkens |
| `made_of` | what a builder needs, in the words of `game/materials/materials.json` (from `made.py`). `kit.gd: made_of(house)` adds up a whole house |
| `stand_in` | simple, until a sculpted model comes |

`game/town/ways.gd` makes a net of points 0.25 m apart from this: floors, minus everything one bumps into, joined by doors and stairs. It finds the place to stand for each `use`. The test walks on it, inhabitants can do the same. If a piece comes or goes, make the net anew.

## What opens
What opens in reality opens in the game (director, 2026-12-26). A new thing with a door or a lid: draw it without the leaf and with a finished inside, draw the leaf as a piece of its own, and write one line into `HANG` in `kit_list.py`. The rest follows: the sign, E, the sound, the test.
- `game/town/leaves.gd` turns everything. A leaf never pushes: it waits while somebody stands in its way. Doors are solid; the small leaves are not, one walks through an open cupboard door.
- The thing counts its leaves in `made_of`; a leaf by itself says what it takes to replace it.
- Shut shutters make the room dark: its light is worked out anew in a thread and changes over in half a second.
- Two leaves of a window open into the room; through them one reaches the shutters. A gathered curtain leaves its window free.
- What stands differently from the plan is kept in `opened` of the house: name -> 0 to 1.
- `game/town/knocks.gd` plays the sounds: latch, creak, shut, three of each, quiet and dull behind a wall. `sounds.py` makes them out of numbers.

## Light in the rooms
`rooms.gd` lets light spread through small cells of 0.6 m (`light` in `measure.json`): sky through windows, sky through doors, hearth, candles. Those are three small pictures with three sides for each plan: what the walls give back, and what comes straight from the windows and from the doors, with the direction it comes from. So a wall across from a window is white, soft into the room, and the back of a chair is dark. By day the eye gets used to the room one stands in, slowly, like a real one (`adapt()` in `town.gd`, `used` in the shader; the limits stand in `USED`); in the evening less. The boards below the roofs are limewashed for the same reason: a loft has few windows, white boards give their light back. `house.gdshader` reads it for everything indoors, furniture too, so whatever is put into a room is lit rightly. The sun comes through the windows as real light. For its shadow walls and roofs get a skin that laps over (`tight()` in `kit.gd`), or sun would shine through the joints.
Rooms are drawn only from near (19 m) or through an open door; things are set up a few each frame within 54 m.

## Models made elsewhere: `bring.py`
`bring.py FOLDER SET` takes `SET/final/SET.glb`, its pictures and `pieces.json` and writes `game/assets/town/sets/`. `bring.py FOLDER SET:door_grown,hood_low` takes only these pieces. Run it again after every change of a set.
- Nodes `NAME_0`, `NAME_1`, `NAME_2` are the levels, `NAME_PART_0` moving parts with their origin on the hinge. Only positions, no rotation or scale.
- The name of a material says which picture lies on it. **A shared surface** (`FOLDER/shared/oak-worn`): 1.0 in UV is one tile; it is one more layer of 1024 in the game, however many sets use it. **An own picture** (`maps/SET_base.png`, `SET2_base.png`): 1024 or 2048 wide and high; all of them lie side by side on sheets of 2048. `sets/list.json` keeps the places, they never change.
- `_dye`, `_glass`, `_glow`, `_turf` behind the name say what a surface does. Vertex color: tint, alpha: how open. A set with "outside" or "fronts" in its name is lit by the sky; what sits in a wall is lit by the room on its inner side.
- `moves` with axis and angle: the part becomes a leaf, `NAME+PART`, and opens with E. Its body: `solid_parts`, or the box round it. A piece named `door_...` that `stands_on` the wall gets a way through it and lets light in. `moves` with `to` gives `NAME~open`.
- In a plan: `NAME`; `NAME~soup` in a state from `states`. A front with its leaf replaces frame and door: only the front stands in the plan.
- Pictures: `press.py` packs them for the graphics card (BC7) into `game/assets/town/pictures/`; `bring.py` and `pack.py` call it. A shared surface takes 2.8 MB on the card, a sheet 11 MB, for color and relief together, a quarter of what they are unpacked. The unpacked ones lie in `work/pictures/`: whoever has not got them brings all sets anew.
- **Curtains:** `drawn`, `half` and `gathered` are the same points in the same order. They become one leaf that slides (`leaves.gd`); `house.gdshader` goes from one shape to the next. A drawn curtain holds off sun and light.
- A set may lie in several files `SET/final/*.glb`; `file` in its `pieces.json` is only for people. `SET:door_grown,...` still brings single pieces.
- `_cut` behind the name: a picture with holes (herbs, onions, straw). It is drawn from both sides, the normals of the back are not turned. Horn, the panes of a lantern (`HORNS`): yellow, cloudy, bright when its candle burns. `_glow` with a picture `*_glow.png`: embers. The upper 3 cm of the wax round a flame glow with it.
- `spins` and `rolls` (spinning wheel, cradle): E gives a push, it runs on and comes to rest. `run()` in `leaves.gd`.
- What `bring.py` adds by itself stands at its top: which panes are horn, how much light a dormer lets in, where the shaft of a chimney is cut, how steps and porches are walked on.
- **Missing:** glass of a set takes the picture of the kit's window. Things held in the hand have a shader of their own and do not come this way.
- In the game now: see `sets/*.json`. What the plans put on a table, a wall or a peg is written out in `houses.py`.

## Three levels
Up to 18 m everything is cut out of single stones and boards; up to 44 m the same stones with fewer corners; beyond that plain shapes with pictures baked from the first level. They melt into each other dot by dot, all parts of a house at the same moment. **The change must not be seen** (director, 2026-12-27): compare `--only 1` with `--only 2` at 35 and 44 m, on Low and on High. The far pictures (`far_base`, `far_relief`) are made with the pieces beside them in place, or every joint gets a dark line, and hold the shadow in the joints of stones and slates. Far shapes lap over each other by some centimetres, and where two pieces of turf meet both keep the same corners: else the sky shines through as white dots. Every stone draws its shape and color from a number of its own (`own_luck` in `geo.py`), so both near levels have the same stones.

## Build again
| Step | File |
|---|---|
| shared pictures (only when they change) | `paint.py SCANS SHARED`: the folder with the scans named in `game/CREDITS.md`, and that of the shared surfaces of the towns: oak and the face of slate are the same as on doors and furniture |
| shapes | `geo.py` (stone, block, beam, sheet), `pieces.py` (the pieces). `pack.py raw` |
| pictures of the far level | `blender -b --python bake.py -- far [piece ...]`, about a minute. **After every change of a piece's look or far shape**; without it the piece is one flat color from 35 m on (so it was until 2026-12-27). It needs 3 GB of the graphics card, so nothing else on it; `far cpu` works without the card. Without `far` it also works out the shade in the corners of the near levels: the director has never seen that, do not use it unasked |
| what the game knows of the pieces | `kit_list.py`, `made.py`; the pieces themselves also in `rooms.py`, `yard.py`, `things.py` |
| sounds of doors and lids | `sounds.py` writes `game/town/sound/` |
| into the game | `pack.py`. `pack.py draft`: a first look without Blender. New files are written beside the old ones and take their place at the very end, so the game never loads half a kit |
| plans to lists | `houses.py`, last: new plans need the new kit |

What is made on the way lies in `work/` and is not in Git. Python needs numpy, scipy, pillow, shapely 2.1 or newer.
