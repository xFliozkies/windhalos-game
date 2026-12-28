# Testing

DIR must exist. GODOT is the engine in `.local/`.

| Command | Tests |
|---|---|
| `GODOT --headless --path game --script res://skills/test.gd` | the rules, without the game |
| `GODOT --headless --path game --script res://skills/preview.gd` | loading and effects; without `--headless` and with `-- DIR` also pictures |
| `uv run play.py friends` | messages, also broken ones |
| `uv run play.py --skills DIR --part keys` | real keys and mouse, the shard on the wheel, rituals and how they break off, the bar, the list |
| `... --part hits` and `--part hurt` | every skill strikes; what they do to this player |
| `... --part looks` and `--part theirs` | pictures. `--only 5,14`, `--at-dune 1`, `--night 1`, `--quality low` |
| `... --part cost` | milliseconds, when the slow pictures came, and what is left behind. Run it alone. `--only 14`, `--only 15,16` and `--only 1` (in the storm of another) measure a part |
| `... --as host` and `... --as guest`, started together | two copies on one computer. Their lines "SKILLS circle" must be the same |

One game reserves about 8.7 GB, on Low too: host and guest together need about 18 GB of free commit, more than a computer with 16 GB may have. Without a window the game does not get past its loading picture.

More than two games at once on one computer load so slowly that the tests run out of time.
