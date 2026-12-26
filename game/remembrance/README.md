# Remembrance, the God Shard of Memory
The quest of the desert. This page is the contract between its parts; change it together with the code.

## Where it stands (metres from the middle of the desert, x east, z south; add `DESERT` of `../main.gd` for the world)
| Place | Is | At |
|---|---|---|
| Azhara, lived in | the village `well` in `../../land/dune/dune_plan.py` | 322, -64 |
| Veyrath, abandoned | the village `oasis` there | -146, 236 |
| Oasis of Memories | `POND` | -30, 186 |
| Three obelisks, sundial, solar seal | beside the great `ARCH` | near 92, 150 (arch turned -30 degrees) |
| Survey stone, the origin of all coordinates | on the way before the gate | 1, 268 |

**147 W / 032 N** counts from the survey stone, one step is one metre, west is -x, north is -z: 1 - 147 = -146 and 268 - 32 = 236, the middle of Veyrath. No settlement was moved for it. The map in the archivist's house says where the stone stands and how long a step is.

## Rules
- **One authority.** All progress is decided in one state machine without nodes, so that it runs in a test without a picture. Alone the player's own game holds it; together the host does. Guests send only what they want to do; the host checks membership, stage, distance and action. Doing a thing twice changes nothing.
- **A party is a run.** Each run has its own state. Several runs can go on in one world and do not touch each other. What a run has opened, cleared or lit shows only to its members: visuals and collision follow the state of the own run.
- **Kept:** `user://remembrance.json`, written to a second file first and then renamed. A random token of the player, never their name, tells who comes back. Runs are kept by the authority; finished history and the reward by each player. A file that cannot be read is put aside, never overwritten.
- **The reward comes once** for each player, however often the scene is skipped, repeated or loaded.
- Everything one can tune stands in `quest.json`: order, angles, tolerance, time, hints, anchors.
- All words stand in one table for `tr()`. Every sound has a line of text and something to see.
- No combat, harm, loss, lockout or time limit. The clock, the sun and the weather of the world are never changed.
- Everything obeys `../../AGENTS.md`: `made_of` for what people made, 144 FPS, nothing blocks the main thread, Linux and Windows, one statement on each line.

## In the running game
`../main.gd` creates `quest.gd` behind the loading picture. If something cannot be read, one line in the log says what, and the game goes on without the quest.

| File | Does |
|---|---|
| `quest.gd` | the controller. **What a part is and what it may use stands at its top.** Also F, J, the offers, and `beginning()`: a run at any stage, made by the rules themselves |
| `desert.gd` | the part in the desert, stages 1 to 5: Azhara, Veyrath, the dunes, the oasis, the arch with the seal and its stair. Its top lists them and explains how one gets below a land that has no hole |
| `vision.gd` | what the oasis shows: the old kingdom, painted once by a small shader and mirrored in the water, and the three signs. Also the drawings on pages: map, sketch, the vision in the journal |
| `people.gd` | the echoes one meets: two children with a hoop, and who goes ahead over the dunes. **Stand-ins:** the game's own figure in the look of a memory |
| `sanctuary.gd` | the part below: the vestibule, and class `Room`, what all rooms below share: walls, columns, doors, candles, water, who is sent outside |
| `hall.gd` | stage 6, the Hall of Memories: four paintings in the wrong order. **Stand-ins:** the statues are the game's own figure in the limestone of the kit; what a real one would take stands in `quest.json`, `script_made` |
| `echo.gd` | stage 7, the Echo Chamber: plates, echoes, balcony, bowl |
| `trial.gd` | stage 8, the Trial of Mirages: seven stones and one answer in the water. **The next slice begins where it says FOR THE NEXT SLICE** |
| `hud.gd` | the prompt, the lines for sounds and voices, the page of a thing one reads |
| `journal.gd` | the journal, key J |
| `test_base.gd` | the test of the frame around it, and the tour with pictures and with the cost on the graphics card (`--part cost`) |
| `test_desert.gd` | stages 1 to 5, played with real keys: right, wrong, again, saved and loaded in between |
| `test_halls.gd` | stages 6 to 8, played the same way, and walks across each room in many directions |


Shaders of the quest, in `../shaders/`: `kit`, `kit_glass` (the things), `remembrance_vision` (the city in the water), `remembrance_beam` (light of mirrors and dial), `remembrance_gust` (the sand of a called gust). `remembrance_water` (the shallow water below; it reckons what it mirrors), `remembrance_mirage` (the one reflection, and the sign for whoever cannot see it), `remembrance_sand` (a false light that falls). The footprints are computed in the sand itself: `barefoot()` in `dune.gdshaderinc`, only on the pieces of ground they cross (`trail()` in `../dune.gd`).

