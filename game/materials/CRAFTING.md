# Crafting
How players make things, and **what every new asset must bring along for it**. The other half of the rule in [`README.md`](README.md): that one says what a thing is made of, this one how it is made. Director, 2026-12-27.

**Two things can be made so far: cord and the stone axe** (`../craft/`), alone, not yet with friends. Everything else here is the plan and the data. To try it: two stones, a branch and cord lie behind the starting place. **Any second stone is good enough to strike with** (`or` in `../craft/stone_axe.json`), the small one as well as a second big one. Look at them, press E, then hold the left mouse button. Or gather everything: a branch of the tree at the start, stones along the path, three handfuls of long grass for the cord.

## You make a new asset? This is your part
For everything people made: tools, furniture, workplaces, parts of houses, food, clothes, pots.

1. **Say how it is made**, beside `made_of`: `"craft": {"at": "carpenters_bench", "work": ["saw", "plane", "hammer"]}`. The names stand in `crafting.json`. Many things of one sort: one line under `things` there instead. `uv run play.py materials` refuses a thing without it.
2. **Think how hands would really put it together, and model those parts.** A stool is a seat, three legs, three wedges, each a closed shape of its own, not one skin over all. The player watches it come together from 50 cm away, so the end of a leg that sits in its hole must look right as well. Hand over one joined model for the finished thing, and keep the parts in the source.
3. **Name the parts in the order in which they are joined** (`seat`, `leg_1` ... `wedge_3`). Sensible orders only: nothing is put in through something that is already there.
4. **`made_of` and the parts must agree.** Three legs of oak in the model, but no `oak rail` in `made_of`: one of the two is wrong.
5. **A tool is a model of its own**, never baked into a bench. A right or left hand must be able to hold it: a grip 2.5 to 4 cm thick, free on all sides, long enough for one hand (11 cm) or two. Say where the hand holds it and which edge or face does the work.
6. **A workplace** says where one stands and where the hands work (`use`: `stand`, `at`, `hands`, `look`, as in the town kit). Whatever moves there is a separate part with its hinge or axis: bellows, wheel, treadle, lid. Leave the working surface free: the thing grows there. Fire, water and loose tools are separate too.
7. **What changes while one works changes smoothly.** No model may be seen being swapped: a bar becomes a blade by blows, a cloth grows row by row. If your thing changes its shape (iron, clay, dough, a carved piece), keep the same points from beginning to end, so that one shape can flow into the other.
8. **Missing tool or place?** Add it (`materials.json`: `tools`, `places`) with what it is made of. **Never an animation for one thing:** all things share the movements in `crafting.json`, `work`. Only if none of them comes near, propose a new one.
9. Carefully sculpted, must not look low poly, nothing ugly from 50 cm: hands and thing are close to the eyes.

Nature (trees, plants, stones) needs no `craft`, but says what one takes from it and with which tool: `materials.json`, `take` and `by`.

## Decided by the director
- **Not like the crafting table in Minecraft:** no grid of squares. Each thing is made where it would really be made, and one sees the hands do it.
- **Nothing merges by itself.** The player lays the materials together, on the ground or at a workplace. When one looks at them, a small line says what they can become ("Stone axe, E make it"), or what is still needed ("needs cord"). E begins it, looking away is a no.
- **A thing that needs a workplace is not mentioned on the ground.** No line ever says "needs a carpenter's bench".
- **The void only stores.** No drawings or blueprints float in it.
- **Hands are animated for each kind of work, never for each thing:** hammer, saw, chop, tie and so on, and the thing grows under them. The stone axe is the only one with a movement of its own.
- **A tool is used from the hand:** hold F, click it in the void, and the right hand holds it. Left mouse button: it swings. It never lies in a bar or a grid. All tools of one shape share one movement (`../craft/held.gd`), and friends see it on the whole body. With friends a tool can be taken out of the void; other things not yet.
- **The first materials come with bare hands from what stands near the start:** a thin branch pulled off a tree, stones from the path and the shore of the pond, cord twisted out of long grass. Logs need the axe. **Only some trees have such a branch, and it is one of their own:** a side shoot of the crown within reach, never a lone stick low on the trunk. It bends, creaks, snaps, and grows again after some days.
- **Thickness decides how wood is won, on every tree:** thin wood (up to about 6 cm) snaps off with bare hands; what is too thick for hands needs the axe. **Kept simple** (director, 2026-12-27: "they just turn into logs"): after a few blows, more for thicker wood, the limb beyond that place simply is wood on the ground, by its thickness: logs, poles, branches. Whoever strikes the trunk gets the whole tree like that; a low stump stays. No notch, nothing that bends and falls. It grows again after some days, with nobody near (`../craft/cut.gd`).
- **Parts are not held together piece by piece in two hands** either. That does not scale to a chest of sixteen parts. The ground, a table or a workplace holds them.
- **Two ways.** A simple one for casual players, and a sophisticated one for veterans "that engineers would actually like".
- **Blueprints are learned once and burn away.** From then on the player knows the thing. Nobody carries a book or pages.
- **Every player knows the basic things from the start:** `known` in `crafting.json`, thirteen today.
- **The iron furnace is not one of them.** One gets to it: ore that a campfire cannot melt, then a town where a furnace burns beside the smithy, and in the chest there its blueprint. Every town with a smithy has it, and each player can take it once, also if a friend was there before: `always_found`.
- **Charcoal is not made by hand:** wood stacked close, covered with turf, lit, left alone, opened later. It comes before the furnace, because wood alone does not burn hot enough.

