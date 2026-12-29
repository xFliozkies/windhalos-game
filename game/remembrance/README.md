# Remembrance, the God Shard of Memory
The quest of the desert. This page is the contract between its parts; change it together with the code.

## Where it stands (metres from the middle of the desert, x east, z south; add `DESERT` of `../main.gd` for the world)
| Place | Is | At |
|---|---|---|
| Azhara, lived in | the village `well` in `../../land/dune/dune_plan.py` | 322, -64 |
| Veyrath, abandoned | the village `oasis` there | -846, 236 |
| Six wind markers | `ROUTES["guide"]`, from Veyrath to the bank | -843, 317 to -548, 584 |
| Oasis of Memories | `POND`, in a hollow behind two crests | -512, 518 |
| Canyon: two shoulders of rock, a split rock with a dead branch | `CANYON`; its puzzle comes later | -698, 672 |
| Solar court: three mirrors, three cups, sundial | `COURT` | -826, 746 |
| Door of two hands, stair | `DOOR` | -884, 866 |
| Survey stone, the origin of all coordinates | on the way before the gate | 1, 268 |

**847 W / 032 N** counts from the survey stone, one step is one metre, west is -x, north is -z: 1 - 847 = -846 and 268 - 32 = 236, the middle of Veyrath. The original clue ID remains valid for existing saves. The Ancient Book and the three volumes are in the church at (320, -139) on the terrace 17 metres above the plaza. The map in the archivist's house says where the stone stands and how long a step is.

## The church and the journey west

The Ancient Book, the volumes and the sketches belong to each reader before a party forms at the tablet. **The Ancient Book** lies on the lectern beside the aisle; E takes it. B opens and closes it, the left and right arrows or the mouse wheel turn its ten pages, and one walks on meanwhile. Every page carries what is to be done now (`task()` in `quest.gd`): it follows the run, never the page. The page left open is kept in the own file as `bookmark` and goes to nobody. The volumes are only to be read; nothing waits for them. Press E at each volume on the west shelves. Use the left and right arrows to turn the pages of the third volume. Inspect each mural to keep a copy in the journal. The stone stays accessible after leaving a run.

The two sliding puzzles lie in the leaves of the door over the stair, and nowhere else: left the village (3 x 3), right the shard (4 x 4), dead stone until the left is whole. They can be moved in stage `seal` only, by whoever stands before the leaf. They belong to the party. Each push includes the board the player saw, so a stale one cannot change a newer board. Z takes back only the own last pushes: as soon as somebody else moves a stone, there is nothing left to take back. R lays all as in the beginning. The finished picture closes its joints for ever; its missing stone is the last. Old files keep their boards, half or whole; two whole boards open the door.

Oasis, court and seal lie hidden: each is seen only at the bend before it. The places of `quest.json` stand on the built land and are the same as in `dune_plan.py`; `tools/check_desert_memory.py` compares both and measures sight lines and slopes, and `test_desert.gd way` walks it all. Box, hole, scene and way back of the stair are measured from `solar_seal` alone (`seat()` in `desert.gd`). The mirrors and the beam of the hour aim at `receivers`; when one of these is moved, `obelisks` needs new angles: the mirror stands half way between sun and shield.

## Rules
- **One authority.** All progress is decided in one state machine without nodes, so that it runs in a test without a picture. Alone the player's own game holds it; together the host does. Guests send only what they want to do; the host checks membership, stage, distance and action. Doing a thing twice changes nothing.
- **A party is a run.** Each run has its own state. Several runs can go on in one world and do not touch each other. What a run has opened, cleared or lit shows only to its members: visuals and collision follow the state of the own run.
- **Kept:** `user://remembrance.json`, written to a second file first and then renamed. A random token of the player, never their name, tells who comes back; each world of somebody else gets a token of its own, made from it. Two games on the same file take over what the other has written. Runs are kept by the authority; finished history and the reward by each player. A file that cannot be read is put aside, never overwritten.
- **The reward comes once** for each player, however often the scene is skipped, repeated or loaded.
- Everything one can tune stands in `quest.json`: order, angles, tolerance, time, hints, anchors.
- All words stand in one table for `tr()`. Every sound has a line of text and something to see.
- No combat, harm, loss, lockout or time limit. The clock, the sun and the weather of the world are never changed.
- Everything obeys `../../AGENTS.md`: `made_of` for what people made, 144 FPS, nothing blocks the main thread, Linux and Windows, one statement on each line.

## In the running game
`../main.gd` creates `quest.gd` behind the loading picture. If something cannot be read, one line in the log says what, and the game goes on without the quest.

