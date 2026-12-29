extends RefCounted
# The rules of the quest Remembrance, without a node or a picture. Whoever has the say holds one of these: alone the own game, together the host (net_bridge.gd).
# apply() takes what one player wants to do, tick() lets time pass, snapshot() says what one player may see. A token is the secret of a player and never gets into news or snapshots.
# here: who is in the world now, {token: {id: number in the session, at: place in the world}}; "at" is missing while nobody knows it.
#
# What one can do, and with what. Doing it again changes nothing ("again"). A wrong answer is no refusal: it only says what was wrong.
# hello {rewarded}   take_book: from the lectern, each for themselves   examine_tablet   take_fragment {fragment}   place_fragment {fragment, slot}   request_gust {marker}: the guide goes ahead from this cairn   reach_cairn {cairn}, 1 to 6   inspect_oasis   inspect_canyon
# adjust_obelisk {which, yaw, pitch}, degrees: only turns a mirror; what its light does then is seen by tick()   slide {side, before, index, reset}: a stone in the leaf of the door with 3 x 3 or 4 x 4; before: how the player saw the board, an old one is refused   enter_sanctuary   exit_sanctuary   swap_murals {mural, slot}: this painting to this place
# step_plate {plate, occupied}   leave_echo {plate}   dismiss_echo {plate}   clear_echoes   reset_echo   inspect_shard {slot}   finish_guardian, also when skipped
# settle: an old journey stands on safe sand   visit_kingdom   return_present   leave_run   show_clue {clue}: to those of the own run, not again within CLUE_REST seconds   disconnect
# sun: the last argument of apply() and tick(), what the host's own desert sees now: {hour: 0 to 24, to: the way to the sun}. Without it there is no light. Nothing a player sends can stand for it.
const VERSION := 2  # of what is saved. 1 is still read, see _from_one(); store.gd asks from_dict() for nothing else
const MOST_RUNS := 64
const MOST_PLAYERS := 1000  # when a new one comes, the oldest one who is away and in no run makes room
const Slides := preload("res://remembrance/slides.gd")
const MOST_NAMED := 32  # so many players of a run are named in a snapshot, or it would not fit into one message (session.gd, QUEST_MOST)
const CLUE_REST := 3.0
# The one who goes ahead over the dunes, one for each run. Metres and seconds
const WAY := "res://data/dune/way.json"
const PACE := 2.7  # metres a second on level sand; a walking player makes 4.2
const STOPS := 2.5  # metres a second each second
const PRESSED := 1.22  # so much faster with somebody at its heels
const UPHILL := 1.6  # so much of its pace a slope takes
const STARTS := 2.0  # until it sets off
const WAITS := 12.0  # nobody nearer behind it: it stops
const ON := 7.0  # and goes on when somebody is as near as this
const AWAY := 80.0  # nobody as near as this for so long: it is gone
const PATIENCE := 30.0
const PARTS := 6.0  # so long it still points on after somebody has come to the cairn
const TOLD := 0.5  # between two messages while it walks
# from which stage of the run on a clue may be shown to the others: whoever knows it from an earlier journey does not give it away
const KNOWN := {
	"coord_147w_032n": "tablet",
	"time_1730": "dunes",
	"noon_riddle": "dunes",
	"order_moon_star_sun": "oasis",
	"kingdom_remembered": "kingdom"
}
const SLOTS: Array[String] = ["left", "center", "right"]
const LIES: Array[String] = ["hidden", "found", "placed"]  # a piece only goes on
# accepted; everything else is a refusal
const ACCEPTED: Array[String] = [
	"ok", "again", "wrong_fragment", "not_aligned", "wrong_order", "too_dark", "wrong_hour", "wrong_plate", "false_shard"
]
# from which stage on a member of a run may do it
const FROM := {
	"show_clue": "tablet",
	"take_fragment": "tablet",
	"place_fragment": "tablet",
	"request_gust": "dunes",
	"reach_cairn": "dunes",
	"inspect_oasis": "dunes",
	"inspect_canyon": "oasis",
	"adjust_obelisk": "court",
	"slide": "seal",
	"enter_sanctuary": "hall",
	"swap_murals": "hall",
	"step_plate": "echo",
	"leave_echo": "echo",
	"dismiss_echo": "echo",
	"clear_echoes": "echo",
	"reset_echo": "echo",
	"inspect_shard": "trial",
	"finish_guardian": "guardian",
}
# only this of a run leaves the machine, beside the players and the plates. The true pedestal must never stand here
const SHOWN: Array[String] = [
	"id",
	"stage",
	"fragments",
	"cairn",
	"picture",
	"inscription",
	"oasis_seen",
	"canyon_seen",
	"obelisks",
	"seal_open",
	"murals",
	"hall_open",
	"echo_step",
	"echo_solved",
	"mirage_cleared",
	"cinematic_done",
]
static var quest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://remembrance/quest.json"))
static var stones := []  # of the court, as meets() wants them
static var cups := {}  # which -> [its middle, the way it looks]
static var false_ways := _false_ways()  # for each cairn the way of the false one, radians from +x to +z; null: none is free
static var way := _way()  # for each cairn the way to the next, the last leads to the water: places in the world, about a metre from one to the next
var guides := {}  # id of a run: who goes ahead, see _lead(). Not saved: after loading one calls again
var steps := {}  # id of a run: what its members must hear of the guide after this apply() or tick(), see _step_of()
var runs := {}  # id: run, the oldest first
var players := {}  # token: see _nobody()
var dirty := false  # something has changed that must be saved
var member_of := {}  # token: id of the run
var hold := {}  # id of a run: seconds all four plates are held
var lit := {}  # id of a run: seconds the light of its next mirror has stayed in the cup
var shown := {}  # token: seconds until this one may show a clue again. It counts on when they go, so that coming back does not help
var in_trial := {}  # token: stands in the room of the seven shards
var news := {}
var dice := RandomNumberGenerator.new()


func _init() -> void:
	dice.randomize()


# ---- places
static func place(name: String) -> Vector3:  # in the world
	var p: Dictionary = quest.places[name]
	var o: Array = quest.spaces[p.in]
	return Vector3(o[0] + p.at[0], o[1] + p.at[1], o[2] + p.at[2])


static func _built() -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(WAY)) if FileAccess.file_exists(WAY) else null


static func _false_ways() -> Array:
	var read: Variant = _built()
	return read["false"] if read is Dictionary else []


