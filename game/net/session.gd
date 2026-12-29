extends Node
# Playing together. One player hosts the world, everybody else talks only to the host, who passes on where the others are.
# Two ways in at the same time: the same network (ENet, UDP port 24877) and an invite code over the internet (WebRTC, invite.gd).
# There is no limit of players in the game. What ends it is the host's connection: every guest hears of every player, so 10 players need about 0.4 Mbit/s up, 50 about 10.
# Nothing here draws or asks the land. net/check.gd runs a host and many guests without a picture.
signal changed  # who is here, or the state
signal ended(why: String)  # this world is over for us
signal joined(id: int)
signal left(id: int)
signal moved(id: int, stamp: int, at: Vector3, turn: float, speed: float, flags: int, rite: Vector3, word: float, life: int, tool: Vector3)  # rite, word, life, tool: see pose
signal waked(id: int, v: Array)  # somebody calls the storm, says where it strikes, or breaks it off (words/wake.gd)
signal thrown(id: int, goal: Vector3, normal: Vector3, power: float)  # a word of somebody else (words/words.gd)
signal asked(who: int, v: Array)  # the host: somebody wants to take, lay down or move something (hom/share.gd)
signal told(v: Array)  # the host has decided it
signal rolled(who: int, rows: PackedByteArray)  # things that move. who: 0 when the host says it
signal quest_acted(id: int, action: String, args: Dictionary)  # the host hears what a guest wants to do in a quest (remembrance/net_bridge.gd)
signal quest_told(news: Dictionary)  # a guest hears from the host how a quest stands
signal commanded(id: int, text: String)  # the host hears a command of a guest (dev/others.gd: may they?)
signal ordered(v: Array)  # the host gives this player something, takes it back or sends them somewhere (dev/others.gd)
signal skill_asked(who: int, v: Array)  # the host: somebody wants to use a skill, or answers a blow (skills/judge.gd)
signal skill_told(v: Array)  # the host has decided what happens
signal emptied  # somebody has taken the light of the God Shard in this world
# chat; 20 ms of voice (voice.gd)
signal said(id: int, text: String)
signal voiced(id: int, sound: PackedByteArray)
signal found(list: Array, note: String)  # public worlds: {code, name, players}
signal problem(text: String)  # something did not work, the world goes on
const Invite := preload("invite.gd")
# raise PROTOCOL with every change of the messages
const PORT := 24877
const CALL := 24878
const PROTOCOL := 126
enum {
	HELLO = 1,
	WELCOME,
	REFUSED,
	PLAYERS,
	PINGS,
	MOVE,
	POSES,
	PING,
	PONG,
	CLOCK,
	BYE,
	CHAT,
	VOICE,
	ORDER,
	WORD,
	WAKE,
	QUEST_ACT,
	QUEST_STATE,
	ASK,
	THINGS,
	ROLL,
	COMMAND,
	SKILL_ASK,
	SKILL
}
# metres; seconds between two messages about places; milliseconds of silence until somebody counts as gone; bytes a player
const NEAR := 160.0
const EARSHOT := 40.0
const SOUND := 163
const LONGEST := 160
const ACT_MOST := 200
const QUEST_MOST := 2048
const TICK := 0.05
const QUIET := 15000
const ROW := 36
var state := "alone"  # alone, joining, hosting, visiting
# id: {name, ping}; the host is 1
var me := 1
var my_name := "Traveler"
var players := {}
# the land we stand on: its name and its fingerprint, written by play.py. Players can only meet on the same land
var land := FileAccess.get_file_as_string("res://data/world.txt").strip_edges().split("\n")
# clock() -> [time, ahead]; pose() -> [place, turn, speed, flags, rite, word, life, tool]. flags: 1 microphone on, 2 speaking, 4 in the air.
# rite: seconds since the hands began (first the seals, then the light), how far the own God Shard is out, how many shards that is made of (ritual.gd)
# word: what the hands do with a word, _cast() in figure/gestures.gd
# life: health, 1 to 100, 0 while the shard of a player shatters (life/life.gd)
# tool: what is in the right hand, 0 nothing; seconds of its movement; radians they look up (craft/held.gd)
var clock: Callable
var pose: Callable
var apart: Callable  # (id, id, where) -> bool: near each other and yet in two worlds of their own (remembrance/net_bridge.gd). The host sends no voice across
signal clocked(time: float, ahead: float)
# the invite code, and what to tell while there is none
var code := ""
var code_state := ""
# links, host only: "l5", "w2": the player's id, 0 while nobody has said hello
var lan: ENetMultiplayerPeer
var web: MultiplayerPeer
var invite: Node
var links := {}
var next_id := 2
var tick := 0.0
var beat := 0
var heard := {}
var since := 0
var until := 0
var ahead := 0.0
var turn := 0
var shout: PacketPeerUDP
var ear: PacketPeerUDP
var worlds := {}
var next_shout := 0
var public := false
var fights := true  # players can hurt each other. The host decides it, everybody hears it with the clock
var gray := false  # this player has taken the light of the God Shard. Everybody takes it once for themselves: for all others it is still full
var next_notice := 0
var post: HTTPRequest
var seek: HTTPRequest
var burst := {}
var may := false  # a guest: the host lets us use commands about players
var broken := {}
var leaving := {}  # links of those who were put out: when they are cut. Until then the reason is on its way
var old: Array[Dictionary] = []


