# Playing together

`PROTOCOL` is 122: old and new copies cannot meet. Two new messages in `net/session.gd`: `SKILL_ASK` (guest to host) and `SKILL` (host to guests). Their contents are described at the top of `judge.gd`. `session.gd` checks type, length and range of every value and takes at most 60 asks a second from one player.

A guest never says that they have hit somebody. The host knows the place of each guest to within 5 m of what the guest says. A cheating guest could still lie about the health a blow took from them, as with the words.

Who comes late gets a snapshot of what is going on. Who leaves takes their casts, trails and form along; a guest who leaves a world loses what they were there.