## Stages 1 to 5
| Stage | One does | Wrong | Again |
|---|---|---|---|
| `idle` | opens the archivist's door, looks at the map, reads the tablet | | every page, as often as one likes; the voice in the journal |
| `tablet`, `veyrath` | follows the children, finds three pieces (bed, chest, shelf), sets them together on the table of the elder | the piece slides back | the children come again while a piece is hidden; the page on the table |
| `dunes` | F at a marker calls a gust: steps come out of the sand, the true echo leaves them, a false one leaves none and fades | the false way ends in nothing | at every marker |
| `oasis` | looks into the water and presses F: moon, star, sun | | F, or the journal |
| `oasis`, `seal` | takes a mirror in the hand (A D W S, F lets go), then the dial, until 17:30 | mirror and dial stay as they are | until each stands right |
| `hall` | the seal slides aside, one goes down | | the scene never comes twice |

- **Shared by the run:** pieces, clues, mirrors, dial, seal. **Each for themselves:** whether door and chest stand open, which piece one holds, how much of the trail is bare.
- **A mirror or dial in the hand** (`hold()` in `quest.gd`) moves only for oneself. Its angle goes out when one lets go; the others see it glide there.
- **The beam of the dial is not the sun.** Its direction stands in `quest.json`; `day.gd` is never touched.
- **Showing a clue** is the action `show_clue`: only the own run hears of it, each player once in three seconds.
- **Little motion** (`quest.calm()`): no flying sand, no gliding camera, nobody runs; prints, echoes and the open stair come by a fade.
- **A candle in a house of Veyrath** takes the place of the small fire furthest away while one is inside, because the shaders know only twelve (`guest` in `../dune.gd`).

## Stages 6 to 8, below
| Stage | One does | Wrong | Again |
|---|---|---|---|
| `hall` | F reads a painting, F again takes it, F before another place exchanges the two | nothing says which one is wrong; F at its own place puts it back | as often as one likes; after loading the door simply stands open |
| `echo` | sees the order from the balcony, steps on the plates in that order; F on a plate leaves an echo, up to three; all four held for 1.2 seconds | a muffled note; what was right remains | the bell on the balcony shows it again; F on a plate with the own echo lets it go; the bowl stills everything |
| `trial` | looks beneath seven equal lights and touches the one the water answers to | it falls to sand, shows two children and comes back | the whisper: at the stone by the door, and in the journal |
| `guardian` | the true one waits before the rings (`REST_AT`) | | not built yet |

- **A room is drawn** while one stands in it or next to it (`Room.shown()`). In a doorway to a room that is not drawn hangs a black `veil()`.
- **Each room wears its own look of the kit** (`hall`, `vestibule`, `echo`, `trial`): its own twelve lamps, so no light jumps when one goes through a door. No engine light, no shadow, no reflection of the engine.
- **The answer of the trial** is one mesh, `mirage`. Its place comes only from `reflect_mask`, which the rules send only to who stands in the room. The water shader mirrors walls, columns and candles and nothing else, on every setting the same. After a change there: `--quest-tour DIR --part mirage` on high and low; it sets the true one beneath each of the seven and compares the pictures.
- **Whoever cannot see it** switches on a sign in the journal, only in this stage (`sign` in `menu.kept`): a star of light with a dark edge on the water, and a ringing from there with its line of text.
- **Echoes** belong to who left them, stand where they were left, and go when their owner leaves the room or the world. They are not saved; how far the order was right is.
- **Behind a shut door nobody stays:** who stands in a room the own run has not opened is set on the sand beside the seal (`follow()` in `sanctuary.gd`).

- **To add a place:** put its things into `plan()` of its part, one small job each, and an entry into `offers` for what one can use. Nothing in `../main.gd` has to change.
- **The sanctuary is the fourth space** (`SANCTUARY`, `VAULT_LINE` in `../main.gd`): floor at 0, no sky, no wind, no land. `main.space_at()` says 3 there. Its own light stands in `CLOSED` of `../day.gd`; the hour outside goes on. Arrays of the other spaces have no fourth entry.
- **Who sees whom:** `main.meets()`. In the sanctuary only those of the own run.
- **Settings:** `main.menu.wants("subtitles" | "calm" | "large")`; parts ask `quest.calm()` before anything sways or flashes.
- **Trying:** `--quest STAGE` (idle, tablet, veyrath, dunes, oasis, seal, hall, echo, trial, guardian, kingdom). Tests and `--quest` never touch `user://remembrance.json`.