static func _way() -> Array[PackedVector3Array]:  # out of land/dune/dune_way.py; without the land straight from cairn to cairn
	var o: Array = quest.spaces.desert
	var from := Vector3(o[0], o[1], o[2])
	var out: Array[PackedVector3Array] = []
	var read: Variant = _built()
	for i in int(quest.markers):
		var leg := PackedVector3Array()
		if read is Dictionary:
			for p: Array in read.legs[i]:
				leg.append(from + Vector3(p[0], p[1], p[2]))
		else:
			var a := place("marker_%d" % i)
			var b := place(cairn(i + 1))
			var many := roundi(a.distance_to(b))
			for k in many + 1:
				leg.append(a.lerp(b, float(k) / many))
		out.append(leg)
	return out


static func cairn(i: int) -> String:  # the place of quest.json
	return "marker_%d" % i if i < int(quest.markers) else "bank"


static func long(leg: int) -> float:  # metres, as one counts them on a map
	return float(way[leg].size() - 1)


static func on_way(leg: int, s: float) -> Vector3:
	var p := way[leg]
	var i := clampi(floori(s), 0, p.size() - 2)
	return p[i].lerp(p[i + 1], clampf(s - i, 0.0, 1.0))


static func in_room(at: Vector3, room: String) -> bool:
	var r: Dictionary = quest.rooms[room]
	var o: Array = quest.spaces.sanctuary
	var x: float = at.x - o[0]
	var z: float = at.z - o[2]
	return x >= r.x[0] and x <= r.x[1] and z >= r.z[0] and z <= r.z[1] and absf(at.y - o[1]) < 20.0


static func to_shore(at: Vector3) -> float:  # metres to the water of the oasis
	var o := place("oasis")
	var r: Array = quest.places.oasis.shore
	var d := Vector2(at.x - o.x, at.z - o.z)
	var far := Vector2(d.x / r[0], d.y / r[1]).length()
	return Vector2(d.length() * (1.0 - 1.0 / far) if far > 1.0 else 0.0, at.y - o.y).length()


func _stands(token: String, here: Dictionary, room: String) -> bool:
	var at: Variant = here[token].get("at") if here.has(token) else null
	return at is Vector3 and in_room(at, room)


func _near(token: String, here: Dictionary, action: String, names: Array) -> bool:
	var at: Variant = here[token].get("at")
	return at is Vector3 and names.any(func(n: String) -> bool: return at.distance_to(place(n)) <= quest.reach[action])


# ---- what a message may say
static func _word(args: Dictionary, key: String, of: Array) -> String:
	var v: Variant = args.get(key)
	return v if v is String and v in of else ""


static func _whole(args: Dictionary, key: String, most: int) -> int:  # 0 to most - 1; -1 is none of them
	var v: Variant = args.get(key)
	return v if v is int and v >= 0 and v < most else -1


static func _degrees(args: Dictionary, key: String) -> float:
	var v: Variant = args.get(key)
	return float(v) if (v is float or v is int) and is_finite(v) and absf(v) <= 3600.0 else NAN


# ---- runs and players
func run_of(token: String) -> Dictionary:
	return runs.get(member_of.get(token, ""), {})


func has_shard(token: String, shard: String) -> bool:
	return players.has(token) and shard in players[token].shards


func can_echo(token: String, here: Dictionary) -> bool:  # Memory Echo: lent at the oasis, kept with the shard, and only where the quest has a use for it
	var run := run_of(token)
	return (
		(has_shard(token, quest.shard) or not run.is_empty() and run.oasis_seen)
		and quest.echo_rooms.any(func(r: String) -> bool: return _stands(token, here, r))
	)


# relocate: this journey began before the oasis, the court and the stair moved; at the first step into the desert one is set where it is safe, once
static func _nobody() -> Dictionary:
	return {"book": false, "relocate": false, "sketches": 0, "books": [], "shards": [], "clues": [], "finished": []}


func _me(token: String) -> Dictionary:
	if not players.has(token):
		players[token] = _nobody()
	return players[token]


func merge(token: String, mine: Dictionary, run := "") -> void:  # what a host says about us. Nothing we have is ever taken away
	var me := _me(token)
	me.sketches |= int(mine.get("sketches", 0)) & 3
	if mine.get("book") is bool and mine.book:
		_own_book(me)
	for volume: Variant in mine.get("books", []):
		if volume in ["1", "2", "3"]:
			_put(me.books, volume)
	for c: String in mine.clues:
		if c in quest.clues:
			_put(me.clues, c)
	if mine.rewarded:
		_put(me.shards, quest.shard)
	if mine.finished and run != "":
		_put(me.finished, run.left(32))


func join(other: RefCounted, from: String, to: String) -> void:  # what a second game with the same file has written. from: its token, to: ours, mostly the same. Nothing we have is taken away
	for t: String in other.players:
		var mine := to if t == from else t
		var known := players.has(mine)
		var me := _me(mine)
		if other.players[t].book:
			_own_book(me)
		me.relocate = other.players[t].relocate and (me.relocate or not known)  # done in one game is done
		me.sketches |= other.players[t].sketches
		for k: String in ["books", "clues", "shards", "finished"]:
			for what: String in other.players[t][k]:
				_put(me[k], what)
	for id: String in other.runs:
		var run: Dictionary = other.runs[id]
		run.members = run.members.map(func(t: String) -> String: return to if t == from else t)
		if runs.has(id):
			var ours: Dictionary = runs[id]
			var further: bool = quest.stages.find(run.stage) > quest.stages.find(ours.stage)
			if further:  # the same run, and the other has come further
				_gather(ours, run)
				for k: String in run:
					if not k in ["id", "members", "plates"]:
						ours[k] = run[k]
			if further or _gather(run, ours):
				_go_on(ours)
				lit.erase(id)
				_touch(ours)
		elif runs.size() < MOST_RUNS and not run.members.any(func(t: String) -> bool: return member_of.has(t)):
			runs[id] = run
			for t: String in run.members:
				member_of[t] = id
			dirty = true


static func _gather(from: Dictionary, to: Dictionary) -> bool:  # what was found, laid, caught, reached or finished in one game is so in both
	var any := false
	for f: String in SLOTS:
		if LIES.find(from.fragments[f]) > LIES.find(to.fragments[f]):
			to.fragments[f] = from.fragments[f]
			any = true
	for w: String in quest.obelisks.order:
		if from.obelisks[w].latched and not to.obelisks[w].latched:
			to.obelisks[w] = from.obelisks[w]  # with the angles it was caught at
			any = true
	for side: int in [3, 4]:
		var key := "picture" if side == 3 else "inscription"
		if _whole_board(from, side) and not _whole_board(to, side):
			to[key] = from[key]
			any = true
	if from.cairn > to.cairn:
		to.cairn = from.cairn
		any = true
	return any


