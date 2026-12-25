import { handleRoom, reply, token } from "./room.mjs";
import { handleWorlds } from "./worlds.mjs";

import { handleRoom as handleLegacyRoom } from "./room-v1.mjs";

const maxBody = 48 * 1024;

async function inputJson(request) {
  const reader = request.body?.getReader();
  if (!reader) return null;
  const decoder = new TextDecoder();
  let size = 0;
  let text = "";
  for (;;) {
    const { value, done } = await reader.read();
    if (done) break;
    size += value.byteLength;
    if (size > maxBody) {
      await reader.cancel();
      return null;
    }
    text += decoder.decode(value, { stream: true });
  }
  try {
    return JSON.parse(text + decoder.decode());
  } catch {
    return null;
  }
}

async function iceServers(env) {
  if (env.ICE_URL) {
    const url = new URL(env.ICE_URL);
    if (url.protocol !== "https:") throw Error("ICE provider requires HTTPS");
    const headers = env.ICE_TOKEN ? { Authorization: `Bearer ${env.ICE_TOKEN}` } : {};
    const response = await fetch(url, { method: "POST", headers, redirect: "error" });
    if (!response.ok) throw Error("ICE provider unavailable");
    const { iceServers: servers } = await response.json();
    if (!Array.isArray(servers)) throw Error("ICE response invalid");
    return servers;
  }
  if (!env.TURN_KEY_ID && !env.TURN_KEY_API_TOKEN) {
    return env.STUN_URL ? [{ urls: [env.STUN_URL] }] : [];
  }
  if (!env.TURN_KEY_ID || !env.TURN_KEY_API_TOKEN) throw Error("Incomplete TURN configuration");
  const key = encodeURIComponent(env.TURN_KEY_ID);
  const response = await fetch(`https://rtc.live.cloudflare.com/v1/turn/keys/${key}/credentials/generate-ice-servers`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${env.TURN_KEY_API_TOKEN}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ ttl: 43200 }),
  });
  if (!response.ok) throw Error("TURN credentials unavailable");
  const { iceServers: servers } = await response.json();
  if (!Array.isArray(servers)) throw Error("TURN response invalid");
  // Cloudflare lists an alternate port that some networks block.
  return servers.map(server => ({
    ...server,
    urls: [server.urls].flat().filter(url => !/:53(?:\?|$)/.test(url)),
  })).filter(server => server.urls.length);
}

function roomRequest(env, code, input) {
  return env.ROOMS.getByName(code).fetch("https://room.internal/", {
    method: "POST",
    body: JSON.stringify(input),
  });
}

async function allowCreate(env, request) {
  const ip = request.headers.get("CF-Connecting-IP") || "local";
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(ip));
  const identity = Array.from(new Uint8Array(hash), byte => byte.toString(16).padStart(2, "0")).join("");
  const individual = await roomRequest(env, "quota:" + identity, {
    action: "quota", limit: 12, window: 3600000,
  });
  if (!individual.ok) return false;
  return (await roomRequest(env, "quota:daily", {
    action: "quota", limit: 1000, window: 86400000,
  })).ok;
}

export default {
  async fetch(request, env) {
    const path = new URL(request.url).pathname;
    const version = path.startsWith("/v2/") ? 2 : 1;
    if (request.method === "GET" && path === `/v${version}/health`) return reply({ version });
    if (request.method !== "POST") return reply({ error: "Unknown endpoint" }, 404);

    if (path === `/v${version}/rooms`) {
      const input = version === 2 ? await inputJson(request) : {};
      if (!input || typeof input !== "object" || Array.isArray(input)) {
        return reply({ error: "Invalid or oversized request" }, 400);
      }
      if (!await allowCreate(env, request)) {
        return reply({ error: "Invite creation limit reached. Try again later." }, 429);
      }
      let ice;
      try {
        ice = await iceServers(env);
      } catch {
        return reply({ error: "ICE credentials unavailable" }, 502);
      }
      const code = token(6).toUpperCase();
      const result = await roomRequest(env, code, { action: "create", iceServers: ice, version, protocol: input.protocol });
      if (!result.ok) return result;
      return reply({ code, ...await result.json(), ...(version === 2 ? { handoff: true } : {}) }, 201);
    }

    const listed = path.match(/^\/v2\/worlds\/(list|announce|withdraw)$/);
    if (listed) {
      const input = await inputJson(request);
      if (!input || typeof input !== "object" || Array.isArray(input)) return reply({ error: "Invalid or oversized request" }, 400);
      if (!Number.isInteger(input.protocol)) return reply({ error: "Unknown version" }, 400);
      if (listed[1] !== "list") {
        // Only the host of a living room may put it on the list or take it off.
        if (typeof input.code !== "string" || !/^[0-9A-F]{12}$/.test(input.code) || typeof input.token !== "string") return reply({ error: "Unknown world" }, 403);
        const owner = await roomRequest(env, input.code, { action: "owner", token: input.token, version: 2 });
        if (!owner.ok) return reply({ error: "Unknown world" }, 403);
      }
      const { code, name, players, protocol } = input;
      return roomRequest(env, "worlds", { action: "worlds-" + listed[1], code, name, players, protocol });
    }

    const match = path.match(/^\/v[12]\/rooms\/([0-9A-F]{12})\/(join|exchange|close|list|ready|handoff|decision)$/);
    if (!match) return reply({ error: "Unknown endpoint" }, 404);
    const [, code, action] = match;
    const input = action === "join" && version === 1 ? {} : await inputJson(request);
    if (!input || typeof input !== "object" || Array.isArray(input)) {
      return reply({ error: "Invalid or oversized request" }, 400);
    }
    return roomRequest(env, code, { ...input, action, version });
  },
};

export class Room {
  constructor(ctx) {
    this.ctx = ctx;
  }

  async fetch(request) {
    const input = await request.json();
    return this.ctx.blockConcurrencyWhile(async () => {
      if (input.action === "quota") {
        const storage = this.ctx.storage;
        const bucket = Math.floor(Date.now() / input.window);
        const previous = await storage.get("quota");
        const count = previous?.bucket === bucket ? previous.count : 0;
        if (count >= input.limit) return reply({}, 429);
        await storage.put("quota", { bucket, count: count + 1 });
        if (count === 0) await storage.setAlarm((bucket + 1) * input.window);
        return reply({});
      }
      if (typeof input.action === "string" && input.action.startsWith("worlds-")) return handleWorlds(this.ctx.storage, input);
      const storage = this.ctx.storage;
      const room = await storage.get("room");
      if (room && input.action !== "create" && (Array.isArray(room.guests) ? 2 : 1) !== input.version) {
        return reply({ error: "Use the same Windhalos build as the host" }, 409);
      }
      if (input.version === 1 && !["create", "join", "exchange", "close"].includes(input.action)) {
        return reply({ error: "Unknown operation" }, 404);
      }
      const handle = input.version === 2 ? handleRoom : handleLegacyRoom;
      const result = await handle(storage, input);
      if (result.ok && input.action === "create") {
        const room = await this.ctx.storage.get("room");
        await this.ctx.storage.setAlarm(room.expires);
      }
      if (result.ok && input.action === "close" && !await storage.get("room")) await storage.deleteAlarm();
      return result;
    });
  }

  async alarm() {
    const room = await this.ctx.storage.get("room");
    if (room && room.expires > Date.now()) {
      await this.ctx.storage.setAlarm(room.expires);
    } else if (await this.ctx.storage.get("handoff")) {
      await this.ctx.storage.delete("room");
    } else {
      await this.ctx.storage.deleteAll();
    }
  }
}
