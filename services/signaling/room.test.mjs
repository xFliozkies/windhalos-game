import assert from "node:assert/strict";
import test from "node:test";
import { handleRoom, roomMs } from "./room.mjs";

function fixture() {
  const values = new Map();
  const storage = {
    get: key => structuredClone(values.get(key)),
    put: (key, value) => {
      for (const [name, entry] of typeof key === "string" ? [[key, value]] : Object.entries(key)) {
        values.set(name, structuredClone(entry));
      }
    },
    delete: key => values.delete(key),
  };
  return async (input, now = 100) => {
    const response = await handleRoom(storage, input, now);
    return [response.status, await response.json()];
  };
}

test("guest signals are isolated and a guest cannot impersonate the host", async () => {
  const request = fixture();
  const [, host] = await request({ action: "create", iceServers: [] });
  const [, guest] = await request({ action: "join" });
  assert.notEqual(host.token, guest.token);
  const [, second] = await request({ action: "join" });
  const exchange = { action: "exchange", id: guest.id, from: 0, after: 0 };
  const offer = { kind: "offer", sdp: "offer sdp" };
  const answer = { kind: "answer", sdp: "answer sdp" };
  assert.equal((await request({ ...exchange, token: "wrong", signals: [offer] }))[0], 403);
  assert.equal((await request({ ...exchange, token: guest.token, signals: [offer] }))[0], 400);
  for (let attempt = 0; attempt < 2; attempt++) {
    assert.deepEqual(await request({ ...exchange, token: host.token, signals: [offer] }),
      [200, { received: 1, signals: [] }]);
  }
  assert.deepEqual(await request({ ...exchange, token: second.token, signals: [] }),
    [200, { received: 0, signals: [] }]);
  assert.deepEqual(await request({ ...exchange, token: guest.token, signals: [answer] }),
    [200, { received: 1, signals: [offer] }]);
  assert.deepEqual(await request({ ...exchange, token: host.token, from: 1, signals: [] }),
    [200, { received: 1, signals: [answer] }]);
});

test("rooms close, expire, and reject malformed batches", async () => {
  const request = fixture();
  const [, host] = await request({ action: "create", iceServers: [] });
  const [, guest] = await request({ action: "join" });
  const invalid = { action: "exchange", id: guest.id, from: 3, after: 0, signals: [], token: host.token };
  assert.equal((await request(invalid))[0], 400);
  assert.equal((await request({ action: "join" }, 100 + roomMs))[0], 404);
  assert.equal((await request({ action: "close", token: host.token }))[0], 200);
  assert.equal((await request({ action: "join" }))[0], 404);
});

test("the same invite seats three guests and reuses released or expired capacity", async () => {
  const request = fixture();
  const [, host] = await request({ action: "create", iceServers: [] });
  const guests = [];
  for (let index = 0; index < 3; index++) {
    const [status, guest] = await request({ action: "join" });
    assert.equal(status, 200);
    guests.push(guest);
  }
  assert.equal((await request({ action: "join" }))[0], 409);
  assert.deepEqual(await request({ action: "list", token: host.token }), [200, { guests: [2, 3, 4] }]);
  assert.equal((await request({ action: "ready", id: 2, token: host.token }))[0], 200);
  assert.equal((await request({ action: "close", token: guests[1].token }))[0], 200);
  assert.equal((await request({ action: "join" }))[1].id, 5);
  assert.deepEqual(await request({ action: "list", token: host.token }, 60101), [200, { guests: [2] }]);
  assert.equal((await request({ action: "join" }, 60101))[1].id, 6);
});

test("retries of a join request reuse its reservation", async () => {
  const request = fixture();
  await request({ action: "create", iceServers: [] });
  const input = { action: "join", nonce: "b".repeat(32) };
  const first = await request(input);
  assert.deepEqual(await request(input), first);
  assert.equal((await request({ action: "join" }))[1].id, first[1].id + 1);
});

test("mismatched builds are rejected before reserving a slot", async () => {
  const request = fixture();
  const [, host] = await request({ action: "create", iceServers: [], protocol: 4 });
  assert.equal(host.protocol, 4);
  for (const protocol of [undefined, 3, 5]) {
    assert.equal((await request({ action: "join", protocol }))[0], 409);
  }
  assert.deepEqual(await request({ action: "list", token: host.token }), [200, { guests: [] }]);
  const [status, guest] = await request({ action: "join", protocol: 4 });
  assert.equal(status, 200);
  assert.equal(guest.id, 2);
  assert.equal(guest.protocol, 4);
});

test("handoff is owner-only, atomic, retryable, and keeps the old code usable", async () => {
  const request = fixture();
  const [, host] = await request({ action: "create", iceServers: [], protocol: 7 });
  const [, guest] = await request({ action: "join", protocol: 7 });
  const handoff = { action: "handoff", id: "a".repeat(32), code: "0123456789AB" };
  assert.equal((await request({ ...handoff, token: guest.token }))[0], 400);
  assert.deepEqual(await request({ action: "decision", id: handoff.id }), [200, { redirect: "", expired: false }]);
  assert.deepEqual(await request({ ...handoff, token: host.token }), [200, { redirect: handoff.code }]);
  assert.deepEqual(await request({ ...handoff, token: host.token }), [200, { redirect: handoff.code }]);
  assert.equal((await request({ ...handoff, token: host.token, id: "b".repeat(32) }))[0], 409);
  assert.equal((await request({ action: "close", token: host.token }))[0], 200);
  assert.deepEqual(await request({ action: "join", protocol: 7 }), [200, { redirect: handoff.code, protocol: 7 }]);
  assert.deepEqual(await request({ action: "decision", id: handoff.id }, 100 + roomMs),
    [200, { redirect: handoff.code, expired: true }]);
});
