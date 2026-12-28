extends SceneTree
# Remembrance together: a host and guests in one program, each with an own connection, an own file and an own place, without a picture.
# uv run play.py remembrance
const Bridge := preload("net_bridge.gd")
const State := preload("state.gd")
const Store := preload("store.gd")
const Session := preload("res://net/session.gd")
const PORT := 24893
var folder := OS.get_temp_dir().path_join("windhalos-remembrance-net-%d" % OS.get_process_id())
var fails := 0


class Ear:
	extends "res://net/session.gd"
	var raw: Array[PackedByteArray] = []  # everything that comes in

	func take(from: String, b: PackedByteArray) -> void:
		raw.append(b.duplicate())
		super(from, b)


class Player:
	extends Node
	var net: Ear
	var quest: Bridge
	var at := Vector3.ZERO
	var events := []
	var answers := []
	var times := []
	var chat := []
	var step := PackedInt32Array()  # where the guide is, as this one has heard it

	func _init(n: String, file: String) -> void:
		net = Ear.new()
		net.my_name = n
		net.clock = func() -> Array: return [1234.5, 60.0]
		net.pose = func() -> Array: return [at, 0.0, 0.0, 0, Vector3.ZERO, 0.0, 100.0, Vector3.ZERO]  # the last: health, what is in the hand
		net.clocked.connect(func(t: float, ahead: float) -> void: times.append([t, ahead]))
		net.said.connect(func(_id: int, t: String) -> void: chat.append(t))
		add_child(net)
		quest = Bridge.new(net, file)
		quest.event.connect(func(e: Dictionary) -> void: events.append(e))
		quest.guided.connect(func(s: PackedInt32Array) -> void: step = s)
		quest.answered.connect(func(action: String, code: String) -> void: answers.append([action, code]))
		add_child(quest)

	func count(what: String) -> int:
		return events.filter(func(e: Dictionary) -> bool: return e.what == what).size()

	func stage() -> String:
		return quest.snap.get("stage", "")


var host: Player


func ok(what: String, good: bool) -> void:
	fails += 0 if good else 1
	print("  %s  %s" % ["pass" if good else "FAIL", what])


func same(what: String, is_: Variant, must: Variant) -> void:
	ok(what if is_ == must else "%s: is %s, must be %s" % [what, is_, must], is_ == must)


func until(good: Callable, seconds := 4.0) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not good.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func player(n: String, file := "") -> Player:
	var p := Player.new(n, folder.path_join((n if file == "" else file) + ".json"))
	root.add_child(p)
	return p


func guest(n: String, file := "") -> Player:
	var p := player(n, file)
	await enter(p)
	return p


func enter(p: Player) -> void:
	p.net.join("127.0.0.1", PORT)
	await until(func() -> bool: return not p.answers.is_empty())
	same("%s is known to the host" % p.net.my_name, p.answers, [["hello", "ok"]])


func go(p: Player, place: String) -> void:  # and wait until the host knows it
	p.at = State.place(place)
	if p != host:
		await until(
			func() -> bool:
				return host.net.players.has(p.net.me) and p.at.is_equal_approx(host.net.players[p.net.me].get("at", Vector3.ZERO))
		)


func act(p: Player, action: String, args := {}, place := "") -> String:
	if action == "examine_tablet" and place == "tablet":
		await act(p, "take_book", {}, "lectern")
	if place != "":
		await go(p, place)
	var n := p.answers.size()
	p.quest.do(action, args)
	if not await until(func() -> bool: return p.answers.size() > n):
		return "no answer"
	return p.answers[-1][1]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	await process_frame
	await story()
	await everybody_away()
	await four_in_the_chamber()
	await everybody_away()
	await two_in_the_chamber()
	await everybody_away()
	await own_pages()
	for c: Node in root.get_children():
		c.queue_free()
	await process_frame
	for f: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(f))
	DirAccess.remove_absolute(folder)
	print("All good." if fails == 0 else "%d faults." % fails)
	quit(0 if fails == 0 else 1)