## The two ways, as proposed
The director has heard these and not turned them down; **they get their shape when one can try them.**

| | Simple | Veteran |
|---|---|---|
| Begins with | the materials laid together, on the ground or at a workplace; several choices: mouse wheel | an empty drawing |
| Then | hold the left mouse button, the hands build it. Let go: they stop, go on later | choose shape, material and how it is joined, within what the sculpted parts allow; see weight, balance and the weakest spot first |
| Result | always a good, solid thing | different, good at one job and worse at others, **never simply better**: nobody may be forced into the hard way |
| Later | | a finished design becomes a blueprint for friends. Machines: water wheel, shafts, gears, a hammer that strikes by itself |

- **Both are one system.** A thing that every player can make is a design that we have made. So a part gets sizes that can change (a handle from 0.4 to 0.9 m) and must look good at every one of them. Parts are joined and resized, never shaped freely: a player's own design may not come out ugly.
- No scores and no failing while one works. Holding the button is enough, for one thing as for the twentieth.
- What takes long goes on alone: charcoal, furnace, kiln, pot. It remembers what is in it and since when; what has become of it is computed when somebody looks.
- Several can work at one place: one at the bellows, one at the anvil. The host checks and gives, friends see hands, tool and thing.
- No dark boxes of text, no list, no item bar (`game/dev/README.md`: rules for everything one reads).

## Where things are made
| Place | For |
|---|---|
| `ground`, anywhere | the first tools, cord, torch, mat, basket |
| `site`, where it will stand | walls, roofs, hearth, furnace, the first table |
| `first_table` | what needs a surface but no iron: cutting and sewing cloth |
| a workplace: `carpenters_bench`, `slate_bench`, `forge`, `kiln`, `bloomery`, `loom`, `spinning_wheel`, `chainpot`, `bread_oven`, `tanner_frame`, `campfire`, `charcoal_pile` | its own material |

## From bare hands to boards
Branch, stones, long grass → cord → **stone axe** and **wooden spade** → logs, turf → **charcoal pile** → ore from the bog → *the smithy of a town: blueprint of the furnace* → **furnace** → iron → **hand saw** → boards → everything else, from blueprints.

**The basics alone must never leave anybody stuck.** The check walks this way with only `known` and `always_found`, and stops if iron or boards (`must_reach`) are out of reach or if one of the known things cannot be made.

## `crafting.json`
| Part | Holds |
|---|---|
| `anywhere` | the places that nobody has to build |
| `work` | the movements of the hands, each with the tool, or the workplace, it needs. **The list of animations to make** |
| `known` | what every player knows from the start. Its `made_of` stands here or, for tools, places and materials, in `materials.json` |
| `always_found` | blueprints that never depend on luck, and where they are |
| `must_reach` | what one must be able to get with those two |
| `things` | names of pieces or files with `at` and `work`. The first line that fits counts; a `craft` in the thing itself comes before all of them; `cask~open` is made like `cask` |

## How the stone axe was made
The only thing with a movement of its own. For the shared movements steps 2, 3 and 5 hold as well.

The hands are not steered while the game runs. Their movement is worked out and tested beforehand, and the game plays it as far as the button has been held.

| Step | Where |
|---|---|
| 1. **The things before and after,** out of the finished model: every point knows where it lay on the raw piece and what brings it to its place (which blow, which stroke, how many metres of cord). So nothing is ever swapped | `../../tools/craft/things.py` |
| 2. **Grips:** the fingers close joint by joint until the real skin touches the real surface. Look at each from four sides | `grips` in `../../tools/craft/stone_axe.py`, `grips.py` |
| 3. **The movement:** where the working edge must be at each moment; the hand follows from the grip. Then the test: does a hand go through the other one or through a thing? More than 3 mm only for a tenth of a second, while a hand opens or closes | `move`, and `look` for quick pictures |
| 4. **The raw things as goods,** from the same points | `../../tools/goods/pack.py` |
| 5. **Sounds** at their moments | `../../tools/craft/sounds.py` |
| 6. In the game: what lies together, the line over it, kneeling, the things on the ground | `../craft/craft.gd`, `work.gdshader` |

What proved right: hands reach a thing from the side of the palm, open, and leave it the same way. Forearms come from below, never across the picture. A stone slides in the hand from the palm to the fingertips; it never turns there. Things lie flat on the ground and apart from each other. The thing that is worked on stays in the upper half of the picture.

## What is not settled
- **Places, work and amounts are first proposals,** set for whole groups at once. They become right when somebody makes the thing in the game.
- Where the other blueprints lie, how rare they are, what a blueprint is made of, how one writes one for a friend.
- How long the charcoal pile and the furnace take.
- Plane, chisel, auger and tongs belong to their workplace for now and are no tools of their own. A needle is missing.
- The older models of the kit were made before this rule: their parts are partly one skin. They are opened up when their turn comes.
