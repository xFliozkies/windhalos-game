extends "../ritual/test.gd"


# uv run play.py --words DIR [--part throw,friend,limits,cost,fire ...]: a player with a real mouse throws "tak"; a made-up friend does the same. Pictures go to DIR, which must exist
func run(m: Node3D) -> void:
	main = m
	dir = main.args.words
	main.walker.begin()
	main.net.state = "alone"
	var part: String = main.args.get("part", "limits,throw,friend")
	main.play(1)
	await wait(0.5)
	if "limits" in part:
		await limits()
	main.ritual.holds = 1
	if "throw" in part:
		await throws()
	if "friend" in part:
		await friend()
	if "body" in part:
		await body()
	if "later" in part:
		await later()
	if "loud" in part:
		await loud()
	if "voice" in part:
		await voices()
	if "kneels" in part:
		await kneels()
	if "crossed" in part:
		await crossed()
	if "flame" in part:
		await flame()
	if "fire" in part:
		await fires()
	if "guard" in part:
		await guards()
	if "sweep" in part:
		await sweep()
	if "take" in part:
		await take()
	if "film" in part:
		await films()
	if "storm" in part:
		await storm()
	if "near" in part:
		await near()
	if "price" in part:
		await price()
	if "ally" in part:
		await ally()
	if "rules" in part:
		await rules()
	if "rift" in part:
		await rift()
	if "gap" in part:
		await gap()
	if "undo" in part:
		await undo()
	if "torn" in part:
		await torn()
	if "ward" in part:
		await ward()
	if "shown" in part:
		await shown()
	if "answer" in part:
		await answer()
	if "cost" in part:
		await costs()
	main.get_tree().quit()


func pick() -> void:
	await word("tak")
	await wait(1.4)


func ok(what: String, good: bool) -> void:
	print("WORDS %s  %s" % ["pass" if good else "FAIL", what])


func flying() -> Array:
	return main.words.pool.filter(func(c: Node3D) -> bool: return c.phase >= 2)


func limits() -> void:
	var w: Node3D = main.words
	main.ritual.holds = 0
	put(0, 4, 0, -8)
	scroll()
	await wait(0.1)
	ok("without a God Shard the wheel knows only the word of the ritual", w.chosen == "mul")
	scroll()
	await wait(0.1)
	ok("and empty hands", w.chosen == "pan")
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.5)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.3)
	ok("without a God Shard there is no word", w.charge == 0.0 and flying().is_empty())
	main.ritual.holds = 1
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.3)
	click(MOUSE_BUTTON_LEFT, false)
	ok("empty hands throw nothing", w.charge == 0.0 and flying().is_empty())
	scroll()
	scroll()
	await wait(0.2)
	ok("a word one passes makes no seal", w.chosen == "tak" and w.gather == 0.0)
	scroll(-1)
	scroll(-1)
	await wait(0.6)
	ok("and back at empty hands nothing happens", w.chosen == "pan" and w.gather == 0.0)
	scroll()
	scroll()
	await wait(0.65)
	ok("the wheel stands still: the seal begins, %.2f s" % w.gather, w.gather > 0.15 and w.gather < 0.45)
	scroll(-1)
	scroll(-1)
	await wait(0.5)
	ok("turned on in the middle of it: the hands go back", w.gather == 0.0 and w.state() == 0.0)
	scroll()
	scroll()
	await wait(1.3)
	ok("ready: %.1f" % w.state(), w.state() == 3.0)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(1.0)
	var slow: float = w.charge
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.2)
	ok("one second charges %.2f and it flies when the button is let go" % slow, absf(slow - 1.0 / w.FULL) < 0.06 and flying().size() == 1)
	await wait(0.8)
	click(MOUSE_BUTTON_LEFT, true)
	click(MOUSE_BUTTON_RIGHT, true)
	await wait(0.6)
	ok("with the right button faster: %.2f after 0.6 s, hurried %.2f" % [w.charge, w.hurried], w.charge > 0.6 and w.hurried > 0.55)
	await wait(3.0)
	ok(
		"it never leaves by itself: %.2f, reach %.0f m" % [w.charge, w.reach()],
		w.charge == 1.0 and flying().size() == 1 and w.reach() == w.TO
	)
	main.menu.open = true
	await wait(0.6)
	main.menu.open = false
	await wait(0.3)
	ok("the menu puts it out: %.2f" % w.charge, w.charge == 0.0 and flying().size() == 1)
	click(MOUSE_BUTTON_LEFT, false)
	click(MOUSE_BUTTON_RIGHT, false)
	await wait(0.3)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.04)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.7)
	ok("a short click throws a short one: %.1f m" % main.walker.cam.global_position.distance_to(flying().back().goal), flying().size() == 2)
	main.walker.tilt = 1.0
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.5)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(1.2)
	ok("thrown at the sky it goes out in the air", flying().size() == 2)
	for i in 14:
		main.walker.tilt = -0.3
		click(MOUSE_BUTTON_LEFT, true)
		await wait(0.33)
		click(MOUSE_BUTTON_LEFT, false)
		await wait(0.55)
	ok("fourteen in a row: %d nodes" % w.pool.size(), w.pool.size() == w.POOL)
	await wait(0.4)  # at few FPS the thrust takes longer
	ok("after the throws it is still ready: %.2f, %.0f FPS" % [w.state(), Engine.get_frames_per_second()], w.state() == 3.0)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.5)
	scroll()
	await wait(0.2)
	click(MOUSE_BUTTON_LEFT, false)
	ok("the wheel puts a charged word out", w.charge == 0.0)
	await pick()
	press(KEY_E, true)
	await wait(0.8)
	ok("their own God Shard needs the hands", w.state() == 0.0 and w.chosen == "pan" and main.ritual.s > 0.0)
	press(KEY_E, false)
	await wait(9.5)
	ok("and nothing is left of them", flying().is_empty() and not main.me.hands.visible)


func throws() -> void:
	for q: Array in [
		["meadow", 0, 4, 0, -10, 1.1],
		["cliff", 270, -880, 20, 8, 2.3],
		["night", 0, 4, 0, -10, 1.1],
		["red", main.storm.heart.x + 6, main.storm.heart.z + 16, 40, -10, 1.1]
	]:
		if q[0] == "night":
			main.day.ahead = 60.0 * 18.0
		else:
			main.day.ahead = 0.0
		put(q[1], q[2], q[3], q[4])
		await wait(1.0)
		if q[0] == "meadow":
			scroll()
			scroll()
			for t: float in [0.2, 0.55, 0.78, 0.9, 1.0, 1.1, 1.6]:
				while main.words.turned < t:
					await main.get_tree().process_frame
				await shot("wheel-%04.2f" % t)
		await wait(1.0)
		click(MOUSE_BUTTON_LEFT, true)
		await main.get_tree().process_frame
		await main.get_tree().process_frame
		for t: float in [0.15, 0.4, q[5]]:
			while main.words.held_for < t:
				await main.get_tree().process_frame
			await shot("%s-0-holds-%04.2f" % [q[0], t])
		click(MOUSE_BUTTON_LEFT, false)
		while flying().is_empty() or flying().all(func(c: Node3D) -> bool: return c.age > 1.0):
			await main.get_tree().process_frame
		var c: Node3D = flying().filter(func(c: Node3D) -> bool: return c.age < 1.0)[0]
		print(
			(
				"WORDS %s: goal %.1f m away, power %.2f, flight %.2f s"
				% [q[0], main.walker.cam.global_position.distance_to(c.goal), c.power, c.long]
			)
		)
		for t: float in [0.03, c.long * 0.6, c.long + 0.03, c.long + 0.12, c.long + 0.3, c.long + 0.9, c.long + 3.5]:
			while c.age < t:
				await main.get_tree().process_frame
			await shot("%s-1-%05.2f" % [q[0], t - c.long + 1.0])
		if q[0] != "cliff":  # once more, near
			main.walker.tilt = -0.42
			await wait(0.3)
			click(MOUSE_BUTTON_LEFT, true)
			await wait(0.32)
			click(MOUSE_BUTTON_LEFT, false)
			await wait(0.30)
			for i in 4:
				await shot("%s-2-near-%d" % [q[0], i])
				await wait([0.10, 0.25, 0.9, 0.0][i])
		await wait(1.0)


func friend() -> void:
	main.day.ahead = 0.0
	put(3.2, 3.2, 55, -4)
	main.net.players[2] = {"name": "Mara", "ping": 0}
	var at := Vector3(0, main.ground_at(0, 0), 0)
	var goal := Vector3(0, main.ground_at(0, -9), -9)
	var t := 0.0
	var threw := false
	var seals := [0.65, 1.2]
	var marks := [0.7, 1.3, 1.52, 1.60, 1.68, 1.9]
	await wait(0.5)
	while t < 1.3:  # her seal
		t += main.get_process_delta_time()
		main.friends.moved(2, Time.get_ticks_msec(), at, 0.0, 0.0, 0, Vector3(0, 0, 1), 4.0 + t if t < 0.73 else 3.0)
		await main.get_tree().process_frame
		if seals and t > seals[0]:
			await shot("friend-0-seal-%04.2f" % seals.pop_front())
	t = 0.0
	while t < 2.6:
		t += main.get_process_delta_time()
		var x := minf(t / 2.2, 0.6) if t < 1.4 else (1.0 + (t - 1.4) if t < 1.86 else 3.0)
		if t >= 1.4 and not threw:
			threw = true
			main.net.thrown.emit(2, goal, Vector3.UP, 0.6)
		main.friends.moved(2, Time.get_ticks_msec(), at, 0.0, 0.0, 0, Vector3(0, 0, 1), x)
		await main.get_tree().process_frame
		if marks and t > marks[0]:
			await shot("friend-%04.2f" % marks.pop_front())
	ok("the word of a friend flies and strikes", flying().size() >= 1)
	var w: CharacterBody3D = main.walker
	for q: Array in [[1.2, true], [6.0, false]]:  # and one that strikes beside this player
		await wait(1.2)
		var stood: Vector3 = w.position
		var far := stood + Vector3(q[0], 0, 0)
		far.y = main.ground_at(far.x, far.z)
		main.friends.moved(2, Time.get_ticks_msec(), at, 0.0, 0.0, 0, Vector3(0, 0, 1), 1.0)
		await wait(0.2)
		main.net.thrown.emit(2, far, Vector3.UP, 1.0)
		main.friends.moved(2, Time.get_ticks_msec(), at, 0.0, 0.0, 0, Vector3(0, 0, 1), 1.2)
		await wait(1.6)
		var went := stood.distance_to(w.position)
		ok("tak %.1f m away pushes this player %.1f m" % [q[0], went], went > 0.8 and went < 6.0 if q[1] else went < 0.1)
	main.friends.drop(2)