func story() -> void:
	host = player("Mara")
	host.net.host(false, PORT)
	var a := await guest("Ana")
	var b := await guest("Bo")
	var c := await guest("Cy")
	var other := await guest("Dee")
	var party: Array[Player] = [host, a, b, c]
	same("an own run", await act(other, "examine_tablet", {}, "tablet"), "ok")
	await go(other, "azhara")
	for p in party:
		same("%s reads the tablet" % p.net.my_name, await act(p, "examine_tablet", {}, "tablet"), "ok")
	await until(func() -> bool: return a.quest.snap.members.size() == 4)
	same("four are one run", Array(a.quest.snap.members), [1, a.net.me, b.net.me, c.net.me])
	ok("the other run is another", other.quest.snap.id != a.quest.snap.id)
	same(
		"where one stands is not what one says",
		await act(b, "take_fragment", {"fragment": "left", "at": State.place("fragment_left"), "pos": [0, 0, 0]}),
		"too_far"
	)

	same("a clue is shown", await act(a, "show_clue", {"clue": "coord_147w_032n"}), "ok")
	await until(func() -> bool: return [host, b, c].all(func(p: Player) -> bool: return p.count("clue_shown") == 1))
	same("all of the own run read it", party.map(func(p: Player) -> int: return p.count("clue_shown")), [1, 1, 1, 1])
	same("not again at once", await act(a, "show_clue", {"clue": "coord_147w_032n"}), "too_soon")
	same("nobody of another run, and it stands in no chat", [other.count("clue_shown"), other.chat, c.chat], [0, [], []])
	await pause(1.0)  # a host hears at most ten wishes a second from one guest, and Ana has many left

	var pieces := {"left": a, "center": b, "right": c}
	for f: String in pieces:
		await act(pieces[f], "take_fragment", {"fragment": f}, "fragment_" + f)
	for f: String in pieces:
		await act(a, "place_fragment", {"fragment": f, "slot": f}, "elder_table")
	await behind_the_guide(party, other)
	same("the water speaks without a board", await act(b, "inspect_oasis", {}, "oasis"), "ok")
	same("one reads the stone in the canyon", await act(c, "inspect_canyon", {}, "reading_stone"), "ok")
	var now := {"sun": {}}  # over the desert of the host; what a guest believes counts nowhere
	host.quest.sky = func() -> Dictionary: return now.sun
	for p: Player in [a, b, c]:
		p.quest.sky = func() -> Dictionary: return State.noon()
	await go(host, "stair_foot")  # who holds the world is elsewhere
	var turned := {}
	for w: String in State.quest.obelisks.order:
		var q: Vector2 = State.aim(w, State.noon().to)
		turned[w] = {"which": w, "yaw": snappedf(q.x, 0.01), "pitch": snappedf(q.y, 0.01)}
	var lie: Dictionary = turned.moon.merged({"hour": 12.0, "sun": State.noon().to, "latched": true})
	same("a guest says at night that it is noon", await act(a, "adjust_obelisk", lie, "obelisk_moon"), "too_dark")
	await pause(0.8)
	ok("and nothing holds", party.all(func(p: Player) -> bool: return not p.quest.snap.obelisks.moon.latched))
	now.sun = State.noon()
	ok(
		"at noon it holds, and nobody touches it",
		await until(func() -> bool: return party.all(func(p: Player) -> bool: return p.quest.snap.obelisks.moon.latched))
	)
	await act(b, "adjust_obelisk", turned.star, "obelisk_star")
	await until(func() -> bool: return c.quest.snap.obelisks.star.latched)
	await act(c, "adjust_obelisk", turned.sun, "obelisk_sun")
	await until(func() -> bool: return party.all(func(p: Player) -> bool: return p.stage() == "seal"))
	for side in [3, 4]:
		var path := []
		State.Slides.scramble(side, 18 if side == 3 else 36, path)
		var where := "leaf_village" if side == 3 else "leaf_shard"
		var key := "picture" if side == 3 else "inscription"
		await go(host, where)
		await go(b, where)
		for k in path.size():
			var old: String = host.quest.snap[key]
			var who: Player = b if k % 5 == 1 else host  # two at one leaf
			await until(func() -> bool: return b.quest.snap[key] == host.quest.snap[key])
			if who == b:
				await pause(0.11)  # a host hears at most ten wishes a second from one guest; no hand is that fast
			same("a shared stone", await act(who, "slide", {"side": side, "before": old, "index": path[k]}), "ok")
			if k == 1:
				await until(func() -> bool: return host.quest.snap[key] != old)
				same(
					"who saw an older board is refused",
					await act(host, "slide", {"side": side, "before": old, "index": path[k]}),
					"bad_args"
				)
				await until(func() -> bool: return party.all(func(p: Player) -> bool: return p.quest.snap[key] == host.quest.snap[key]))
				same(
					"all see the same stones", party.map(func(p: Player) -> String: return p.quest.snap[key]).count(host.quest.snap[key]), 4
				)
	await until(func() -> bool: return party.all(func(p: Player) -> bool: return p.stage() == "hall"))
	same("everybody sees the open door", party.map(func(p: Player) -> bool: return p.quest.snap.seal_open), [true, true, true, true])
	same("the clue of one is the clue of all", c.quest.snap.mine.clues, ["coord_147w_032n", "noon_riddle", "order_moon_star_sun"])
	var order := ["spring", "kingdom", "fracture", "burial"]
	for i in 4:
		await act(c, "swap_murals", {"mural": order[i], "slot": i}, "mural_%d" % i)

	# somebody goes while standing on a plate
	await act(a, "step_plate", {"plate": "moon", "occupied": true}, "plate_moon")
	await act(b, "step_plate", {"plate": "star", "occupied": true}, "plate_star")
	await act(c, "step_plate", {"plate": "sun", "occupied": true}, "plate_sun")
	await until(func() -> bool: return a.quest.snap.echo_step == 3)
	same("three plates are held", a.quest.snap.plates.values().map(func(p: Dictionary) -> int: return p.live.size()), [1, 1, 1, 0])
	var gone_id := b.net.me
	b.net.stop()
	await until(func() -> bool: return a.quest.snap.plates.star.live.is_empty())
	same("who goes frees the plate", [Array(a.quest.snap.plates.star.live), a.quest.snap.echo_step], [[], 3])
	ok("and is no longer named", not gone_id in a.quest.snap.members)
	await act(a, "leave_echo", {"plate": "moon"})
	await act(a, "step_plate", {"plate": "star", "occupied": true}, "plate_star")
	same("the last plate", await act(host, "step_plate", {"plate": "water", "occupied": true}, "plate_water"), "ok")
	same("the others finish", await until(func() -> bool: return a.stage() == "trial" and c.stage() == "trial"), true)

	# back again, with the token of before; and twice at once
	b.quest.free()
	b.net.free()
	b.free()
	b = await guest("Bo")
	party[2] = b
	same("who comes back is in the same run, as far as the others", [b.quest.snap.id == a.quest.snap.id, b.stage()], [true, "trial"])
	var twin := player("Twin", "Bo")
	twin.net.join("127.0.0.1", PORT)
	await until(func() -> bool: return not twin.answers.is_empty())
	await alone_in_the_sanctuary(a, c, other)
	same("the same token twice at once is refused", twin.answers, [["hello", "in_use"]])
	twin.quest.do("examine_tablet", {})
	await until(func() -> bool: return twin.answers.size() > 1)
	same("and can do nothing", [twin.answers[-1], twin.quest.snap], [["examine_tablet", "stranger"], {}])

	# nobody has heard too much
	var secret := [host, a, b, c, other].map(func(p: Player) -> String: return p.quest.store.token)
	secret.append_array(host.quest.tokens.values())
	var heard := 0
	var bad := []
	for p: Player in [a, b, c, other, twin]:
		for m in p.net.raw:
			var text := m.hex_encode()
			heard += 1 if m[0] == Session.QUEST_STATE else 0
			for w: String in secret + ["pedestal", "reflect_mask"]:
				if text.contains(w.to_ascii_buffer().hex_encode()):
					bad.append([p.net.my_name, w])
	same("in %d messages stands no token and nothing of the true shard" % heard, [bad, heard > 40], [[], true])
	var here_ := [a, c, other].map(func(p: Player) -> String: return host.quest.tokens[p.net.me])
	same("the token for this world is sent once", here_.map(func(t: String) -> int: return heard_by_host(t)), [1, 1, 1])
	same("the own secret never", secret.slice(1, 5).map(func(t: String) -> int: return heard_by_host(t)), [0, 0, 0, 0])
	ok("and another world gets another", Store.token_for(a.quest.store.token, other.quest.store.world()) != here_[0])

	# the seven shards: two in the same moment
	await go(a, "shards")
	ok("in the room one sees the mark", await until(func() -> bool: return a.quest.snap.get("reflect_mask", 0) > 0))
	ok("those outside do not", c.quest.snap.get("reflect_mask", 0) == 0 and b.quest.snap.get("reflect_mask", 0) == 0)
	var slot := roundi(log(a.quest.snap.reflect_mask) / log(2.0))
	same("a false one", await act(a, "inspect_shard", {"slot": (slot + 3) % 7}, "shard_%d" % ((slot + 3) % 7)), "false_shard")
	await pause(0.2)
	same("those outside do not hear which", [a.count("false_shard"), c.count("false_shard")], [1, 0])
	await go(a, "shard_%d" % slot)
	await go(c, "shard_%d" % slot)
	a.quest.do("inspect_shard", {"slot": slot})
	c.quest.do("inspect_shard", {"slot": slot})
	await until(
		func() -> bool: return a.answers[-1][0] == "inspect_shard" and c.answers[-1][0] == "inspect_shard" and a.stage() == "guardian"
	)
	var codes := [a.answers[-1][1], c.answers[-1][1]]
	codes.sort()
	same("both have chosen it, one has opened it", codes, ["again", "ok"])
	a.quest.do("finish_guardian", {})
	c.quest.do("finish_guardian", {})
	host.quest.do("finish_guardian", {})  # stands in the other room
	await until(func() -> bool: return party.all(func(p: Player) -> bool: return p.stage() == "kingdom"))
	await pause(0.3)
	same("everybody has the shard", party.map(func(p: Player) -> bool: return p.quest.has_shard()), [true, true, true, true])
	for p in party:
		var mine := p.events.filter(func(e: Dictionary) -> bool: return e.what == "reward" and e.who == p.net.me)
		same("%s gets it once" % p.net.my_name, mine.size(), 1)
	same("the other run has not moved", [other.stage(), other.quest.has_shard(), other.quest.snap.seal_open], ["tablet", false, false])
	same("nor heard of it", other.count("reward") + other.count("obelisk") + other.count("plate"), 0)

	# the clock is what it was: message 10 with the time and how far the day is ahead
	# it goes out every few seconds, and may be lost: wait for one
	var is_clock := func(m: PackedByteArray) -> bool: return m[0] == 10
	await until(func() -> bool: return a.net.raw.any(is_clock), 10.0)
	var clocks := a.net.raw.filter(is_clock)
	ok(
		"the clock says what it always said",
		clocks.size() > 0 and clocks.all(func(m: PackedByteArray) -> bool: return bytes_to_var(m.slice(1)) == [1234.5, 60.0, true])  # the last: players can hurt each other
	)
	ok("and nobody's time has moved", a.times.all(func(t: Array) -> bool: return absf(t[0] - 1234.5) < 0.5 and t[1] == 60.0))

	# the twin is let in as soon as the first is gone
	var id := b.net.me
	b.net.stop()
	ok("the token is free again", await until(func() -> bool: return twin.stage() == "kingdom" and twin.net.me != id))

	# what is reached stays with each player, also at home and in another world
	a.net.stop()
	ok("at home the own runs are there again", await until(func() -> bool: return a.stage() == "idle"))
	same("and the shard", [a.quest.has_shard(), a.quest.snap.mine.rewarded], [true, true])
	await pause(1.3)
	var kept := Store.new(folder.path_join("Ana.json"))
	same(
		"also in the file",
		[kept.state.has_shard(kept.token, "remembrance"), kept.state.players[kept.token].clues.size(), kept.state.runs.size()],
		[true, 4, 0]
	)
	var file := Store.new(folder.path_join("Mara.json"))
	same("the host keeps both runs", file.state.runs.size(), 2)
	host.net.stop()
	ok(
		"the end of the world leaves the host's own run",
		await until(func() -> bool: return Array(host.quest.snap.members) == [1]) and host.stage() == "kingdom"
	)


