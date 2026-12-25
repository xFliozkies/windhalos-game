extends "../ritual/test.gd"
# uv run play.py --words DIR [--part throw,friend,limits,cost]: a player with a real mouse throws "tak"; a made-up friend does the same. Pictures go to DIR, which must exist
var mouse := {}


func click(b: MouseButton, on: bool) -> void:
	mouse[b] = on
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = on
	e.button_mask = (1 if mouse.get(MOUSE_BUTTON_LEFT, false) else 0) | (2 if mouse.get(MOUSE_BUTTON_RIGHT, false) else 0)
	e.position = Vector2(300, 200)
	Input.parse_input_event(e)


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
	if "film" in part:
		await films()
	if "cost" in part:
		await costs()
	main.get_tree().quit()


func scroll(by := 1) -> void:
	for on: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN if by > 0 else MOUSE_BUTTON_WHEEL_UP
		e.pressed = on
		e.position = Vector2(300, 200)
		Input.parse_input_event(e)


func pick() -> void:
	if main.words.chosen == 0:
		scroll()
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
	ok("without a God Shard the wheel does nothing", w.chosen == 0)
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
	await wait(0.2)
	ok("a word one passes makes no seal", w.chosen == 1 and w.gather == 0.0)
	scroll()
	await wait(0.6)
	ok("and back at empty hands nothing happens", w.chosen == 0 and w.gather == 0.0)
	scroll()
	await wait(0.65)
	ok("the wheel stands still: the seal begins, %.2f s" % w.gather, w.gather > 0.15 and w.gather < 0.45)
	scroll(-1)
	await wait(0.5)
	ok("turned on in the middle of it: the hands go back", w.gather == 0.0 and w.state() == 0.0)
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
	ok("after the throws it is still ready", w.state() == 3.0)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.5)
	scroll()
	await wait(0.2)
	click(MOUSE_BUTTON_LEFT, false)
	ok("the wheel puts a charged word out", w.charge == 0.0)
	await pick()
	press(KEY_E, true)
	await wait(0.8)
	ok("their own God Shard needs the hands", w.state() == 0.0 and w.chosen == 0 and main.ritual.s > 0.0)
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
	main.friends.drop(2)


func films() -> void:  # GODOT --path game --write-movie FILE.avi --fixed-fps 60 -- --words DIR --part film
	for q: Array in [
		[0, 4, 0, -10, [[0.35, false], [1.1, false], [0.75, true]]],
		[270, -880, 20, 8, [[2.6, false]]],
		[main.storm.heart.x + 6, main.storm.heart.z + 16, 40, -9, [[0.35, false], [1.6, false]]]
	]:
		put(q[0], q[1], q[2], q[3])
		await wait(1.2)
		if main.words.chosen == 0:
			scroll()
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