func body() -> void:  # "tak" stops at the first player in its way, here a made-up one, and this player when that one throws
	var d: Node = main.dev.parts
	var w: CharacterBody3D = main.walker
	put(0, 4, 0, -4)
	main.dev.run("hour 10")
	d.act_partner("stands")
	await word("tak")
	await wait(1.4)
	for q: Array in [[1.0, 0.0, true], [1.6, 14.0, false]]:  # at them, and past them
		d.act_partner("goes")
		d.act_partner("stands")
		await wait(0.4)
		var they: Vector3 = d.partner.at
		var turn: float = w.turn
		var chest: Vector3 = they + Vector3.UP * 1.1 - w.cam.global_position
		w.tilt = atan2(chest.y, Vector2(chest.x, chest.z).length())
		w.turn += deg_to_rad(q[1])
		click(MOUSE_BUTTON_LEFT, true)
		await wait(q[0])
		await shot("body-mark-%d" % int(q[1]))
		click(MOUSE_BUTTON_LEFT, false)
		while flying().is_empty() or flying().all(func(c: Node3D) -> bool: return c.age > 1.0):
			await main.get_tree().process_frame
		var c: Node3D = flying().filter(func(c: Node3D) -> bool: return c.age < 1.0)[0]
		var off: float = ((c.goal - they) * Vector3(1, 0, 1)).length()
		ok("tak strikes %.2f m from the middle of the partner" % off, off < 0.45 if q[2] else off > 1.0)
		for t: float in [0.02, 0.12, 0.3, 0.8]:
			while c.age < c.long + t:
				await main.get_tree().process_frame
			await shot("body-%d-%04.2f" % [int(q[1]), t])
		ok("a mark in the ground: %s" % c.scar.visible, c.scar.visible != q[2])
		await wait(1.0)
		var went: float = they.distance_to(d.partner.at)
		ok("they are pushed %.1f m, away from me" % went, went > 0.8 and d.partner.at.z < they.z if q[2] else went < 0.1)
		w.turn = turn
	d.act_partner("goes")
	d.act_partner("tak")
	var stood := w.position
	while d.partner.since < 2.45:
		await main.get_tree().process_frame
	var c: Node3D = null
	while c == null or c.phase != 3:
		await main.get_tree().process_frame
		for one: Node3D in main.words.pool:
			if one.by == d.PARTNER and one.phase >= 2:
				c = one
	for t: float in [0.02, 0.12, 0.3]:
		while c.age < c.long + t:
			await main.get_tree().process_frame
		await shot("body-me-%04.2f" % t)
	await wait(1.4)
	ok(
		"theirs strikes me and pushes me %.1f m, away from them" % stood.distance_to(w.position),
		stood.distance_to(w.position) > 0.8 and w.position.z > stood.z
	)
	d.act_partner("goes")


func five_of(id: int) -> Array:
	return main.words.pool.filter(func(c: Node3D) -> bool: return c.phase >= 2 and c.small < 1.0 and c.by == id)


func take() -> void:  # "take" with a real mouse, then against a made-up player, and theirs against this one. Also --at-red 1, --night 1
	var d: Node = main.dev.parts
	var w: CharacterBody3D = main.walker
	if main.args.has("theirs"):
		put(0, 4, 0, -4)
		main.dev.run("hour 10")
		await wait(0.5)
		await theirs(d)
		return
	if main.args.has("at-red"):
		put(main.storm.heart.x + 6, main.storm.heart.z + 16, 40, -8)
	else:
		put(0, 4, 0, -8)
	main.dev.run("hour 22" if main.args.has("night") else "hour 10")
	await wait(0.6)
	await word("take")
	while main.words.gather == 0.0:
		await main.get_tree().process_frame
	for t: float in [0.25, 0.44, 0.60]:
		while main.words.gather < t:
			await main.get_tree().process_frame
		await shot("take-0-seal-%04.2f" % t)
	await wait(0.6)
	ok("ready: %.1f" % main.words.state(), main.words.state() == 3.0)
	click(MOUSE_BUTTON_LEFT, true)
	await main.get_tree().process_frame
	for t: float in [0.22, 0.42, 0.52, 0.7, 1.1, 2.0]:
		while main.words.held_for < t:
			await main.get_tree().process_frame
		await shot("take-1-holds-%04.2f" % t)
	click(MOUSE_BUTTON_LEFT, false)
	while main.words.since < 0.0:
		await main.get_tree().process_frame
	var began: float = main.time
	var many_ := 0
	var times := []
	for t: float in [0.05, 0.12, 0.2, 0.3, 0.42, 0.52, 0.62, 0.72, 0.85, 1.1, 1.6, 4.0]:
		while main.time < began + t:
			await main.get_tree().process_frame
		await shot("take-2-%04.2f" % t)
	many_ = five_of(0).size()
	ok("five fly: %d" % many_, many_ == 5)
	times = five_of(0).map(func(c: Node3D) -> float: return c.long)
	times.sort()
	ok(
		"they strike one after the other: %s" % [times.map(func(x: float) -> String: return "%.2f" % x)],
		many_ == 5 and times[4] - times[0] > 0.15
	)
	ok("the hands are ready again: %.1f" % main.words.state(), main.words.state() == 3.0)
	for i in 6:  # quickly, one after the other
		click(MOUSE_BUTTON_LEFT, true)
		await wait(0.10)
		click(MOUSE_BUTTON_LEFT, false)
		await wait(1.1)
	ok("six in a row: %d of the pool" % main.words.pool.size(), main.words.pool.size() <= main.words.POOL + 6)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.8)
	scroll()
	await wait(1.2)
	click(MOUSE_BUTTON_LEFT, false)
	ok("the wheel puts it out", not main.words.many.held.has(0) and five_of(0).all(func(c: Node3D) -> bool: return c.phase != 1))
	if main.args.has("at-red") or main.args.has("night"):
		return
	main.words.forget()
	put(0, 4, 0, -4)
	d.act_partner("stands")
	await word("take")
	await wait(1.4)
	var they: Vector3 = d.partner.at
	var chest: Vector3 = they + Vector3.UP * 1.1 - w.cam.global_position
	w.tilt = atan2(chest.y, Vector2(chest.x, chest.z).length())
	click(MOUSE_BUTTON_LEFT, true)
	await wait(1.2)
	await shot("take-3-aims")
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.45)
	await shot("take-3-strikes")
	await wait(1.4)
	ok("the one in the middle pushes the partner %.1f m" % they.distance_to(d.partner.at), they.distance_to(d.partner.at) > 0.5)
	await theirs(d)


func hides(t := 1.0) -> void:  # one "taki", with a real mouse
	click(MOUSE_BUTTON_LEFT, true)
	await wait(t)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.9)


func later() -> void:  # "taki": planted, stepped on by a partner, theirs by this player, escaped, struck. Also --at-red 1, --night 1
	var d: Node = main.dev.parts
	var w: CharacterBody3D = main.walker
	var l: Node3D = main.words.later
	if main.args.has("theirs"):
		main.dev.run("hour 10")
		await later_theirs(d)
		return
	if main.args.has("at-red"):
		put(main.storm.heart.x + 6, main.storm.heart.z + 16, 40, -22)
	else:
		put(0, 4, 0, -22)
	main.dev.run("hour 22" if main.args.has("night") else "hour 10")
	await wait(0.6)
	await word("taki")
	while main.words.gather == 0.0:
		await main.get_tree().process_frame
	for t: float in [0.25, 0.44, 0.60]:
		while main.words.gather < t:
			await main.get_tree().process_frame
		await shot("later-0-seal-%04.2f" % t)
	await wait(0.6)
	ok("ready: %.1f" % main.words.state(), main.words.state() == 3.0)
	click(MOUSE_BUTTON_LEFT, true)
	await main.get_tree().process_frame
	for t: float in [0.3, 0.9]:
		while main.words.held_for < t:
			await main.get_tree().process_frame
		await shot("later-1-holds-%04.2f" % t)
	click(MOUSE_BUTTON_LEFT, false)
	while l.traps.is_empty():
		await main.get_tree().process_frame
	var t: RefCounted = l.traps[0]
	for x: float in [0.08, 0.2, 0.3, 0.45, 0.9, 1.9, 3.6]:
		while main.time - t.born < x:
			await main.get_tree().process_frame
		await shot("later-2-%04.2f" % x)
	print("WORDS taki lies %.1f m away" % w.position.distance_to(t.at))
	var stood := w.position
	w.position = t.at + Vector3.UP * 0.1
	await wait(0.5)
	ok("the own feet do not set it off", t.sprung < 0.0)
	w.position = stood
	w.velocity = Vector3.ZERO
	await wait(0.3)
	d.act_partner("walks")
	d.partner.at = t.at + (t.at - stood).normalized() * 4.0
	var last := 0.0
	while t.sprung < 0.0 and last < 5.0:
		last += main.get_process_delta_time()
		await main.get_tree().process_frame
	ok("the partner sets it off", t.sprung >= 0.0)
	var high := 0.0
	var ground: float = d.partner.at.y
	var pictures := [0.2, 0.40, 0.48, 0.53, 0.60, 0.72, 0.9, 1.4, 2.4]
	while main.time - t.sprung < 2.6:
		await main.get_tree().process_frame
		high = maxf(high, d.partner.at.y - ground)
		if pictures and main.time - t.sprung > pictures[0]:
			await shot("later-3-%04.2f" % pictures.pop_front())
	ok("they fly %.1f m up" % high, high > 0.8)
	ok("the slabs stand", l.bursts.any(func(b: RefCounted) -> bool: return b.began >= 0.0 and not b.shapes[0].disabled))
	d.act_partner("goes")
	await wait(6.0)
	await shot("later-3-sinks")
	await wait(3.0)
	ok(
		"and are gone again",
		l.bursts.all(func(b: RefCounted) -> bool: return b.began < 0.0 and b.shapes[0].disabled) and l.traps.is_empty()
	)
	if main.args.has("at-red") or main.args.has("night"):
		return
	for i in 4:
		w.turn += 0.5
		await hides(0.25)
	await wait(0.2)
	ok("never more than three: %d" % l.traps.size(), l.traps.size() == 3)
	w.tilt = 1.0
	await hides(0.4)
	ok("in the sky there is no ground for it: %d" % l.traps.size(), l.traps.size() == 3)
	await wait(1.0)
	var foot: Vector3 = l.traps[0].at
	main.words.knocks(foot + Vector3(1, 0, 0), 2.0, 0.0, 0.0, 0.0, 1, 0)
	await wait(0.8)
	ok("the blow of another word sets one off: %d left" % l.traps.size(), l.traps.size() <= 2)
	await later_theirs(d)


func later_theirs(d: Node) -> void:
	var w: CharacterBody3D = main.walker
	var l: Node3D = main.words.later
	var t: RefCounted
	var stood := Vector3.ZERO
	var last := 0.0
	var high := 0.0
	var pictures := []
	main.words.forget()
	await wait(0.3)
	put(0, 4, 0, -14)
	d.act_partner("taki")
	for x: float in [1.8, 2.5, 2.62]:
		while d.partner.since < x:
			await main.get_tree().process_frame
		await shot("later-4-partner-%04.2f" % x)
	await wait(2.4)
	await shot("later-4-theirs")
	t = l.traps[0]
	stood = t.at
	w.position = t.at + Vector3(0.6, 0.1, 0.6)
	last = 0.0
	high = 0.0
	pictures = [0.3, 0.48, 0.55, 0.7, 1.0]
	while last < 2.2:
		last += main.get_process_delta_time()
		await main.get_tree().process_frame
		high = maxf(high, w.position.y - stood.y)
		if pictures and t.sprung >= 0.0 and main.time - t.sprung > pictures[0]:
			await shot("later-5-me-%04.2f" % pictures.pop_front())
	ok(
		"theirs throws me %.1f m up and %.1f m away" % [high, stood.distance_to(w.position)],
		high > 1.2 and stood.distance_to(w.position) > 2.0
	)
	d.act_partner("goes")
	main.words.forget()
	d.act_partner("taki")
	await wait(4.6)
	t = l.traps[0]
	w.position = t.at + Vector3(1.3, 0.1, 0)
	while t.sprung < 0.0:
		await main.get_tree().process_frame
	stood = w.position
	last = 0.0
	while last < 1.2:  # as fast as they run
		last += main.get_process_delta_time()
		w.velocity = Vector3(7.0, w.velocity.y, 0)
		await main.get_tree().process_frame
	print("WORDS whoever runs at once is %.1f m away, stun %.2f" % [t.at.distance_to(w.position), main.words.stun])
	d.act_partner("goes")