static func clean(n: String) -> String:  # a name: no control signs, no line breaks, at most 20 letters
	var out := ""
	for c in n.left(200):
		var u := c.unicode_at(0)
		out += (
			c
			if (
				u >= 32
				and u != 127
				and not (u >= 0x80 and u < 0xA0)
				and not (u >= 0x200B and u <= 0x200F)
				and not (u >= 0x2028 and u <= 0x202E)
				and not (u >= 0x2066 and u <= 0x2069)
				and u != 0xFEFF
			)
			else ""
		)
	out = out.strip_edges().left(20).strip_edges()
	return out if out != "" else "Traveler"


func free_name(n: String) -> String:  # two of the same name get a number
	var used := {}
	for id: int in players:
		used[players[id].name.to_lower()] = true
	var k := 2
	var out := n
	while used.has(out.to_lower()):
		out = "%s %d" % [n.left(16), k]
		k += 1
	return out


func together() -> bool:
	return state in ["hosting", "visiting"]


# ---- begin and end
func host(with_code := true, port := PORT, for_all := false) -> bool:
	stop()
	public = for_all
	next_notice = 0
	clear_old(1 << 60)
	lan = ENetMultiplayerPeer.new()
	var e := lan.create_server(port, 4095)
	if e != OK:
		lan = null
		problem.emit("Friends on your network cannot join: another world is already open on this computer.")
	else:
		wire(lan, "l")
		shout = PacketPeerUDP.new()
		shout.set_broadcast_enabled(true)
	state = "hosting"
	me = 1
	my_name = clean(my_name)
	players = {1: {"name": my_name, "ping": 0}}
	code = ""
	code_state = ""
	if with_code:
		if Invite.available():
			code_state = "Asking for an invite code ..."
			call_service("")
		else:
			code_state = "No invite code: a part of the game is missing. Close it and run: uv run play.py setup"
	changed.emit()
	return lan != null or with_code


func join(to: String, port := PORT) -> void:  # an invite code or an address
	stop()
	to = to.strip_edges()
	var c := to.replace("-", "").replace(" ", "").to_upper()
	state = "joining"
	my_name = clean(my_name)
	until = Time.get_ticks_msec() + 45000
	if Invite.is_code(c):
		if not Invite.available():
			end("A part of the game is missing. Close it and run: uv run play.py setup")
			return
		call_service(c)
	elif to.is_valid_ip_address():
		lan = ENetMultiplayerPeer.new()
		until = Time.get_ticks_msec() + 10000
		if lan.create_client(to, port) != OK:
			end("The connection could not be opened.")
			return
		wire(lan, "l")
	else:
		end("That is neither an invite code (12 letters and digits) nor an address.")
		return
	changed.emit()


func call_service(c: String) -> void:
	invite = Invite.new()
	add_child(invite)
	invite.peer_ready.connect(_web_ready)
	invite.failed.connect(_web_failed)
	invite.start(Invite.service_url(), c, PROTOCOL)


func _web_ready(p: MultiplayerPeer) -> void:
	web = p
	wire(p, "w")
	if state == "hosting":
		code = invite.code
		code_state = ""
		changed.emit()


func _web_failed(text: String) -> void:
	if state == "hosting":  # the world stays open for the own network
		code = ""
		code_state = "No invite code: " + text + "."
		drop_web.call_deferred()
		changed.emit()
	elif state == "joining" or state == "visiting":
		end.call_deferred(text + ".")


func drop_web() -> void:
	if invite:
		invite.stop()
		invite.queue_free()
		invite = null
	if web:
		for k: String in links.keys():
			if k[0] == "w":
				gone("w", int(k.substr(1)))
	if web:
		web.close()
		web = null


func wire(p: MultiplayerPeer, way: String) -> void:
	p.peer_connected.connect(
		func(id: int) -> void:
			if p == lan or p == web:
				arrived(way, id)
	)
	p.peer_disconnected.connect(
		func(id: int) -> void:
			if p == lan or p == web:
				broken[way + str(id)] = true
				gone.call_deferred(way, id)
	)


func stop() -> void:  # quietly: the others are told, nothing is reported here
	if state == "hosting" and public and code != "":
		announce(false)
	public = false
	if state == "hosting":
		for k: String in links:
			send(k, bytes(BYE, null))
	elif state == "visiting":
		send(way_out(), bytes(BYE, null))
	# so that the farewell arrives before the line is cut
	if lan or web or invite:
		old.append({"lan": lan, "web": web, "invite": invite, "until": Time.get_ticks_msec() + (400 if together() else 0)})
		lan = null
		web = null
		invite = null
	if shout:
		shout.close()
		shout = null
	var were := players.keys()
	state = "alone"
	links.clear()
	broken.clear()
	leaving.clear()
	burst.clear()
	heard.clear()
	code = ""
	code_state = ""
	next_id = 2
	ahead = 0.0
	for id: int in were:
		if id != me:
			left.emit(id)
	players = {}
	me = 1
	changed.emit()


func clear_old(now: int) -> void:
	for o: Dictionary in old.duplicate():
		for p: MultiplayerPeer in [o.lan, o.web]:
			if p and p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
				p.poll()
		if now < o.until:
			continue
		old.erase(o)
		if o.lan:
			o.lan.close()
		if o.web:
			o.web.close()
		if o.invite:
			o.invite.stop()
			o.invite.queue_free()


func end(why: String) -> void:
	stop()
	ended.emit(why)


# ---- messages: one byte that says what it is, then a value or plain numbers
static func bytes(kind: int, v: Variant) -> PackedByteArray:
	var b := PackedByteArray([kind])
	if v != null:
		b.append_array(var_to_bytes(v))
	return b


# never makes objects
static func read(b: PackedByteArray) -> Variant:
	return bytes_to_var(b.slice(1)) if b.size() >= 5 else null


func way_out() -> String:
	return "l1" if lan else "w1"