func _go_on(run: Dictionary) -> void:  # together two games may have all that a stage asks for
	if quest.stages.find(run.stage) < quest.stages.find("dunes") and _all_placed(run):
		_rise(run, "dunes")
		_learn(run, "noon_riddle")
	if run.stage == "court" and _all_latched(run):
		_rise(run, "seal")
	_opens(run)


func _own_book(me: Dictionary) -> void:
	if not me.book:
		me.book = true
		dirty = true


func _put(list: Array, what: String) -> void:
	if not what in list:
		list.append(what)
		dirty = true


static func _blank() -> Dictionary:
	var o := {}
	for w: String in quest.obelisks.order:
		var start: Array = quest.obelisks[w].start
		o[w] = {"yaw": float(start[0]), "pitch": float(start[1]), "latched": false}
	var plates := {}
	for p: String in quest.plates:
		plates[p] = {"live": [], "echo": ""}
	return {
		"id": "",
		"members": [],
		"stage": "tablet",
		"fragments": {"left": "hidden", "center": "hidden", "right": "hidden"},  # then found, then placed
		"cairn": 0,  # the last one the run has reached behind its guide; as many as there are: the water
		"picture": "",
		"inscription": "",
		"oasis_seen": false,
		"canyon_seen": false,
		"obelisks": o,
		"seal_open": false,
		"murals": quest.murals.duplicate(),
		"hall_open": false,
		"echo_step": 0,
		"plates": plates,  # who stands there, whose echo holds it. Not saved: after loading nobody stands anywhere
		"echo_solved": false,
		"true_pedestal": -1,
		"mirage_cleared": false,
		"cinematic_done": false,
	}


func _new_run(here: Dictionary) -> Dictionary:
	if runs.size() >= MOST_RUNS:  # the oldest one of people who are not here makes room; what they have reached they keep themselves
		for id: String in runs:
			if not runs[id].members.any(func(t: String) -> bool: return here.has(t)):
				for t: String in runs[id].members:
					member_of.erase(t)
					players.erase(t)
				runs.erase(id)
				break
	var run := _blank()
	run.id = "%08x%08x" % [dice.randi(), dice.randi()]
	run.true_pedestal = dice.randi_range(0, int(quest.shard_slots) - 1)
	while run.murals == quest.murals:
		for i in range(run.murals.size() - 1, 0, -1):
			var k := dice.randi_range(0, i)
			var m: String = run.murals[i]
			run.murals[i] = run.murals[k]
			run.murals[k] = m
	runs[run.id] = run
	return run


func _tell(run: Dictionary) -> void:  # its members must see it anew
	if not news.has(run.id):
		news[run.id] = []


func _touch(run: Dictionary) -> void:  # and it must be saved
	dirty = true
	_tell(run)


func _event(run: Dictionary, what: String, token: String, here: Dictionary, more := {}) -> void:
	_tell(run)
	news[run.id].append({"what": what, "who": here[token].id if here.has(token) else 0}.merged(more))


func _rise(run: Dictionary, stage: String) -> void:  # a stage only goes up
	if quest.stages.find(stage) > quest.stages.find(run.stage):
		run.stage = stage
	_touch(run)


func _learn(run: Dictionary, clue: String) -> void:
	for t: String in run.members:
		_put(_me(t).clues, clue)


# ---- what one can do
func apply(token: String, action: String, args: Dictionary, here: Dictionary, sun := {}) -> Dictionary:  # {ok, code, changed, news: {id of a run: [events]}}
	news = {}
	steps = {}
	var was := dirty
	dirty = false
	var code := _do(token, action, args, here, sun)
	var changed := dirty
	dirty = dirty or was
	return {"ok": code in ACCEPTED, "code": code, "changed": changed, "news": news}


func _do(token: String, action: String, args: Dictionary, here: Dictionary, sun: Dictionary) -> String:
	var run := run_of(token)
	if action == "disconnect":
		if not run.is_empty():
			_let_go(run, token)
			_tell(run)
		in_trial.erase(token)
		return "ok"
	if not here.has(token):
		return "stranger"
	match action:
		"hello":
			if not players.has(token) and players.size() >= MOST_PLAYERS:
				for t: String in players:
					if not here.has(t) and not member_of.has(t):
						players.erase(t)
						break
			if args.get("rewarded") is bool and args.rewarded:
				_put(_me(token).shards, quest.shard)
			if not run.is_empty():
				_tell(run)
			return "ok"
		"sketch":
			var side := _whole(args, "side", 5)
			if side not in [3, 4]:
				return "bad_args"
			if not _near(token, here, "sketch", ["wall_" + str(side)]):
				return "too_far"
			_me(token).sketches |= 1 << (side - 3)
			dirty = true
			return "ok"
		"take_book":
			if not _near(token, here, action, ["lectern"]):
				return "too_far"
			if _me(token).book:
				return "again"
			_own_book(_me(token))
			return "ok"
		"read_volume":
			var volume := _word(args, "volume", ["1", "2", "3"])
			if volume.is_empty():
				return "invalid"
			if not _near(token, here, action, ["library"]):
				return "too_far"
			_put(_me(token).books, volume)
			if not run.is_empty():
				_tell(run)
			return "ok"
		"examine_tablet":
			return _examine(run, token, here)
		"settle":  # the game has set this one on safe sand, see relocate
			if not _me(token).relocate:
				return "again"
			_me(token).relocate = false
			dirty = true
			if not run.is_empty():
				_tell(run)
			return "ok"
		"leave_run":
			return _leave(run, token, here)
		"visit_kingdom":
			if not has_shard(token, quest.shard):
				return "too_early"
			return "ok" if _near(token, here, action, ["kingdom_gate", "oasis"]) else "too_far"
		"return_present":  # the ways out ask for nothing, so that nobody is ever locked in
			return "ok" if _near(token, here, action, ["return_arch"]) else "too_far"
		"exit_sanctuary":
			return "ok" if _near(token, here, action, ["stair_up"]) else "too_far"
	if not FROM.has(action):
		return "bad_action"
	if run.is_empty():
		return "no_run"
	if quest.stages.find(run.stage) < quest.stages.find(FROM[action]):
		return "too_early"
	match action:
		"show_clue":
			return _show(run, token, args, here)
		"take_fragment":
			return _take(run, token, args, here)
		"place_fragment":
			return _place(run, token, args, here)
		"request_gust":
			var m := _whole(args, "marker", int(quest.markers))
			if m < 0:
				return "bad_args"
			if not _near(token, here, action, ["marker_%d" % m]):
				return "too_far"
			if m > run.cairn:
				return "too_early"
			return _lead(run, m, token, here)
		"reach_cairn":
			return _reach(run, token, args, here)
		"slide":
			return _slide(run, token, args, here)
		"inspect_oasis":
			return _oasis(run, token, here)
		"adjust_obelisk":
			return _turn(run, token, args, here, sun)
		"inspect_canyon":
			return _canyon(run, token, here)
		"enter_sanctuary":
			return "ok" if _near(token, here, action, ["stair_foot"]) else "too_far"
		"swap_murals":
			return _swap(run, token, args, here)
		"step_plate":
			return _step(run, token, args, here)
		"leave_echo":
			return _leave_echo(run, token, args, here)
		"dismiss_echo":
			var p := _word(args, "plate", quest.plates)
			if p == "":
				return "bad_args"
			if run.plates[p].echo != token:
				return "again"
			run.plates[p].echo = ""
			_touch(run)
			return "ok"
		"clear_echoes":
			return "ok" if _drop_echoes(run, token) else "again"
		"reset_echo":
			return _reset(run, token, here)
		"inspect_shard":
			return _shard(run, token, args, here)
		"finish_guardian":
			return _gift(run, token, here)
	return "bad_action"


