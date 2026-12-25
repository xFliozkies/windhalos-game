extends Node
# Joining over the internet with an invite code: host and friend exchange what WebRTC needs through a small service (Cloudflare), then talk directly.
# From the earlier game, changed here: the host frees the friend's place in the service as soon as the friend is connected,
# so the service's limit of 3 only counts friends who are connecting at the same moment, and a world has no limit.

signal peer_ready(peer)
signal failed(message)
signal link_removed(id)

const MAX_BATCH = 8
const CHANNELS = []
const SERVICE = "https://windhalos-signaling.windhalos.workers.dev"
const EXTENSION = "res://addons/webrtc_native/webrtc_native.gdextension"  # play.py downloads it

var endpoint = ""
var code = ""
var token = ""
var hosting = false
var stopped = false
var deadline = 0
var next_poll = 0
var next_list = 0
var last_peer = 0
var web: HTTPRequest
var peer: WebRTCMultiplayerPeer
var ice_servers = []
var public_turn = false
var links = {}
var pending = []
var join_nonce = ""
var redirects = 0
var protocol = 0
var supports_handoff = false


static func service_url() -> String:
	var configured = OS.get_environment("WINDHALOS_SIGNAL_URL").strip_edges()
	if configured.is_empty():
		configured = SERVICE
	configured = configured.rstrip("/")
	if configured.begins_with("https://"):
		return configured
	if configured.begins_with("http://127.0.0.1:") and configured.get_slice(":", 2).is_valid_int():
		return configured
	return ""


static func is_code(value: String) -> bool:
	return value.length() == 12 and value.is_valid_hex_number(false)


static func available() -> bool:
	if not FileAccess.file_exists(EXTENSION):
		return false
	if not GDExtensionManager.is_extension_loaded(EXTENSION):
		GDExtensionManager.load_extension(EXTENSION)
	return GDExtensionManager.is_extension_loaded(EXTENSION)


func native_ice_servers(servers: Array) -> Array:
	var supported = []
	for server in servers:
		if not server is Dictionary:
			continue
		var urls = server.get("urls", [])
		if urls is String:
			urls = [urls]
		if not urls is Array:
			continue
		var usable = []
		for url in urls:
			if not url is String:
				continue
			# The desktop extension's libjuice backend supports UDP TURN.
			var scheme = url.get_slice(":", 0).to_lower()
			var query = url.get_slice("?", 1).to_lower().split("&")
			var udp = not query.has("transport=tcp") and not query.has("transport=tls")
			if scheme == "stun" or (scheme == "turn" and udp):
				usable.append(url)
		if not usable.is_empty():
			var entry = server.duplicate()
			entry.urls = usable
			supported.append(entry)
	return supported


func start(server: String, invite_code: String, wire_protocol: int):
	protocol = wire_protocol
	endpoint = server
	code = invite_code
	hosting = code.is_empty()
	deadline = Time.get_ticks_msec() + 45000
	web = HTTPRequest.new()
	web.timeout = 8.
	web.max_redirects = 0
	web.body_size_limit = 192 * 1024
	add_child(web)
	web.request_completed.connect(response)
	if hosting:
		send("create", 0, {"protocol": protocol})
	else:
		join_nonce = Crypto.new().generate_random_bytes(16).hex_encode()
		send("join", 0, {"nonce": join_nonce, "protocol": protocol})


var request_action = ""
var request_id = 0