| File | Does |
|---|---|
| `quest.gd` | the controller. **What a part is and what it may use stands at its top.** Also E, J, the offers, and `beginning()`: a run at any stage, made by the rules themselves |
| `desert.gd` | the part in the desert, stages 1 to 5: Azhara, Veyrath, the dunes, the oasis and the stair under the door. Its top lists them and explains how one gets below a land that has no hole |
| `court.gd` | the carved stone in the canyon and the court: mirrors, cups, dial, paving, the line to the door, and the beam. The faces of the mirrors have a shader of their own (`GLASS`): it follows the ray they really throw back to the sky or the sand. It decides nothing: rays and light come from the functions under "the court" in `state.gd` |
| `test_court.gd` | canyon and court, played under a sun the test sets: wrong hour, wrong order, aimed at night and caught at noon, the real scene against the rule, what it costs, all of it on foot |
| `door.gd` | the door of two hands: gatehouse, leaves, both puzzles, the view that goes to them, the dust. Its top says how. Shader: `../shaders/remembrance_door.gdshader` |
| `test_door.gd` | the door, played: nothing hovers, mouse and keys, back and anew, two at one leaf, it opens, on foot down the stair |
| `slides.gd` | the rules of the two sliding puzzles, without anything one sees: how they lie in the beginning, which stone may move, how a board is written down |
| `vision.gd` | what the oasis shows: the old kingdom, painted once by a small shader and mirrored in the water, and the three signs. Also the drawings on pages: map, sketch, the vision in the journal |
| `people.gd` | the echoes one meets: two children with a hoop. **Stand-ins:** the game's own figure in the look of a memory |
| `guide.gd` | the Shadow Guide, who goes ahead over the dunes: its body, its steps and prints, turning, looking back, waiting, pointing; and the false one beside it. Where it is and whether it waits, the host decides (`state.gd`, `_go_ahead()`) |
| `sanctuary.gd` | the part below: the vestibule, and class `Room`, what all rooms below share: walls, columns, doors, candles, water, who is sent outside |
| `hall.gd` | stage 6, the Hall of Memories: four paintings in the wrong order. **Stand-ins:** the statues are the game's own figure in the limestone of the kit; what a real one would take stands in `quest.json`, `script_made` |
| `echo.gd` | stage 7, the Echo Chamber: plates, echoes, balcony, bowl |
| `trial.gd` | stage 8, the Trial of Mirages: seven stones and one answer in the water. It keeps the true shard and the rings for the scene that follows |
| `gift.gd` | stage 9, the Guardian's Gift: the scene, taking the shard, skipping, how all rooms look afterwards, and the door to the kingdom |
| `guardian.gd` | the guardian itself, made by script on threads, with its five poses. **Stand-in:** what a sculpted one would take stands in `quest.json`, `script_made`; its top says what a real one must answer to |
| church.gd | Timber church, belfry, vaults and altar on the summit of Azhara. Built on a worker thread and placed by desert.gd. |
| `kingdom.gd` | stage 10, the Kingdom Remembered: `enter()` and `back()`, the ground (`height()`, `deck()`), and `Mason`, which cuts all of the city on a thread while the game loads. No houses of a modeller yet: **stand-ins**, see `script_made` in quest.json |
| `threads.gd` | work on threads beside the game, and how to wait for its end. **Never load the file of a shader on a thread, and never wait for one in any other way:** its top says why the game would stand still for good |
| `hud.gd` | the prompt, the lines for sounds and voices, the page of a thing one reads |
| `book.gd` | the Ancient Book in the hands: the open book and the gloves on the camera, its words drawn once on two sheets. Models in `MODELS`, the letters in `FACE`. The measure of the stone is only drawn as cuts, never as a number |
| `../../tools/expedition.py` | makes 21 models of the kit and the two paintings out of the pack Expedition v2, and corrects the number on `Coordinate_Tablet`; how to run it stands at its top. Do not edit those files by hand. `Sanctuary_Door`, cairn, banner and compass are not in the world yet |
| `journal.gd` | the journal, key J |
| `test_base.gd` | the test of the frame around it, and the tour with pictures with the cost on the graphics card (`--part cost`) and with whole pictures in play at 1920 x 1080 at six places (`--part frames [--quality low] [--only court,door]`: middle, 95 and 99 of 100, the worst; nothing else may run then) |
| `test_desert.gd` | stages 1 to 5 without the court, played with real keys: right, wrong, again, saved and loaded in between |
| `test_guide.gd` | the way over the dunes on real feet, in five parts: walking all of it, running ahead, standing still, walking away and back, closing the game in each leg. In every picture the feet against the sand one sees, stones, slope, and the place the host has it |
| `test_halls.gd` | stages 6 to 8, played the same way, and walks across each room in many directions |
| `test_gift.gd` | stage 9: played, skipped, little motion, no sound, saved before, in and after it, with the shard already owned, two of one run, the oasis |
| `test_kingdom.gd` | stage 10 by keys: the whole way, out and in again, 22 ways across, against each edge, through the water |
| `test_journey.gd` | from one stage into the next: the gift, the gate, the city, the arch, the oasis, and the same on another day; and that the walk below steers as well with 25 pictures a second |
| `tour_journey.gd` | pictures of these ways: `--quest-tour DIR --part journey`. With `--walk --longest 1500` instead the whole desert on real keys, from the book to the open stair (`--legs dunes,court`: some of it); in each picture it looks for jumps of the view, floating feet and places where one gets stuck |
| `tour_kingdom.gd` | its pictures and its cost: `--quest-tour DIR --part kingdom --quest kingdom [--only 01,08 or cost or ways]` |
| `tour_gift.gd` | its pictures and its cost: `--quest-tour DIR --part gift --gift poses,scene,flow,rooms,cost` |