func fires() -> void:  # "gar" with a real mouse: the line, the fire, who may pass and who not; then a partner's. Also --at-red 1, --night 1
	var d: Node = main.dev.parts
	var w: CharacterBody3D = main.walker
	var f: Node3D = main.words.fire
	var red: bool = main.args.has("at-red")
	if red:
		put(main.storm.heart.x + 6, main.storm.heart.z + 16, 40, -14)
	else:
		put(0, 4, 0, -14)
	main.dev.run("hour 22" if main.args.has("night") else "hour 10")
	await wait(0.6)
	await word("gar")
	while main.words.gather == 0.0:
		await main.get_tree().process_frame
	for t: float in [0.25, 0.36, 0.45, 0.60]:
		while main.words.gather < t:
			await main.get_tree().process_frame
		await shot("fire-0-seal-%04.2f" % t)
	await wait(0.6)
	ok("ready: %.1f" % main.words.state(), main.words.state() == 3.0)
	click(MOUSE_BUTTON_LEFT, true)
	await main.get_tree().process_frame
	for t: float in [0.3, 0.9, 2.3]:
		while main.words.held_for < t:
			await main.get_tree().process_frame
		await shot("fire-1-holds-%04.2f" % t)
	click(MOUSE_BUTTON_LEFT, false)
	var b := await burning()
	var turned: float = w.turn
	var pictures := [0.08, 0.2, 0.32, 0.5, 0.75, 1.05, 1.4, 1.75]
	while b.led:  # they look to the left, then to the right, and the fire goes there
		w.turn = turned + 0.75 * sin((main.time - b.born) * 3.6)
		await main.get_tree().process_frame
		if pictures and main.time - b.born > pictures[0]:
			await shot("fire-2-%04.2f" % pictures.pop_front())
	w.turn = turned
	await wait(0.5)
	await shot("fire-2-stands")
	var bent := 0.0
	for p: Vector3 in b.points:
		var off: Vector3 = p - b.points[0]
		bent = maxf(bent, absf(off.dot(Vector3(cos(turned), 0, -sin(turned)))))
	print("WORDS gar burns over %.1f m, %d points, %.1f m beside the straight line" % [b.ends, b.points.size(), bent])
	ok("it follows where they look", bent > 1.0)
	var middle: Vector3 = b.at(b.ends * 0.5)
	var way: Vector3 = ((b.at(b.ends * 0.5 + 0.5) - b.at(b.ends * 0.5 - 0.5)) * Vector3(1, 0, 1)).normalized()
	var side: Vector3 = way.cross(Vector3.UP)
	look_from(middle - side * 9.0, middle)
	await wait(0.15)
	await shot("fire-3-side")
	look_from(middle - side * 3.0 - way * 1.5, middle)
	await wait(0.15)
	await shot("fire-3-near")
	look_from(middle - side * 1.6, middle)
	ok("before they touch it they do not burn", not f.burns_now(0))
	var last := 0.0
	while last < 0.7:  # they run through it
		last += main.get_process_delta_time()
		w.velocity = Vector3(side.x * 7.0, w.velocity.y, side.z * 7.0)
		await main.get_tree().process_frame
	ok("it holds nobody up: %.1f m beyond it" % (w.position - middle).dot(side), (w.position - middle).dot(side) > 1.0 and w.thrown <= 0.0)
	ok("but they burn", b.hit.has(0) and f.burns_now(0))
	await shot("fire-3-i-burn")
	await wait(1.0)
	await shot("fire-3-i-burn-on")
	await wait(2.6)
	ok("and it goes out by itself", not f.burns_now(0) and not f.alight.has(0))
	look_from(b.points[0] - way * 3.0 - side * 2.0, middle)
	while main.time - b.born < 7.0:
		await main.get_tree().process_frame
	for x: float in [7.3, 7.6, 7.9, 9.0, 14.0]:
		while main.time - b.born < x:
			await main.get_tree().process_frame
		await shot("fire-4-dies-%05.2f" % x)
	w.position = middle
	w.velocity = Vector3.ZERO
	await wait(0.3)
	ok("cold, one may stand on it", not b.hit.has(0) or main.time - b.hit[0] > 1.0)
	while b.born >= 0.0:
		await main.get_tree().process_frame
	ok("and nothing of it is left", not b.ground.visible and not f.fire.visible and not b.burns.playing)
	if red or main.args.has("night") or main.args.has("quality"):
		return
	put(0, 4, 0, -14)
	for i in 3:
		w.turn = turned + 0.5 * i
		click(MOUSE_BUTTON_LEFT, true)
		await wait(0.4)
		click(MOUSE_BUTTON_LEFT, false)
		await wait(1.3)
	var many: int = f.all.filter(func(q: RefCounted) -> bool: return q.born >= 0.0 and main.time - q.born - f.HITS < q.dies).size()
	ok("never more than two burn: %d" % many, many == 2)
	main.words.forget()
	main.words.later._plant(0, [10, 1, f.line(9.0)[4], Vector3.UP, 0.0, main.time - 3.0])
	click(MOUSE_BUTTON_LEFT, true)
	await wait(1.0)
	click(MOUSE_BUTTON_LEFT, false)
	b = await burning()
	await wait(1.0)
	var traps: Array = main.words.later.traps
	ok("it sets off a hidden word", traps.is_empty() or traps[0].sprung >= 0.0)
	main.words.forget()
	await wait(0.3)
	put(0, 4, 0, -14)
	d.act_partner("gar")
	for x: float in [1.8, 2.6, 3.0, 3.4, 4.6]:
		while d.partner.since < x:
			await main.get_tree().process_frame
		await shot("fire-5-partner-%04.2f" % x)
	b = f._newest(d.PARTNER)
	middle = b.at(6.0)
	side = ((b.at(6.5) - b.at(5.5)) * Vector3(1, 0, 1)).normalized().cross(Vector3.UP)
	w.position = middle + side * 0.8
	w.velocity = -side * 4.0
	await wait(0.5)
	ok("theirs sets me on fire and does not push", b.hit.has(0) and f.burns_now(0) and w.thrown <= 0.0)
	b.dies = 0.0
	await wait(0.2)
	main.words.forget()
	click(MOUSE_BUTTON_LEFT, true)  # and theirs in the own one
	await wait(1.0)
	click(MOUSE_BUTTON_LEFT, false)
	b = await burning()
	await wait(0.8)
	d.partner.does = "stands"
	d.partner.at = b.at(3.0) + Vector3(0.3, 0, 0)
	var from: Vector3 = d.partner.at
	await wait(0.1)
	await shot("fire-6-partner-touches")
	await wait(0.6)
	ok("the partner burns and is not pushed", f.burns_now(d.PARTNER) and from.distance_to(d.partner.at) < 0.1)
	b.dies = 0.0
	for x: float in [2.0, 4.5]:
		look_from(d.partner.at + Vector3(x, 0, x * 0.4), d.partner.at + Vector3.UP * 0.2)
		await wait(0.1)
		await shot("fire-6-partner-burns-%.1f" % x)
	await wait(3.0)
	ok("then they are out", not f.alight.has(d.PARTNER))
	d.act_partner("goes")
	main.words.forget()


func voices() -> void:  # "ren" with a real mouse: seal, breath, shout, the ring; whom it reaches, and what holds it off. Also --at-red 1, --night 1, --quality low
	var d: Node = main.dev.parts
	var w: CharacterBody3D = main.walker
	var v: Node3D = main.words.voice
	var red: bool = main.args.has("at-red")
	if red:
		put(main.storm.heart.x + 6, main.storm.heart.z + 16, 40, -8)
	else:
		put(0, 4, 0, -8)
	main.dev.run("hour 22" if main.args.has("night") else "hour 10")
	await wait(0.6)
	d.act_partner("stands")
	await wait(0.3)
	await word("ren")
	while main.words.gather == 0.0:
		await main.get_tree().process_frame
	for t: float in [0.30, 0.45, 0.60]:
		while main.words.gather < t:
			await main.get_tree().process_frame
		await shot("voice-0-seal-%04.2f" % t)
	while main.words.state() != 3.0:
		await main.get_tree().process_frame
	click(MOUSE_BUTTON_LEFT, true)
	await main.get_tree().process_frame
	for t: float in [0.4, 1.2, 2.4]:
		while main.words.held_for < t:
			await main.get_tree().process_frame
		await shot("voice-1-breath-%04.2f" % t)
	var they: Vector3 = d.partner.at
	var stood := w.position
	click(MOUSE_BUTTON_LEFT, false)
	var q := await shouting()
	for t: float in [0.10, 0.20, 0.27, 0.32, 0.38, 0.46, 0.56, 0.70, 0.90, 1.30]:
		while main.time - q.born < t:
			await main.get_tree().process_frame
		await shot("voice-2-%04.2f" % t)
	await wait(0.6)
	ok("full it goes %.1f m" % q.full, q.full > 13.9)
	ok("the partner is thrown back %.1f m" % they.distance_to(d.partner.at), they.distance_to(d.partner.at) > 1.0)
	ok("it does not move the one who shouts", stood.distance_to(w.position) < 0.1)
	d.act_partner("goes")
	d.act_partner("ren")
	for t: float in [0.45, 1.6, 2.7, 3.06, 3.14, 3.24, 3.36, 3.6]:
		while d.partner.since < t:
			await main.get_tree().process_frame
		if t == 2.7:
			stood = w.position
		await shot("voice-3-partner-%04.2f" % t)
	await wait(0.6)
	ok("theirs throws me back %.1f m" % stood.distance_to(w.position), stood.distance_to(w.position) > 1.0)
	d.act_partner("goes")
	await wait(1.6)
	ok("nothing is left of it", v.all.all(func(o: RefCounted) -> bool: return o.born < 0.0 and not o.ring.visible))
	if red or main.args.has("night") or main.args.has("quality"):
		return
	put(0, 4, 0, -8)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.4)
	click(MOUSE_BUTTON_LEFT, false)
	q = await shouting()
	ok("let go early it goes %.1f m" % q.full, q.full < 8.0)
	await wait(1.5)
	var id: int = d.PARTNER
	var ahead := Vector3(-sin(w.turn), 0, -cos(w.turn))
	for far: float in [8.0, 13.0]:
		stood = w.position
		var at := stood + ahead * far
		at.y = main.ground_at(at.x, at.z)
		main.net.waked.emit(id, [18, at, 0.0, 12.0, main.time])
		await wait(1.6)
		ok("from %.0f m of 12: %.1f m" % [far, stood.distance_to(w.position)], (stood.distance_to(w.position) > 0.5) == (far < 12.0))
	var rock := StaticBody3D.new()  # between the two, 3 m wide and high: the shout does not go through it
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(3, 3, 3)
	rock.add_child(box)
	rock.collision_layer = main.ROCK
	main.add_child(rock)
	stood = w.position
	rock.position = stood + ahead * 4.0 + Vector3.UP
	await wait(0.2)
	var behind := stood + ahead * 8.0
	behind.y = main.ground_at(behind.x, behind.z)
	main.net.waked.emit(id, [18, behind, 0.0, 12.0, main.time])
	await wait(1.6)
	ok("behind a rock, 8 m of 12: %.1f m" % stood.distance_to(w.position), stood.distance_to(w.position) < 0.1)
	rock.queue_free()
	main.words.later._plant(0, [10, 1, main.words._even(w.position + ahead * 4.0, Vector3.UP), Vector3.UP, 0.0, main.time - 3.0])
	main.words.later.traps[-1].at = Vector3(
		w.position.x + ahead.x * 4.0,
		main.ground_at(w.position.x + ahead.x * 4.0, w.position.z + ahead.z * 4.0),
		w.position.z + ahead.z * 4.0
	)
	v.throws(0.2)
	await wait(0.9)
	var traps: Array = main.words.later.traps
	ok("it sets off a hidden word", traps.is_empty() or traps[0].sprung >= 0.0)
	main.words.forget()
	await wait(0.4)
	put(0, 4, 0, -8)
	await word("taku")
	while main.words.state() != 3.0:
		await main.get_tree().process_frame
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.6)
	stood = w.position
	var from := stood + ahead * 6.0
	from.y = main.ground_at(from.x, from.z)
	main.net.waked.emit(id, [18, from, 0.0, 12.0, main.time])
	await wait(0.9)
	ok(
		"taku holds it off: %.1f m, load %.1f" % [stood.distance_to(w.position), main.words.guard.load_of(0)],
		stood.distance_to(w.position) < 0.2
	)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.6)
	main.words.forget()