func send(to: String, b: PackedByteArray, sure := true) -> void:
	var p: MultiplayerPeer = lan if to[0] == "l" else web
	var id := int(to.substr(1))
	if broken.has(to) or p == null or p.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	if to[0] == "w" and not (p.has_peer(id) and open(p.get_peer(id))):
		return
	p.set_target_peer(id)
	p.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if sure else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	p.put_packet(b)


static func open(peer: Dictionary) -> bool:
	for c: WebRTCDataChannel in peer.channels:
		if c.get_ready_state() != WebRTCDataChannel.STATE_OPEN:
			return false
	return true


func everybody(b: PackedByteArray, sure := true) -> void:
	for k: String in links:
		if links[k] > 0:
			send(k, b, sure)


func arrived(way: String, id: int) -> void:
	if not state in ["hosting", "joining"]:
		return
	if way == "w" and invite:
		invite.connected(id)
	if state == "hosting":
		links[way + str(id)] = 0
		heard[way + str(id)] = Time.get_ticks_msec()
		if way == "l":  # or ENet throws most places and pings away for seconds, when the first answers of a guest come unevenly. Holds for both ends
			lan.get_peer(id).throttle_configure(5000, 32, 0)
	elif state == "joining" and id == 1:
		since = Time.get_ticks_msec()
		send(way + "1", bytes(HELLO, [PROTOCOL, my_name, "\n".join(land)]))


func gone(way: String, id: int, cut := false) -> void:  # cut: the line may still stand
	var k := way + str(id)
	if state == "hosting":
		if not links.has(k):
			return
		var who: int = links[k]
		links.erase(k)
		heard.erase(k)
		broken.erase(k)
		leaving.erase(k)
		if way == "w" and invite:
			invite.remove_link(id)
		if way == "l" and lan and cut:
			lan.disconnect_peer(id)
		if who > 0 and players.erase(who):
			left.emit(who)
			tell()
			changed.emit()
	elif id == 1 and state in ["joining", "visiting"]:
		end("The host could not be reached." if state == "joining" else "The connection to the host is lost.")


static func other_land(ours: String, theirs: String) -> String:
	if ours == theirs:
		return "The land of the host is older or newer than yours. Both need the newest one."
	return 'The host plays the world "%s" and you have "%s". Both need the same one.' % [ours, theirs]


func tell() -> void:
	var n := {}
	for id: int in players:
		n[id] = players[id].name
	everybody(bytes(PLAYERS, n))


