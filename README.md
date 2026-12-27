# Windhalos
A game about exploring endless highlands shaped by the shards of a broken God. So far it is one world with three regions: the open highland with a far view, the red land, where a storm stands over a God Shard on a mountain in the clouds, and a desert of dunes with an oasis and two villages. One walks from each to the others.

## Just play, on Windows
Nothing has to be installed.
1. Download **Windhalos-Windows.zip** from the [newest release](https://github.com/xFliozkies/windhalos-game/releases/latest) (about 1 GB).
2. Right-click the zip, **Extract All**.
3. Double-click **Windhalos.exe**, then **Play**. If Windows says it protected your PC: **More info**, then **Run anyway**, because the game is not signed.

When there is something new, the first window offers it. **Update** fetches only what has changed; **Play** plays what you have. Version 0.3.0 and older cannot do this yet: download the zip once more. `uv run play.py package` makes the zip.

## Set up from the source, on Linux or Windows
You need a 64-bit computer with an Intel or AMD processor, a graphics chip with Vulkan, about 3 GB of free disk space, and the internet for the first start.

The first start downloads the engine (Godot 4.8) and the finished land, together about 900 MB. After that the game starts in a few seconds. Without the download, or when you change the land yourself, your computer builds it, which takes about ten minutes.

### Linux (Mint, Ubuntu, Debian)
1. Open a terminal (Ctrl+Alt+T).
2. Install Git and uv. uv brings everything else the setup needs:
   ```bash
   sudo apt install git curl
   curl -LsSf https://astral.sh/uv/install.sh | sh
   ```
3. Close the terminal and open a new one, so that it finds uv.
4. Get the game, go into its folder and play:
   ```bash
   git clone https://github.com/xFliozkies/windhalos-game.git windhalos
   cd windhalos
   uv run play.py
   ```

### Windows 10 and 11
1. Get the project: with [GitHub Desktop](https://desktop.github.com) (**File, Clone repository**; best if you want to work on the game), or on its GitHub page with **Code, Download ZIP** (then right-click the zip, **Extract All**).
2. Open the folder and double-click **play.bat**. It brings everything else itself, into this folder. If Windows warns: **More info**, then **Run anyway**.

In a terminal, `play.bat` stands for `uv run play.py`, for example `play.bat check`.

### Next time
In the `windhalos` folder:

| Command | Does |
|---|---|
| `uv run play.py` (Windows: double-click `play.bat`) | play |
| `git pull`, then `uv run play.py` | get the newest version and play. If the land has changed, only the changed files are downloaded |
| `uv run play.py setup` | set everything up without starting the game |

## Keys
| Key | Does |
|---|---|
| W A S D, mouse | walk, look |
| Shift, Space | run, jump |
| T, held | time runs 40 times faster. A whole day and night takes 40 minutes, with T one minute |
| E, held | at the God Shard in the red land: the ritual |
| Enter | chat, while others are here |
| V | your microphone on or off. It is off until you turn it on |
| Tab, held | who is here, and their ping |
| Esc | menu: graphics, sound, leave the game |
| F3 | FPS, and below it the graphics chip, the size of the picture, the graphics setting and the place where you stand. Send this line along when you report a fault |

At launch the game takes the strongest graphics chip and keeps it until you close it. Low, Medium and High only change how much is drawn.

## The way to the desert
Turn round at the start and follow the trail to the west, about 120 m, to the stone arch full of dust. Walk through it. A second arch in the desert leads back.

## The way to the red land
At the start, turn round: a second path leaves the old one behind you and goes east over the hills. After about a kilometre the meadow turns red and the storm begins. Follow the path along the mountains, through the crack, through the fog, and up to the shard. At a run it takes about eleven minutes. `uv run play.py --at shard` begins beside the shard.

## Play together
In the main menu, write your name, then:

| You want to | Do |
|---|---|
| let friends into your world | **Host a world**, **Friends**. Esc shows the invite code; "Copy the invite code" and send it to them |
| let everybody in | **Host a world**, **Everybody**. Your world stands in the public list under your name |
| go to somebody | **Join a world**: type the code, or choose a world from the lists. |

One player hosts, and the world is open as long as they play. All need the same version of the game. The game sets no limit of players; the internet connection of the host does. Voices carry 40 metres. In a public world everybody nearby hears you when your microphone is on.
The first time, Windows asks whether the game may use the network: allow it, or nobody on your network can join.

## If something goes wrong
| What you see | What helps |
|---|---|
| `uv` or `git` is not found | close the terminal and open a new one |
| The download of the engine is damaged | start again |
| The game does not open, or says something about Vulkan | install the newest driver of your graphics card |
| Something is broken in the land | `uv run play.py land` builds it again |

## Change the world
Nobody changes the real world directly. Make a copy, with a name of small letters:

```bash
uv run play.py world red-canyon
```
(Windows: `play.bat world red-canyon`.) This makes the folder `worlds/red-canyon` with the whole game in it, on its own branch `world/red-canyon`. Play it there with `uv run play.py` or a double-click on its `play.bat`. The real world stays as it is and can be played at any time. This needs a cloned project (GitHub Desktop), not a downloaded ZIP.

- **With Claude Code:** open it in the project folder and say what you want to change. `AGENTS.md` tells it to make the copy and the branch by itself. What can be changed where: `land/README.md`.
- **To show it to somebody:** push the branch. They run `git fetch` and `uv run play.py world red-canyon` with the same name and get your world.
- **To play together in it:** everybody needs the same world. The game says so if somebody has another one.
- **When it is good:** open a pull request on GitHub. It is looked at, checked and then merged into `main`. **From there it goes to all players:** the launcher offers it to them, with the title of your pull request as the news. So write the title for players.
- **To remove a copy:** save it first (commit and push), then `git worktree remove worlds/red-canyon`. The branch stays.

## For work on the game
| Path | Holds |
|---|---|
| `play.py` | setup and start, for both systems. `play.bat` starts it on Windows |
| `game/` | the game, a Godot project. `game/README.md` explains the files and tests |
| `land/` | scripts that build the land, those for the red region in `land/red/`, those for the desert in `land/dune/`, into `game/data/` (not in Git). `land/README.md`: how to change the world |
| `worlds/` | copies of the world, one folder and one branch each (not in Git of `main`) |
| `AGENTS.md` | rules for AI agents; `CLAUDE.md` leads Claude to them |
| `tools/hooks/` | stop commits and pushes that go straight to `main`. `play.py` switches them on |

`main` always works. Every change is made on a branch, checked with `uv run play.py check`, and then merged.
Sources of fonts and sounds: `game/CREDITS.md`.
