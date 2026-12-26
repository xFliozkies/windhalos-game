# The game
**One world** (`main.gd`): outside, the highland, where one begins, and two kilometres east of it the red land with its range (`data/highland/`); behind the crack in the range the island in the clouds (`data/red/`), a space of its own. Everything is loaded at once.

Two things make the highland good, and both are rules: **ground and grass share one color** (one source, `shaders/place.gdshaderinc`), and **no swap of a model can be seen**. Its first view was made after a picture the director chose on 2026-12-25; it must stay as it is.

| Command, in the folder above | Does |
|---|---|
| `uv run play.py` | walk. Esc: menu. F3: FPS and the place where one stands, written like a view: `--pics DIR --views` takes it as it is. T: time runs faster |
| `uv run play.py --pics DIR --views red_way,red_plain` | pictures of the red land; its views begin with `red_` and count from its own middle |
| `uv run play.py --at shard` | begins beside the God Shard, to try the ritual without the long way |
| `uv run play.py check` | **after every change of land, stones or walker:** 200 walkers run everywhere, every third one on the island, without a picture, about a minute. Stops without a reason and falls through the land must both be 0. `check --many 200 --seconds 20 --at 480,-1030` starts all at one place |
| `uv run play.py check --route 1 --many 4 --seconds 800` | walkers follow the whole way from the start to the shard; all must come to its end. About five minutes |
| `uv run play.py materials` | **after every new model:** does everything people made say what it is made of, and can one get it with bare hands to begin with? Also lists what the land still lacks. The rule: `materials/README.md` |
| `uv run play.py friends` | **after every change in `net/`:** a host and 5 guests without a picture, about 12 s. `--code 1`: over the internet, by invite code |
| `GODOT --path game --script res://figure/test/hands_view.gd -- DIR` | **after every change of a pose:** only the hands, through the eyes and from the side. `DIR seals 0.05`: the whole series in time |
| `uv run --with numpy,libigl,scipy python tools/hands/motion.py check` | **do the hands go through each other?** Asked of every point of the skin at 864 moments of the series, 20 seconds. Must say: cuts 0, bad 0. `moves FILE` and `figure FILE` ask the same of what the game itself did (`figure/test/hands_moves.gd`: springs and letting go; `figure_hands.gd`: the hands friends see) |
| `GODOT --path game --script res://figure/test/friend_view.gd -- DIR` | **after every change of `arms.gd`:** the ritual as a friend sees it, near and in plain light, from three sides. Look at the wrists. DIR must exist |
| `uv run play.py --meet DIR --as host`, and at the same time `--as guest` | two copies of the game meet, talk and take pictures |
| `uv run play.py --meet DIR --as list` | pictures of the list of players with made-up players: alone, by day, at sunset, at night, in the red land, 24 and 70 players; and what the list costs. `--only day,red` takes only these |
| `uv run play.py --tour DIR` | walks by itself, tries the menu and all three settings, reports position and slow pictures. DIR must exist |
| `uv run play.py --shards 1` | begins with one God Shard absorbed: the wheel of words works at once |
| `uv run play.py --rite DIR --part absorb` | **the rules of absorbing:** wheel, seals, word, throw, second click, letting go. All must pass. "a real key came in": somebody typed into its window, run it again |
| the same with `--part strike`, `throw`, `smooth`, `price` | the word strikes the stone: pictures from five sides, a film of ten seconds (`--side`), every frame as a number, milliseconds |
| the same with `--part sounds`, `oddsounds` | the word for its sound, filmed: written, held, thrown, put away; let go early, thrown at once |
| `uv run play.py --words DIR --part limits,throw,friend,cost` | **after every change in `words/`:** a player with a real mouse picks, seals, charges and throws "tak"; all must pass. Pictures go to DIR, which must exist |
| `uv run play.py --rite DIR --part body,mine,again,friend,cost` | the own body from above, the ritual with real keys, the ritual of a friend, and what it all costs. Pictures go to DIR, which must exist |
| `GODOT --path game --write-movie FILE.avi --fixed-fps 60 -- --rite DIR --part film` | films the ritual with its sound; `--part breaks`: let go too early |
| `uv run play.py --pics DIR --views start,grass` | pictures, 1920 x 1080. Views: `VIEWS` in `main.gd` |
| `uv run play.py --tour DIR --walk 2395,2660` | runs by itself along a piece of the way (a point each metre), here through the crack, and tells where a picture took long |
| `uv run play.py --measure 1 --views start --sweep "high,low"` | milliseconds from picture to picture |
| `--quality low`, `--change "bold=1.2&scale=0.7"` | with any of the tests: another setting, or single values of it |
| `CARD=intel uv run play.py ...` | Linux: the chip inside the processor, for tests |
| `uv run play.py land` | the land again. Happens by itself when a file in `land/` has changed |

