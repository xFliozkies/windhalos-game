# The 17 skills

The numbers come from `game/skills/catalog.gd` and are for playtesting. Harm is for each blow; 100 is full health. Under Dominion every normal skill also deals 1.15 times the harm and rests 0.8 times as long.

| No. | Skill | Kirren | What it does | Cooldown s | Reach m | Radius m | Harm | Under Dominion |
|---|---|---|---|---|---|---|---|---|
| 1 | Sandstorm | rin hal | Obscure enemy vision. | 18 | 0 | 10 | 0 | - |
| 2 | Shifting Sands | tur mi hal | Leave a decoy and move faster. | 14 | 0 | 0 | 0 | - |
| 3 | Dust Devil | nim halo los | Launch a moving whirlwind. | 12 | 32 | 2 | 4 | - |
| 4 | Boulder Hurl | ves gor | Charge and throw a boulder. | 8 | 40 | 1 | 20 | splash of 3 m where it lands |
| 5 | Sand Spikes | ves kire | Warn, then erupt once. | 10 | 30 | 3 | 18 | half as wide again |
| 6 | Stone Barrage | wor gore | Fire five stones in sequence. | 10 | 40 | 0.3 | 6 | seven stones |
| 7 | Quicksand | kap mi mor | Slow enemies inside the pool. | 16 | 30 | 4 | 0 | - |
| 8 | Sandstone Armor | nim goro pan | Reduce damage until the shell breaks. | 22 | 0 | 0 | 0 | - |
| 9 | Burrowing Strike | tur mi mor | Burrow and strike on emergence. | 15 | 15 | 3 | 20 | - |
| 10 | Fissure | tak mor | Advance a fracture along the ground. | 12 | 32 | 2 | 16 | branches to both sides between 10 and 24 m |
| 11 | Scorching Sands | gar mor | Burn enemies on heated sand. | 14 | 30 | 4 | 4 | - |
| 12 | Sand Lance | nim kir | Pierce distinct enemies. | 7 | 42 | 0.2 | 16 | burning trail for 3 s |
| 13 | Rockfall | gore tur | Drop three boulders. | 18 | 36 | 3 | 14 | four rocks |
| 14 | Call of the Leviathan | rin moro rag | Warn and erupt four times. | 120 | 42 | 6.5 | 25 | - |
| 15 | Judgment of the Sun | wor veno sil | Summon, mark and guide a beam. | 100 | 42 | 2 | 5 | - |
| 16 | Dominion of the Sands | tol moro hale | Enhance normal skills. | 110 | 0 | 0 | 0 | - |
| 17 | Desert Resonance | kire mal | Empower a normal skill after five stacks. | 0 | 0 | 0 | 0 | - |

Controls: **1 to 4** normal skills, **R** the ultimate, the same key again or the **left button** casts, the **right button** leaves the aim. Boulder Hurl: hold left to charge, let go to throw. **K** opens the list; four normal skills and one ultimate can be carried.

Like the words, skills need at least one absorbed God Shard. To try them: `uv run play.py --shards 1`, then F1 for the made-up partner. A skill is chosen by its number, never by its phrase: Fissure and the word Rift are both `tak mor`.

Desert Resonance: each cast that takes health gives one stack; five make the next damaging cast 1.10 times as strong.
