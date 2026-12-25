import assert from "node:assert/strict";
import test from "node:test";
import worker, { Room } from "./worker.mjs";

// The whole service in memory: every name gets its own Room, as at Cloudflare.
function service() {
  const rooms = new Map();
  const open = name => {
    if (!rooms.has(name)) {
      const values = new Map();
      const storage = {
        get: async key => structuredClone(values.get(key)),
        put: async (key, value) => { for (const [k, v] of typeof key === "string" ? [[key, value]] : Object.entries(key)) values.set(k, structuredClone(v)); },
        delete: async key => values.delete(key), deleteAll: async () => values.clear(), setAlarm: async () => {}, deleteAlarm: async () => {},
      };
      rooms.set(name, new Room({ storage, blockConcurrencyWhile: run => run() }));
    }
    return { fetch: (url, init) => rooms.get(name).fetch(new Request(url, init)) };
  };
  return async (path, body) => {
    const answer = await worker.fetch(new Request("https://x" + path, { method: "POST", body: JSON.stringify(body) }), { ROOMS: { getByName: open } });
    return [answer.status, await answer.json()];
  };
}

test("a host lists a world, others find it, strangers cannot change it", async () => {
  const call = service();
  const [, room] = await call("/v2/rooms", { protocol: 101 });
  const world = { code: room.code, token: room.token, name: "Mara\u202e\n", players: 3, protocol: 101 };
  assert.equal((await call("/v2/worlds/announce", { ...world, token: "wrong" }))[0], 403);
  assert.equal((await call("/v2/worlds/announce", { ...world, code: "000000000000" }))[0], 403);
  assert.equal((await call("/v2/worlds/announce", world))[0], 200);
  assert.deepEqual((await call("/v2/worlds/list", { protocol: 101 }))[1], { worlds: [{ code: room.code, name: "Mara", players: 3 }] });
  assert.deepEqual((await call("/v2/worlds/list", { protocol: 102 }))[1], { worlds: [] });
  assert.equal((await call("/v2/worlds/withdraw", { ...world, token: "wrong" }))[0], 403);
  assert.equal((await call("/v2/worlds/withdraw", world))[0], 200);
  assert.deepEqual((await call("/v2/worlds/list", { protocol: 101 }))[1], { worlds: [] });
  assert.equal((await call("/v2/worlds/list", []))[0], 400);
});

test("a world whose host fell silent leaves the list", async () => {
  const { handleWorlds } = await import("./worlds.mjs");
  const values = new Map(); const storage = { get: async k => values.get(k), put: async (k, v) => values.set(k, v) };
  await handleWorlds(storage, { action: "worlds-announce", code: "A", protocol: 1 }, 0);
  const at = async now => (await (await handleWorlds(storage, { action: "worlds-list", protocol: 1 }, now)).json()).worlds.length;
  assert.equal(await at(70000), 1); assert.equal(await at(76000), 0);
});