func kneels() -> void:  # a partner strikes "ren" into even ground, into hillsides and into the floor of a house: do the palms meet it? With a picture of each
	var d: Node = main.dev.parts
	var places := [["even", Vector3(-2.7, 0, -4.3), PI]]
	for steep: float in [0.2, 0.4, 0.6]:  # metres up for each metre ahead
		var best := [9.0]
		for i in 4000:
			var p := Vector3(fposmod(i * 0.754877, 1.0) * 160.0 - 80.0, 0, fposmod(i * 0.569840, 1.0) * 160.0 - 80.0)
			var h: float = main.ground_at(p.x, p.z)
			var up := Vector2(main.ground_at(p.x + 0.5, p.z) - h, main.ground_at(p.x, p.z + 0.5) - h) * 2.0
			var back := Vector2(h - main.ground_at(p.x - 0.5, p.z), h - main.ground_at(p.x, p.z - 0.5)) * 2.0
			var off := absf(up.length() - steep) + up.distance_to(back)
			if off < best[0] and main.depth_at(p.x, p.z) <= 0.0 and absf(main.craft._floor(p.x, p.z, h) - h) < 0.05:
				best = [off, p, atan2(-up.x, -up.y)]
		for q: Array in [["up", 0.0], ["down", PI], ["across", PI * 0.5]]:
			places.append(["%s_%d" % [q[0], roundi(steep * 100.0)], best[1], best[2] + q[1]])
	main.town.finish()
	for one: Dictionary in main.town.standing:
		if one.name != "cottage" or places[-1][0] == "house":
			continue
		var rooms: RefCounted = main.town.made[one.name].rooms
		for i in 400:  # a free place in a room
			var l := Vector3(fposmod(i * 0.754877, 1.0) * 10.0 - 5.0, 0.6, fposmod(i * 0.569840, 1.0) * 10.0 - 5.0)
			if not rooms.indoors(l) or not rooms.indoors(l + Vector3(0, 0, 1.6)) or not rooms.indoors(l - Vector3(0, 0, 1.6)):
				continue
			var p: Vector3 = one.at * l
			var h: float = main.craft._floor(p.x, p.z, p.y)
			var free := true
			for k in 25:
				var v := p + Vector3(k % 5 - 2, 0, k / 5 - 2) * 0.5
				free = free and absf(main.craft._floor(v.x, v.z, p.y) - h) < 0.04
			if free:
				places.append(["house", Vector3(p.x, h, p.z), one.at.basis.get_euler().y])
				print("WORDS the floor of the house lies %.2f m over the land" % (h - main.ground_at(p.x, p.z)))
				break
	ok("a house was found", places[-1][0] == "house")
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.fov = 40.0
	main.add_child(cam)
	for q: Array in places:
		var at: Vector3 = q[1]
		var side := Vector3(cos(q[2]), 0, -sin(q[2]))
		var ahead := Vector3(-sin(q[2]), 0, -cos(q[2]))
		if q[0] != "house":
			at.y = main.ground_at(at.x, at.z)
		var far: float = 1.7 if q[0] == "house" else 2.8
		put(at.x - ahead.x * 5.0, at.z - ahead.z * 5.0, rad_to_deg(q[2]))
		if q[0] == "house":  # not above the roof
			main.walker.position = at - ahead * 1.4
		d.act_partner("goes")
		await wait(1.0)
		d.act_partner("stands")
		var p: Dictionary = d.partner
		p.at = at
		p.home = at
		p.turn = q[2]
		p.speed = Vector3.ZERO
		await wait(0.8)
		d.act_partner("ren")
		var eye := at + side * far + ahead * far * 0.5
		eye.y = maxf(at.y, main.craft._floor(eye.x, eye.z, at.y + 1.0)) + 1.1
		cam.look_at_from_position(eye, at + ahead * 0.35 + Vector3.UP * 0.45)
		cam.make_current()
		var b: Node3D = main.friends.all[d.PARTNER].figure
		var s: Skeleton3D = b.skeleton
		while p.since < 3.25:
			await main.get_tree().process_frame
			cam.make_current()
		await b.arms.modification_processed  # only now the joints are where one sees them
		var text := ""
		var worst := 0.0
		for n: String in ["LeftHand", "RightHand"]:
			var v: Vector3 = b.global_transform * b.joint(n)
			var off: float = v.y - main.craft._floor(v.x, v.z, at.y) - 0.056 * s.global_basis.get_scale().y
			worst = maxf(worst, absf(off))
			text += "%s %+.3f  " % [n, off]
		for n: String in ["LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot"]:
			var v: Vector3 = b.global_transform * b.joint(n)
			text += "%s %.2f  " % [n, v.y - main.craft._floor(v.x, v.z, at.y)]
		ok("%s: palms off the ground by %s" % [q[0], text], worst < 0.04)
		await shot("kneels-" + q[0])
	d.act_partner("goes")
	cam.queue_free()
	main.walker.cam.make_current()


func loud() -> void:  # what the shout of "ren" costs on the card, seen by whoever shouts and by whoever stands before them
	var v: Node3D = main.words.voice
	var id: RID = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	put(0, 4, 0, -8)
	await wait(0.6)
	var at: Vector3 = main.walker.position
	for n: String in ["own", "other"]:
		for many: int in [0, 1, 3, 0]:
			var all := []
			for i in 90:
				for k in many:
					if v.all[k].born < 0.0:
						v._begin(98, [18, at + Vector3(k * 2.0, 0, 0 if n == "own" else -9), 0.0, 14.0, main.time])
					v.all[k].hit[0] = true
					v.all[k].born = main.time - v.GASP - 0.2
				await main.get_tree().process_frame
				all.append(RenderingServer.viewport_get_measured_render_time_gpu(id))
			main.words.forget()
			all = all.slice(20)
			all.sort()
			print("COST %s, %d shouts: card %.2f ms, slow tenth %.2f" % [n, many, all[35], all[63]])


func shouting() -> RefCounted:  # the newest shout
	while true:
		for q: RefCounted in main.words.voice.all:
			if q.born >= 0.0 and main.time - q.born < 0.15:
				return q
		await main.get_tree().process_frame
	return null


func crossed() -> void:  # two walls of "gar", one through the other and one behind the other, from four sides; --at-red 1, --night 1
	var f: Node3D = main.words.fire
	var w: CharacterBody3D = main.walker
	if main.args.has("at-red"):
		put(main.storm.heart.x + 6, main.storm.heart.z + 16, 40, -14)
	else:
		put(0, 4, 0, -14)
	main.dev.run("hour 22" if main.args.has("night") else "hour 10")
	await wait(0.4)
	var turned: float = w.turn
	var from := w.position
	var ahead := Vector3(-sin(turned), 0, -cos(turned))
	var side := ahead.cross(Vector3.UP)
	for k in 2:
		look_from(from if k == 0 else from + ahead * 9.0 - side * 8.0, from + ahead * 20.0 if k == 0 else from + ahead * 9.0)
		var straight: float = w.turn
		await main.get_tree().process_frame
		f.throws(1.0)
		var b: RefCounted = f._newest(0)
		while b.led:
			w.turn = straight + (0.5 * sin((main.time - b.born) * 3.0) if k else 0.0)
			await main.get_tree().process_frame
		b.dies = 60.0
	await wait(0.6)
	var middle: Vector3 = from + ahead * 9.0
	var places := {
		"front": -ahead * 9.0 - side * 4.0,
		"left": -side * 9.0 + ahead * 4.0,
		"right": side * 6.0 - ahead * 5.0,
		"behind": ahead * 10.0 + side * 5.0
	}
	for n: String in places:
		look_from(middle + places[n], middle)
		w.tilt = 0.02
		await wait(0.2)
		await shot("crossed-" + n)
	if main.args.has("at-red") or main.args.has("night"):
		return
	await word("taku")
	while main.words.state() != 3.0:
		await main.get_tree().process_frame
	var first: RefCounted = f.all.filter(func(q: RefCounted) -> bool: return q.born >= 0.0)[0]
	var to: Vector3 = first.at(4.0)
	var way: Vector3 = ((first.at(4.5) - first.at(3.5)) * Vector3(1, 0, 1)).normalized().cross(Vector3.UP)
	for guarded: bool in [true, false]:
		look_from(to - way * 2.2, to)
		first.hit.clear()
		click(MOUSE_BUTTON_LEFT, guarded)
		await wait(0.6)
		ok("the guard is up" if guarded else "the guard is down", (main.words.guard.held > 0.3) == guarded)
		var walked := 0.0
		while walked < 1.1:
			walked += main.get_process_delta_time()
			w.velocity = Vector3(way.x * 4.0, w.velocity.y, way.z * 4.0)
			await main.get_tree().process_frame
		ok("through it, %.1f m" % (w.position - to).dot(way), (w.position - to).dot(way) > 0.9)
		ok("behind taku they do not burn" if guarded else "without it they do", f.burns_now(0) != guarded)
		click(MOUSE_BUTTON_LEFT, false)
		await wait(0.5)
	ok("still burning", f.burns_now(0))
	var p: Dictionary = main.place.pond
	w.position = Vector3(p.x, p.level, p.z)
	await wait(0.5)
	ok("water puts it out, %.1f m deep" % main.depth_at(w.position.x, w.position.z), not f.burns_now(0))
	main.words.forget()