func behind_the_guide(party: Array[Player], other: Player) -> void:
	for p in party:
		await go(p, "marker_0")
	same("a guest calls the guide", await act(party[1], "request_gust", {"marker": 0}), "ok")
	for k in 20:  # Ana follows, the others stay
		await pause(0.25)
		if party[1].step.size() == 4:
			party[1].at = State.on_way(0, maxf(party[1].step[1] / 100.0 - 3.0, 0.0))
	var there: Dictionary = host.quest.store.state.guides.values()[0]
	var off := party.map(
		func(p: Player) -> float: return absf(p.step[1] / 100.0 + p.step[2] / 100.0 * 0.25 - there.s) if p.step.size() == 4 else 99.0
	)
	ok("all four see it at the same place, %.2f m apart at most, after %.1f m" % [off.max(), there.s], off.max() < 1.0 and there.s > 5.0)
	same("the other run sees none", other.step.size(), 0)
	for i in 6:
		if i:
			await act(party[i % 4], "request_gust", {"marker": i}, State.cairn(i))
		same("stone %d counts for all" % (i + 1), await act(party[i % 4], "reach_cairn", {"cairn": i + 1}, State.cairn(i + 1)), "ok")
	ok("everybody knows", await until(func() -> bool: return party.all(func(p: Player) -> bool: return p.quest.snap.cairn == 6)))