func _examine(run: Dictionary, token: String, here: Dictionary) -> String:
	if not _near(token, here, "examine_tablet", ["tablet"]):
		return "too_far"
	if not run.is_empty():
		return "again"
	if not _me(token).book:
		return "too_early"
	run = _beside(token, here)
	if run.is_empty():
		run = _new_run(here)
	run.members.append(token)
	member_of[token] = run.id
	_put(_me(token).clues, "coord_147w_032n")
	_touch(run)
	_event(run, "joined", token, here)
	return "ok"


func _beside(token: String, here: Dictionary) -> Dictionary:  # the run of the nearest one who stands here and has not got far yet
	var best := {}
	var least: float = quest.reach.join_run
	for t: String in here:
		var run := run_of(t)
		if t == token or run.is_empty() or quest.stages.find(run.stage) > quest.stages.find("veyrath") or not here[t].get("at") is Vector3:
			continue
		var d: float = here[t].at.distance_to(here[token].at)
		if d <= least:
			least = d
			best = run
	return best


func _leave(run: Dictionary, token: String, here: Dictionary) -> String:
	if run.is_empty():
		return "again"
	_let_go(run, token)
	run.members.erase(token)
	member_of.erase(token)
	in_trial.erase(token)
	_touch(run)
	_event(run, "left", token, here)
	if run.members.is_empty():
		runs.erase(run.id)
		hold.erase(run.id)
		lit.erase(run.id)
		guides.erase(run.id)
	return "ok"


static func shows(stage: String, clue: String) -> bool:
	return quest.stages.find(stage) >= quest.stages.find(KNOWN.get(clue, "kingdom"))


func _show(run: Dictionary, token: String, args: Dictionary, here: Dictionary) -> String:
	var clue := _word(args, "clue", _me(token).clues)
	if clue == "":
		return "bad_args"
	if not shows(run.stage, clue):
		return "too_early"
	if shown.has(token):
		return "too_soon"
	shown[token] = CLUE_REST
	_event(run, "clue_shown", token, here, {"clue": clue})
	return "ok"


func _take(run: Dictionary, token: String, args: Dictionary, here: Dictionary) -> String:
	var f := _word(args, "fragment", SLOTS)
	if f == "":
		return "bad_args"
	if not _near(token, here, "take_fragment", ["fragment_" + f]):
		return "too_far"
	if run.fragments[f] != "hidden":
		return "again"
	run.fragments[f] = "found"
	_rise(run, "veyrath")
	_event(run, "fragment_found", token, here, {"fragment": f})
	return "ok"


func _place(run: Dictionary, token: String, args: Dictionary, here: Dictionary) -> String:
	var f := _word(args, "fragment", SLOTS)
	var slot := _word(args, "slot", SLOTS)
	if f == "" or slot == "":
		return "bad_args"
	if not _near(token, here, "place_fragment", ["elder_table"]):
		return "too_far"
	if run.fragments[f] == "hidden":
		return "not_found"
	if run.fragments[f] == "placed":
		return "again"
	if f != slot:
		return "wrong_fragment"
	run.fragments[f] = "placed"
	_touch(run)
	_event(run, "fragment_placed", token, here, {"fragment": f})
	if _all_placed(run):
		_rise(run, "dunes")
		_learn(run, "noon_riddle")
		_event(run, "tablet_whole", token, here)
	return "ok"


func _slide(run: Dictionary, token: String, args: Dictionary, here: Dictionary) -> String:  # a stone in one leaf of the door
	var side := _whole(args, "side", 5)
	if side not in [3, 4] or not args.get("before") is String:  # what a guest sends can be anything
		return "bad_args"
	if not _near(token, here, "slide", ["leaf_village" if side == 3 else "leaf_shard"]):
		return "too_far"
	var key := "picture" if side == 3 else "inscription"
	var anew: bool = args.get("reset") is bool and args.reset
	var index := _whole(args, "index", side * side)
	if index < 0 and not anew:
		return "bad_args"
	if run.seal_open or _whole_board(run, side):
		return "again"
	if side == 4 and not _whole_board(run, 3):
		return "too_early"
	if args.before != run[key]:
		return "bad_args"
	var cells := Slides.initial(side) if run[key] == "" else Slides.unpack(run[key], side)
	if anew:
		cells = Slides.initial(side)
	elif not Slides.shift(cells, side, index):
		return "bad_args"
	run[key] = Slides.pack(cells)
	_touch(run)
	_open_door(run, token, here)
	return "ok"


static func _whole_board(run: Dictionary, side: int) -> bool:
	return run["picture" if side == 3 else "inscription"] == Slides.pack(Slides.solved(side))


static func _opens(run: Dictionary) -> bool:  # the mirrors have woken the door, and both its pictures are whole
	if run.stage != "seal" or run.seal_open or not (_whole_board(run, 3) and _whole_board(run, 4)):
		return false
	run.seal_open = true
	run.stage = "hall"
	return true


func _open_door(run: Dictionary, token: String, here: Dictionary) -> void:
	if _opens(run):
		_touch(run)
		_event(run, "seal_opened", token, here)


func _oasis(run: Dictionary, token: String, here: Dictionary) -> String:
	var at: Variant = here[token].get("at")
	if not (at is Vector3 and to_shore(at) <= quest.reach.inspect_oasis):
		return "too_far"
	if run.oasis_seen:
		return "again"
	if run.cairn < int(quest.markers):
		return "too_early"
	run.oasis_seen = true
	_rise(run, "oasis")
	_learn(run, "order_moon_star_sun")
	_event(run, "oasis_seen", token, here)
	return "ok"


