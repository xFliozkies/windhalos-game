# How it hangs together

| File in `game/skills/` | Does |
|---|---|
| `catalog.gd` | all definitions and numbers |
| `execution.gd` | the timeline of one caster: ritual, windup, charge, beats, cooldowns, one hit for each target and window |
| `judge.gd` | the rules. Runs only at the host, or for whoever plays alone |
| `skills.gd` | keys, aiming, the shard on the wheel, burrowing and floating, what a blow does to this player, messages |
| `show.gd` | everything one sees and hears, made only from what the judge has told |
| `rite.gd` | the circle of a ritual round the feet, with the words of Kirren that light up |
| `zone.gd` | a piece of desert for a while: ground, storm, wall of sand, whirlwinds |
| `form.gd` | the plates of the armor and the sand form of Dominion (a stand-in) |
| `arena.gd` | the arena of Dominion: floor, hourglass, walls and light; holds this player while it opens, takes them in, brings them back |
| `clones.gd` | the figures of sand in a Sandstorm, as every computer shows them |
| `hud.gd` | the bar at the bottom right and the list |
| `assets.gd`, `solids.gd` | what is loaded, and the shapes made by code, on another thread |
| `effects.gd` | hands out these shapes and takes them back: `solid()` stands or flies, `project()` lies on the land |
| `test.gd`, `preview.gd`, `play_test.gd`, `net_test.gd` | see TESTING.md |

A cast has four stages (`RITE`, `READY`, `CASTING`, `ACTIVE` in `judge.gd`). In the ritual nothing happens yet, and then the skill waits for the left button: only at that click the host takes origin and goal anew, checks them, and starts the cooldown. Broken off, it costs nothing.

**The arenas are spaces of their own** (`main.gd`: `ARENA_LINE`, `ARENAS`, `arena_at()`): z above 14336, eight places beside each other in x, space 4 to 11. Whatever asks whether two things are in the same space (`space_at()`) keeps them apart from each other and from the world, so nobody sees, hears or strikes from one into another. The host gives out the place and says who is in it, when it stands and when it closes; each computer moves only its own player and remembers where they stood. In there `arena.lights()` puts its own light over that of the day in each picture; the next word of `day.gd` takes it away again. The maps of the land stay laid while one is in there (`enter_space()`): to hand them over cost a picture of 60 ms.

Input asks the judge, the judge decides and tells, `show.gd` draws. Whoever is struck takes the harm away on their own computer (`life/life.gd`, after Guard, Ward and armor) and answers how much it was. Only that answer gives a stack.

Hooks elsewhere: `walker.gd` (speed, burrowing, floating, shaking), `life.gd` (armor), `words.gd` (the God Shard of Memory `malo kir` in `LIST`; the wheel rests while a skill holds the hands), `figure/gestures.gd` (hands; `_rite()` plays the seals), `net/friends.gd` (hands and names of others), `words.struck` in `words.gd` (a word breaks a figure of sand), `sounds.gd` (closed in an arena), `menu.gd` (setting Flashes), `dev/parts.gd` (the partner feels skills).
