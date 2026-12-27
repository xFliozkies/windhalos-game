# Materials
**Its other half is [`CRAFTING.md`](CRAFTING.md): how a thing is made, where, and what a model needs so that hands can make it. Read both before making anything.**

**The rule** (director, 2026-12-26): players build this world. Everything people made, a cup as well as a house, must be reproducible: it says what it is made of, and each material comes from somewhere in the land.

`uv run play.py materials` checks this. So do the hook before every commit, `play.py check`, and GitHub before anything comes into `main`. It also lists what the land still lacks.

| File | Holds |
|---|---|
| `materials.json` | `nature`: what grows and lies in the land, and where. `materials`: each with its unit, and either `take` (from nature) or `made_of` + `gives`. `by`: which work it needs (hand, axe, saw, knife ...). `at`: at which place. `tools` and `places` are made things too |
| `crafting.json` | at which place and by which work each thing is made, and what every player knows from the start: `CRAFTING.md` |
| `assets.json` | every file in `../assets` and every model: `made`, `nature`, `wonder` (of the God: nobody can make it), `body`, `plan`, `picture`, `text`. The first line that fits counts |

## A new thing that people made
1. Say what it is made of, in units of `materials.json`: `"made_of": {"oak board": 4, "oak peg": 6}`. Count what a builder would need, dyes and glaze too. No parts such as "bucket" or "hinge": name what they are made of.
2. One thing: a line in `assets.json` with `made_of`. A whole set: a line with `"pieces": "assets/SET/pieces.json"`, and `made_of` in each piece.
3. A set that is still in the workshop: `uv run play.py materials PATH/pieces.json`.

Then say where and how it is made: `"craft": {"at": ..., "work": [...]}`, see `CRAFTING.md`.

## A new material
Only if none on the list fits: "oak post" is an `oak beam`. The words under `also` are not valid names; the check uses them to say the right one. Then add one line, with its unit and its source. If the plant, animal or rock has no model yet, add it under `nature` with `"asset": "missing"`. When the model comes, put its path there, or `FILE.json: PIECE`; the check looks whether it exists.

The check walks the whole chain: with bare hands one breaks branches, lifts stones and pulls hemp; from these comes the stone axe, then wood, charcoal, iron, a saw, boards. A material that nobody could ever reach is a fault.

## What is not settled
- **All amounts, units and steps are first proposals.** They become right when one can craft. The names and the sources are what others build on.
- `made_of` is about the thing, not its picture: which picture or color a surface has stands in the model.
- The check cannot know whether a `made_of` is true. Look at the model.
- Things that only a script builds in the game, without a file, are not found by the check. Give them a list of pieces, as the town has.