Shaders of the quest, in `../shaders/`: `kit`, `kit_glass` (the things), `remembrance_vision` (the city in the water), `remembrance_beam` (light of the mirrors), `remembrance_guide` (the cloth of the guide: it follows its legs, its hem falls into sand), `remembrance_gust` (the low sand round it). `remembrance_water` (the shallow water below; it reckons what it mirrors), `remembrance_mirage` (the one reflection, and the sign for whoever cannot see it), `remembrance_sand` (a false light that falls), `remembrance_guardian` (stone and bronze of the guardian, in the light of the room), `remembrance_kingdom` (leaves, dunes, falling water and mist of the city). The footprints are computed in the sand itself: `barefoot()` in `dune.gdshaderinc`, only on the pieces of ground they cross (`trail()` in `../dune.gd`).

## Stages 1 to 5
| Stage | One does | Wrong | Again |
|---|---|---|---|
| `idle` | at the church north of the archivist, take the Ancient Book from the lectern, then read the tablet at the altar. The map stays in the house | without the book the tablet says nothing | every page, as often as one likes; the voice in the journal |
| `tablet`, `veyrath` | follows the children, finds three pieces (bed, chest, shelf), sets them together on the table of the elder | the piece slides back | the children come again while a piece is hidden; the page on the table |
| `dunes` | E at a marker calls the wind: the guide comes out of the sand and goes ahead to the next one; it leaves prints and waits for whoever follows. A false one leaves none and fades | the false way ends in nothing. Whoever loses the guide calls it again at the last marker | at every marker |
| `oasis` | look into the water and press E: the three signs | | E, or the journal |
| `oasis` | go back to the split rock and read the stone with the three signs | the other stone is bare | E, or the journal |
| `court` | take a mirror in hand (A D W S, E lets go) and throw the light of the sun into the cup with its sign: moon, star, sun, while the shadow on the dial lies between the two cuts | by night no light; at another hour the light lies in the cup and the cup stays cold; the mirror keeps its angle | until each holds; what holds stays |
| `seal` | E at a leaf of the door: the view goes there. Mouse, arrows or A D W S push a stone, Z takes back, R begins anew, E or Esc steps back. First the left, then the right | dead stone, or the stone stays | the pictures hang in the church, and in the journal of whoever looked |
| `hall` | dust falls, the leaves turn inwards, one goes down | | the scene never comes twice |

- **The guide:** each run has its own. The host moves it along `way.json` at walking pace, slower uphill, a little faster with somebody at its heels; it stops when nobody is within 12 m behind it, goes on at 7 m, and is gone when nobody was within 80 m for half a minute. Members hear four small numbers twice a second (`guide` in a quest message, `read_step()`), and go on by themselves between them. `cairn`, 0 to 6, is the last marker the run was led to: only this is saved. It rises by `reach_cairn`, one at a time, for a member who stands within 5 m of the next one while the guide is on that leg. Without the sixth the water shows nothing. An old journey that had begun the picture or seen the oasis has all six.
- **Its prints** are 48 steps drawn into the look of the sand (`tread()` in `../dune.gd`), at the same places where its feet stood; heights and what one walks on never change.
- **Shared by the run:** pieces, clues, mirrors, both boards, door. **Each for themselves:** whether door and chest stand open, which piece one holds.
- **A mirror in the hand** (`hold()` in `quest.gd`) moves only for oneself. Its angle goes out when one lets go, or when its light has just come to rest in its cup; the others see it glide there.
- **The light of the court is the sun.** The host hands `apply()` and `tick()` the hour and the way to the sun over its desert (`sun()` in `net_bridge.gd`, from `day.way()`, never the light in the scene, which is the moon by night). No sun handed over means no light. A guest says only which mirror stands how. The ray goes from the pivot as R = I - 2 (I.N) N against cups and stones (`cup`, `solids` in `quest.json`); it must lie in the cup for `light.steady` seconds within `light.window`. A mirror that stands right catches by itself when its hour comes, whoever is elsewhere. `day.gd` is never touched. **Whoever moves a stone of the court changes `solids` with it**; `test_court.gd` compares both.
- **Showing a clue** is the action `show_clue`: only the own run hears of it, each player once in three seconds.
- **Little motion** (`quest.calm()`): no flying sand, no gliding camera, nobody runs; prints, echoes and the open stair come by a fade.
- **A candle in a house of Veyrath** takes the place of the small fire furthest away while one is inside, because the shaders know only twelve (`guest` in `../dune.gd`).