func flame() -> void:  # only how the wall of "gar" looks: from both sides, near and along it, and what it costs; --night 1, --at-red 1
	var f: Node3D = main.words.fire
	if main.args.has("at-red"):
		put(main.storm.heart.x + 6, main.storm.heart.z + 16, 40, -14)
	else:
		put(0, 4, 0, -14)
	main.dev.run("hour 22" if main.args.has("night") else "hour 10")
	await wait(0.4)
	f.throws(1.0)
	var b: RefCounted = f._newest(0)
	var turned: float = main.walker.turn
	while b.led:
		main.walker.turn = turned + 0.6 * sin((main.time - b.born) * 3.6)
		await main.get_tree().process_frame
	b.dies = 60.0
	await wait(0.6)
	var middle: Vector3 = b.at(9.0)
	var side: Vector3 = ((b.at(10.0) - b.at(8.0)) * Vector3(1, 0, 1)).normalized().cross(Vector3.UP)
	var places := {"side": -side * 10.0, "near": -side * 2.6, "other": side * 6.0, "along": b.points[0] - middle - _ahead(b) * 3.0}
	for n: String in places:
		look_from(middle + places[n], middle)
		main.walker.tilt = 0.02
		await wait(0.2)
		await shot("flame-" + n)
	var id: RID = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	for n: String in ["near", "along", "side"]:  # what it costs on the card, with the fire and without
		look_from(middle + places[n], middle)
		main.walker.tilt = 0.02
		for on: bool in [true, false]:
			b.dies = 60.0 if on else -30.0
			await wait(0.25)
			var all := []
			for i in 60:
				await main.get_tree().process_frame
				all.append(RenderingServer.viewport_get_measured_render_time_gpu(id))
			all.sort()
			print("COST %s, %s: card %.2f ms, slow tenth %.2f" % [n, "burning" if on else "nothing", all[30], all[54]])


func _ahead(b: RefCounted) -> Vector3:
	return ((b.at(1.0) - b.at(0.0)) * Vector3(1, 0, 1)).normalized()


func burning() -> RefCounted:  # the newest fire
	while true:
		for b: RefCounted in main.words.fire.all:
			if b.born >= 0.0 and main.time - b.born < 0.9:
				return b
		await main.get_tree().process_frame
	return null


func look_from(at: Vector3, to: Vector3) -> void:
	var w: CharacterBody3D = main.walker
	at.y = main.ground_at(at.x, at.z) + 0.05
	w.position = at
	w.velocity = Vector3.ZERO
	w.turn = atan2(at.x - to.x, at.z - to.z)
	w.tilt = -0.22


func blow(by: int, from: Vector3, strong := 7.0) -> bool:  # somebody's word strikes this player on the trunk, out of that direction
	var w: CharacterBody3D = main.walker
	return main.words.knocks(w.position + from * 0.38 + Vector3.UP * 1.1, 2.5, 3.0, strong, 3.4, 1, by)


func rests() -> void:  # until "taku" can be raised again
	while main.words.guard.busy() or main.words.guard.rest > 0.0 or main.words.stun > 0.0:
		await main.get_tree().process_frame
	await wait(0.2)


func guards() -> void:  # "taku" with a real mouse: what it catches and what not, what flies back, when it breaks; then a partner holds it. Also --at-red 1, --night 1
	var d: Node = main.dev.parts
	var w: CharacterBody3D = main.walker
	var g: Node3D = main.words.guard
	var id: int = d.PARTNER
	if main.args.has("at-red"):
		put(main.storm.heart.x + 6, main.storm.heart.z + 16, 40, -6)
	else:
		put(0, 4, 0, -6)
	main.dev.run("hour 22" if main.args.has("night") else "hour 10")
	await wait(0.6)
	d.act_partner("stands")
	await word("taku")
	while main.words.gather == 0.0:
		await main.get_tree().process_frame
	for t: float in [0.25, 0.44, 0.60]:
		while main.words.gather < t:
			await main.get_tree().process_frame
		await shot("guard-0-seal-%04.2f" % t)
	await wait(0.6)
	ok("ready: %.1f" % main.words.state(), main.words.state() == 3.0)
	var ahead := Vector3(-sin(w.turn), 0, -cos(w.turn))
	var stood := w.position
	ok("down it catches nothing", not g.catches(0, stood + ahead * 0.38 + Vector3.UP, id, 7.0))
	click(MOUSE_BUTTON_LEFT, true)
	while g.held < 0.0:
		await main.get_tree().process_frame
	for t: float in [0.06, 0.16, 0.6]:
		while g.held < t:
			await main.get_tree().process_frame
		await shot("guard-1-up-%04.2f" % t)
	ok("from the front it is caught", not blow(id, ahead) and g.load_of(0) > 0.99)
	var hit: float = main.time
	for t: float in [0.04, 0.12, 0.35]:
		while main.time - hit < t:
			await main.get_tree().process_frame
		await shot("guard-2-caught-%04.2f" % t)
	ok("and they do not move: %.2f m" % stood.distance_to(w.position), stood.distance_to(w.position) < 0.05)
	blow(id, ahead.rotated(Vector3.UP, 0.5))
	hit = main.time
	for t: float in [0.05, 0.15, 0.30]:
		while main.time - hit < t:
			await main.get_tree().process_frame
		await shot("guard-2-side-%04.2f" % t)
	g.all[0].load = 1.0  # as if that one had not been
	blow(id, ahead.rotated(Vector3.UP, 1.0))
	await wait(0.4)
	ok("60 degrees to the side as well: %.1f" % g.load_of(0), g.load_of(0) > 1.99)
	await shot("guard-2-two")
	d.partner.at = stood + ahead * 7.0
	d.partner.at.y = main.ground_at(d.partner.at.x, d.partner.at.z)
	d.partner.speed = Vector3.ZERO
	w.tilt = atan2(d.partner.at.y + 1.1 - main.walker.cam.global_position.y, 7.0)
	await wait(0.4)
	var they: Vector3 = d.partner.at
	click(MOUSE_BUTTON_LEFT, false)
	while g.after < 0.0:
		await main.get_tree().process_frame
	for t: float in [0.04, 0.10, 0.16, 0.24, 0.34, 0.50]:
		while g.after >= 0.0 and g.after < t:
			await main.get_tree().process_frame
		await shot("guard-3-back-%04.2f" % t)
	await wait(0.8)
	ok("both fly back, the partner is thrown %.1f m" % they.distance_to(d.partner.at), they.distance_to(d.partner.at) > 1.0)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.1)
	click(MOUSE_BUTTON_LEFT, false)
	await rests()
	ok("nothing is left of it", g.all.is_empty() or not g.all[0].up)
	if main.args.has("at-red") or main.args.has("night"):
		return
	# from behind, from below
	for how: String in ["behind", "below"]:
		put(0, 4, 0, -6)
		stood = w.position
		click(MOUSE_BUTTON_LEFT, true)
		await wait(0.6)
		ok("it is up", g.held > 0.3)
		if how == "behind":
			d.partner.at = stood - ahead * 5.0
			blow(id, -ahead)
		else:
			d.partner.at = stood + ahead * 5.0
			main.words.knocks(stood, 3.0, 4.0, 7.5, 8.0, 1, id)
		await wait(0.5)
		ok(
			"from %s it hits: %.1f m, and the word goes out" % [how, stood.distance_to(w.position)],
			stood.distance_to(w.position) > 0.8 and g.held < 0.0
		)
		click(MOUSE_BUTTON_LEFT, false)
		await rests()
	# too much, and too long
	put(0, 4, 0, -6)
	d.partner.at = w.position + ahead * 7.0
	stood = w.position
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.5)
	for i in 3:
		blow(id, ahead)
		await wait(0.12)
	ok("three it bears: %.1f" % g.load_of(0), g.held > 0.0)
	blow(id, ahead)
	for t: float in [0.05, 0.15, 0.30]:
		while g.after >= 0.0 and g.after < t:
			await main.get_tree().process_frame
		await shot("guard-4-breaks-%04.2f" % t)
	await wait(0.6)
	ok("the fourth breaks it, back %.1f m" % stood.distance_to(w.position), g.broke and stood.distance_to(w.position) > 1.0)
	click(MOUSE_BUTTON_LEFT, false)
	await rests()
	put(0, 4, 0, -6)
	stood = w.position
	click(MOUSE_BUTTON_LEFT, true)
	var long := 0.0
	while not g.busy():
		await main.get_tree().process_frame
	while g.held >= 0.0 and long < 6.0:
		long += main.get_process_delta_time()
		await main.get_tree().process_frame
	ok("held too long it breaks after %.1f s" % long, g.broke and absf(long - 4.0) < 0.2)
	click(MOUSE_BUTTON_LEFT, false)
	await rests()
	await guards_theirs(d)


func guards_theirs(d: Node) -> void:  # a partner holds it against this player's "tak"
	var g: Node3D = main.words.guard
	var w: CharacterBody3D = main.walker
	var id: int = d.PARTNER
	main.words.away()
	put(0, 4, 0, -4)
	var stood := w.position
	d.act_partner("goes")
	await wait(0.2)
	d.act_partner("taku")
	await wait(1.6)
	await shot("guard-5-partner-up")
	var at: Vector3 = d.partner.at
	var c: Node3D = main.words._free()
	c.take(true)
	c.from = Transform3D(Basis.from_scale(Vector3.ONE * 0.1), main.walker.cam.global_position + Vector3(0, -0.2, -0.5))
	c.by = 0
	c.fly(at + Vector3(0, 1.1, 0.38), Vector3.BACK, 1.0)
	while g.load_of(id) == 0.0 and c.phase != 0:
		await main.get_tree().process_frame
	ok("theirs catches my word: %.1f" % g.load_of(id), g.load_of(id) > 0.5 and at.distance_to(d.partner.at) < 0.1)
	var hit: float = main.time
	for t: float in [0.05, 0.4]:
		while main.time - hit < t:
			await main.get_tree().process_frame
		await shot("guard-6-partner-caught-%04.2f" % t)
	while g.load_of(id) > 0.0:
		await main.get_tree().process_frame
	var began: float = main.time
	for t: float in [0.10, 0.18, 0.26, 0.40]:
		while main.time - began < t:
			await main.get_tree().process_frame
		await shot("guard-7-partner-back-%04.2f" % t)
	await wait(0.8)
	ok("and it comes back: I am thrown %.1f m" % stood.distance_to(w.position), stood.distance_to(w.position) > 1.0)
	main.words.forget()
	ok("forget leaves nothing", g.all.is_empty())


func sweep() -> void:  # "take" as a film: --write-movie FILE.avi --fixed-fps 60 -- --words DIR --part sweep
	var d: Node = main.dev.parts
	var w: CharacterBody3D = main.walker
	put(0, 4, 0, -14)
	main.dev.run("hour 17")
	await wait(1.0)
	await word("take")
	await wait(1.6)
	for t: float in [1.5, 0.2, 0.2, 0.8]:
		click(MOUSE_BUTTON_LEFT, true)
		await wait(t)
		click(MOUSE_BUTTON_LEFT, false)
		await wait(1.5)
	d.act_partner("stands")
	await wait(0.6)
	var chest: Vector3 = d.partner.at + Vector3.UP * 1.1 - w.cam.global_position
	w.tilt = atan2(chest.y, Vector2(chest.x, chest.z).length())
	click(MOUSE_BUTTON_LEFT, true)
	await wait(1.2)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(2.2)
	d.act_partner("goes")
	d.act_partner("take")
	await wait(5.0)
	d.act_partner("goes")
	main.dev.run("hour 22")
	put(0, 4, 0, -14)
	await wait(1.0)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(1.6)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(3.0)


func theirs(d: Node) -> void:
	var w: CharacterBody3D = main.walker
	d.act_partner("goes")
	d.act_partner("take")
	var stood := w.position
	for t: float in [0.42, 1.6, 2.3, 2.48, 2.58, 2.68, 2.8, 2.95]:
		while d.partner.since < t:
			await main.get_tree().process_frame
		await shot("take-4-partner-%04.2f" % t)
	await wait(1.4)
	ok("theirs push me %.1f m" % stood.distance_to(w.position), stood.distance_to(w.position) > 0.4)
	d.act_partner("goes")


