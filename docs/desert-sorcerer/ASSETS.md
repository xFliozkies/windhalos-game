# Assets

The pack lies unchanged in `game/assets/skills/desert-sorcerer/`. It is registered in `game/materials/assets.json`; the source stands in `game/CREDITS.md`. A member of the team made it for this game with generators and says that it is their own. License: for Windhalos only, `LICENSE.txt` in that folder. Still to be noted: which generators.

Of its pictures only the icons, the cracks and the two rings are still in use. All other effects have shapes of their own, made by code (VFX.md).

The arena, its hourglass and the figures of sand are conjured by a skill and built by nobody, like the other effects, so they need no `made_of` and no `craft`.

Stand-ins, not final:
- **Sounds:** the pack has none. `SOUNDS` in `assets.gd` names sounds of this game.
- **Hand movements:** built from poses the game already had (`SKILLS` in `figure/gestures.gd`). No clips of their own. The seals of the ritual are the beginnings of the tested series of the words `mul`, `rin rag`, `tak mor` and `rag mulu`.
- **Dominion:** no fitted figure. The cloth is colored by `sanded` in `shaders/figure.gdshaderinc`; hood, cape and eyes are simple shapes that follow the bones.
- **Leviathan:** its own animation is not used; the model has no bones, the shader bends it.
- **Sandstone Armor:** the model of the pack, hung on the bones, not fitted.

The models have flat colors. `sandstone.gdshader` gives them grain and the light of the sky; the engine's own ambient light is zero in this game, so any lit material without `ambient()` is black in the shade.