func everybody_away() -> void:
	for p: Node in root.get_children():
		if p is Player:
			p.net.stop()
			p.queue_free()
	await pause(0.3)


func party_at_the_chamber(names: Array) -> Array[Player]:  # they read the tablet together; then the run is set on to the chamber
	host = player(names[0])
	host.net.host(false, PORT)
	var out: Array[Player] = [host]
	await act(host, "examine_tablet", {}, "tablet")
	for n: String in names.slice(1):
		var p := await guest(n)
		same("%s goes along" % n, await act(p, "examine_tablet", {}, "tablet"), "ok")
		out.append(p)
	var run: Dictionary = host.quest.store.state.run_of(host.quest.store.token)
	run.merge({"stage": "echo", "oasis_seen": true, "seal_open": true, "murals": State.quest.murals.duplicate(), "hall_open": true}, true)
	host.quest.store.state._touch(run)
	await act(host, "show_clue", {"clue": "coord_147w_032n"})  # with some news the state goes out
	ok("all are at the chamber", await until(func() -> bool: return out.all(func(p: Player) -> bool: return p.stage() == "echo")))
	await pause(1.05)  # a host hears at most ten wishes a second
	return out


func echoes(p: Player) -> Array:
	return p.quest.snap.plates.values().map(func(q: Dictionary) -> int: return q.echo)


