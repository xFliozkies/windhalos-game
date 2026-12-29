extends SceneTree
# Playing together without a picture: a host and many guests in one program, each with its own connection.
# uv run play.py friends [--guests 5] [--seconds 12] [--code 1]   --code 1: through the invite service and WebRTC instead of the own network
const Session := preload("res://net/session.gd")
var args := {}
var host: Node
var guests: Array[Node] = []
var seen := {}
var began := 0
var far := 0.0
var fails := 0
var closed := 0
var clocks := 0
var step := 0
var many := 0
var named := ""
var out := 0
var chats := []
var rites := 0  # the ritual of another player arrives as it was sent
var voices := {}
var words := []
var graves := []  # the gravest words (session.gd, WAKE)
var asks := []  # what the host was asked about things (session.gd, ASK), and by whom
var decided := 0  # guests who know what the host decided
var rolls := []
var spells := []  # skills: what the host is asked, and what the guests hear from it
var tells := 0
var acts := []  # a quest: what the host hears from the guests, and what a guest hears from the host
var told := []
var orders := []  # what the host has given to whom (session.gd, ORDER)
var away := 0
var whys := []
var stranger: Node  # has another land and must not come in
var refused := ""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		args[a[i].trim_prefix("--")] = a[i + 1]
	many = int(args.get("guests", "5"))
	began = Time.get_ticks_msec()
	host = one("Mara")
	host.asked.connect(func(id: int, v: Array) -> void: asks.append([id, v]))
	host.rolled.connect(func(id: int, b: PackedByteArray) -> void: rolls.append([id, b.size()]))
	host.skill_asked.connect(func(id: int, v: Array) -> void: spells.append([id, v]))
	await process_frame
	host.host(args.has("code"), 24890)
	if not args.has("code"):
		for i in many:
			enter("127.0.0.1")


func one(n: String) -> Node:
	var s := Session.new()
	s.my_name = n
	root.add_child(s)
	var k := guests.size() + 1
	s.clock = func() -> Array: return [1234.5, 60.0]
	s.pose = func() -> Array:
		return [place(k), 1.0, 4.2, k % 4, Vector3(k * 1.5, 2.3, k), 0.37, 40 + k, Vector3(k % 3, 0.9 + k * 0.01, -0.5)]
	s.problem.connect(func(t: String) -> void: print("problem: ", t))
	return s


func place(k: int) -> Vector3:
	return Vector3(500.0 if k == many else k * 2.0, 5.0, sin(Time.get_ticks_msec() / 1000.0 + k) * 4.0)  # the last one stands far away


func enter(to: String) -> void:
	# all want the same name
	var s := one("Mara")
	guests.append(s)
	s.moved.connect(
		func(id: int, _t: int, at: Vector3, _w: float, _s: float, _f: int, rite: Vector3, word: float, life: int, tool: Vector3) -> void:
			seen[[s.get_instance_id(), id]] = at
			if (
				rite.is_equal_approx(Vector3(rite.z * 1.5, 2.3, rite.z))
				and rite.z > 0.0
				and is_equal_approx(word, 0.37)
				and life == 40 + int(rite.z)
				and tool.is_equal_approx(Vector3(int(rite.z) % 3, 0.9 + rite.z * 0.01, -0.5))
			):
				rites += 1
			out += 1
	)
	s.clocked.connect(
		func(t: float, _a: float) -> void:
			if t > 1234.0:
				clocks += 1
	)
	s.thrown.connect(func(id: int, goal: Vector3, _n: Vector3, power: float) -> void: words.append([id, goal, power]))
	s.waked.connect(func(id: int, v: Array) -> void: graves.append([id, v]))
	s.told.connect(func(v: Array) -> void: decided += 1 if v == [3, 1, 77] else 0)
	s.rolled.connect(func(id: int, b: PackedByteArray) -> void: rolls.append([id, b.size()]))
	s.skill_told.connect(func(v: Array) -> void: tells += 1 if v in good_tells() else 100)
	s.quest_told.connect(func(news: Dictionary) -> void: told.append([s, news]))
	s.ordered.connect(func(v: Array) -> void: orders.append([s, v]))
	s.said.connect(func(id: int, text: String) -> void: chats.append([id, text]))
	s.voiced.connect(func(id: int, b: PackedByteArray) -> void: voices[[s.me, id]] = b.size())
	s.ended.connect(
		func(why: String) -> void:
			closed += 1
			if step == 2:
				whys.append(why)
			elif step != 3:
				fails += 1
				print("a guest was put out: ", why)
	)
	s.join(to, 24890)


