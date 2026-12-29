# Testing

DIR must exist. GODOT is the engine in `.local/`.

| Command | Tests |
|---|---|
| `GODOT --headless --path game --script res://skills/test.gd` | the rules, without the game |
| `GODOT --headless --path game --script res://skills/preview.gd` | loading and effects; without `--headless` and with `-- DIR` also pictures |
| `uv run play.py friends` | messages, also broken ones |
| `uv run play.py --skills DIR --part keys` | real keys and mouse, the shard on the wheel, rituals and how they break off, the bar, the list |
| `... --part once` | clicks and keys again and again: nothing before the ritual is over, then one cast |
| `... --part hangs` | how long Dust Devil holds whom |
| `... --part dome` and `--part domes` | a whole Dominion with the partner, with pictures; its other ends |
| `... --part clones` | the figures of a Sandstorm |
| `... --part dive`, `--part sky`, `--part hand` | pictures: the Leviathan from the side, Judgment from far away, the shard over the palm |
| `... --part hits` and `--part hurt` | every skill strikes; what they do to this player |
| `... --part looks` and `--part theirs` | pictures. `--only 5,14`, `--at-dune 1`, `--night 1`, `--quality low` |
| `... --part cost` | milliseconds, when the slow pictures came, and what is left behind. Run it alone. `--only 14`, `--only 15,16` and `--only 1` (in the storm of another) measure a part |
| `... --as host --part blows` and `... --as guest --part blows`, started together; then both with `--part dome`, then both with `--part far` | two copies on one computer. Their lines "SKILLS circle" must be the same |

One game reserves about 8.7 GB, on Low too. Without a window it takes about 4.5 GB: put `--headless` before the `--` of the engine (`GODOT --headless --path game -- --skills DIR --part hits`). All parts but the pictures and `cost` work so, host and guest too. One error of `grass.gd` at the start belongs to it.

More than two games at once on one computer load so slowly that the tests run out of time.
