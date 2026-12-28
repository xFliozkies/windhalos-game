# Kirren, the language of the shards
*Kir* is a shard, *ren* a voice. Whoever built the ruins wrote in it. This page is the one source for the language: new words go into the dictionary below, and `uv run kirren/build.py` checks them.

![The signs](signs.svg)

## How it is written
One word is one glyph, and every glyph is a **broken spine**, read from top to bottom:
1. The first consonant grows from the upper half.
2. The vowel sits in the break.
3. The last consonant hangs from the lower half, upside down.
4. An ending hangs below the foot.

A word is consonant, vowel, consonant; either consonant may be missing. That gives 780 possible words.

**Consonants.** The shape tells how a sound is made, the side tells where.

| | lips: left | tongue: right | throat: both sides |
|---|---|---|---|
| blade, cut off | p | t | k |
| bow, hummed | m | n | g |
| horn, breathed | v | s | h |
| branch, flowing | w | l | r |

**Vowels** `a e i o u` are spoken as in Spanish. The same five signs, below the foot, are the whole grammar:

| Ending | Sign | Means | Example |
|---|---|---|---|
| `-a` | cut | done, past | `taka` broke |
| `-e` | shard | many | `kire` shards |
| `-i` | splinters | still to come | `rini` will wake |
| `-o` | ring | of, belonging to | `halo` of the wind |
| `-u` | empty cup | not | `mulu` does not sleep |

A word takes at most two endings: `kireo`, of the shards.

- **On stone** words stand below each other or side by side. A double bar ends a sentence.
- **The name of the God** is the only unbroken spine. It has no break, so it has no vowel, and nobody can say it: people leave a silence. In the font it is `*`.

## Sentences
- Who, does, what: `kir mal sil`, the shard remembers the light.
- A word with `-o` stands before what it belongs to: `halo ren`, the voice of the wind.
- Without a "who" it is a command: `kap kire`, take the shards.
- `ha` asks: `ha rini`, who will wake?

| Kirren | Word for word | Means |
|---|---|---|
| `rag mulu` | wrath sleep-not | Wrath does not sleep. **Carved into the gate on the red island**; the player answers blows with it (`game/words/ward.gd`) |
| `mul` | sleep | Sleep! A command. **The hands push it into the shard of Wrath** at the end of their seals (`SPOKEN` in `build.py`), and it stays cut into the stone |
| `tak` | break | Break! **The player throws it** (`game/words/`) |
| `hom` | void, keep | **Engraved on the back of everybody's right hand** (`game/hom/`). Whoever carries it needs no seals to store a thing in the void |
| `take` | break-many | Break, all of you! **The player sweeps five small ones out at once** (`game/words/many.gd`) |
| `taki` | break-to-come | It will break. **The player hides it in the ground, and it breaks under the feet of others** (`game/words/later.gd`) |
| `taku` | break-not | Do not break! **The player holds it before them like a shield**; let go, the "not" falls off, and it flies back as `tak` (`game/words/guard.gd`) |
| `gar` | burn | Burn! **The player draws a wall of fire over the land with it** (`game/words/fire.gd`) |
| `ren` | speak | Speak! **The player shouts it, and the voice throws back everybody round them** (`game/words/voice.gd`) |
| `rin rag` | wake wrath | Wake, Wrath! **The player calls a storm with it** (`game/words/wake.gd`): "rin" flies into the sky, "rag" stands in the clouds |
| `tak mor` | break land | Break the land! **The player tears the ground open with it** (`game/words/rift.gd`): "tak" goes into the ground, "mor" runs along it |
| `malo kir` | remember-of shard | The shard of memory. **The player turns the wheel to it, and as long as it is in their hand the desert answers** (`game/skills/`): every one of its skills is spoken in Kirren first, word after word |
| `* taka. hale mal.` | (silence) break-done. wind-many remember | God broke. The winds remember. |
| `gulo los rini` | dusk-of ring wake-to-come | The ring of dusk will wake. |
| `ta lir halo ren` | you hear wind-of voice | You hear the voice of the wind. |
| `vem ko tao wan` | walk toward you-of home | Walk toward your home. |
| `nae turi` | I-many return-to-come | We will return. |
| `hal los` | wind ring | Windhalos |
| `ven tur` | sky return | The sky comes back. People said it when the dragon crossed over them, until it was his name: **Ven Tur** (`game/dragon/`) |

## Numbers
Counting goes by nine, like the aspects. On an unbroken spine with a foot, a bar on the left is worth 1 and a bar on the right 3. Nine is written `10`, ten `11`, eighteen `20`. The font knows `0` to `8`.

## The font
`game/assets/kirren/Kirren.ttf`, made for this game. Type Kirren in Latin letters with spaces between the words; the font puts each word together by itself. Capital letters look the same. `.` is the double bar, `*` the God. Letters that Kirren does not have (b c d f j q x y z) are missing on purpose.

In Godot, load it like the other fonts (`load_dynamic_font`, see `menu.gd`). Words with endings reach below the line: leave room there.

## To carve something else
The words on the gate are a picture of distances, `game/assets/kirren/gate.png`, cut into the stone by `cut()` in `game/shaders/building.gdshader`. Another text on the same gate: change `CARVED` in `build.py` and run it. Another stone: `village.gd` says which piece carries the picture and where (`CARVED`). The land does not have to be built again.

## Dictionary
Only words without endings. One meaning may be a thing and a deed at once: `vem` is the path and to walk.

| Kirren | Means |
|---|---|
| `lev` | Vitality; life |
| `nel` | Benevolence; kind |
| `gor` | Fortitude; stone |
| `kel` | Wisdom; to know |
| `rag` | Wrath |
| `wor` | Providence; to give |
| `tol` | Sovereignty; to rule |
| `ves` | Transcendence; to rise |
| `nim` | Creation; to make |
| `kir` | shard |
| `ren` | voice, to speak |
| `tak` | to break |
| `mal` | to remember |
| `hom` | the void; to keep in it |
| `sil` | light |
| `hal` | wind |
| `los` | ring |
| `vem` | path, to walk |
| `mor` | land |
| `ven` | sky |
| `nul` | moon |
| `pir` | star |
| `gul` | dusk |
| `wel` | water |
| `gar` | fire, to burn |
| `tem` | tree |
| `tam` | person |
| `pan` | hand |
| `sen` | eye, to see |
| `lir` | to hear |
| `kap` | to take |
| `rin` | to wake |
| `mul` | to sleep |
| `tur` | to return |
| `hos` | death, to die |
| `wan` | home |
| `na` | I |
| `ta` | you |
| `sa` | he, she, it, they |
| `mi` | in |
| `ko` | toward |
| `ha` | who? what? |
