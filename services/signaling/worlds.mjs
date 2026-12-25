// The list of public worlds. One object keeps it in its storage; an entry lives 75 seconds and is renewed by the host every 30.
import { reply } from "./room.mjs";

const lifeMs = 75 * 1000;
const most = 200;

export function cleanName(value) {
  if (typeof value !== "string") return "Traveler";
  const name = [...value.normalize("NFC").replace(/[\p{C}\p{Zl}\p{Zp}]/gu, "")].slice(0, 20).join("").trim();
  return name || "Traveler";
}

export async function handleWorlds(storage, input, now = Date.now()) {
  const saved = (await storage.get("worlds")) ?? [];
  const worlds = saved.filter(world => world.expires > now);
  if (input.action === "worlds-list") {
    const list = worlds.filter(world => world.protocol === input.protocol)
      .sort((a, b) => b.players - a.players).slice(0, 50)
      .map(({ code, name, players }) => ({ code, name, players }));
    return reply({ worlds: list });
  }
  const rest = worlds.filter(world => world.code !== input.code);
  if (input.action === "worlds-announce") {
    if (rest.length >= most) return reply({ error: "The public list is full" }, 409);
    const players = Number.isInteger(input.players) ? Math.min(Math.max(input.players, 1), 9999) : 1;
    rest.push({ code: input.code, name: cleanName(input.name), players, protocol: input.protocol, expires: now + lifeMs });
  } else if (input.action !== "worlds-withdraw") return reply({ error: "Unknown operation" }, 404);
  await storage.put("worlds", rest);
  return reply({});
}
