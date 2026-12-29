# Playing together

`PROTOCOL` is 126: old and new copies cannot meet. Two messages in `net/session.gd`: `SKILL_ASK` (guest to host) and `SKILL` (host to guests). Their contents are described at the top of `judge.gd`. `session.gd` checks type, length and range of every value and takes at most 60 asks a second from one player.

Since 123: `CAST` carries the stage (ritual, casting, active) as a number, so everybody sees the ritual, and whoever comes late sees it where it stands. A guest asks `HOLDS` when they take the God Shard of Memory into their hand or put it away; the host tells everybody (`HOLDER`) and lets nobody begin who does not hold it.

Since 124: `ARENA` says whose arena stands at which place, its stage (opens, stands, closes), for how long, and everybody in it. A guest answers `OUT` when they cannot come in (they ride, are dead, or came too late) or have left. The host cannot know that somebody rides; it learns it from this answer. Each computer moves its own player there and back, and the figure of somebody else jumps from one place to the other instead of flying across the world. `CLONE` says where a figure of sand runs from and to, and whether it stands.

Since 125: after the ritual a cast has the stage `READY`, and the guest asks `GO` with eyes and goal when they press the left button. The host checks the goal then; if it does not fit it says why, and the skill stays ready.

If the host vanishes, each guest leaves the arena by themselves. If it only falls silent, they do so after 45 s.

Whom a strike of the Leviathan seeks, chance decides at the host alone; the others are told the place.

A guest never says that they have hit somebody. The host knows the place of each guest to within 5 m of what the guest says. A cheating guest could still lie about the health a blow took from them, as with the words.

Who comes late gets a snapshot of what is going on. Who leaves takes their casts, trails and form along; a guest who leaves a world loses what they were there.
