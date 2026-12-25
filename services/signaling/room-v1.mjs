export const roomMs = 15 * 60 * 1000;
const maxSignals = 128;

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

// The caller serializes access per room. This logic has no Cloudflare dependencies.
export async function handleRoom(storage, input, now = Date.now()) {
  const room = await storage.get("room");
  if (input.action === "create") {
    if (room && room.expires > now) return reply({ error: "Room code collision" }, 409);
    const created = {
      host: token(), guest: "", expires: now + roomMs,
      hostSignals: [], guestSignals: [], iceServers: input.iceServers,
    };
    await storage.put("room", created);
    return reply({ token: created.host, iceServers: created.iceServers, expiresIn: roomMs / 1000 });
  }
  if (!room || room.expires <= now) return reply({ error: "Invite expired or unknown" }, 404);
  if (input.action === "join") {
    if (room.guest) return reply({ error: "Invite was already used" }, 409);
    room.guest = token();
    await storage.put("room", room);
    return reply({ token: room.guest, iceServers: room.iceServers, expiresIn: Math.ceil((room.expires - now) / 1000) });
  }

  const host = input.token === room.host;
  if (!host && (!room.guest || input.token !== room.guest)) {
    return reply({ error: "Invalid session token" }, 403);
  }
  if (input.action === "close") {
    await storage.delete("room");
    return reply({});
  }
  const sent = host ? room.hostSignals : room.guestSignals;
  const remote = host ? room.guestSignals : room.hostSignals;
  const { from, after, signals } = input;
  if (!Number.isInteger(from) || from < 0 || from > sent.length
    || !Number.isInteger(after) || after < 0 || after > remote.length
    || !Array.isArray(signals) || from + signals.length > maxSignals
    || !signals.every(signal => validSignal(signal, host))) {
    return reply({ error: "Invalid signaling batch" }, 400);
  }

  // In a retry, the receiver may already have committed the batch.
  const added = signals.slice(sent.length - from);
  if (added.length) {
    sent.push(...added);
    await storage.put("room", room);
  }
  return reply({ signals: remote.slice(after, after + 8), received: sent.length });
}