| File | Holds |
|---|---|
| `main.gd`: `through()`, `enter_space()`, `share_at()` | **how the regions hang together.** `OUT` and `IN` say where the red land and the island lie. In the crack, where the fog hides everything, `through()` moves whoever walks there from one space to the other; then other maps, other things. `share_at()`: how much red air, light and storm there is at a place (0 highland, 1 red), from `data/highland/realm.png` |
| `red_at()` in `shaders/place.gdshaderinc` | **how red the land is.** Ground, blades, bushes and stones hold every color twice, for the highland and as `red_...`, and ask here how much of which. At 0 the highland is exactly what it was |
| `look.json`, `look_red.json` | every color and light value of the afternoon in the highland (the approved look) and in the red land; on the way from one to the other they are mixed. Change it, start again, done |
| `day.json`, `day_red.json`, `day.gd` | **day and night:** 26 minutes of light, 14 of night. Twelve moments with their colors; the game blends between them. Everything follows from the seconds since the start, so that players in one world can share one sky |
| `storm.gd`, `shaders/storm.gdshaderinc` | **the red land (Wrath):** dust, the light of the shard in it, storm cloud, lightning, thunder. All in closed formulas along the line of sight, no volume and no real lights. Every strike follows from the time, so all players see the same one: about 18 a minute, the closer to the shard the more (`DRAWN_IN`), never two within 1.3 s, up to four on their way at once (`LANES`). `--strike 3` holds a strike for pictures. `left` says how much light the stone still has: without it the land loses its glow |
| `shaders/crag.gdshaderinc` (`crag`: island, `crag_wall`: outside range) | the red rock: broad colors, cut faces from `data/hewn.png`, earth on what is flat. From three sides, but only those that count for the point. At its foot (`low`) it takes the color, relief, shadow and light of the ground beside it, so that no line shows; a change of the earth in `ground.gdshader` belongs here too |
| `shaders/ground.gdshader`, `cliff.gdshader` | the ground everywhere; rock walls of the highland |
| `shaders/earth.gdshaderinc` | bare red earth, one source for ground and rock: where they meet nobody can say where one ends |
| `cracked()` in `shaders/ground.gdshader`, `shaders/sparks.gdshader` | cracks round the shard with real depth and no more triangles; sparks as thin curved lines, the way of one spark in 1/22 second. The method and why it looks right: `cracks()` and `strips()` in `storm.gd` |
| `within()` in `main.gd` | which of the two spaces a place belongs to: the island lies at z below `LINE`. Whoever falls off the island is put back where they last stood (`over_the_edge()` in `walker.gd`) |
| `village.gd`, `shaders/building.gdshader` | villages and ruins: four levels that melt into each other, floors of the terraces, what one bumps into. `CARVED` and `cut()`: words cut into a stone, with real depth and no more triangles (view `red_words`) |
| `assets/kirren/` | the font of Kirren, the language of the ruins, the words on the gate, and the word of the ritual. Made by `../kirren/build.py`; the language: `../kirren/README.md` |
| `storm.gd`: `crystal()`, `shaders/god_shard.gdshader`, `assets/shard/` | the God Shard, the same stone as in the forest, with the light of Wrath, and the plates of crust it pushed up. `life`, `drain` and `exit_point` belong to the ritual |
| `figure/figure.gd`, `shaders/figure.gdshaderinc`, `assets/figure/` | **the figure in the black coat:** friends, and the own body. Read once in a thread, then copied. `move()` blends standing, walk, jog, run, jump; the way of the legs may differ from the way of the chest |
| `figure/me.gd` | **the own body:** one sees it only when one looks down (from about 60 degrees), its shadow always. Head and hat only throw their shadow |
| `figure/hands.gd`, `hands.bin` | **the hands before the own eyes:** a pair of its own with its own field of view, made of the figure's bare hand and sleeve on a skeleton measured from that hand. A wrist bends in an arc of 4 cm (`ARC`), at most 55 degrees back. The figure wears the same hands |
| `figure/gestures.gd`, `poses.json`, `hand_rig.json`, `seals.bin` | what two hands do: springs between the open poses, and the series of five seals before the ritual as one stored movement (`SERIES`: which one closes when; the sound hangs on the same seconds). After the seals the hands fight with the light (`_struggle()`: seconds and forces; `ritual_light.gd` and `ritual_sound.gd` have the same moments). One source for the own hands and for the arms of the figure (`arms.gd`) that friends see. There the hands are a little smaller and nearer to the chest than before the own eyes, and the elbows lie behind them, or the wrists would bend like no real wrist |
| `figure/stole.json` | the stole beside a raised left arm: eight poses out of a cloth simulation, mixed by where elbow and wrist are (`arms.gd`, `_drape()`). Its swing in idle, walk, run and jump lies in the movements of `character.glb` |
| `../tools/hands/` | **where hands and movement are made; never edit the four files above by hand.** `signs.py` works out the poses from what is wanted of them, `motion.py` the way between them, `export.py` writes the rest. Change a sign in `signs.py`, run the three one after the other, then the check above |
| `ritual/ritual.gd` | **the ritual:** a word on the wheel like the others (`words/`). The wheel picks `mul`, the hands make five seals anywhere (3.6 s; a stone that is near flares up at each) and wait at `t` = `SEALS`. Then hold the left button at the shard; the right one does nothing. E only shows the own God Shard. The word `mul`, sleep! writes itself between the hands and waits there (`WRITES`, `HELD` in `gestures.gd`). Let go: the palm throws it and it burns itself into the stone (`PUSHES`, `STRIKES`; its flight: `show_word()` in `ritual_light.gd`; the cut: `god_shard.gd` and its shader). There it waits (`STANDS`, at most `STAYS` seconds) for the second click: hold, and the light of the stone comes; afterwards the word stays in the gray stone. At `SEALS`, `HELD` and `STANDS` `t` stands still for as long as the player wants. `t` seconds since the hands began (the light begins at `LIGHT`), `s` how far the own God Shard is outside, `holds` how many shards of light it is made of. These three numbers go over the network, everything else follows from them. Only one player at a time; whoever lets go too early gives the light back. **Kept only while the game runs: there are no saved worlds yet** |
| `ritual/ritual_light.gd`, `ritual_sound.gd`, `pieces.gd`, the shaders there | light and sound of the ritual, closed formulas of the time. While the word waits in the hands or stands in the stone, `t` stands still: then both live on the clock, on one breath, `sin(TAU * .22 * main.time)`. No real lights: the figure gets the light between its hands as `held_at` |
| `words/words.gd`, `wheel.gd`, `cast.gd`, the shaders there | **words the player throws.** The mouse wheel picks one (`LIST`: `mul` absorbs a God Shard, see `ritual/`; the others must be won by absorbing), the hands make its seal, then: hold left, right as well for faster but less straight, let go. The first is `tak`, break! What the hands do is one number, `_cast()` in `figure/gestures.gd`, and goes over the network with the place; where it strikes is the message `WORD`. Sounds: `sound/words/` |
| `flora.gd`, `shaders/wrath_*.gdshader*` | the two trees and five plants of the red island, everything leans away from the shard. Two of the plants are magical: **stonebearer** (carries small God Shards as fruit; along the way and round the heart) and **heartcup** (light climbs through its veins; near rock). `wrath_magic.gdshader` makes their light, `magic_pool.gdshader` lays it on the ground, `magic.gdshaderinc` lets all of them flare up just before a strike. No real lights. Roots and cushions follow every slope in the shader (`roots`, `drape`), and the wind does not move roots. `recolor` on the leaves is prepared for the time when the biome burns back |
| `shaders/lamps.gdshaderinc`, `flame.gdshader` | the fires of the villages: a formula on walls and ground, no real lights |
| `quality.gd` | **Low, Medium, High.** The rule stands at its top: every setting draws every pixel with the same light, colors and surfaces; only number and fineness of things differ |
| `menu.gd` | loading picture, menu, what the player has chosen (`user://settings.json`, for each graphics chip by itself) |
| `sounds.gd`, `sound/` | (bus "World" inside "Sounds": the ritual turns it down, `_hush()` in `ritual.gd`) wind, steps, echo; birds and grasshoppers by day, crickets at night. Sources: `CREDITS.md` |
| `storm_wind.gd`, `sound/storm_*.wav` | **the sound of the turning storm** over the red land: the whole wheel from afar, the arm of cloud that passes overhead (asked with the formula of the sky, so it is heard where it is seen), the roar that circles in the shaft over the shard. `mix` holds the loudness by distance to the heart. A bus of its own, "Storm", plays into "World", so the ritual turns it down like the rest; in the highland nothing of it runs. Files: `../tools/storm_wind.py` |
| `music.gd`, `sound/menu.ogg` | **the music** of the loading picture and the main menu. It sinks when one walks into the world and comes back in the main menu; its own slider in the settings. The notes and how it is played: `../tools/menu_music.py`; if the form changes, `LOOP` changes too |
| `net/session.gd` | **playing together:** the host passes on places, chat and voices; same network and invite code at the same time; public worlds. Raise `PROTOCOL` with every change of the messages |
| `net/invite.gd` | invite codes over the internet (WebRTC). The service: `../services/signaling/` |
| `net/voice.gd`, `net/friends.gd`, `net/panel.gd` | voices nearby; the others with name and microphone sign, their movements and rituals; chat and microphone |
| `net/players.gd`, `shaders/vista.gdshader` | **the list of players** (Tab): a small view of the land one stands in, with the sun or moon of this hour, all a formula; below it voice, name, place, distance and direction, shards of light and connection of each player. Up to 64 in one, two or four columns |
| `../tools/galaxy.py` | makes the galaxy of the night sky out of NASA's star map |
| `../land/ground.py` | the shape of the land: hills, table mountains, pond, path; what grows where |
| `../land/cliffs.py` | the table mountains: rock walls in broken blocks, with grass over the rim |
| `../land/red/` | the scripts of the red land |
| `../land/red/sculpt.py`, `range.py`, `sculpt.c` | the island and the outside range, cut out of solid stone |
| `../land/mesh.py`, `mesh.c` | cuts the ground into pieces with levels by error |
| `../land/places.py` | stones (the first ones by hand), tree, heather, juniper, flowers |
| `../land/heather.py`, `juniper.py` | draw the sprigs and build the bushes |
| `../land/crown.py` | the crown of the tree for Low and Medium: three small leaves for each large one |
| `shaders/sow.glsl` | **the meadow**: every frame the graphics card finds the tiles in view and sows the blades in them, 230,000, 0.12 ms. Nothing is stored, so it works on any land that has a height map |
| `shaders/beat.gdshaderinc` | one clock for cracks and sparks: a crack glows up before sparks leave it |
| `shaders/air.gdshaderinc` | the blue of the distance and the sky, one source for everything |
| `data/` | `data/highland/` (everything outside), `data/red/` (the island) and what both share. Made by the scripts in `../land/`, not in Git |