func take(from: String, b: PackedByteArray) -> void:
	if b.is_empty():
		return
	var kind := b[0]
	var now := Time.get_ticks_msec()
	if state == "hosting":
		if not links.has(from) or leaving.has(from) or b.size() > 2048:
			return
		var who: int = links[from]
		heard[from] = now
		if who == 0:
			if kind != HELLO:
				return
			var v: Variant = read(b)
			if not (v is Array and v.size() >= 2 and v[0] is int and v[1] is String):
				return
			if v[0] != PROTOCOL:
				send(from, bytes(REFUSED, "The host has another version of the game. Both need the newest one."))
				return
			if v.size() != 3 or not v[2] is String:
				return
			var theirs: PackedStringArray = v[2].split("\n")
			if theirs[-1] != land[-1]:
				send(from, bytes(REFUSED, other_land(clean(land[0]), clean(theirs[0]))))
				return
			who = next_id
			next_id += 1
			links[from] = who
			players[who] = {"name": free_name(clean(v[1])), "ping": -1}
			send(from, bytes(WELCOME, [who] + clock.call() + [fights]))
			tell()
			joined.emit(who)
			changed.emit()
			return
		match kind:
			MOVE:
				if b.size() != 1 + ROW - 4:
					return
				var row := PackedByteArray()
				row.resize(4)
				row.encode_u32(0, who)
				row.append_array(b.slice(1))
				var at := Vector3(row.decode_float(8), row.decode_float(12), row.decode_float(16))
				if not at.is_finite() or absf(at.x) + absf(at.y) + absf(at.z) > 1e6:
					return
				players[who].row = row
				players[who].at = at
				show_row(row, 0)
			CHAT:
				var v: Variant = read(b)
				if v is String and often(who, "chat", 5):
					var t := tidy(v)
					if t != "":
						everybody(bytes(CHAT, [who, t]))
						said.emit(who, t)
			VOICE:
				if b.size() == 1 + SOUND and often(who, "voice", 70):
					spread(who, b.slice(1))
			WORD:
				var v: Variant = read(b)
				if a_word(v) and players[who].has("at") and v[0].distance_to(players[who].at) < THROW and often(who, "word", 4):
					everybody(bytes(WORD, [who] + v))
					thrown.emit(who, v[0], v[1], v[2])
			WAKE:
				var v: Variant = read(b)
				if (
					a_wake(v)
					and players[who].has("at")
					and (not v[0] in [0, 3] or absf(v[4] - float(clock.call()[0])) < 3.0 and v[1].distance_to(players[who].at) < 12.0)
					and (v[0] != 1 or v[2].distance_to(players[who].at) < 3600.0)
					and (v[0] != 6 or absf(v[1] - float(clock.call()[0])) < 3.0)
					and (v[0] != 8 or v[4].distance_to(players[who].at) < 12.0)
					and (v[0] != 9 or Array(v[1]).all(func(p: Vector3) -> bool: return p.distance_to(players[who].at) < THROW))
					and (v[0] != 10 or v[2].distance_to(players[who].at) < 24.0 and absf(v[5] - float(clock.call()[0])) < 3.0)
					and (v[0] != 11 or absf(v[3] - float(clock.call()[0])) < 3.0)
					and (v[0] != 13 or Array(v[1]).all(func(p: Vector3) -> bool: return p.distance_to(players[who].at) < THROW))
					and (not v[0] in [15, 18] or v[1].distance_to(players[who].at) < 12.0 and absf(v[4] - float(clock.call()[0])) < 3.0)
					and (v[0] != 16 or Array(v[2]).all(func(p: Vector3) -> bool: return p.distance_to(players[who].at) < 60.0))
					and often(who, "wake", 20)
				):
					everybody(bytes(WAKE, [who] + v))
					waked.emit(who, v)
			ASK:
				var v: Variant = read(b)
				if a_wish(v) and players[who].has("at") and often(who, "wish", 90):
					asked.emit(who, v)
			ROLL:
				if (b.size() - 1) % 24 == 0 and players[who].has("at") and often(who, "roll", 45):
					rolled.emit(who, b.slice(1))
			COMMAND:
				var v: Variant = read(b) if b.size() <= 800 and often(who, "command", 5) else null
				if v is String and v.length() <= LONGEST:
					commanded.emit(who, v)
			SKILL_ASK:
				var v: Variant = read(b)
				if a_skill(v, ASKS) and often(who, "skill", 60):
					skill_asked.emit(who, v)
			QUEST_ACT:
				var v: Variant = read(b) if b.size() <= ACT_MOST and often(who, "quest", 10) else null
				if v is Array and v.size() == 2 and v[0] is String and v[1] is Dictionary:
					quest_acted.emit(who, v[0], v[1])
			PONG:
				var v: Variant = read(b)
				if v is int and v <= now and now - v < 10000:
					players[who].ping = now - v
			BYE:
				gone(from[0], int(from.substr(1)), true)
		return
	since = now
	match kind:
		WELCOME:
			var v: Variant = read(b)
			if state == "joining" and v is Array and v.size() == 4:
				state = "visiting"
				gray = false
				may = false
				fights = v[3] == true
				me = int(v[0])
				players = {me: {"name": my_name, "ping": -1}}
				clocked.emit(float(v[1]), float(v[2]))
				changed.emit()
		REFUSED:
			end(str(read(b)))
		PLAYERS:
			var v: Variant = read(b)
			if state != "visiting" or not v is Dictionary:
				return
			var fresh := []
			for id: Variant in v:
				if not id is int:
					continue
				if not players.has(id):
					players[id] = {"name": "", "ping": 0 if id == 1 else -1}
					fresh.append(id)
				players[id].name = clean(str(v[id]))
			for id: int in players.keys():
				if not v.has(id):
					players.erase(id)
					left.emit(id)
			for id: int in fresh:
				joined.emit(id)
			changed.emit()
		PINGS:
			for i in range(1, b.size() - 5, 6):
				var id := b.decode_u32(i)
				if players.has(id):
					players[id].ping = b.decode_s16(i + 4)
		POSES:
			for i in range(1, b.size() - ROW + 1, ROW):
				show_row(b, i)
		PING:
			b[0] = PONG
			send(from, b, false)
		CLOCK:
			var v: Variant = read(b)
			if state == "visiting" and players.has(me) and v is Array and v.size() == 3:
				fights = v[2] == true
				clocked.emit(float(v[0]) + maxf(players[me].ping, 0) / 2000.0, float(v[1]))
		CHAT:
			var v: Variant = read(b)
			if v is Array and v.size() == 2 and v[0] is int and players.has(v[0]):
				said.emit(v[0], tidy(str(v[1])))
		VOICE:
			if b.size() == 5 + SOUND and players.has(b.decode_u32(1)):
				voiced.emit(b.decode_u32(1), b.slice(5))
		WORD:
			var v: Variant = read(b)
			if v is Array and v.size() == 4 and v[0] is int and v[0] != me and players.has(v[0]) and a_word(v.slice(1)):
				thrown.emit(v[0], v[1], v[2], v[3])
		WAKE:
			var v: Variant = read(b)
			if v is Array and v.size() > 1 and v[0] is int and v[0] != me and players.has(v[0]) and a_wake(v.slice(1)):
				waked.emit(v[0], v.slice(1))
		THINGS:
			var v: Variant = read(b)
			if state == "visiting" and v is Array and v.size() > 1 and v[0] is int:
				told.emit(v)
		SKILL:
			var v: Variant = read(b)
			if state == "visiting" and a_skill(v, SAYS):
				skill_told.emit(v)
		ROLL:
			if state == "visiting" and (b.size() - 1) % 24 == 0:
				rolled.emit(0, b.slice(1))
		QUEST_STATE:
			var v: Variant = read(b) if state == "visiting" and b.size() <= QUEST_MOST else null
			if v is Dictionary:
				quest_told.emit(v)
		ORDER:
			var v: Variant = read(b)
			if state == "visiting" and an_order(v):
				if v[0] == "may":
					may = v[1]
				ordered.emit(v)
		BYE:
			end("The host has closed this world.")


const THROW := 70.0  # metres: no word flies farther, whatever a message says


static func a_word(v: Variant) -> bool:  # goal, normal, power
	if not (v is Array and v.size() == 3 and v[0] is Vector3 and v[1] is Vector3 and v[2] is float):
		return false
	return v[0].is_finite() and v[1].is_finite() and absf(v[1].length() - 1.0) < 0.01 and v[2] >= 0.0 and v[2] <= 1.0


func throw(goal: Vector3, normal: Vector3, power: float) -> void:
	if state == "visiting":
		send(way_out(), bytes(WORD, [goal, normal, power]))
	elif together():
		everybody(bytes(WORD, [me, goal, normal, power]))