func four_in_the_chamber() -> void:
	print("four in the chamber, no echo")
	var party := await party_at_the_chamber(["Eli", "Fay", "Gus", "Hal"])
	var names := ["moon", "star", "sun", "water"]
	for i in 4:
		same("%s is held" % names[i], await act(party[i], "step_plate", {"plate": names[i], "occupied": true}, "plate_" + names[i]), "ok")
	same("nobody has left an echo", echoes(party[3]), [0, 0, 0, 0])
	ok(
		"four pairs of feet open the way",
		await until(func() -> bool: return party.all(func(p: Player) -> bool: return p.stage() == "trial"))
	)
	same("each hears of it once", party.map(func(p: Player) -> int: return p.count("echo_solved")), [1, 1, 1, 1])


func two_in_the_chamber() -> void:
	print("two in the chamber, with echoes; one drops out in the middle")
	var party := await party_at_the_chamber(["Ida", "Jon"])
	var a := party[0]
	var b := party[1]
	await act(a, "step_plate", {"plate": "moon", "occupied": true}, "plate_moon")
	same("one leaves an echo", await act(a, "leave_echo", {"plate": "moon"}), "ok")
	await act(b, "step_plate", {"plate": "star", "occupied": true}, "plate_star")
	same("the other too", await act(b, "leave_echo", {"plate": "star"}), "ok")
	var both := [a.net.me, b.net.me, 0, 0]
	ok("each sees whose they are", await until(func() -> bool: return echoes(a) == both and echoes(b) == both))
	same("nobody lets go what is not theirs", [await act(b, "dismiss_echo", {"plate": "moon"}), echoes(a)], ["again", both])
	b.net.stop()
	ok("who drops out takes the echo along", await until(func() -> bool: return echoes(a) == [a.net.me, 0, 0, 0]))
	same("what was right remains", a.quest.snap.echo_step, 2)
	b.free()
	b = await guest("Jon")
	await until(func() -> bool: return b.stage() == "echo")
	await act(b, "step_plate", {"plate": "star", "occupied": true}, "plate_star")
	same("back again, and once more", await act(b, "leave_echo", {"plate": "star"}), "ok")
	await act(a, "step_plate", {"plate": "sun", "occupied": true}, "plate_sun")
	same("the last plate", await act(b, "step_plate", {"plate": "water", "occupied": true}, "plate_water"), "ok")
	ok("two and two echoes open the way", await until(func() -> bool: return a.stage() == "trial" and b.stage() == "trial"))
	same("the echoes are gone", echoes(b), [0, 0, 0, 0])