func _canyon(run: Dictionary, token: String, here: Dictionary) -> String:
	if not _near(token, here, "inspect_canyon", ["reading_stone"]):
		return "too_far"
	if run.canyon_seen:
		return "again"
	run.canyon_seen = true
	_rise(run, "court")
	_event(run, "canyon_seen", token, here)
	return "ok"


# ---- the one who goes ahead
func _lead(run: Dictionary, leg: int, token: String, here: Dictionary) -> String:
	var g: Dictionary = guides.get(run.id, {})
	if not g.is_empty() and g.leg == leg and not g.waits:  # somebody of the run is walking behind it
		return "again"
	# s: metres it has made on its leg; v: how fast; lone: seconds nobody was near; rest: seconds since it had nothing more to do here; told: seconds since its members have heard of it
	guides[run.id] = {"leg": leg, "s": 0.0, "v": 0.0, "waits": false, "starts": STARTS, "lone": 0.0, "rest": 0.0, "told": 0.0}
	steps[run.id] = _step_of(guides[run.id])
	_event(run, "gust", token, here, {"marker": leg})
	return "ok"


func _reach(run: Dictionary, token: String, args: Dictionary, here: Dictionary) -> String:
	var c := _whole(args, "cairn", int(quest.markers) + 1)
	if c < 1:
		return "bad_args"
	if not _near(token, here, "reach_cairn", [cairn(c)]):
		return "too_far"
	if c <= run.cairn:
		return "again"
	if c != run.cairn + 1 or guides.get(run.id, {}).get("leg", -1) != run.cairn:
		return "too_early"
	run.cairn = c
	_touch(run)
	_event(run, "cairn", token, here, {"cairn": c})
	return "ok"


static func _step_of(g: Dictionary) -> PackedInt32Array:  # leg, centimetres, centimetres a second, 1: it waits, 2: it is at the end of its leg
	var arrived: bool = g.s >= long(g.leg)
	return PackedInt32Array([g.leg, roundi(g.s * 100.0), roundi(g.v * 100.0), (1 if g.waits else 0) + (2 if arrived else 0)])


static func read_step(v: Variant) -> PackedInt32Array:  # one from the net; empty: there is no guide, or this says nothing
	if (
		v is PackedInt32Array
		and v.size() == 4
		and v[0] >= 0
		and v[0] < way.size()
		and v[1] >= 0
		and v[1] <= long(v[0]) * 100.0
		and v[2] >= 0
		and v[2] <= 1000
	):
		return v
	return PackedInt32Array()


func _go_ahead(run: Dictionary, dt: float, here: Dictionary) -> void:
	var g: Dictionary = guides[run.id]
	var at := on_way(g.leg, g.s)
	var end := way[g.leg][-1]
	var near := INF
	var ahead := false  # whoever is nearer to the end than the guide is not behind it
	for t: String in run.members:
		var p: Variant = here[t].get("at") if here.has(t) else null
		if p is Vector3 and p.is_finite():
			var d := Vector2(p.x - at.x, p.z - at.z).length()
			if d < near:
				near = d
				ahead = Vector2(p.x - end.x, p.z - end.z).length() < Vector2(at.x - end.x, at.z - end.z).length()
	ahead = ahead and near < AWAY * 2.5  # whoever has run on to the next stone sees it come
	g.lone = g.lone + dt if near > AWAY and not ahead else 0.0
	var arrived: bool = g.s >= long(g.leg)
	if arrived and run.cairn > g.leg and near <= WAITS:
		g.rest += dt
	if g.lone > PATIENCE or g.rest > PARTS:
		guides.erase(run.id)
		steps[run.id] = PackedInt32Array()
		return
	var waited: bool = g.waits
	g.starts = maxf(g.starts - dt, 0.0)
	g.waits = arrived or not ahead and near > (ON if waited else WAITS)
	var to := 0.0
	if not g.waits and g.starts <= 0.0:
		var up := on_way(g.leg, g.s + 1.0).y - on_way(g.leg, g.s - 1.0).y
		to = PACE * (1.0 - UPHILL * clampf(up * 0.5, 0.0, 0.25)) * remap(clampf(near, 3.0, 7.0), 3.0, 7.0, PRESSED, 1.0)
	g.v = 0.0 if arrived else move_toward(g.v, to, dt * STOPS)
	g.s = minf(g.s + g.v * dt, long(g.leg))
	g.told += dt
	if g.told > (TOLD if g.v > 0.0 else 2.0) - 0.01 or g.waits != waited:
		g.told = 0.0
		steps[run.id] = _step_of(g)


# ---- the court: mirrors, cups and the sun. court.gd draws with the same functions, so that what one sees and what counts are one ray
static func noon() -> Dictionary:
	var n: Array = quest.light.noon
	return {"hour": 12.0, "to": Vector3(n[0], n[1], n[2])}


static func pivot(which: String) -> Vector3:  # the point a mirror turns round; its light goes out from here
	return place("obelisk_" + which) + Vector3.UP * quest.obelisks.pivot


static func faces(which: String) -> Vector3:  # the way a cup looks
	return Vector3.BACK.rotated(Vector3.UP, deg_to_rad(quest.places["cup_" + which].turn))


static func cup(which: String) -> Vector3:  # its middle
	return place("cup_" + which) + Vector3.UP * quest.cup.high + faces(which) * quest.cup.ahead


static func normal(yaw: float, pitch: float) -> Vector3:  # of a mirror; pitch: up from level
	return Basis.from_euler(Vector3(-deg_to_rad(pitch), deg_to_rad(yaw), 0.0)) * Vector3.BACK


static func thrown(n: Vector3, to_sun: Vector3) -> Vector3:  # where a mirror sends the sun: R = I - 2 (I.N) N, and I = -S
	return (n * 2.0 * n.dot(to_sun) - to_sun).normalized()


static func aim(which: String, to_sun: Vector3) -> Vector2:  # yaw and pitch that send the sun into its cup. For tests and pictures, no player hears it
	var n := (to_sun + (cup(which) - pivot(which)).normalized()).normalized()
	return Vector2(fposmod(rad_to_deg(atan2(n.x, n.z)), 360.0), rad_to_deg(asin(n.y)))


# What a ray meets first among the stones of the court: {far: metres, INF for nothing, cup: whose, or ""}. but: the thing it starts from
static func meets(from: Vector3, way_: Vector3, but := "") -> Dictionary:
	if stones.is_empty():
		_lay_stones()
	var far := INF
	var into := ""
	for w: String in cups:
		var to: Vector3 = cups[w][1]
		var against := way_.dot(to)
		if against > -0.001:  # it comes from behind, or along the face
			continue
		var middle: Vector3 = cups[w][0]
		var t := (middle - from).dot(to) / against
		if t > 0.0 and t < far and (from + way_ * t).distance_to(middle) <= quest.cup.radius:
			far = t
			into = w
	var flat := Vector2(way_.x, way_.z)
	var long_ := flat.length()
	var start := Vector2(from.x, from.z)
	for q: Array in stones:
		var aside: Vector2 = q[1] - start
		if absf(flat.cross(aside)) > q[2] * long_ + 0.001 or aside.dot(flat) < -q[2]:  # it passes this one by: so do most
			continue
		if q[0] == but or into != "" and q[0] == "cup_" + into:
			continue
		var t := _pillar(Vector3(-aside.x, from.y - q[3], -aside.y), way_, q[4])
		if t < far:
			far = t
			into = ""
	return {"far": far, "cup": into}