# The gravest words. The storm (words/wake.gd): [0, where they stand, which way they look, a number for its luck, the time of the first thrust], [1, number of the bolt, where it strikes, how many seconds after the first thrust] or [2], broken off.
# "tak mor" (words/rift.gd): [3, like 0], [4, which way it tears] or [5]
# "rag mulu" (words/ward.gd): [6, the time of the first thrust], [7] broken off, [8, who carries it, number of the word, who sent the blow, where it was caught]: this one comes from whoever would have been hit
# "take" (words/many.gd): [9, five goals, five normals, power]
# "taki" (words/later.gd): [10, its number, where, normal, which way they look, when], [11, whose, its number, when it was set off]: this one comes from whoever stepped on it
# "taku" (words/guard.gd): [12, how strong the blow was that it caught, out of which direction], [13, goals, normals, power] let go, up to four, or [14] it broke
# "gar" (words/fire.gd): [15, where it begins, which way it runs, how far it may come, when], then again and again, as they lead it, [16, number of the next point, the points of its way, how long it is at the end, -1 before that], or [17]: this player has caught fire
# "ren" (words/voice.gd): [18, where they stand, which way they look, how far it goes, when]
static func a_wake(v: Variant) -> bool:
	if not (v is Array and v.size() > 0 and v[0] is int):
		return false
	match v[0]:
		0:
			return (
				v.size() == 5
				and v[1] is Vector3
				and v[2] is float
				and v[3] is int
				and v[4] is float
				and v[1].is_finite()
				and is_finite(v[2])
				and is_finite(v[4])
				and v[4] >= 0.0
			)
		1:
			return (
				v.size() == 4
				and v[1] is int
				and v[1] >= 0
				and v[1] < 9
				and v[2] is Vector3
				and v[2].is_finite()
				and v[3] is float
				and v[3] > 4.0
				and v[3] < 17.0
			)
		3:
			return (
				v.size() == 5
				and v[1] is Vector3
				and v[2] is float
				and v[3] is int
				and v[4] is float
				and v[1].is_finite()
				and is_finite(v[2])
				and is_finite(v[4])
				and v[4] >= 0.0
			)
		4:
			return v.size() == 2 and v[1] is float and is_finite(v[1])
		6:
			return v.size() == 2 and v[1] is float and is_finite(v[1]) and v[1] >= 0.0
		8:
			return (
				v.size() == 5
				and v[1] is int
				and v[2] is int
				and v[2] >= 0
				and v[2] < 9
				and v[3] is int
				and v[4] is Vector3
				and v[4].is_finite()
			)
		9:
			return (
				v.size() == 4
				and v[1] is PackedVector3Array
				and v[2] is PackedVector3Array
				and v[3] is float
				and v[1].size() == 5
				and v[2].size() == 5
				and Array(v[1]).all(func(p: Vector3) -> bool: return p.is_finite())
				and Array(v[2]).all(func(p: Vector3) -> bool: return p.is_finite() and absf(p.length() - 1.0) < 0.01)
				and v[3] >= 0.0
				and v[3] <= 1.0
			)
		10:
			return (
				v.size() == 6
				and v[1] is int
				and v[2] is Vector3
				and v[3] is Vector3
				and v[4] is float
				and v[5] is float
				and v[2].is_finite()
				and v[3].is_finite()
				and absf(v[3].length() - 1.0) < 0.01
				and is_finite(v[4])
				and is_finite(v[5])
				and v[5] >= 0.0
			)
		11:
			return v.size() == 4 and v[1] is int and v[2] is int and v[3] is float and is_finite(v[3]) and v[3] >= 0.0
		15, 18:
			return (
				v.size() == 5
				and v[1] is Vector3
				and v[2] is float
				and v[3] is float
				and v[4] is float
				and v[1].is_finite()
				and is_finite(v[2])
				and v[3] >= 1.0
				and v[3] <= 18.1
				and is_finite(v[4])
				and v[4] >= 0.0
			)
		16:
			return (
				v.size() == 4
				and v[1] is int
				and v[1] >= 1
				and v[2] is PackedVector3Array
				and v[1] + v[2].size() <= 20
				and Array(v[2]).all(func(p: Vector3) -> bool: return p.is_finite())
				and v[3] is float
				and (v[3] == -1.0 or v[3] >= 0.0 and v[3] <= 19.0)
			)
		12:
			return (
				v.size() == 3
				and v[1] is float
				and v[1] >= 0.0
				and v[1] <= 3.0
				and v[2] is Vector3
				and v[2].is_finite()
				and absf(v[2].length() - 1.0) < 0.01
			)
		13:
			return (
				v.size() == 4
				and v[1] is PackedVector3Array
				and v[2] is PackedVector3Array
				and v[3] is float
				and v[1].size() <= 4
				and v[2].size() == v[1].size()
				and Array(v[1]).all(func(p: Vector3) -> bool: return p.is_finite())
				and Array(v[2]).all(func(p: Vector3) -> bool: return p.is_finite() and absf(p.length() - 1.0) < 0.01)
				and v[3] >= 0.0
				and v[3] <= 1.0
			)
		2, 5, 7, 14, 17:
			return v.size() == 1
	return false


func wake(v: Array) -> void:
	if state == "visiting":
		send(way_out(), bytes(WAKE, v))
	elif together():
		everybody(bytes(WAKE, [me] + v))