func five(at: Vector3, many_: int) -> Array:  # "take"
	var goals := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in many_:
		goals.append(at + Vector3(i, 0, -9))
		normals.append(Vector3.UP)
	return [9, goals, normals, 0.5]


func good_graves() -> Array:  # "tak mor" and "rag mulu" as the game sends them
	return [
		[3, place(1), 1.0, 5, 1234.5],
		[4, 1.0],
		[6, 1234.5],
		[8, 1, 4, 3, place(1)],
		[7],
		five(place(1), 5),
		[10, 1, place(1), Vector3.UP, 0.5, 1234.5],
		[11, 3, 1, 1234.5],
		[12, 1.0, Vector3.RIGHT],
		[13] + five(place(1), 3).slice(1),
		[14],
		[15, place(1), 0.5, 12.0, 1234.5],
		[16, 1, PackedVector3Array([place(1), place(1) + Vector3(0, 0.2, -1)]), 1.7],
		[17],
		[18, place(1), 0.5, 14.0, 1234.5]
	]


func bad_graves() -> Array:  # another time, a splinter that is not there, caught far away, something missing
	return [
		[6, 1200.0],
		[6, NAN],
		[8, 1, 9, 3, place(3)],
		[8, 1, 4, 3, Vector3(0, 0, -900)],
		[8, 1, 4],
		[7, 1],
		five(place(3), 4),
		[10, 1, place(3), Vector3.UP, 0.5, 900.0],
		[10, 1, Vector3(0, 0, -900), Vector3.UP, 0.5, 1234.5],
		[11, 3, 1, INF],
		[12, 9.0, Vector3.RIGHT],
		[12, 1.0, Vector3.ZERO],
		[13] + five(place(3), 5).slice(1),
		[13] + five(Vector3(0, 0, -900), 2).slice(1),
		[14, 1],
		[17, 1],
		[18, place(3), 0.5, 40.0, 1234.5],
		[18, Vector3(0, 0, -900), 0.5, 9.0, 1234.5],
		[15, place(3), 0.5, 40.0, 1234.5],
		[15, Vector3(0, 0, -900), 0.5, 9.0, 1234.5],
		[15, place(3), 0.5, 9.0, 900.0],
		[16, 1, PackedVector3Array([Vector3(0, NAN, 0)]), -1.0],
		[16, 1, PackedVector3Array([Vector3(0, 0, -900)]), -1.0],
		[16, 19, PackedVector3Array([place(3), place(3)]), -1.0],
		five(Vector3(0, 0, -900), 5)
	]


func good_wishes() -> Array:  # about things, as hom/share.gd sends them
	var at := Transform3D(Basis(Vector3.UP, 0.7), place(1))
	return [
		[0, 1 << 20 | 1, "stool_a", at, Vector3.ZERO, Vector3.ZERO, 1, []],
		[0, 1 << 20 | 2, "cobble", at, Vector3.UP, Vector3.ZERO, 0, ["finds", 3]],
		[1, 1 << 20 | 1, false, -1],
		[1, 0, false, 4],
		[2, PackedInt64Array([5, 6])],
		[3, 7],
		[4, 7, at, true],
		[5, "pull", 0],
		[7, Vector3(0.2, 1.1, 0.4)]
	]