func films() -> void:  # GODOT --path game --write-movie FILE.avi --fixed-fps 60 -- --words DIR --part film
	for q: Array in [
		[0, 4, 0, -10, [[0.35, false], [1.1, false], [0.75, true]]],
		[270, -880, 20, 8, [[2.6, false]]],
		[main.storm.heart.x + 6, main.storm.heart.z + 16, 40, -9, [[0.35, false], [1.6, false]]]
	]:
		put(q[0], q[1], q[2], q[3])
		await wait(1.2)
		if main.words.chosen == "pan":
			await word("tak")
			await wait(1.9)
		for c: Array in q[4]:
			click(MOUSE_BUTTON_LEFT, true)
			click(MOUSE_BUTTON_RIGHT, c[1])
			await wait(c[0])
			click(MOUSE_BUTTON_LEFT, false)
			click(MOUSE_BUTTON_RIGHT, false)
			await wait(1.5)
		await wait(0.8)


func costs() -> void:
	var id: RID = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	put(0, 4, 0, -14)
	await wait(1.0)
	for turn in 2:
		for many: int in [0, 1, 6]:
			var all := []
			for i in 80:
				for k in many:
					var c: Node3D = main.words.pool[k]
					if c.phase != 3 or c.age > 0.9:
						c.take(true)
						c.from = Transform3D(Basis(), main.walker.cam.global_position)
						c.quiet = true
						var g := Vector3((k - 2.5) * 1.4 if many > 1 else 0.0, 0, -2.5)
						g.y = main.ground_at(g.x, g.z)
						c.fly(g, Vector3.UP, 1.0)
						c.age = c.long + 0.05
				await main.get_tree().process_frame
				all.append(RenderingServer.viewport_get_measured_render_time_gpu(id))
			all.sort()
			print("COST %d words in the ground, 7 m away: card %.2f ms, slow tenth %.2f" % [many, all[40], all[72]])
			if many == 6:
				await shot("cost-six")
			for c: Node3D in main.words.pool:
				c.stop()


# --part storm: "rin rag" with a real mouse, its rules, and pictures of every moment. --at-red 1: on the island
func storm() -> void:
	var w: Node3D = main.words
	var k: Node3D = w.wake
	var red: bool = main.args.has("at-red")
	if red:
		put(main.storm.heart.x + 30, main.storm.heart.z + 120, 0, 10)
	else:
		put(0, 4, 0, 8)
	await wait(1.0)
	await word("rin rag")
	await wait(0.25)
	await shot("storm-00-wheel")
	for t: float in [0.50, 1.05, 1.60, 2.15, 2.80]:
		while k.y < t:
			await main.get_tree().process_frame
		await shot("storm-01-seal-%04.2f" % t)
	await wait(1.6)
	ok("after five seals it is ready: %.2f" % k.y, absf(k.y - 3.6) < 0.001 and k.idle())
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.9)
	await shot("storm-02-rin")
	ok("it waits as long as the button is held", k.idle())
	click(MOUSE_BUTTON_LEFT, false)
	while k.since() < 0.0:
		await main.get_tree().process_frame
	var marks := [0.06, 0.2, 0.45, 0.8, 1.0, 1.4, 1.9, 2.4, 2.9, 3.3, 3.56, 3.65, 3.9, 4.2]
	for t: float in marks:
		while k.since() < t:
			await main.get_tree().process_frame
		await shot("storm-03-%05.2f" % t)
	await at_moment(4.7)
	ok("now the lightning is theirs", k.wields() and k.y >= 16.0)
	await shot("storm-04-hands")
	var far := [-0.16, -0.05, 0.0]
	for i in 3:
		main.walker.tilt = far[i]
		var foot := await bolt("storm-04-%d" % i)
		ok(
			"bolt %d strikes %.0f m away, %.1f m beside what they looked at" % [i, main.walker.position.distance_to(foot), beside(foot)],
			beside(foot) < maxf(2.0, main.walker.position.distance_to(foot) * 0.05)
		)
	main.walker.tilt = -0.05
	await at_moment(k.LAST + 0.1)
	ok("the last one comes by itself where they look: %.1f m beside it" % beside(k.strikes[k.BOLTS].foot), k.strikes.has(k.BOLTS))
	await shot("storm-04-last")
	for t: float in [17.0, 18.0, 19.5, 21.0, 24.0]:
		while k.since() < t:
			await main.get_tree().process_frame
		await shot("storm-05-%05.2f" % t)
		if t == 21.0:
			scroll()
			await wait(0.1)
			ok("the hands are stone and take no word", w.chosen == "pan" and k.heavy())
			await shot("storm-05-stone")
	while k.stone_of(0) > 0.0 or k.began >= 0.0:
		await main.get_tree().process_frame
	await wait(0.3)
	await shot("storm-06-after")
	ok("everything is as before: wind %.2f, gloom %.2f" % [main.blow, main.day.gloom], main.blow == 1.0 and main.day.gloom == 0.0)


func beside(foot: Vector3) -> float:  # metres between a place and the way they look
	var cam: Camera3D = main.walker.cam
	var d := foot - cam.global_position
	return (d + cam.global_basis.z * d.dot(-cam.global_basis.z)).length()


func bolt(name_ := "", holds := 0.5) -> Vector3:  # aims, lets go, waits for the blow
	var k: Node3D = main.words.wake
	while k.falls >= 0.0:
		await main.get_tree().process_frame
	click(MOUSE_BUTTON_LEFT, true)
	await wait(holds)
	if name_:
		await shot(name_ + "-0-aims")
	var i: int = k.asked
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.2)
	if not k.strikes.has(i):
		print("WORDS no bolt: spot %s, y %.2f, asked %d, storm %.2f" % [k.spot, k.y, k.asked, k.since()])
		return Vector3.INF
	for t: float in [-0.4, -0.1, 0.02, 0.12, 0.5]:
		await at_moment(k.strikes[i].at + t)
		if name_:
			await shot("%s-1-%04.2f" % [name_, t + 1.0])
	return k.strikes[i].foot


func rules() -> void:  # aiming, blows, breaking off, a second storm
	var k: Node3D = main.words.wake
	var w: CharacterBody3D = main.walker
	put(0, 4, 0, -10)
	await word("tak")
	while main.words.gather < 0.5:
		await main.get_tree().process_frame
	await shot("rules-seal-of-tak")
	main.words.away()
	await wait(0.6)
	put(0, 4, 0, -52)
	await call_storm()
	await at_moment(4.6)
	var at: Vector3 = w.position
	var foot := await bolt("", 0.25)
	await wait(0.4)
	ok(
		"a bolt %.1f m away throws its own caller %.1f m, blow %.2f" % [at.distance_to(foot), at.distance_to(w.position), main.words.stun],
		at.distance_to(foot) < 3.6 and at.distance_to(w.position) > 2.0
	)
	w.tilt = -0.10
	await wait(0.6)
	at = w.position
	foot = await bolt("", 0.25)
	await wait(0.3)
	ok("one %.1f m away does not" % at.distance_to(foot), at.distance_to(foot) > 3.6 and at.distance_to(w.position) < 0.1)
	w.tilt = 1.2
	var n: int = k.asked
	foot = await bolt("", 0.2)
	ok("nothing to strike in the empty sky, and no bolt is lost", foot == Vector3.INF and k.asked == n)
	w.tilt = -0.10
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.3)
	main.menu.open = true
	await wait(0.2)
	click(MOUSE_BUTTON_LEFT, false)
	main.menu.open = false
	await wait(0.2)
	ok("the menu lets no bolt go: %d, %d, aims %.2f, y %.2f" % [n, k.asked, k.aims, k.y], k.asked == n)
	await word("tak")
	await wait(1.2)
	ok("another word in the middle of the storm: %s, storm %.1f" % [main.words.made, k.since()], main.words.state() == 3.0 and k.wields())
	await word("rin rag")
	await wait(0.6)
	ok("and back: the storm still obeys, without seals", k.y >= 16.0)
	k.forget()
	main.walker.tilt = 0.0
	main.words.away()
	await wait(0.5)
	await call_storm()
	while k.since() < 2.6:
		await main.get_tree().process_frame
	scroll()
	await wait(0.2)
	ok("turned on before the second thrust it breaks off", k.broken < 3.5 and k.y == 0.0 and not k.heavy() and k.stone_of(0) == 0.0)
	await shot("rules-broken")
	await wait(2.6)
	ok("and nothing is left of it", k.began < 0.0 and k.strikes.is_empty() and main.blow == 1.0)
	put(0, 4, 0, 0)
	main.net.players[7] = {"name": "Mara", "ping": 0}
	k.heard(7, [0, w.position, 0.0, 5, main.time - 5.0])
	await word("rin rag")
	await wait(4.4)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(1.2)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.2)
	ok("never two storms at once", k.caller == 7)
	k.heard(8, [1, 0, w.position, k.since() + 1.0])
	ok("only its caller says where it strikes", k.strikes.is_empty())
	at = w.position
	k.heard(7, [1, 0, at + Vector3(1.5, 0, 0), k.since() + 1.0])
	k.heard(7, [1, 1, at, k.since() + 1.2])
	ok("two bolts at once are refused", k.strikes.size() == 1)
	await wait(1.6)
	ok("the bolt of another player throws this one %.1f m" % at.distance_to(w.position), at.distance_to(w.position) > 2.0)
	await wait(2.5)
	at = w.position
	k.heard(7, [1, 2, at, k.since() + 1.0])
	await wait(0.35)  # they see it
	press(KEY_W, true)
	press(KEY_SHIFT, true)
	await wait(0.95)
	press(KEY_W, false)
	press(KEY_SHIFT, false)
	ok(
		"whoever runs when the ground glows gets away %.1f m, blow %.2f" % [at.distance_to(w.position), main.words.stun],
		main.words.stun == 0.0
	)
	main.net.players.erase(7)
	k.forget()


func call_storm() -> void:
	await word("rin rag")
	await wait(4.4)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(1.2)
	click(MOUSE_BUTTON_LEFT, false)
	while main.words.wake.since() < 0.0:
		await main.get_tree().process_frame


func at_moment(t: float) -> void:
	while main.words.wake.since() < t:
		await main.get_tree().process_frame


func near() -> void:  # --part near: one bolt nine metres away, the word in the clouds, ash and stone hands; --at-red 1: on the island
	var k: Node3D = main.words.wake
	if main.args.has("at-red"):
		put(-20, -800 + main.IN.z, -8, 6)
	else:
		put(0, 4, 0, 0)
	if main.args.has("night"):
		main.day.ahead = 60.0 * 18.0
	await wait(1.0)
	var to := Vector3(-sin(main.walker.turn), 0, -cos(main.walker.turn))
	k.begin(0, main.walker.position, to, 5, main.time - 0.7)
	await at_moment(3.45)
	await shot("near-0-3.45")
	await at_moment(3.75)
	await shot("near-0-3.75")
	var spot: Vector3 = main.walker.position + to * 9.0
	spot.y = main.ground_at(spot.x, spot.z)
	main.walker.tilt = -0.12
	await at_moment(5.0)
	k.land(0, spot, k.since() + 1.0)
	var when: float = k.strikes[0].at
	for t: float in [-0.45, -0.25, -0.06, 0.015, 0.1, 0.25, 0.6, 1.2]:
		await at_moment(when + t)
		await shot("near-1-%05.3f" % (t + 1.0))
	main.walker.tilt = 0.0
	main.time += 15.2 - k.since()
	await at_moment(16.3)
	await shot("near-2-last")
	for t: float in [17.0, 18.0, 19.2, 20.6, 22.3]:
		await at_moment(t)
		await shot("near-3-%05.2f" % t)
	main.time += 6.0
	await wait(3.5)
	scroll()
	await wait(0.8)
	await shot("near-4-refuses")


