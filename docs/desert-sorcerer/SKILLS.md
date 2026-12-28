# The 17 skills

The numbers come from `game/skills/catalog.gd` and are for playtesting. Harm is for each blow; 100 is full health. Under Dominion every normal skill also deals 1.15 times the harm and rests 0.8 times as long.

| No. | Skill | Kirren | What it does | Ritual s | Cooldown s | Reach m | Radius m | Harm | Under Dominion |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Sandstorm | rin hal | A small desert with a storm round the caster. Enemies in it see badly. | 1.2 | 18 | 0 | 10 | 0 | - |
| 2 | Shifting Sands | tur mi hal | Leave a decoy and move faster. | 1.7 | 14 | 0 | 0 | 0 | - |
| 3 | Dust Devil | nim halo los | A whirlwind that runs on and throws people up, about 2.5 m. | 1.7 | 12 | 32 | 2 | 4 | - |
| 4 | Boulder Hurl | ves gor | Charge and throw a boulder. | 1.2 | 8 | 40 | 1 | 20 | splash of 3 m where it lands |
| 5 | Sand Spikes | ves kire | Warn, then erupt once. | 1.2 | 10 | 30 | 3 | 18 | half as wide again |
| 6 | Stone Barrage | wor gore | Fire five stones in sequence. | 1.2 | 10 | 40 | 0.3 | 6 | seven stones |
| 7 | Quicksand | kap mi mor | Slow enemies inside the pool. | 1.7 | 16 | 30 | 4 | 0 | - |
| 8 | Sandstone Armor | nim goro pan | Reduce damage until the shell breaks. | 1.7 | 22 | 0 | 0 | 0 | - |
| 9 | Burrowing Strike | tur mi mor | Burrow and strike on emergence. | 1.7 | 15 | 15 | 3 | 20 | - |
| 10 | Fissure | tak mor | Advance a fracture along the ground. | 1.2 | 12 | 32 | 2 | 16 | branches to both sides between 10 and 24 m |
| 11 | Scorching Sands | gar mor | Burn enemies on heated sand. | 1.2 | 14 | 30 | 4 | 4 | - |
| 12 | Sand Lance | nim kir | Pierce distinct enemies. | 1.2 | 7 | 42 | 0.2 | 16 | burning trail for 3 s |
| 13 | Rockfall | gore tur | Drop three boulders. | 1.2 | 18 | 36 | 3 | 14 | four rocks |
| 14 | Call of the Leviathan | rin moro rag | A desert round the caster. Five times it leaps out of the sand at one enemy in there, whom chance picks. | 2.7 | 120 | 26 | 6.5 | 25 | - |
| 15 | Judgment of the Sun | wor veno sil | Rise 5 m into the air and guide a beam of the sun. | 2.7 | 100 | 42 | 2 | 5 | - |
| 16 | Dominion of the Sands | tol moro hale | Become sand: stronger normal skills, and sand wherever one steps (only to be seen). | 2.7 | 110 | 0 | 0 | 0 | - |
| 17 | Desert Resonance | kire mal | Empower a normal skill after five stacks. | - | 0 | 0 | 0 | 0 | - |

**The God Shard of Memory, `malo kir`.** The skills answer only while the mouse wheel stands on it. With anything else in the hands there is no bar, no list and no cast, only a hint. It floats beside whoever holds it, for others too. What already runs goes on when it is put away. It needs one absorbed God Shard, like the words. **Open: there is no place in the world where one finds this shard yet**; for now it is on the wheel as soon as any God Shard has been absorbed.

**The ritual.** No skill is instant. The hands make one seal for each word of its phrase, the shard floats between them, and the words light up one after another in a circle of gold round the feet. 0.5 s for each word and 0.2 s at the end, for an ultimate 0.7 s and 0.6 s. One may walk, but not in the ritual of an ultimate. The goal follows the eyes until the end. The right button, a stun, the menu or death break it off: no effect and no cooldown.

Controls: turn the **wheel** to the shard, **1 to 4** normal skills, **R** the ultimate, the same key again or the **left button** begins the ritual, the **right button** leaves the aim or breaks the ritual off. Boulder Hurl: hold left through the ritual and on to charge, let go to throw; whoever lets go during the ritual throws with the least charge. **K** opens the list; four normal skills and one ultimate can be carried.

**Call of the Leviathan** needs no enemy. The desert has a radius of 26 m and stays where it was called. Each strike is announced 2 s before with a red ring of 6.5 m; with nobody there it takes any place between 8 and 24 m from the middle. It never seeks whoever called it.

**Judgment of the Sun:** the caster rises when the ritual is over and really is up there, so what strikes the ground misses them. A ceiling stops them. Afterwards they sink softly; broken off they fall, but not so fast that it hurts.

**Dust Devil** throws up at 8 m/s. Guard and Ward catch it.

To try them: `uv run play.py --shards 1`, turn the wheel, then F1 for the made-up partner. A skill is chosen by its number, never by its phrase: Fissure and the word Rift are both `tak mor`.

Desert Resonance: each cast that takes health gives one stack; five make the next damaging cast 1.10 times as strong.
