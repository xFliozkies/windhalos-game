# How it hangs together

| File in `game/skills/` | Does |
|---|---|
| `catalog.gd` | all definitions and numbers |
| `execution.gd` | the timeline of one caster: windup, charge, beats, cooldowns, one hit for each target and window |
| `judge.gd` | the rules. Runs only at the host, or for whoever plays alone |
| `skills.gd` | keys, aiming, what a blow does to this player, messages |
| `show.gd` | everything one sees and hears, made only from what the judge has told |
| `form.gd` | the plates of the armor and the sand form of Dominion (a stand-in) |
| `hud.gd` | the bar at the bottom right and the list |
| `assets.gd`, `effects.gd` | loading on another thread, sprites that are used again, marks on the ground |
| `test.gd`, `preview.gd`, `play_test.gd`, `net_test.gd` | see TESTING.md |

Input asks the judge, the judge decides and tells, `show.gd` draws. Whoever is struck takes the harm away on their own computer (`life/life.gd`, after Guard, Ward and armor) and answers how much it was. Only that answer gives a stack.

Hooks elsewhere: `walker.gd` (speed, burrowing, shaking), `life.gd` (armor), `words.gd` (the wheel rests while a skill holds the hands), `figure/gestures.gd` (hands), `net/friends.gd` (hands and names of others), `menu.gd` (setting Flashes), `dev/parts.gd` (the partner feels skills).
