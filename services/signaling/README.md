# The invite service
A small Cloudflare Worker. It gives a world its invite code, lets host and friend find each other, and keeps the list of public worlds. The game itself then runs directly between the players.

| Command, in this folder | Does |
|---|---|
| `node --test` | the tests |
| `npx wrangler deploy` | puts the present version online. Needs the login of the owner |

`room-v1.mjs` serves old builds. What is stored: rooms for 15 minutes after the last sign of life of the host, list entries for 75 seconds, a counter for each hashed address.