static func _lay_stones() -> void:  # once out of quest.json: a ray is asked for in every picture
	var o := place("court")
	for w: String in quest.obelisks.order:
		cups[w] = [cup(w), faces(w)]
	for q: Dictionary in quest.solids:
		stones.append([q.of, Vector2(q.at[0] + quest.spaces.desert[0], q.at[1] + quest.spaces.desert[2]), float(q.wide), o.y, q])


static func _pillar(from: Vector3, way_: Vector3, q: Dictionary) -> float:  # an upright round one with a flat top and bottom; from: seen from its foot
	var a := way_.x * way_.x + way_.z * way_.z
	var b := from.x * way_.x + from.z * way_.z
	var c: float = from.x * from.x + from.z * from.z - q.wide * q.wide
	var enter := 0.0
	var leave := INF
	if a > 1e-9:
		var d := b * b - a * c
		if d < 0.0:
			return INF
		enter = maxf((-b - sqrt(d)) / a, 0.0)
		leave = (-b + sqrt(d)) / a
	elif c > 0.0:
		return INF
	if absf(way_.y) > 1e-9:
		var low: float = (q.from - from.y) / way_.y
		var high: float = (q.to - from.y) / way_.y
		enter = maxf(enter, minf(low, high))
		leave = minf(leave, maxf(low, high))
	elif from.y < q.from or from.y > q.to:
		return INF
	return enter if enter <= leave else INF


static func is_sun(sun: Dictionary) -> bool:
	return sun.get("to") is Vector3 and sun.to.is_finite() and sun.to.y > 0.0 and sun.get("hour") is float


static func in_window(sun: Dictionary) -> bool:
	return is_sun(sun) and sun.hour >= quest.light.window[0] and sun.hour < quest.light.window[1]


static func light(which: String, yaw: float, pitch: float, sun: Dictionary) -> String:  # what the light of a mirror does now: "ok" is in its cup, at the right hour
	if not is_sun(sun):
		return "too_dark"
	var n := normal(yaw, pitch)
	if n.dot(sun.to) <= 0.0 or meets(pivot(which), sun.to, "obelisk_" + which).far != INF:
		return "too_dark"
	if meets(pivot(which), thrown(n, sun.to), "obelisk_" + which).cup != which:
		return "not_aligned"
	return "ok" if in_window(sun) else "wrong_hour"


static func _next(run: Dictionary) -> String:  # the mirror whose turn it is, "" when all are caught
	for w: String in quest.obelisks.order:
		if not run.obelisks[w].latched:
			return w
	return ""


func _turn(run: Dictionary, token: String, args: Dictionary, here: Dictionary, sun: Dictionary) -> String:
	var w := _word(args, "which", quest.obelisks.order)
	var yaw := _degrees(args, "yaw")
	var pitch := _degrees(args, "pitch")
	if w == "" or is_nan(yaw) or is_nan(pitch) or absf(pitch) > quest.obelisks.pitch_most:
		return "bad_args"
	if not _near(token, here, "adjust_obelisk", ["obelisk_" + w]):
		return "too_far"
	var o: Dictionary = run.obelisks[w]
	if o.latched:
		return "again"
	yaw = snappedf(fposmod(yaw, 360.0), 0.01)
	pitch = snappedf(pitch, 0.01)
	if o.yaw != yaw or o.pitch != pitch:
		o.yaw = yaw
		o.pitch = pitch
		if w == _next(run):
			lit.erase(run.id)
		_touch(run)
	var code := light(w, yaw, pitch, sun)
	return "wrong_order" if code == "ok" and w != _next(run) else code


func _shine(run: Dictionary, dt: float, here: Dictionary, sun: Dictionary) -> void:  # wherever its members are: a mirror needs nobody beside it
	var w := _next(run) if run.stage == "court" else ""
	if w == "" or not in_window(sun) or light(w, run.obelisks[w].yaw, run.obelisks[w].pitch, sun) != "ok":
		lit.erase(run.id)
		return
	lit[run.id] = lit.get(run.id, 0.0) + dt
	if lit[run.id] < quest.light.steady - 0.001:
		return
	lit.erase(run.id)
	run.obelisks[w].latched = true
	_touch(run)
	_event(run, "obelisk", "", here, {"which": w})
	if _all_latched(run):
		_rise(run, "seal")
		_open_door(run, "", here)  # whoever finished both boards before there was a door


static func _all_placed(run: Dictionary) -> bool:
	return run.fragments.values().all(func(s: String) -> bool: return s == "placed")


static func _all_latched(run: Dictionary) -> bool:
	return run.obelisks.values().all(func(o: Dictionary) -> bool: return o.latched)


func _swap(run: Dictionary, token: String, args: Dictionary, here: Dictionary) -> String:
	var m := _word(args, "mural", quest.murals)
	var slot := _whole(args, "slot", run.murals.size())
	if m == "" or slot < 0:
		return "bad_args"
	var from: int = run.murals.find(m)
	if not _near(token, here, "swap_murals", ["mural_%d" % slot, "mural_%d" % from]):
		return "too_far"
	if run.hall_open or from == slot:
		return "again"
	run.murals[from] = run.murals[slot]
	run.murals[slot] = m
	_touch(run)
	_event(run, "murals", token, here)
	if run.murals == quest.murals:
		run.hall_open = true
		_rise(run, "echo")
		_event(run, "hall_opened", token, here)
	return "ok"


# ---- the four plates
func _step(run: Dictionary, token: String, args: Dictionary, here: Dictionary) -> String:
	var p := _word(args, "plate", quest.plates)
	if p == "" or not args.get("occupied") is bool:
		return "bad_args"
	var live: Array = run.plates[p].live
	if run.echo_solved:
		return "again"
	if not args.occupied:
		if not token in live:
			return "again"
		live.erase(token)
		_touch(run)
		return "ok"
	if not _near(token, here, "step_plate", ["plate_" + p]):
		return "too_far"
	if token in live:
		return "again"
	for other: String in run.plates:  # nobody stands on two
		run.plates[other].live.erase(token)
	live.append(token)
	_touch(run)
	var k: int = quest.plates.find(p)
	if k > run.echo_step:
		_event(run, "wrong_plate", token, here, {"plate": p})
		return "wrong_plate"
	if k == run.echo_step:
		run.echo_step += 1
		_event(run, "plate", token, here, {"plate": p, "step": run.echo_step})
	return "ok"


