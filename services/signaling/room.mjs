export const roomMs = 15 * 60 * 1000;
const reservationMs = 60 * 1000;
const maxSignals = 128;
const maxGuests = 3;

export function reply(value, status = 200) {
  return Response.json(value, { status, headers: { "Cache-Control": "no-store" } });
}

export function token(bytes = 24) {
  return Array.from(crypto.getRandomValues(new Uint8Array(bytes)),
    value => value.toString(16).padStart(2, "0")).join("");
}

function validSignal(signal, host) {
  if (!signal || typeof signal !== "object") return false;
  if (signal.kind === (host ? "offer" : "answer")) {
    return typeof signal.sdp === "string" && signal.sdp.length <= 16000;
  }
  return signal.kind === "ice" && typeof signal.media === "string" && signal.media.length <= 64
    && Number.isInteger(signal.index) && signal.index >= 0 && signal.index <= 32
    && typeof signal.candidate === "string" && signal.candidate.length <= 2000;
}

function wireVersion(value) {
  return Number.isInteger(value) && value > 0 && value <= 65535 ? value : 0;
}

// The adapter serializes all operations for a room.
export async function handleRoom(storage, input, now = Date.now()) {
  const room = await storage.get("room");
  if (input.action === "create") {
    if (room && room.expires > now) return reply({ error: "Room code collision" }, 409);
    const created = { host: token(), guests: [], nextId: 2, expires: now + roomMs,
      iceServers: input.iceServers, protocol: wireVersion(input.protocol) };
    await storage.put("room", created);
    return reply({ token: created.host, iceServers: created.iceServers, protocol: created.protocol });
  }
  if (input.action === "decision" && typeof input.id === "string" && /^[0-9a-f]{32}$/.test(input.id)) {
    const decision = await storage.get("handoff");
    return reply({ redirect: decision?.id === input.id ? decision.code : "", expired: !room || room.expires <= now });
  }
  if (!room || room.expires <= now || !Array.isArray(room.guests)) {
    return reply({ error: "Invite expired or unknown" }, 404);
  }
  const active = room.guests.filter(guest => guest.ready || guest.expires > now);
  if (input.action === "join") {
    if (wireVersion(input.protocol) !== (room.protocol ?? 0)) {
      return reply({ error: "Multiplayer builds differ. Update both games and create a new invite." }, 409);
    }
    if (room.redirect) return reply({ redirect: room.redirect, protocol: room.protocol });
    const nonce = typeof input.nonce === "string" && /^[0-9a-f]{32}$/.test(input.nonce) ? input.nonce : "";
    const existing = nonce && active.find(guest => guest.nonce === nonce);
    if (existing) return reply({ id: existing.id, token: existing.token, iceServers: room.iceServers, protocol: room.protocol ?? 0 });
    if (active.length >= maxGuests) return reply({ error: "This world is full" }, 409);
    const guest = { id: room.nextId++, token: token(), nonce, expires: now + reservationMs,
      ready: false, hostSignals: [], guestSignals: [] };
    room.guests = [...active, guest];
    await storage.put("room", room);
    return reply({ id: guest.id, token: guest.token, iceServers: room.iceServers, protocol: room.protocol ?? 0 });
  }

  const host = input.token === room.host;
  const guest = active.find(entry => host ? input.id === entry.id : input.token === entry.token);
  if (input.action === "owner") return host ? reply({}) : reply({ error: "Not the host" }, 403);
  if (!host && !guest) return reply({ error: "Join reservation expired or invalid" }, 403);
  if (input.action === "handoff" && host) {
    if (typeof input.id !== "string" || !/^[0-9a-f]{32}$/.test(input.id)
      || typeof input.code !== "string" || !/^[0-9A-F]{12}$/.test(input.code)) {
      return reply({ error: "Invalid handoff" }, 400);
    }
    const existing = await storage.get("handoff");
    if (existing) {
      return existing.id === input.id && existing.code === input.code ? reply({ redirect: existing.code })
        : reply({ error: "This room already moved" }, 409);
    }
    room.redirect = input.code;
    await storage.put({ room, handoff: { id: input.id, code: input.code } });
    return reply({ redirect: room.redirect });
  }
  if (input.action === "list" && host) {
    // Refresh the lease at most once per minute to keep idle polling read-only.
    const renew = room.expires < now + roomMs - 60000;
    if (renew || active.length !== room.guests.length) {
      if (renew) room.expires = now + roomMs;
      room.guests = active;
      await storage.put("room", room);
    }
    return reply({ guests: active.map(entry => entry.id) });
  }
  if (input.action === "close") {
    if (host && input.id === undefined && !room.redirect) await storage.delete("room");
    else if (guest) {
      room.guests = active.filter(entry => entry !== guest);
      await storage.put("room", room);
    }
    return reply({});
  }
  if (!guest) return reply({ error: "Join reservation expired or invalid" }, 404);
  if (input.action === "ready" && host) {
    guest.ready = true;
    await storage.put("room", room);
    return reply({});
  }
  if (input.action !== "exchange") return reply({ error: "Invalid operation" }, 400);
  const sent = host ? guest.hostSignals : guest.guestSignals;
  const remote = host ? guest.guestSignals : guest.hostSignals;
  const { from, after, signals } = input;
  if (!Number.isInteger(from) || from < 0 || from > sent.length
    || !Number.isInteger(after) || after < 0 || after > remote.length
    || !Array.isArray(signals) || from + signals.length > maxSignals
    || !signals.every(signal => validSignal(signal, host))) {
    return reply({ error: "Invalid signaling batch" }, 400);
  }
  const added = signals.slice(sent.length - from);
  if (added.length) {
    sent.push(...added);
    await storage.put("room", room);
  }
  return reply({ signals: remote.slice(after, after + 8), received: sent.length });
}
