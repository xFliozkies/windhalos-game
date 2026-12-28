# Testing

DIR must exist. GODOT is the engine in `.local/`.

| Command | Tests |
|---|---|
| `GODOT --headless --path game --script res://skills/test.gd` | the rules, without the game |
| `GODOT --headless --path game --script res://skills/preview.gd` | loading and effects; without `--headless` and with `-- DIR` also pictures |
| `uv run play.py friends` | messages, also broken ones |
| `uv run play.py --skills DIR --part keys` | real keys and mouse, the bar, the list |
| `... --part hits` and `--part hurt` | every skill strikes; what they do to this player |
| `... --part looks` and `--part theirs` | pictures. `--only 5,14`, `--at-dune 1`, `--night 1`, `--quality low` |
| `... --part cost` | milliseconds and what is left behind. Run it alone |
| `... --as host` and `... --as guest`, started together | two copies on one computer. Their lines "SKILLS circle" must be the same |

More than two games at once on one computer load so slowly that the tests run out of time.