## Stages 6 to 9, below
| Stage | One does | Wrong | Again |
|---|---|---|---|
| `hall` | E reads a painting, E again takes it, E before another place exchanges the two | nothing says which one is wrong; E at its own place puts it back | as often as one likes; after loading the door simply stands open |
| `echo` | sees the order from the balcony, steps on the plates in that order; E on a plate leaves an echo, up to three; all four held for 1.2 seconds | a muffled note; what was right remains | the bell on the balcony shows it again; E on a plate with the own echo lets it go; the bowl stills everything |
| `trial` | looks beneath seven equal lights and touches the one the water answers to | it falls to sand, shows two children and comes back | the whisper: at the stone by the door, and in the journal |
| `guardian` | the rings turn into one plane, the guardian rises, kneels, speaks and offers the shard; E at its hands takes it, E held anywhere before that skips | whoever stands where it rises is asked to step back | the scene plays anew after loading until the shard is taken; its words and the gift stay in the journal |
| `kingdom` | E at the door of light behind it, or at the stone on the bank of the oasis for who carries the shard | | as often as one likes |

- **A room is drawn** while one stands in it or next to it (`Room.shown()`). In a doorway to a room that is not drawn hangs a black `veil()`.
- **Each room wears its own look of the kit** (`hall`, `vestibule`, `echo`, `trial`): its own twelve lamps, so no light jumps when one goes through a door. No engine light, no shadow, no reflection of the engine.
- **The answer of the trial** is one mesh, `mirage`. Its place comes only from `reflect_mask`, which the rules send only to who stands in the room. The water shader mirrors walls, columns and candles and nothing else, on every setting the same. After a change there: `--quest-tour DIR --part mirage` on high and low; it sets the true one beneath each of the seven and compares the pictures.
- **The kingdom has a sky, the rooms have none.** `golden_at()` in main.gd says where; day.gd then draws the one afternoon `REMEMBERED` and does not touch the clock. The sky is switched, no map is handed over: that would hold a picture for 50 ms.
- **Whoever cannot see it** switches on a sign in the journal, only in this stage (`sign` in `menu.kept`): a star of light with a dark edge on the water, and a ringing from there with its line of text.
- **What is saved** has version 2 since the Ancient Book. `state.gd` still reads version 1 by its old rules and turns it into what it has earned (`_from_one`, `_earned`); nothing earned is lost, and the file is written anew. `relocate` marks a journey from before oasis, court and stair moved: the first time one stands in the desert, the game sets whoever stands in an old place or not on free dry sand on the last place earned (`settle()` in `desert.gd`), and the action `settle` takes the mark off. A file from the time of the turning dial that had seen the oasis has the canyon too; mirrors that held then still hold, and `time_1730` stays as a note.
- **Echoes** belong to who left them, stand where they were left, and go when their owner leaves the room or the world. They are not saved; how far the order was right is.
- **The scene of the guardian belongs to each player alone** (`gift.gd`). The rules give the shard to all of the run when the first one takes it; who still watches sees the scene to its end and hears of it then.
- **The restored rooms** are one number, `glow`, from 0 to 1: it glides while one is below and stands at its end after loading. The walls lose their stains only two rooms away from the own feet.
- **Behind a shut door nobody stays:** who stands in a room the own run has not opened is set on the sand before the door (`follow()` in `sanctuary.gd`).

- **To add a place:** put its things into `plan()` of its part, one small job each, and an entry into `offers` for what one can use. Nothing in `../main.gd` has to change.
- **The sanctuary is the fourth space** (`SANCTUARY`, `VAULT_LINE` in `../main.gd`): floor at 0, no sky, no wind, no land. `main.space_at()` says 3 there. Its own light stands in `CLOSED` of `../day.gd`; the hour outside goes on. Arrays of the other spaces have no fourth entry.
- **Who sees whom:** `main.meets()`. In the sanctuary only those of the own run.
- **Settings:** `main.menu.wants("subtitles" | "calm" | "large")`; parts ask `quest.calm()` before anything sways or flashes.
- **Trying:** `--quest STAGE` (idle, tablet, veyrath, dunes, oasis, court, seal, hall, echo, trial, guardian, kingdom). Tests and `--quest` never touch `user://remembrance.json`.
