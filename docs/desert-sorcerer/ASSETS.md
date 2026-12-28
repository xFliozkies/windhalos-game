# Assets

The pack lies unchanged in `game/assets/skills/desert-sorcerer/`. It is registered in `game/materials/assets.json`; the source stands in `game/CREDITS.md`. **The license and the right to pass it on are not known.**

Stand-ins, not final:
- **Sounds:** the pack has none. `SOUNDS` in `assets.gd` names sounds of this game.
- **Hand movements:** built from poses the game already had (`SKILLS` in `figure/gestures.gd`). No clips of their own.
- **Dominion:** no fitted figure. The cloth is colored by `sanded` in `shaders/figure.gdshaderinc`; hood, cape and eyes are simple shapes that follow the bones.
- **Sandstone Armor:** the model of the pack, hung on the bones, not fitted.

The models have flat colors. `sandstone.gdshader` gives them grain and the light of the sky; the engine's own ambient light is zero in this game, so any lit material without `ambient()` is black in the shade.