func _leave_echo(run: Dictionary, token: String, args: Dictionary, here: Dictionary) -> String:
	var p := _word(args, "plate", quest.plates)
	if p == "":
		return "bad_args"
	if run.echo_solved or run.plates[p].echo != "":
		return "again"
	if not token in run.plates[p].live or not can_echo(token, here):
		return "not_there"
	if run.plates.values().filter(func(q: Dictionary) -> bool: return q.echo == token).size() >= quest.echoes_each:
		return "no_more_echoes"
	run.plates[p].echo = token
	_touch(run)
	_event(run, "echo", token, here, {"plate": p})
	return "ok"


func _drop_echoes(run: Dictionary, token: String) -> bool:
	var any := false
	for p: String in run.plates:
		if run.plates[p].echo == token:
			run.plates[p].echo = ""
			any = true
	if any:
		_touch(run)
	return any


func _let_go(run: Dictionary, token: String) -> void:
	_drop_echoes(run, token)
	for p: String in run.plates:
		if token in run.plates[p].live:
			run.plates[p].live.erase(token)
			_touch(run)


func _reset(run: Dictionary, token: String, here: Dictionary) -> String:
	if not _near(token, here, "reset_echo", ["echo_reset"]):
		return "too_far"
	if run.echo_solved or run.echo_step == 0 and run.plates.values().all(func(q: Dictionary) -> bool: return q.echo == ""):
		return "again"
	run.echo_step = 0
	for p: String in run.plates:
		run.plates[p] = {"live": [], "echo": ""}
	_touch(run)
	_event(run, "echo_reset", token, here)
	return "ok"


func tick(dt: float, here: Dictionary, sun := {}) -> Dictionary:  # news, like apply()
	news = {}
	steps = {}
	for t: String in shown.keys():
		shown[t] -= dt
		if shown[t] <= 0.0:
			shown.erase(t)
	var awake := {}
	for t: String in here:
		var run := run_of(t)
		if run.is_empty():
			continue
		awake[run.id] = run
		if not _stands(t, here, "echo"):
			_drop_echoes(run, t)
		for p: String in run.plates:
			if t in run.plates[p].live and not _near(t, here, "step_plate", ["plate_" + p]):
				run.plates[p].live.erase(t)
				_touch(run)
		var inside := _sees_trial(run, t, here)
		if inside != in_trial.has(t):  # what this one may see has changed
			if inside:
				in_trial[t] = true
			else:
				in_trial.erase(t)
			_tell(run)
	for id: String in awake:
		_hold(awake[id], dt, here)
		_shine(awake[id], dt, here, sun)
	for id: String in guides.keys():
		if awake.has(id):
			_go_ahead(awake[id], dt, here)
		else:
			guides.erase(id)
	return news


func _hold(run: Dictionary, dt: float, here: Dictionary) -> void:
	var all: bool = run.plates.values().all(func(q: Dictionary) -> bool: return q.echo != "" or not q.live.is_empty())
	if run.echo_solved or run.echo_step < run.plates.size() or not all:
		hold.erase(run.id)
		return
	hold[run.id] = hold.get(run.id, 0.0) + dt
	if hold[run.id] < quest.hold_seconds:
		return
	hold.erase(run.id)
	run.echo_solved = true
	for p: String in run.plates:
		run.plates[p] = {"live": [], "echo": ""}
	_rise(run, "trial")
	_event(run, "echo_solved", "", here)


# ---- the seven shards and the gift
func _sees_trial(run: Dictionary, token: String, here: Dictionary) -> bool:
	return run.stage == "trial" and _stands(token, here, "trial")


func _shard(run: Dictionary, token: String, args: Dictionary, here: Dictionary) -> String:
	var slot := _whole(args, "slot", int(quest.shard_slots))
	if slot < 0:
		return "bad_args"
	if not _near(token, here, "inspect_shard", ["shard_%d" % slot]):
		return "too_far"
	if run.mirage_cleared:
		return "again"
	# which one it was is told only to those who stand in the room
	if slot != run.true_pedestal:
		_event(run, "false_shard", token, here, {"slot": slot, "room": "trial"})
		return "false_shard"
	run.mirage_cleared = true
	_rise(run, "guardian")
	_event(run, "true_shard", token, here, {"slot": slot, "room": "trial"})
	return "ok"


func _gift(run: Dictionary, token: String, here: Dictionary) -> String:
	if not _stands(token, here, "trial"):
		return "too_far"
	if run.cinematic_done:
		return "again"
	run.cinematic_done = true
	_rise(run, "kingdom")
	_learn(run, "kingdom_remembered")
	for t: String in run.members:  # also those who are away: they find it when they come back
		_put(_me(t).finished, run.id)
		if not has_shard(t, quest.shard):
			_put(_me(t).shards, quest.shard)
			_event(run, "reward", t, here)
	return "ok"


# ---- what one player may see
func snapshot(token: String, here: Dictionary) -> Dictionary:
	var run := run_of(token)
	var me: Dictionary = players.get(token, _nobody())
	var out := {}
	if run.is_empty():
		out = {"id": "", "stage": quest.stages[0]}
	else:
		for k: String in SHOWN:
			out[k] = run[k]
		out.members = _ids(run.members, here)
		out.plates = {}
		for p: String in run.plates:
			var echo: String = run.plates[p].echo
			out.plates[p] = {"live": _ids(run.plates[p].live, here).slice(0, 4), "echo": here[echo].id if here.has(echo) else 0}
		if _sees_trial(run, token, here):
			out.reflect_mask = 1 << int(run.true_pedestal)
	out.mine = {
		"book": me.book,
		"relocate": me.relocate,
		"sketches": me.sketches,
		"books": me.books,
		"clues": me.clues,
		"rewarded": quest.shard in me.shards,
		"finished": not run.is_empty() and run.id in me.finished
	}
	# Only the door shows the boards, and once it is open both are whole.
	if out.stage != "seal":
		out.erase("picture")
		out.erase("inscription")
	else:  # and then nobody sees the hall or stands on a plate: that makes room for the names of 32 players
		out.erase("murals")
		out.erase("plates")
	if quest.stages.find(out.stage) > quest.stages.find("seal"):
		out.erase("cairn")
		out.erase("canyon_seen")
	if me.books.is_empty():
		out.mine.erase("books")
	if not me.relocate:
		out.mine.erase("relocate")
	if out.has("members") and out.members.size() > 8:
		var excess := maxi(0, var_to_bytes(out).size() - 1512)
		out.members = out.members.slice(0, maxi(8, out.members.size() - ceili(excess / 4.0)))
	return out.duplicate(true)