func ally() -> void:  # a made-up friend calls the storm
	put(2.4, 3.4, 50, 3)
	main.net.players[2] = {"name": "Mara", "ping": 0}
	var k: Node3D = main.words.wake
	var at := Vector3(0, main.ground_at(0, 0), 0)
	var x := 0.0
	var marks := [1.2, 2.3, 4.7, 6.2, 7.0, 8.2, 9.0, 9.7, 10.2]
	await wait(0.4)
	while x < 10.6:
		var before := x
		x += main.get_process_delta_time()
		if x > 3.7 and x < 4.0:
			x = 4.0
		if x > 5.0 and x < 6.0:
			x = 6.0
		if before < 6.0 and x >= 6.0:
			main.net.waked.emit(2, [0, at, PI, 9, main.time])
		if k.began >= 0.0 and k.caller == 2:
			x = 6.0 + k.since()
		main.friends.moved(2, Time.get_ticks_msec(), at, 0.0, 0.0, 0, Vector3(0, 0, 1), 10.0 + x if x < 10.5 else 0.0)
		await main.get_tree().process_frame
		if marks and x > marks[0]:
			await shot("ally-%05.2f" % marks.pop_front())
	k.heard(2, [1, 0, at + Vector3(4, 0, -9), k.since() + 1.25])
	ok("the storm of a friend strikes where they say", k.strikes.has(0))
	x = 0.0
	marks = [0.45, 1.0, 1.14, 1.3]
	while x < 1.75:  # her hand rises, and comes down with the bolt
		x += main.get_process_delta_time()
		main.friends.moved(2, Time.get_ticks_msec(), at, 0.0, 0.0, 0, Vector3(0, 0, 1), 26.0 + minf(x * 4.0, 0.99) if x < 0.5 else 27.5 + x)
		await main.get_tree().process_frame
		if marks and x > marks[0]:
			await shot("ally-wields-%04.2f" % marks.pop_front())
	main.time += 15.0
	await wait(1.5)
	main.friends.moved(2, Time.get_ticks_msec(), at, 0.0, 0.0, 0, Vector3(0, 0, 1), 0.0)
	await wait(0.2)
	await shot("ally-stone")
	main.friends.drop(2)
	k.forget()


func price() -> void:  # milliseconds on the card before, during and after the storm, and the longest frame of it
	var id: RID = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	put(0, 4, 0, 6)
	await wait(1.5)
	var k: Node3D = main.words.wake
	for turn in 2:
		for q: Array in [["before", 0.0, 2.0], ["cloud comes", 0.0, 3.5], ["hunt", 4.0, 12.0], ["ash", 17.0, 20.0]]:
			if q[0] == "cloud comes":
				k.begin(0, main.walker.position, Vector3(0, 0, -1), 5, main.time)
			elif q[0] != "before" and k.since() < q[1]:
				main.time += q[1] - k.since() if q[0] == "ash" else 0.0
			var card := []
			var frames := []
			var began: float = main.time
			var was := Time.get_ticks_usec()
			while main.time - began < q[2] - q[1]:
				await main.get_tree().process_frame
				var now := Time.get_ticks_usec()
				frames.append((now - was) / 1000.0)
				was = now
				card.append(RenderingServer.viewport_get_measured_render_time_gpu(id))
				if q[0] == "hunt" and k.asked < 6 and k.since() > 4.5 + k.asked * 1.3:
					k.asked += 1
					k.land(k.asked - 1, main.walker.position + Vector3(3.0 * k.asked - 10.0, 0, -14), k.since() + 1.05)
			card.sort()
			frames.sort()
			print(
				(
					"COST %-12s card %.2f ms, slow tenth %.2f; frame %.2f, longest %.1f"
					% [q[0], card[card.size() / 2], card[card.size() * 9 / 10], frames[frames.size() / 2], frames[-1]]
				)
			)
		k.forget()


# --part rift: "tak mor" with a real mouse, and pictures of every moment. --at-red 1: on the island. --night
func rift() -> void:
	var g: Node3D = main.words.graves[0]
	var red: bool = main.args.has("at-red")
	if main.args.has("night"):
		main.day.ahead = 60.0 * 18.0
	if red:
		put(main.storm.heart.x + 6, main.storm.heart.z + 16, 40, -6)
	else:
		put(0, 4, 0, -8)
	await wait(1.0)
	await word("tak mor")
	for t: float in g.series:
		while g.y < t:
			await main.get_tree().process_frame
		await shot("rift-01-seal-%04.2f" % t)
	await wait(1.4)
	ok("after five seals it is ready: %.2f" % g.y, absf(g.y - 3.6) < 0.001 and g.idle())
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.9)
	await shot("rift-02-tak")
	click(MOUSE_BUTTON_LEFT, false)
	while g.since() < 0.0:
		await main.get_tree().process_frame
	for t: float in [0.08, 0.2, 0.5, 0.9, 1.3, 1.6, 1.9, 2.05, 2.2, 2.4, 2.7, 3.1, 3.8, 4.6]:
		while g.since() < t:
			await main.get_tree().process_frame
		if t == 1.3:
			main.walker.turn += 0.12
		await shot("rift-03-%05.2f" % t)
	ok("%d slabs, %d metres" % [g.slabs.size(), g.points.size() - 1], g.torn and g.slabs.size() > 20 and g.points.size() > 40)
	ok("the hands are stone", main.words.wake.heavy())
	var p: PackedVector3Array = g.points
	var way: Vector3 = (p[12] - p[8]).normalized()
	for q: Array in [
		["on", 7, 0.0, 0.0, -30], ["beside", 14, 6.0, 90.0, -6], ["near", 16, 2.2, 60.0, -35], ["end", p.size() - 1, 0.0, 180.0, -5]
	]:
		var at: Vector3 = p[q[1]] + way.cross(Vector3.UP) * q[2]
		put(at.x, at.z, 0, q[4])
		main.walker.turn = atan2(-way.x, -way.z) + deg_to_rad(q[3])
		await wait(0.6)
		await shot("rift-04-%s" % q[0])
	put(p[0].x - way.x * 3.4, p[0].z - way.z * 3.4, 0, -8)
	main.walker.turn = atan2(-way.x, -way.z)
	for t: float in [18.0, 22.0, 24.0, 26.5, 29.0, 30.5]:
		while g.since() < t and g.began >= 0.0:
			await main.get_tree().process_frame
		await shot("rift-05-%05.2f" % t)
	ok("nothing is left of it", g.began < 0.0 and g.slabs.is_empty())


# --part torn: whom it hits, the price on the card
func torn() -> void:
	var g: Node3D = main.words.graves[0]
	var w: CharacterBody3D = main.walker
	main.net.players[2] = {"name": "Mara", "ping": 0}
	for q: Array in [[0.4, true], [2.0, true], [4.6, false]]:
		main.words.forget()
		put(0, -30, 180, -5)
		await wait(0.3)
		var from := Vector3(0, main.ground_at(0, 4), 4)
		main.net.waked.emit(2, [g.BEGIN, from, 0.0, 5, main.time])
		await wait(1.7)
		main.net.waked.emit(2, [g.TEAR, 0.0])
		var to: Vector3 = (g.points[18] - g.points[14]).normalized()
		var spot: Vector3 = g.points[16] + to.cross(Vector3.UP) * float(q[0])
		put(spot.x, spot.z, 180, -5)
		var stood := w.position
		var high := 0.0
		var shown := false
		while g.since() < g.arrives(16) + 0.9:
			await main.get_tree().process_frame
			high = maxf(high, w.position.y - stood.y)
			if not shown and g.since() > g.arrives(16) + 0.3:
				shown = true
				await shot("torn-hit-%.1f" % q[0])
		await wait(1.2)
		var went := Vector2(w.position.x - stood.x, w.position.z - stood.z).length()
		ok("%.1f m beside the line: thrown %.1f m, %.1f m up" % [q[0], went, high], went > 2.0 and high > 0.8 if q[1] else went < 0.1)
		var inside := 0
		for s: Dictionary in g.slabs:
			var box: AABB = s.node.mesh.get_aabb().grow(-0.35)
			inside += int(box.has_point(s.node.global_transform.affine_inverse() * (w.position + Vector3.UP * 0.9)))
		ok("and is not shut in a slab", inside == 0)
	var id: RID = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	put(0, 4, 0, -8)
	var price := []
	for k in 2:
		var all := []
		for i in 60:
			await main.get_tree().process_frame
			all.append(RenderingServer.viewport_get_measured_render_time_gpu(id))
		all.sort()
		price.append(all[30])
		main.words.forget()
	print("COST rift: card %.2f ms with, %.2f ms without" % price)
	for round_ in 3:  # after many of them the slabs are as solid as at first
		main.words.forget()
		g.begin(2, Vector3(0, main.ground_at(0, 4), 4), 0.0, 5, main.time)
		g.tear(0.0)
		g.began = main.time - 5.0
		await wait(0.3)
	var best := {}
	for q: Dictionary in g.slabs:
		if best.is_empty() or q.tall > best.tall:
			best = q
	var ray := PhysicsRayQueryParameters3D.create(best.at * Vector3(0, 6, 0), best.at * Vector3(0, 0.2, 0), main.ROCK)
	var hit: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(ray)
	ok(
		"a slab is solid: hit %.1f m over its foot, it is %.1f m tall" % [hit.position.y - best.at.origin.y if hit else 0.0, best.tall],
		hit and hit.position.y - best.at.origin.y > 0.5 * best.tall
	)
	w.position = best.at * Vector3(0, best.tall + 0.4, 0)
	w.velocity = Vector3.ZERO
	await wait(0.4)
	ok(
		"and one can stand on it, %.1f m over the ground" % (w.position.y - main.ground_at(w.position.x, w.position.z)),
		w.position.y - main.ground_at(w.position.x, w.position.z) > 0.8
	)


# --part undo: breaking off, two at the same time, hands of stone, walking up the gap
func undo() -> void:
	var g: Node3D = main.words.graves[0]
	var w: CharacterBody3D = main.walker
	main.net.players[2] = {"name": "Mara", "ping": 0}
	put(0, 4, 0, -8)
	main.words.wake.forget()
	await word("tak mor")
	await wait(4.6)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.5)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.9)
	ok("it has begun", g.since() > 0.3 and not g.torn)
	scroll()
	await wait(0.3)
	ok("the wheel breaks it off, and there is no price", g.began < 0.0 and not main.words.wake.heavy() and not main.words.wake.tired.has(0))
	main.words.away()
	await wait(1.0)
	main.net.waked.emit(2, [g.BEGIN, Vector3(0, main.ground_at(0, 4), 4), 0.0, 5, main.time])
	await word("tak mor")
	await wait(4.6)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.8)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.3)
	ok("one whose caller has gone is over, and the next can begin", g.caller == 0 and g.since() > 0.0)
	await wait(5.0)
	ok("then their hands are stone, storm or not: %s" % main.words.chosen, main.words.wake.heavy() and main.words.chosen == "pan")
	await shot("torn-stone")
	put(0, -2, 0, -5)
	press(KEY_W, true)
	var top := 0.0
	for i in 240:
		await main.get_tree().process_frame
		top = maxf(top, w.position.y - main.ground_at(w.position.x, w.position.z))
	press(KEY_W, false)
	ok("walking up the gap: %.1f m on, highest %.1f m over the ground" % [-2 - w.position.z, top], -2 - w.position.z > 3.0)
	main.friends.drop(2)