func bad_wishes() -> Array:  # broken places, wrong kinds of values, something missing, a kind that is not there
	var at := Transform3D(Basis(Vector3.UP, 0.7), place(3))
	var broken := Transform3D(Basis(Vector3.UP, 0.7), Vector3(0, NAN, 0))
	var huge := Transform3D(Basis.from_scale(Vector3.ONE * 50.0), place(3))
	return [
		[0, 5, "stool_a", broken, Vector3.ZERO, Vector3.ZERO, 1, []],
		[0, 5, "stool_a", huge, Vector3.ZERO, Vector3.ZERO, 1, []],
		[0, 5, "stool_a", at, Vector3(INF, 0, 0), Vector3.ZERO, 1, []],
		[0, 5, "stool_a", at, Vector3.ZERO, Vector3.ZERO, 9, []],
		[0, -5, "stool_a", at, Vector3.ZERO, Vector3.ZERO, 1, []],
		[0, 5, 12, at, Vector3.ZERO, Vector3.ZERO, 1, []],
		[0, 5, "stool_a", at, Vector3.ZERO, Vector3.ZERO, 1, ["finds"]],
		[0, 5, "stool_a"],
		[1, "all", false, -1],
		[1, 5],
		[2, [5, 6]],
		[3, 7.5],
		[4, 7, broken, true],
		[5, 3, 0],
		[6, 1],
		[7, Vector3(NAN, 0, 0)],
		[8, Vector3.ZERO],
		["PUT", 5],
		[]
	]


func good_spells() -> Array:  # skills, as skills/skills.gd asks for them
	return [
		[0, PackedInt32Array([4, 5, 8, 12, 14])],
		[1, 1, 4, place(1), place(1)],
		[2, place(1), place(1)],
		[3, place(1), place(1)],
		[4],
		[5, 1, 9.5],
		[6, 0.5],
		[7, true],
		[8],
		[9, place(1), place(1)]
	]


func good_tells() -> Array:  # and what the host says about them: stacks, an arena, a figure of sand
	return [
		[4, 3, 2],
		[9, 1, 7, 0, 1, 0.5, PackedInt32Array([1, 2, 3])],
		[9, 1, 7, 7, 2, 0.0, PackedInt32Array([1])],
		[10, 1, 7, 3, true, Vector3(-3, 20, 7.5), Vector3(4, 21, -2.5), 0.25],
		[10, 1, 7, 3, false, Vector3(-3, 20, 7.5), Vector3(-3, 20, 7.5), 0.0]
	]


func bad_tells() -> Array:
	return [
		[4, 3, "two"],
		[9, 1, 7, 0, 1, 0.5],
		[9, 1, 7, 0, 1, 0.5, [1, 2, 3]],
		[9, 1, 7, 0, 1, NAN, PackedInt32Array([1])],
		[9, 1, 7, 0, 1, 0.5, PackedInt32Array(range(65))],
		[10, 1, 7, 3, 1, Vector3(-3, 20, 7.5), Vector3(4, 21, -2.5), 0.25],
		[10, 1, 7, 3, true, Vector3(INF, 0, 0), Vector3(4, 21, -2.5), 0.25],
		[10, 1, 7, 3, true, Vector3(-3, 20, 7.5), Vector3(4, 21, -2.5)],
		[11, 1]
	]


func bad_spells() -> Array:
	return [
		[0, [4, 5, 8, 12, 14]],
		[0, PackedInt32Array([1, 2, 3, 4, 5, 6, 7, 8, 9])],
		[1, 1, 4, place(1)],
		[1, 1.0, 4, place(1), place(1)],
		[1, 1, 4, Vector3(NAN, 0, 0), place(1)],
		[2, place(1), Vector3(0, INF, 0)],
		[4, 1],
		[5, 1, NAN],
		[6, 1],
		[7],
		[7, 1],
		[8, true],
		[9],
		[9, place(1), Vector3(0, NAN, 0)],
		[10],
		[-1],
		["BEGIN"],
		[],
		null
	]


func ok(what: String, good: bool) -> void:
	fails += 0 if good else 1
	print("%s  %s" % ["pass" if good else "FAIL", what])