# ---- things (hom/share.gd). What a guest may ask for: [0 PUT, number, kind, where, how fast, how it turns, 0 free 1 laid down 2 lies still 3 comes out of a tear, what of the land it was],
# [1 TAKE, number, for a work, which stone of the path or -1], [2 USED, numbers], [3 CLAIM, number], [4 REST, number, where, laid down], [5 LAND, "pull" or "pick", which], [7 BLOW, where on the tree]
static func a_wish(v: Variant) -> bool:
	if not (v is Array and v.size() > 1 and v[0] is int):
		return false
	var whole := func(t: Variant) -> bool: return t is Transform3D and t.is_finite() and absf(absf(t.basis.determinant()) - 1.0) < 0.05
	match v[0]:
		0:
			return (
				v.size() == 8
				and v[1] is int
				and v[1] > 0
				and v[1] < 1 << 32
				and v[2] is String
				and whole.call(v[3])
				and v[4] is Vector3
				and v[4].is_finite()
				and v[5] is Vector3
				and v[5].is_finite()
				and v[6] is int
				and v[6] >= 0
				and v[6] <= 3
				and v[7] is Array
				and (v[7].is_empty() or v[7].size() == 2 and v[7][0] is String and v[7][1] is int)
			)
		1:
			return v.size() == 4 and v[1] is int and v[2] is bool and v[3] is int
		2:
			return v.size() == 2 and v[1] is PackedInt64Array and v[1].size() <= 12
		3:
			return v.size() == 2 and v[1] is int
		4:
			return v.size() == 4 and v[1] is int and whole.call(v[2]) and v[3] is bool
		5:
			return v.size() == 3 and v[1] is String and v[2] is int
		7:
			return v.size() == 2 and v[1] is Vector3 and v[1].is_finite()
	return false


func wish(v: Array) -> void:  # the host asks itself
	if state == "visiting":
		send(way_out(), bytes(ASK, v))
	elif state == "hosting":
		asked.emit(me, v)


func tells(v: Array, to := 0) -> void:  # the host has decided. to: only this one
	if to == me:
		told.emit(v)
		return
	var b := bytes(THINGS, v)
	for k: String in links:
		if links[k] > 0 and (to == 0 or links[k] == to):
			send(k, b)
	if to == 0:
		told.emit(v)


# ---- the skills of the Desert Sorcerer (skills/judge.gd). What stands in a message, by its first number: there it is written what each means
const ASKS := [
	[TYPE_PACKED_INT32_ARRAY],
	[TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3],
	[TYPE_VECTOR3, TYPE_VECTOR3],
	[TYPE_VECTOR3, TYPE_VECTOR3],
	[],
	[TYPE_INT, TYPE_FLOAT],
	[TYPE_FLOAT],
	[TYPE_BOOL],
	[],
	[TYPE_VECTOR3, TYPE_VECTOR3]
]
const SAYS := [
	[TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT, TYPE_FLOAT, TYPE_BOOL, TYPE_BOOL, TYPE_FLOAT],
	[TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT],
	[TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_VECTOR3],
	[TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL, TYPE_FLOAT],
	[TYPE_INT, TYPE_INT],
	[TYPE_INT, TYPE_INT, TYPE_VECTOR3],
	[TYPE_INT, TYPE_STRING],
	[TYPE_INT, TYPE_FLOAT],
	[TYPE_INT, TYPE_BOOL],
	[TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_PACKED_INT32_ARRAY],
	[TYPE_INT, TYPE_INT, TYPE_INT, TYPE_BOOL, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT]
]


static func a_skill(v: Variant, all: Array) -> bool:
	if not (v is Array and v.size() > 0 and v[0] is int and v[0] >= 0 and v[0] < all.size() and v.size() == all[v[0]].size() + 1):
		return false
	for i in all[v[0]].size():
		var x: Variant = v[i + 1]
		if typeof(x) != all[v[0]][i] or x is float and not is_finite(x) or x is Vector3 and not x.is_finite():
			return false
		if x is PackedInt32Array and x.size() > (64 if all == SAYS else 8):  # everybody in an arena, or the chosen skills
			return false
	return true


func skill_ask(v: Array) -> void:  # a guest to the host
	if state == "visiting":
		send(way_out(), bytes(SKILL_ASK, v))


func skill_tell(v: Array, to := 0) -> void:  # the host to its guests. to: only this one
	if state != "hosting":
		return
	var b := bytes(SKILL, v)
	for k: String in links:
		if links[k] > 0 and (to == 0 or links[k] == to):
			send(k, b)


func roll(rows: PackedByteArray, to := 0) -> void:  # nobody misses one of these: the next one comes soon
	var b := PackedByteArray([ROLL])
	b.append_array(rows)
	if state == "visiting":
		send(way_out(), b, false)
		return
	for k: String in links:
		if links[k] == to:
			send(k, b, false)


func quest_act(action: String, args: Dictionary) -> void:  # a guest to the host, at most ten a second
	if state == "visiting":
		send(way_out(), bytes(QUEST_ACT, [action, args]))


func quest_tell(id: int, news: Dictionary) -> void:  # the host to one guest
	var b := bytes(QUEST_STATE, news)
	if state != "hosting" or b.size() > QUEST_MOST:
		return
	for k: String in links:
		if links[k] == id:
			send(k, b)


# ---- the host and one guest (dev/others.gd): ["skill", which or "all"], ["clear"], ["thing", kind, how many], ["tp", where, beside whoever stands there],
# ["shards", how many God Shards more], ["may", use commands or no longer], ["says", the answer to a command]
static func an_order(v: Variant) -> bool:
	if not (v is Array and v.size() > 0 and v[0] is String):
		return false
	match v[0]:
		"skill", "says":
			return v.size() == 2 and v[1] is String
		"may":
			return v.size() == 2 and v[1] is bool
		"shards":
			return v.size() == 2 and v[1] is int and v[1] >= 1 and v[1] <= 12
		"clear":
			return v.size() == 1
		"thing":
			return v.size() == 3 and v[1] is String and v[2] is int and v[2] >= 1 and v[2] <= 64
		"tp":
			return v.size() == 3 and v[1] is Vector3 and v[1].is_finite() and v[1].length() < 1e6 and v[2] is bool
	return false