func heard_by_host(token: String) -> int:  # how often
	var hex := token.to_ascii_buffer().hex_encode()
	return host.net.raw.filter(func(m: PackedByteArray) -> bool: return m.hex_encode().contains(hex)).size()


func own_pages() -> void:
	print("each reads the own book")
	host = player("Kit")
	host.net.host(false, PORT)
	var b := await guest("Lou")
	same("the guest takes one", await act(b, "take_book", {}, "lectern"), "ok")
	same("the host has none by that", host.quest.snap.mine.book, false)
	same("the host takes another", await act(host, "take_book", {}, "lectern"), "ok")
	var before := host.net.raw.filter(func(m: PackedByteArray) -> bool: return m[0] == Session.QUEST_ACT).size()
	host.quest.store.bookmark = 2
	b.quest.store.bookmark = 7
	for p: Player in [host, b]:
		p.quest.store.state.dirty = true
	await pause(1.4)
	var pages := ["Kit", "Lou"].map(func(n: String) -> int: return Store.new(folder.path_join(n + ".json")).bookmark)
	same("each their own page, kept in the own file", pages, [2, 7])
	same(
		"the host hears nothing of a page",
		host.net.raw.filter(func(m: PackedByteArray) -> bool: return m[0] == Session.QUEST_ACT).size(),
		before
	)
	ok("the book of the guest stays theirs at home", Store.new(folder.path_join("Lou.json")).state.players[b.quest.store.token].book)


func voices(p: Player) -> int:
	return p.net.raw.filter(func(m: PackedByteArray) -> bool: return m[0] == Session.VOICE).size()


func alone_in_the_sanctuary(a: Player, c: Player, other: Player) -> void:  # found by the review of 2026-12-27
	var sound := PackedByteArray()
	sound.resize(Session.SOUND)
	for p: Player in [a, c, other]:
		await go(p, "mural_0")
	for i in 5:
		a.net.speak(sound)
		await pause(0.03)
	ok("in the sanctuary the own run hears one", await until(func() -> bool: return voices(c) > 0))
	await pause(0.2)
	same("another run does not even get the sound", voices(other), 0)
	for p: Player in [a, c, other]:
		await go(p, "azhara")
	for i in 5:
		a.net.speak(sound)
		await pause(0.03)
	ok("outside everybody hears everybody", await until(func() -> bool: return voices(other) > 0))

	# a host that says more than it was asked
	var n := other.answers.size()
	host.net.quest_tell(other.net.me, {"answer": ["visit_kingdom", "ok"]})
	host.net.quest_tell(other.net.me, {"world": "%032x" % 7})
	await pause(0.3)
	same("an answer to nothing is none", other.answers.size(), n)
	same("nobody tells a second token", heard_by_host(Store.token_for(other.quest.store.token, "%032x" % 7)), 0)