func _process(_dt: float) -> bool:
	var t := (Time.get_ticks_msec() - began) / 1000.0
	var inside := guests.filter(func(g: Node) -> bool: return g.state == "visiting").size()
	if step == 0:
		if args.has("code") and guests.is_empty() and host.code != "":
			print("invite code after %.1f s" % t)
			for i in many:
				enter(host.code)
		elif args.has("code") and guests.is_empty() and t > 20.0:
			ok("the invite service answers (%s)" % host.code_state, false)
			return finish()
		if inside == many or t > 60.0:
			ok("%d of %d guests are in after %.1f s" % [inside, many, t], inside == many)
			step = 1
			began = Time.get_ticks_msec()
			seen.clear()
			out = 0
	elif step == 1 and t > float(args.get("seconds", "6")):
		var ids := {}
		for g in guests:
			ids[g.me] = g
		var good := 0
		for g in guests:
			for id: int in g.players:
				if id != g.me and seen.has([g.get_instance_id(), id]):
					good += 1
		ok("everybody sees everybody: %d of %d, %d messages about places a second" % [good, many * many, out / t], good == many * many)
		var names := {}
		for id: int in host.players:
			names[host.players[id].name] = true
		ok("%d players, all names differ, for example %s" % [names.size(), names.keys().slice(0, 3)], names.size() == many + 1)
		var pings: Array = host.players.values().map(func(p: Dictionary) -> int: return p.ping)
		ok(
			"ping known everywhere, the slowest %d ms" % pings.max(),
			pings.min() >= 0 and guests[0].players.values().all(func(p: Dictionary) -> bool: return p.ping >= 0)
		)
		ok("the clock of the host arrives", clocks >= many)
		ok("the ritual and the health of another player arrive whole: %d of %d" % [rites, out], rites > 0 and rites >= out * 0.9)
		guests[1].gray = true
		for v: Array in [["skill", "tak"], ["clear"], ["thing", "cobble", 3], ["shards", 1], ["may", true], ["tp", Vector3(1, 2, 3), true]]:
			host.order(guests[1].me, v)
		for v: Variant in [
			["thing", "cobble", 0],
			["thing", "cobble", 900],
			["tp", Vector3(NAN, 0, 0), true],
			["shards", 99],
			["may", 1],
			["skill"],
			["dance"],
			[],
			null,
			"clear"
		]:
			host.send(host.links.find_key(guests[1].me), Session.bytes(Session.ORDER, v))
		guests[2].send(guests[2].way_out(), Session.bytes(Session.ORDER, ["clear"]))  # a guest orders nobody about
		guests[2].order(guests[1].me, ["clear"])
		guests[2].put_out(guests[1].me, "no")
		host.fights = false
		chats.clear()
		voices.clear()
		words.clear()
		graves.clear()
		guests[0].throw(place(2) + Vector3(0, 0, -20), Vector3.UP, 0.5)
		guests[0].throw(Vector3(0, 0, -900), Vector3.UP, 0.5)  # too far: the host does not pass it on
		for w: Array in good_graves():
			guests[0].wake(w)
		for w: Array in bad_graves():
			guests[2].wake(w)
		asks.clear()
		rolls.clear()
		decided = 0
		for w: Array in good_wishes():
			guests[0].wish(w)
		for w: Array in bad_wishes():
			guests[2].wish(w)
		host.tells([3, 1, 77])
		spells.clear()
		tells = 0
		for w: Array in good_spells():
			guests[0].skill_ask(w)
		for w: Variant in bad_spells():
			guests[2].send(guests[2].way_out(), Session.bytes(Session.SKILL_ASK, w))
		guests[1].skill_tell([4, 3, 2])  # only the host says what happens
		for w: Array in good_tells() + bad_tells():
			host.skill_tell(w)
		host.skill_tell([4, 3, 2], guests[1].me)
		var row := PackedByteArray()
		row.resize(48)
		guests[0].roll(row)
		guests[2].roll(row.slice(0, 31))  # half a row
		host.roll(row, guests[1].me)
		guests[0].say("  Hello\nthere  ")
		host.quest_acted.connect(func(id: int, action: String, args: Dictionary) -> void: acts.append([id, action, args]))
		for i in 30:  # a flood
			guests[-1].quest_act("turn", {"to": i})
		guests[1].quest_act("long", {"text": "x".repeat(300)})
		for v: Variant in ["word", ["word"], [1, {}], ["word", 1], ["word", {}, 1], null]:  # not what was agreed
			guests[1].send(guests[1].way_out(), Session.bytes(Session.QUEST_ACT, v))
		host.quest_tell(guests[1].me, {"stage": "oasis"})
		host.quest_tell(guests[1].me, {"stage": "x".repeat(3000)})
		var v := PackedByteArray()
		v.resize(163)
		guests[0].speak(v)
		stranger = one("Stranger")
		stranger.land = PackedStringArray(["other-world", "another fingerprint"])
		stranger.ended.connect(func(why: String) -> void: refused = why)
		stranger.join(host.code if args.has("code") else "127.0.0.1", 24890)
		step = 9
		began = Time.get_ticks_msec()
	elif step == 9 and t > 2.5 and (refused != "" or t > 20.0):
		ok("a player with another land stays out: %s" % refused, refused.contains("other-world") and host.players.size() == many + 1)
		ok("chat reaches all: %s" % [chats.slice(0, 1)], chats.size() == many and chats[0][1] == "Hello there")
		var threw: int = guests[0].me
		ok(
			"a thrown word reaches all others, one too far reaches nobody: %d" % words.size(),
			words.size() == many - 1 and words.all(func(w: Array) -> bool: return w[0] == threw and w[2] == 0.5)
		)
		var fair := good_graves()
		var came := (
			graves.filter(func(w: Array) -> bool: return w[0] == threw and fair.any(func(f: Array) -> bool: return f[0] == w[1][0])).size()
		)
		ok(
			(
				"the gravest words reach all others: %d of %d, wrong ones reach nobody: %d"
				% [came, fair.size() * (many - 1), graves.size() - came]
			),
			came == fair.size() * (many - 1) and graves.size() == came
		)
		ok(
			(
				"what a guest asks about things reaches the host: %d of %d, wrong ones: %d"
				% [asks.size(), good_wishes().size(), asks.filter(func(w: Array) -> bool: return w[0] != threw).size()]
			),
			asks.size() == good_wishes().size() and asks.all(func(w: Array) -> bool: return w[0] == threw)
		)
		ok("what the host decides reaches all: %d" % decided, decided == many)
		ok(
			"skills: the host is asked %d of %d, nothing broken comes through" % [spells.size(), good_spells().size()],
			spells.size() == good_spells().size() and spells.all(func(w: Array) -> bool: return w[0] == threw)
		)
		ok("what the host says about them reaches all, and one alone once more: %d" % tells, tells == many * good_tells().size() + 1)
		rolls.sort()
		ok("what moves goes to the host, and from there to one guest: %s" % [rolls], rolls == [[0, 48], [threw, 48]])
		ok("a voice reaches the %d near ones, not the one far away" % voices.size(), voices.size() == many - 2)
		var turns := acts.filter(func(a: Array) -> bool: return a[0] == guests[-1].me and a[1] == "turn")
		ok("what a guest wants to do in a quest reaches the host, a flood does not: %d of 30" % turns.size(), turns.size() in range(10, 21))
		ok("nor what is too long or no such message", acts.size() == turns.size())
		ok("the answer reaches only the one it is for", told == [[guests[1], {"stage": "oasis"}]])
		ok(
			"a guest takes the light of the stone for themselves, for all others it is full",
			guests.filter(func(g: Node) -> bool: return g.gray) == [guests[1]] and not host.gray
		)
		ok(
			"orders of the host reach only the one they are for, wrong ones nobody: %s" % [orders],
			(
				orders.map(func(o: Array) -> Variant: return [o[0], o[1][0]])
				== ["skill", "clear", "thing", "shards", "may", "tp"].map(func(w: String) -> Array: return [guests[1], w])
			)
		)
		ok("the host lets nobody hurt each other, everybody knows it", guests.all(func(g: Node) -> bool: return not g.fights))
		guests[0].stop()
		away = guests[3].me
		host.put_out(away, "Out")
		step = 2
		began = Time.get_ticks_msec()
	elif step == 2 and t > 1.5:
		ok(
			"one leaves, one is put out: the host counts %d, another guest %d" % [host.players.size(), guests[1].players.size()],
			host.players.size() == many - 1 and guests[1].players.size() == many - 1
		)
		ok(
			"one is put out, knows why, and the line is cut: %s, %d links" % [whys, host.links.size()],
			whys == ["Out"] and guests[3].state == "alone" and host.links.size() == many - 2
		)
		step = 3
		closed = 0
		host.stop()
		began = Time.get_ticks_msec()
	elif step == 3 and t > 2.0:
		ok("the host closes the world: %d of %d guests know it" % [closed, many - 2], closed == many - 2)
		return finish()
	return false


func finish() -> bool:
	print("All good." if fails == 0 else "%d faults." % fails)
	quit(0 if fails == 0 else 1)
	return true