static func _ids(tokens: Array, here: Dictionary) -> PackedInt32Array:  # packed: half the bytes in a message
	return PackedInt32Array(
		tokens.filter(func(t: String) -> bool: return here.has(t)).slice(0, MOST_NAMED).map(func(t: String) -> int: return here[t].id)
	)


static func read_snapshot(v: Variant) -> Dictionary:  # one from the net: only what we know, each of its right kind, or {}
	if not v is Dictionary:
		return {}
	var none: bool = v.get("id") is String and v.id == ""
	var like := {
		"id": "",
		"stage": "",
		"mine": {"book": false, "relocate": false, "sketches": 0, "books": [], "clues": [], "rewarded": false, "finished": false},
	}
	if not none:
		var blank := _blank()
		for k: String in SHOWN:
			like[k] = blank[k]
		like.members = PackedInt32Array()
		like.reflect_mask = 0
		like.plates = {}
		for p: String in quest.plates:
			like.plates[p] = {"live": PackedInt32Array(), "echo": 0}
	var out: Variant = _like(like, v)
	return out if out != null and out.stage in quest.stages and (none or _in_order(out)) else {}


# ---- saving
func to_dict() -> Dictionary:
	var out := {}
	for id: String in runs:
		out[id] = runs[id].duplicate(true)
		out[id].erase("plates")
	return {"runs": out, "players": players.duplicate(true)}


static func from_dict(d: Variant, version := VERSION) -> RefCounted:  # null: this was never written by us, or it is damaged
	if version == 1:
		return _from_one(d)
	if version != VERSION:
		return null
	return _read(d, _blank(), _nobody())


static func _read(d: Variant, a_run: Dictionary, a_player: Dictionary) -> RefCounted:
	if not (d is Dictionary and d.get("runs") is Dictionary and d.get("players") is Dictionary):
		return null
	var s: RefCounted = new()
	for id: Variant in d.runs:
		var run: Variant = _like(a_run, d.runs[id])
		if run == null or not id is String or run.id != id or id == "" or run.members.is_empty() or not _in_order(run):
			return null
		if run.true_pedestal < 0 or run.true_pedestal >= quest.shard_slots:
			return null
		for p: String in run.plates:
			run.plates[p] = {"live": [], "echo": ""}
		if run.has("cairn") and (run.oasis_seen or run.picture != ""):  # from before there was a guide
			run.cairn = int(quest.markers)
		for t: String in run.members:
			if s.member_of.has(t):
				return null
			s.member_of[t] = id
		# from before the sun counted: whoever had seen the water has the canyon behind them. Such a run still knows the minutes of a dial
		if run.has("canyon_seen") and run.oasis_seen and d.runs[id].has("dial_minutes"):
			run.canyon_seen = true
			if run.stage == "oasis":
				run.stage = "court"
		if run.has("cairn"):  # one of version 1 has more to come, see _earned()
			_opens(run)
		s.runs[id] = run
	for t: Variant in d.players:
		var p: Variant = _like(a_player, d.players[t])
		if p == null or not t is String:
			return null
		s.players[t] = p
	return s


# Version 1: three volumes and four levers opened the tablet, there was no Ancient Book, no court and no cairn. It is read by its own rules and then becomes what it has earned
static func _from_one(d: Variant) -> RefCounted:
	var a_run := _blank()
	a_run.erase("cairn")
	a_run.erase("canyon_seen")
	var a_player := _nobody()
	a_player.erase("book")
	a_player.erase("relocate")
	a_player.levers = 0
	var s := _read(d, a_run, a_player)
	if s == null:
		return null
	for t: String in s.member_of:
		if not s.players.has(t):
			s.players[t] = a_player.duplicate(true)
	for t: String in s.players:
		var p: Dictionary = s.players[t]
		p.book = p.levers != 0 or p.sketches != 0 or not (p.books + p.clues + p.shards).is_empty() or s.member_of.has(t)
		p.relocate = p.book
		p.erase("levers")
	for run: Dictionary in s.runs.values():
		if run.stage == "court":
			return null
		_earned(run)
	s.dirty = true
	return s


static func _earned(run: Dictionary) -> void:
	var before := func(stage: String) -> bool: return quest.stages.find(run.stage) < quest.stages.find(stage)
	if run.seal_open and before.call("hall"):
		run.stage = "hall"
	elif before.call("hall") and (run.stage == "seal" or _all_latched(run)):
		run.stage = "seal"
		for w: String in quest.obelisks.order:
			var to := aim(w, noon().to)
			run.obelisks[w] = {"yaw": snappedf(to.x, 0.01), "pitch": snappedf(to.y, 0.01), "latched": true}
		_opens(run)
	elif before.call("seal") and (run.stage == "oasis" or run.oasis_seen):
		run.stage = "court"
	run.canyon_seen = not before.call("court")
	run.oasis_seen = run.oasis_seen or run.canyon_seen
	run.cairn = int(quest.markers) if run.canyon_seen or run.picture != "" else 0


static func _in_order(run: Dictionary) -> bool:
	var m: Array = run.murals.duplicate()
	var all: Array = quest.murals.duplicate()
	m.sort()
	all.sort()
	return (
		m == all
		and (run.picture == "" or not Slides.unpack(run.picture, 3).is_empty())
		and (run.inscription == "" or not Slides.unpack(run.inscription, 4).is_empty())
		and run.stage in quest.stages
		and run.get("cairn", 0) >= 0
		and run.get("cairn", 0) <= int(quest.markers)
		and run.echo_step >= 0
		and run.echo_step <= quest.plates.size()
		and run.fragments.values().all(func(f: String) -> bool: return f in ["hidden", "found", "placed"])
	)


# v in the shape of the pattern, lists hold words: numbers become whole again after JSON, what is missing is taken from the pattern, what is unknown stays out. null: of another kind
static func _like(pattern: Variant, v: Variant) -> Variant:
	if pattern is int or pattern is float:
		if not (v is int or v is float) or not is_finite(v):
			return null
		return int(v) if pattern is int else float(v)
	if typeof(pattern) != typeof(v):
		return null
	if pattern is Dictionary:
		var out := {}
		for k: String in pattern:
			out[k] = _like(pattern[k], v[k]) if v.has(k) else pattern[k]
			if out[k] == null:
				return null
		return out
	if pattern is Array:
		var list: Array = v.map(func(e: Variant) -> Variant: return _like("", e))
		return null if null in list else list
	return v