func send(action: String, id = 0, body = {}):
	request_action = action
	request_id = id
	var path = "/v2/rooms" if action == "create" else "/v2/rooms/%s/%s" % [code, action]
	if web.request(endpoint + path, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		failed.emit("Could not contact the invite service")


func response(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray):
	if stopped:
		return
	var action = request_action
	var id = request_id
	var data = JSON.parse_string(body.get_string_from_utf8())
	if result != HTTPRequest.RESULT_SUCCESS or status >= 500:
		if action == "create":
			failed.emit(
				str(data.get("error", "The invite service did not respond")) if data is Dictionary else "The invite service did not respond"
			)
		else:
			if action in ["ready", "close"]:
				pending.push_front([action, id])
			next_poll = Time.get_ticks_msec() + 1000
		return
	if hosting and id != 0 and status in [403, 404]:
		if not (links.has(id) and links[id].connected):
			remove_link(id, false)
		return
	if not hosting and action == "exchange" and status in [403, 404] and links.has(1) and links[1].description:
		return  # the host sees the connection already and has freed the place
	if action == "join" and status == 409 and data is Dictionary and "full" in str(data.get("error", "")):
		next_poll = Time.get_ticks_msec() + 1000  # three others are connecting right now: wait for a place
		return
	if not data is Dictionary or status < 200 or status >= 300:
		failed.emit(
			str(data.get("error", "The invite service rejected the request")) if data is Dictionary else "Invalid invite service response"
		)
		return
	match action:
		"create", "join":
			if action == "join" and data.has("redirect"):
				var destination = str(data.redirect)
				if not is_code(destination) or redirects >= 12 or int(data.get("protocol", 0)) != protocol:
					failed.emit("This invite moved. Ask the current host for their code.")
					return
				redirects += 1
				code = destination
				call_deferred("send", "join", 0, {"nonce": join_nonce, "protocol": protocol})
				return
			supports_handoff = action == "create" and data.get("handoff", false) == true
			code = str(data.get("code", code))
			token = str(data.get("token", ""))
			if not is_code(code) or token.is_empty() or not data.get("iceServers") is Array:
				failed.emit("The invite service returned an invalid room")
				return
			if int(data.get("protocol", 0)) != protocol:
				failed.emit("The invite service does not support this multiplayer build")
				return
			ice_servers = native_ice_servers(data.iceServers)
			public_turn = uses_public_turn(ice_servers)
			peer = WebRTCMultiplayerPeer.new()
			var error = peer.create_server(CHANNELS) if hosting else peer.create_client(int(data.get("id", 0)), CHANNELS)
			if error != OK:
				failed.emit("Could not create WebRTC multiplayer peer (%s)" % error_string(error))
				return
			if not hosting and not open_link(1):
				return
			peer_ready.emit(peer)
		"list":
			var active = {}
			for value in data.guests:
				active[int(value)] = true
			for existing in links.keys():
				if not active.has(existing) and not links[existing].connected:
					remove_link(existing, false)
			for guest in active:
				if not links.has(guest) and not pending.has(["close", guest]):
					open_link(guest)
		"exchange":
			if links.has(id):
				read_exchange(id, data)


static func uses_public_turn(servers: Array) -> bool:
	for server in servers:
		var urls = server.get("urls", [])
		if urls is String:
			urls = [urls]
		for url in urls:
			var endpoint = str(url).to_lower().get_slice("?", 0)
			if (
				endpoint in ["turn:turn.cloudflare.com", "turns:turn.cloudflare.com"]
				or endpoint.begins_with("turn:turn.cloudflare.com:")
				or endpoint.begins_with("turns:turn.cloudflare.com:")
			):
				return true
	return false


static func public_candidate(candidate: String) -> bool:
	var fields = candidate.split(" ", false)
	if fields.size() < 8:
		return false
	var address = fields[4].to_lower()
	if not address.is_valid_ip_address():
		return false
	if ":" in address:
		# Cloudflare cannot relay to local, mapped, or multicast IPv6 addresses.
		var prefix = address.get_slice(":", 0).hex_to_int()
		return prefix >= 0x2000 and prefix < 0x4000
	var octets = address.split(".")
	var first = int(octets[0])
	var second = int(octets[1])
	return (
		first > 0
		and first < 224
		and first not in [10, 127]
		and not (first == 100 and second >= 64 and second < 128)
		and not (first == 169 and second == 254)
		and not (first == 172 and second >= 16 and second < 32)
		and not (first == 192 and second == 168)
		and not (first == 198 and second in [18, 19])
	)


func relay_sdp(description: String) -> String:
	if not public_turn:
		return description
	var lines = description.split("\n")
	return "\n".join(Array(lines).filter(func(line): return not line.begins_with("a=candidate:") or public_candidate(line.strip_edges())))


func open_link(id: int) -> bool:
	var link = WebRTCPeerConnection.new()
	var error = link.initialize({"iceServers": ice_servers})
	if error == OK:
		error = peer.add_peer(link, id, 100)
	if error != OK:
		link_failed(id, "Could not initialize WebRTC channels (%s)" % error_string(error))
		return false
	links[id] = {
		"link": link,
		"sent": 0,
		"received": 0,
		"outgoing": [],
		"ice": [],
		"description": false,
		"connected": false,
		"deadline": Time.get_ticks_msec() + 45000
	}
	link.session_description_created.connect(local_description.bind(id))
	link.ice_candidate_created.connect(local_candidate.bind(id))
	if hosting:
		error = link.create_offer()
		if error != OK:
			link_failed(id, "Could not create the WebRTC offer (%s)" % error_string(error))
			return false
	return true


func local_description(kind: String, sdp: String, id: int):
	if not links.has(id) or links[id].connected:
		return
	var state = links[id]
	if state.link.set_local_description(kind, sdp) != OK:
		link_failed.call_deferred(id, "Could not apply the local WebRTC description")
		return
	state.outgoing.append({"kind": kind, "sdp": relay_sdp(sdp)})


func local_candidate(media: String, index: int, candidate: String, id: int):
	if links.has(id) and not links[id].connected and (not public_turn or public_candidate(candidate)):
		links[id].outgoing.append({"kind": "ice", "media": media, "index": index, "candidate": candidate})


func read_exchange(id: int, data: Dictionary):
	var state = links[id]
	if state.connected:
		return
	var ack = int(data.get("received", -1))
	if ack < state.sent or ack > state.outgoing.size() or not data.get("signals") is Array:
		link_failed(id, "The invite service returned invalid signals")
		return
	state.sent = ack
	for item in data.signals:
		if not item is Dictionary or not apply_signal(state, item):
			link_failed(id, "Could not apply a remote WebRTC signal")
			return
		state.received += 1


func apply_signal(state: Dictionary, item: Dictionary) -> bool:
	var kind = item.get("kind", "")
	if kind == "ice":
		if not state.description:
			state.ice.append(item)
			return true
		return add_candidate(state.link, item)
	if kind != ("answer" if hosting else "offer") or state.description:
		return false
	if state.link.set_remote_description(kind, relay_sdp(str(item.get("sdp", "")))) != OK:
		return false
	state.description = true
	for candidate in state.ice:
		if not add_candidate(state.link, candidate):
			return false
	state.ice.clear()
	return true


func add_candidate(link: WebRTCPeerConnection, item: Dictionary) -> bool:
	var candidate = str(item.get("candidate", ""))
	if public_turn and not public_candidate(candidate):
		return true
	return link.add_ice_candidate(str(item.get("media", "")), int(item.get("index", -1)), candidate) == OK


func _process(_dt):
	if stopped:
		return
	var now = Time.get_ticks_msec()
	if not peer:
		if now >= deadline:
			failed.emit("The invite request expired")
		elif not hosting and now >= next_poll and web.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
			next_poll = now + 1000
			send("join", 0, {"nonce": join_nonce, "protocol": protocol})
		return
	for id in links.keys():
		var state = links[id]
		if not state.connected and (now >= state.deadline or state.link.get_connection_state() == WebRTCPeerConnection.STATE_FAILED):
			link_failed(id, "WebRTC could not connect")
			if stopped:
				return
	if now < next_poll or web.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	next_poll = now + 350
	if not pending.is_empty():
		var action = pending.pop_front()
		send(action[0], action[1], {"token": token, "id": action[1]})
		return
	if hosting and now >= next_list:
		next_list = now + 2500
		send("list", 0, {"token": token})
		return
	var waiting = links.keys().filter(func(id): return not links[id].connected)
	waiting.sort()
	if waiting.is_empty():
		return
	var index = waiting.bsearch(last_peer + 1) % waiting.size()
	var id = waiting[index]
	last_peer = id
	var state = links[id]
	send(
		"exchange",
		id,
		{
			"token": token,
			"id": id,
			"from": state.sent,
			"after": state.received,
			"signals": state.outgoing.slice(state.sent, state.sent + MAX_BATCH)
		}
	)


func connected(id: int):
	if not links.has(id) or links[id].connected:
		return
	links[id].connected = true
	links[id].outgoing.clear()
	links[id].ice.clear()
	# frees the place, the connection stays
	if hosting:
		pending.append(["close", id])


func link_failed(id: int, message: String):
	if stopped:
		return
	if hosting:
		remove_link(id)
		push_warning(message)
	else:
		failed.emit(message)


func remove_link(id: int, release = true):
	var was = links.has(id) and links[id].connected
	if links.has(id):
		links[id].link.close()
		links.erase(id)
	if peer and peer.has_peer(id):
		peer.remove_peer(id)
	link_removed.emit(id)
	pending = pending.filter(func(action): return action[1] != id)
	if release and not was:
		pending.append(["close", id])


func stop():
	stopped = true
	for state in links.values():
		state.link.close()
	if web:
		web.cancel_request()
	if token.is_empty():
		return
	# Best-effort release. Abandoned rooms and reservations also expire.
	var request = HTTPRequest.new()
	request.timeout = 4.
	request.max_redirects = 0
	get_parent().add_child(request)
	request.request_completed.connect(func(_r, _s, _h, _b): request.queue_free())
	if (
		request.request(
			endpoint + "/v2/rooms/%s/close" % code,
			["Content-Type: application/json"],
			HTTPClient.METHOD_POST,
			JSON.stringify({"token": token})
		)
		!= OK
	):
		request.queue_free()