func guests() -> Array:  # host: the numbers of all who are here by a line of their own
	return links.values().filter(func(id: int) -> bool: return id > 0 and players.has(id)) if state == "hosting" else []


func order(id: int, v: Array) -> void:
	for k: String in links:
		if state == "hosting" and links[k] == id:
			send(k, bytes(ORDER, v))


func command(text: String) -> void:  # a guest who may
	if state == "visiting":
		send(way_out(), bytes(COMMAND, text.left(LONGEST)))


func put_out(id: int, why: String) -> void:  # the host sends somebody away. They read why, a moment later the line is cut
	if state != "hosting" or id == me:
		return
	for k: String in links:
		if links[k] != id:
			continue
		send(k, bytes(REFUSED, why))
		links[k] = 0
		leaving[k] = Time.get_ticks_msec() + 1000
		players.erase(id)
		left.emit(id)
		tell()
		changed.emit()
		return


static func tidy(t: String) -> String:
	return (
		t
		. left(LONGEST * 2)
		. replace("\n", " ")
		. replace("\t", " ")
		. strip_escapes()
		. replace("\u2028", " ")
		. replace("\u2029", " ")
		. replace("\u202e", "")
		. strip_edges()
		. left(LONGEST)
	)


func often(who: int, what: String, most: int) -> bool:  # at most so many a second from one player
	var k := [who, what, Time.get_ticks_msec() / 1000]
	if burst.size() > 500:
		burst.clear()
	burst[k] = int(burst.get(k, 0)) + 1
	return burst[k] <= most


func say(text: String) -> void:
	text = tidy(text)
	if text == "" or not together():
		return
	if state == "visiting":
		send(way_out(), bytes(CHAT, text))
	else:
		everybody(bytes(CHAT, [1, text]))
		said.emit(1, text)


func speak(sound: PackedByteArray) -> void:
	if state == "visiting":
		var b := PackedByteArray([VOICE])
		b.append_array(sound)
		send(way_out(), b, false)
	elif state == "hosting":
		spread(1, sound)


func spread(who: int, sound: PackedByteArray) -> void:  # a voice goes only to those within earshot; nobody else gets the data
	var from: Variant = pose.call()[0] if who == 1 else players[who].get("at")
	if from == null:
		return
	if who != 1 and hears(who, 1, from, pose.call()[0]):
		voiced.emit(who, sound)
	var b := PackedByteArray([VOICE, 0, 0, 0, 0])
	b.encode_u32(1, who)
	b.append_array(sound)
	for k: String in links:
		var id: int = links[k]
		if id > 0 and id != who and players[id].has("at") and hears(who, id, from, players[id].at):
			send(k, b, false)


func hears(who: int, id: int, from: Vector3, to: Vector3) -> bool:
	return from.distance_to(to) < EARSHOT and not (apart.is_valid() and apart.call(who, id, from))


func show_row(b: PackedByteArray, i: int) -> void:
	var id := b.decode_u32(i)
	if id != me and players.has(id):
		moved.emit(
			id,
			b.decode_u32(i + 4),
			Vector3(b.decode_float(i + 8), b.decode_float(i + 12), b.decode_float(i + 16)),
			b.decode_u16(i + 20) / 65536.0 * TAU,
			b.decode_u16(i + 22) / 100.0,
			b[i + 24],
			Vector3(b.decode_u16(i + 25) / 1000.0, b[i + 27] / 100.0, b[i + 28]),
			b.decode_u16(i + 29) / 500.0,  # the numbers of the hands go beyond 65 (figure/gestures.gd)
			mini(b[i + 31], 100),
			Vector3(b[i + 32], b.decode_u16(i + 33) / 1000.0, b.decode_s8(i + 35) / 80.0)
		)


func my_row() -> PackedByteArray:
	var p: Array = pose.call()
	var b := PackedByteArray()
	b.resize(ROW - 4)
	b.encode_u32(0, Time.get_ticks_msec())
	b.encode_float(4, p[0].x)
	b.encode_float(8, p[0].y)
	b.encode_float(12, p[0].z)
	b.encode_u16(16, int(fposmod(p[1], TAU) / TAU * 65536.0) & 65535)
	b.encode_u16(18, clampi(int(p[2] * 100.0), 0, 65535))
	b[20] = int(p[3])
	b.encode_u16(21, clampi(roundi(p[4].x * 1000.0), 0, 65535))
	b[23] = clampi(roundi(p[4].y * 100.0), 0, 255)
	b[24] = clampi(int(p[4].z), 0, 255)
	b.encode_u16(25, clampi(ceili(p[5] * 500.0), 0, 65535))
	b[27] = clampi(int(p[6]), 0, 100)
	b[28] = clampi(int(p[7].x), 0, 255)
	b.encode_u16(29, clampi(roundi(p[7].y * 1000.0), 0, 65535))
	b.encode_s8(31, clampi(roundi(p[7].z * 80.0), -127, 127))
	return b