# --part gap: the open land at once, without the ritual: from all sides, and how it closes. --at-red 1, --night
func gap() -> void:
	var g: Node3D = main.words.graves[0]
	if main.args.has("night"):
		main.day.ahead = 60.0 * 18.0
	if main.args.has("at-red"):
		put(main.storm.heart.x + 6, main.storm.heart.z + 16, 40, -6)
	else:
		put(0, 4, 0, -8)
	await wait(0.8)
	main.time += 30.0
	var turn: float = main.walker.turn
	g.begin(1, main.walker.position, turn, 7, main.time - 1.0)
	g.tear(turn)
	var only: PackedStringArray = main.args.get("only", "").split(",", false)
	if only:
		g.began = main.time - 4.0
	for t: float in [1.5, 1.9, 2.3, 2.6, 3.0, 4.0] if only.is_empty() else [4.0]:
		while g.since() < t:
			await main.get_tree().process_frame
		await shot("gap-0-%04.2f" % t)
	var p: PackedVector3Array = g.points
	var way: Vector3 = (p[12] - p[8]).normalized()
	for q: Array in [
		["on", 7, 0.0, 0.0, -30],
		["down", 20, 0.0, 60.0, -65],
		["beside", 14, 6.0, 90.0, -6],
		["near", 16, 3.0, 60.0, -10],
		["behind", 14, -5.0, -120.0, -6],
		["end", p.size() - 1, 0.0, 180.0, -12]
	]:
		if only and not q[0] in only:
			continue
		var at: Vector3 = p[q[1]] + way.cross(Vector3.UP) * q[2]
		put(at.x, at.z, 0, q[4])
		main.walker.turn = atan2(-way.x, -way.z) + deg_to_rad(q[3])
		await wait(0.35)
		await shot("gap-1-%s" % q[0])
	if only:
		return
	put(p[0].x - way.x * 3.4, p[0].z - way.z * 3.4, 0, -14)
	main.walker.turn = atan2(-way.x, -way.z)
	for t: float in [16.0, 22.5, 24.5]:
		g.began = main.time - t
		await wait(0.2)
		await shot("gap-2-%05.2f" % t)


# --part ward: "rag mulu" before the own eyes; --part answer: who is hit, who is not, the price. Both also --at-red 1, --night 1
func ward() -> void:
	var g: Node3D = main.words.ward
	if main.args.has("night"):
		main.day.ahead = 60.0 * 18.0
	if main.args.has("at-red"):
		put(main.storm.heart.x + 6, main.storm.heart.z + 16, 40, -6)
	else:
		put(0, 4, 0, -8)
	await wait(1.0)
	await word("rag mulu")
	for t: float in g.series:
		while g.y < t:
			await main.get_tree().process_frame
		await shot("ward-01-seal-%04.2f" % t)
	await wait(1.4)
	ok("after five seals it is ready: %.2f" % g.y, absf(g.y - 3.6) < 0.001 and g.idle())
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.9)
	await shot("ward-02-rag")
	click(MOUSE_BUTTON_LEFT, false)
	while not g.shells.has(0):
		await main.get_tree().process_frame
	for t: float in [0.1, 0.2, 0.7, 1.2, 1.7, 1.95, 2.02, 2.2, 2.5, 2.66, 2.75, 2.9, 3.1, 3.5, 4.5, 5.5]:
		while g.shells[0].since() < t:
			await main.get_tree().process_frame
		await shot("ward-03-%05.2f" % t)
	ok("nine words, open", g.shells[0].open() and g.shells[0].spent.is_empty())
	await word("tak")
	await wait(1.3)
	ok("with it round them they throw other words: %.1f" % main.words.state(), main.words.state() == 3.0)
	await shot("ward-04-hands")
	main.words.away()
	g.shells[0].ends = g.shells[0].since() + 0.1
	g.costs(g.shells[0])
	var e: float = g.shells[0].ends
	for t: float in [0.4, 0.8, 1.2, 1.4]:
		while g.shells.has(0) and g.shells[0].since() < e + t:
			await main.get_tree().process_frame
		await shot("ward-05-%04.2f" % t)
	await wait(1.6)
	ok("then it is gone, and the hands are stone", not g.shells.has(0) and main.words.wake.heavy())
	await shot("ward-06-stone")


func shown() -> void:  # "rag mulu" as a film: --write-movie FILE.avi --fixed-fps 60 -- --words DIR --part shown [--side 1]. Through the own eyes, or, with side, a partner's
	var g: Node3D = main.words.ward
	var d: Node = main.dev.parts
	var w: CharacterBody3D = main.walker
	put(0, 4, 0, -25.0 if main.args.has("side") else -6.0)
	main.dev.run("hour 17")
	if main.args.has("side"):
		d.act_partner("rag mulu")
		await wait(13.0)
		await word("tak")
		await wait(1.4)
		for i in 2:
			click(MOUSE_BUTTON_LEFT, true)
			await wait(0.55)
			click(MOUSE_BUTTON_LEFT, false)
			await wait(3.2)
		g.shells[d.PARTNER].ends = g.shells[d.PARTNER].since() + 0.1
		await wait(2.4)
		return
	await word("rag mulu")
	await wait(4.4)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.9)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(5.2)
	var turn: float = w.turn
	var began: float = main.time
	while main.time < began + 6.0:  # once round
		w.turn = turn + TAU * smoothstep(0.0, 6.0, main.time - began)
		await main.get_tree().process_frame
	w.turn = turn
	for i in 2:
		d.act_partner("goes")
		d.act_partner("tak")
		await wait(4.9)
	g.shells[0].ends = g.shells[0].since() + 0.1
	await wait(3.6)


func answer() -> void:
	var g: Node3D = main.words.ward
	var w: CharacterBody3D = main.walker
	var d: Node = main.dev.parts
	put(0, 4, 0, -4)
	main.dev.run("hour 10")
	d.act_partner("rag mulu")
	await wait(5.4 + 1.6)
	await shot("answer-01-partner-shard")
	await wait(1.4)
	await shot("answer-02-partner-opens")
	await wait(1.5)
	await shot("answer-03-partner-ward")
	var id: int = d.PARTNER
	ok("the partner carries it", g.shells.has(id) and g.shells[id].open())
	# a word of mine against them comes back
	var stood := w.position
	var at: Vector3 = d.partner.at
	main.words.coming[0] = [at + Vector3(0, 0, 1), Vector3.UP, 1.0, 0.0]
	main.words.known = true
	var c: Node3D = main.words._free()
	c.take(true)
	c.from = Transform3D(Basis.from_scale(Vector3.ONE * 0.1), main.walker.cam.global_position + Vector3(0, -0.3, -0.5))
	c.by = 0
	main.words.coming.clear()
	c.fly(at + Vector3(0, 0, 0.8), Vector3.UP, 1.0)
	var high := 0.0
	var pictures := [0.06, 0.18, 0.40, 0.62]
	while g.shells[id].spent.is_empty() and c.phase != 0:
		await main.get_tree().process_frame
	ok("a word catches it", g.shells[id].spent.size() == 1)
	var s: float = g.shells[id].since()
	while g.shells[id].since() < s + 1.6:
		await main.get_tree().process_frame
		high = maxf(high, w.position.y - stood.y)
		if pictures and g.shells[id].since() > s + pictures[0]:
			await shot("answer-04-%04.2f" % pictures.pop_front())
	ok("they are not moved: %.2f m" % at.distance_to(d.partner.at), at.distance_to(d.partner.at) < 0.1)
	ok("and I am thrown: %.1f m, %.1f m up" % [stood.distance_to(w.position), high], stood.distance_to(w.position) > 2.0 and high > 0.3)
	# whoever moves at the end is missed
	put(0, 4, 0, -4)
	await wait(0.3)
	stood = w.position
	g.shells[id].catch(g.shells[id].nearest(at), 0, at + Vector3.UP)
	var q: Dictionary = g.shells[id].spent.values().back()
	while g.shells[id].since() < q.at + g.HOLDS + q.long - g.LOCKS + 0.02:
		await main.get_tree().process_frame
	w.position.x += 2.6
	w.reset_physics_interpolation()
	stood = w.position
	await wait(0.7)
	ok("whoever is 2.6 m away at the end is missed: %.2f m" % stood.distance_to(w.position), stood.distance_to(w.position) < 0.4)
	# mine protects me, and a friend beside me; not from my own word
	main.words.forget()
	put(0, 4, 0, -4)
	await wait(0.3)
	g.begin(0, main.time - 5.0)
	d.act_partner("stands")
	stood = w.position
	ok("my own word is not answered", not g.catches(0, stood, 0))
	ok("a blow from nobody neither", not g.catches(0, stood, -1))
	ok(
		"a blow of the partner does not hit me",
		not main.words.knocks(stood + Vector3(1, 0, 0), 3.0, 5.0, 9.0, 5.0, 1, id) and g.shells[0].spent.size() == 1
	)
	var they: Vector3 = d.partner.at
	await wait(0.35)
	await shot("answer-05-mine")
	await wait(1.0)
	ok(
		"the partner gets it back: %.1f m" % they.distance_to(d.partner.at),
		they.distance_to(d.partner.at) > 1.5 and stood.distance_to(w.position) < 0.1
	)
	d.partner.at = stood + Vector3(4, 0, 0)
	await wait(0.4)
	ok("a friend 4 m beside me is covered", g.catches(id, d.partner.at, 7))
	d.partner.at = stood + Vector3(12, 0, 0)
	await wait(0.4)
	ok("12 m away they are not", not g.catches(id, d.partner.at, 7))
	for i in 9:
		main.words.knocks(stood + Vector3(1, 0, 0), 3.0, 5.0, 9.0, 5.0, 1, id)
	ok("nine blows, then it is spent: %d" % g.shells[0].spent.size(), g.shells[0].spent.size() == 9 and not g.shells[0].open())
	ok("the tenth hits", stood.distance_to(w.position) > 0.0 or w.velocity.length() > 3.0)
	await wait(0.5)
	await shot("answer-06-all")
	while g.shells.has(0):
		await main.get_tree().process_frame
	await wait(0.4)
	ok("they are one again, and the hands are stone", not g.shells.has(0) and main.words.wake.heavy())
	# two that carry it: the answer is not answered
	main.words.forget()
	main.words.wake.tired.clear()
	put(0, 4, 0, -4)
	d.act_partner("stands")
	await wait(0.4)
	g.begin(0, main.time - 5.0)
	g.begin(id, main.time - 5.0)
	main.words.knocks(w.position + Vector3(1, 0, 0), 3.0, 5.0, 9.0, 5.0, 1, id)
	await wait(2.0)
	ok(
		"no endless back and forth: %d, %d" % [g.shells[0].spent.size(), g.shells[id].spent.size()],
		g.shells[0].spent.size() == 1 and g.shells[id].spent.is_empty()
	)
	# what it costs the card
	main.words.forget()
	var view: RID = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var price := []
	for k in 2:
		if k:
			g.begin(0, main.time - 5.0)
			g.begin(id, main.time - 5.0)
		await wait(0.3)
		var all := []
		for i in 60:
			await main.get_tree().process_frame
			all.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		all.sort()
		price.append(all[30])
	print("COST ward: card %.2f ms without, %.2f ms with two of them" % price)
	main.words.forget()
	ok("forget leaves nothing", g.shells.is_empty())
