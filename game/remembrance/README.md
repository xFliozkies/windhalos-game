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
| `desert.gd` | the part in the desert: survey stone, tablet, and the stair under the seal. Its top explains how one gets below a land that has no hole |
| `sanctuary.gd` | the part below: so far only the vestibule |
| `hud.gd` | the prompt, the lines for sounds and voices, the page of a thing one reads |
| `journal.gd` | the journal, key J |
| `test_base.gd` | the test of all this, and the tour with pictures |

- **To add a place:** put its things into `plan()` of its part, one small job each, and an entry into `offers` for what one can use. Nothing in `../main.gd` has to change.
- **The sanctuary is the fourth space** (`SANCTUARY`, `VAULT_LINE` in `../main.gd`): floor at 0, no sky, no wind, no land. `main.space_at()` says 3 there. Its own light stands in `CLOSED` of `../day.gd`; the hour outside goes on. Arrays of the other spaces have no fourth entry.
- **Who sees whom:** `main.meets()`. In the sanctuary only those of the own run.
- **Settings:** `main.menu.wants("subtitles" | "calm" | "large")`; parts ask `quest.calm()` before anything sways or flashes.
- **Trying:** `--quest STAGE` (idle, tablet, veyrath, dunes, oasis, seal, hall, echo, trial, guardian, kingdom). Tests and `--quest` never touch `user://remembrance.json`.