func _process(dt: float) -> void:
	if not old.is_empty():
		clear_old(Time.get_ticks_msec())
	for way: String in ["l", "w"]:
		var p: MultiplayerPeer = lan if way == "l" else web
		if p == null:
			continue
		p.poll()
		while p != null and p == (lan if way == "l" else web) and p.get_available_packet_count() > 0:
			var from := p.get_packet_peer()
			take(way + str(from), p.get_packet())
		if way == "l" and p == lan and state == "joining" and p.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			end("Nobody answers at this address.")
	var now := Time.get_ticks_msec()
	if ear:
		listen()
	if state == "joining" and now > until:
		end("The host could not be reached. Is the world still open?")
	if not together():
		return
	if state == "visiting" and now - since > QUIET:
		end("The connection to the host is lost.")
		return
	tick -= dt
	if tick > 0.0:
		return
	tick = maxf(tick + TICK, 0.0)
	beat += 1
	if state == "visiting":
		var m := PackedByteArray([MOVE])
		m.append_array(my_row())
		send(way_out(), m, false)
		return
	for k: String in links.keys():
		if now - heard[k] > QUIET or now > leaving.get(k, now):
			gone(k[0], int(k.substr(1)), true)
	if not links.is_empty():
		pass_on()
	var c: Array = clock.call()
	if beat % 40 == 0 or c[1] != ahead and beat % 2 == 0:
		ahead = c[1]
		everybody(bytes(CLOCK, c + [fights]), false)
	if beat % 20 == 0:
		for k: String in links:
			if links[k] > 0:
				send(k, bytes(PING, now), false)
		var b := PackedByteArray([PINGS])
		for id: int in players:
			var i := b.size()
			b.resize(i + 6)
			b.encode_u32(i, id)
			b.encode_s16(i + 4, players[id].ping)
		everybody(b)
		changed.emit()
	if public and code != "" and now > next_notice:
		next_notice = now + 30000
		announce(true)
	if shout and now > next_shout:  # tells the own network that a world is open
		next_shout = now + 1500
		var b := JSON.stringify({"windhalos": PROTOCOL, "name": my_name, "players": players.size()}).to_utf8_buffer()
		for a: String in ["255.255.255.255", "127.0.0.1"]:
			shout.set_dest_address(a, CALL)
			shout.put_packet(b)


func pass_on() -> void:  # those near a player 20 times a second, those far away twice
	var id_ := PackedByteArray()
	id_.resize(4)
	id_.encode_u32(0, 1)
	var mine := my_row()
	id_.append_array(mine)
	players[1].row = id_
	players[1].at = pose.call()[0]
	for k: String in links:
		var who: int = links[k]
		if who == 0:
			continue
		var here: Vector3 = players[who].get("at", Vector3.ZERO)
		var b := PackedByteArray([POSES])
		for id: int in players:
			var q: Dictionary = players[id]
			if id == who or not q.has("row") or (id + beat) % 10 != 0 and here.distance_squared_to(q.at) > NEAR * NEAR:
				continue
			b.append_array(q.row)
			if b.size() > 1100:
				send(k, b, false)
				b = PackedByteArray([POSES])
		if b.size() > 1:
			send(k, b, false)


# ---- public worlds: a list in the invite service. Only what stands here is sent: code, the host's player name, number of players
func ask(node: HTTPRequest, what: String, body: Dictionary) -> void:
	node.request(
		Invite.service_url() + "/v2/worlds/" + what, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body)
	)


func announce(there: bool) -> void:
	if post == null:
		post = HTTPRequest.new()
		post.timeout = 8.0
		add_child(post)
		post.request_completed.connect(_announced)
	post.cancel_request()
	ask(
		post,
		"announce" if there else "withdraw",
		{"code": code, "token": invite.token if invite else "", "name": my_name, "players": players.size(), "protocol": PROTOCOL}
	)


func _announced(_r: int, status: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if state != "hosting" or not public:
		return
	var was := code_state
	code_state = "" if status == 200 else "The public list does not answer, so nobody can find this world there. The code works."
	if was != code_state:
		changed.emit()


func browse() -> void:
	if seek == null:
		seek = HTTPRequest.new()
		seek.timeout = 8.0
		seek.body_size_limit = 65536
		add_child(seek)
		seek.request_completed.connect(_found)
	if seek.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		ask(seek, "list", {"protocol": PROTOCOL})


func _found(_r: int, status: int, _h: PackedStringArray, b: PackedByteArray) -> void:
	var v: Variant = JSON.parse_string(b.get_string_from_utf8())
	var out := []
	if status != 200 or not v is Dictionary or not v.get("worlds") is Array:
		found.emit([], "The public list does not answer.")
		return
	for w: Variant in v.worlds:
		if w is Dictionary and Invite.is_code(str(w.get("code", ""))):
			out.append({"code": str(w.code), "name": clean(str(w.get("name", ""))), "players": clampi(int(w.get("players", 1)), 1, 9999)})
	found.emit(out, "" if not out.is_empty() else "Nobody has a public world open right now.")


# ---- worlds on the own network
func look_for_worlds(on: bool) -> void:
	worlds.clear()
	if ear:
		ear.close()
		ear = null
	if on:
		ear = PacketPeerUDP.new()
		if ear.bind(CALL) != OK:
			ear = null


func listen() -> void:
	var now := Time.get_ticks_msec()
	var news := false
	while ear and ear.get_available_packet_count() > 0:
		var b := ear.get_packet()
		var a := ear.get_packet_ip()
		if b.size() > 512:
			continue
		var v: Variant = JSON.parse_string(b.get_string_from_utf8())
		if not v is Dictionary or int(v.get("windhalos", 0)) != PROTOCOL:
			continue
		if a == "127.0.0.1" and worlds.values().any(func(w: Dictionary) -> bool: return w.name == clean(str(v.get("name", "")))):
			continue
		news = news or not worlds.has(a) or worlds[a].players != int(v.get("players", 1))
		worlds[a] = {"name": clean(str(v.get("name", ""))), "players": int(v.get("players", 1)), "at": now}
	for a: String in worlds.keys():
		if now - worlds[a].at > 5000:
			worlds.erase(a)
			news = true
	if news:
		changed.emit()


func _exit_tree() -> void:
	stop()
	clear_old(1 << 60)
	look_for_worlds(false)