**The storm over the red land** (`swirl()` and `sea()` in `shaders/sky.gdshader`): one wheel round the heart, to the horizon. Its clouds are laid out in turns and in the logarithm of the distance, so that every spiral is a straight line there and turning is only a shift: it never winds up. `roof()` is its height (sunken round the heart, with a shaft going up in the middle; `deck()` in `storm.gd` holds the same numbers, for the top of the lightning), `bellies()` its relief, the third and fourth number of `along()` how fast it turns and is sucked in.

**Wind:** a wide gust (about 75 m, every 10 to 25 s) carries small waves of 3 to 5 m. `front()` and `gust()` in the shaders and `front_at`, `gust_at` in `main.gd` are the same numbers; grass, leaves and sound follow them.

**Day and night:** the sun rises in the east (right of the first view) and sets in the west; the full moon takes the same way half a round later. Hold T: 40 times faster. `--sun 176` holds the sun at that angle (0 rises, 90 highest, 180 sets, 270 deepest night), a view `start@176` does so for one picture, `--tour DIR --fast 400` lets a whole day pass. Which hill hides the sun at which angle is worked out with the land (`rising` in `ground.py`), so long shadows of hills cost nothing.

**Which chip, which setting:** on a laptop with two chips `play.py` asks for the NVIDIA card; everywhere else the engine takes the strongest one. A graphics card starts on High, a chip inside the processor on Low; the player can change it. Tested only on one laptop with Linux, not with AMD and not on Windows.

| 1920 x 1080, milliseconds a picture, ten to four places | Low | Medium | High |
|---|---|---|---|
| RTX 4050 Laptop (limit 6.9). High: measured along the whole way on 2026-12-26; Low and Medium before the regions were joined | 2.7 to 3.6 | 3.1 to 4.1 | 4.1 to 5.3 |
| Intel chip of this laptop (below the limit, nobody tunes for it) | 46 to 62 | not measured | not measured |
