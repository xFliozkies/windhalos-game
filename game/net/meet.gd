extends RefCounted


# A test with pictures: two copies of the game meet. --meet DIR --as host | guest [--with ADDRESS or code]
# --as list: one copy alone, pictures of the list of players with made-up players; --only day,red takes only these
func run(main: Node3D) -> void:
	var dir: String = main.args.meet
	var host: bool = main.args.get("as", "host") == "host"
	var w: Node3D = main.walker
	var wait := func(s: float) -> void: await main.get_tree().create_timer(s).timeout
	var shot := func(n: String) -> void:
		await RenderingServer.frame_post_draw
		main.get_viewport().get_texture().get_image().save_png("%s/%s-%s.png" % [dir, "host" if host else "guest", n])
	var press := func(k: Key, on: bool) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = on
		Input.parse_input_event(e)
	var stop: Callable = main.get_tree().quit
	main.get_tree().create_timer(200.0 if main.args.has("part") else 70.0).timeout.connect(stop)
	main.menu.who.text = "Mara" if host else "Ilo"
	main.menu.show_home()
	if main.args.get("part") == "commands":
		await load("res://dev/pair.gd").new().run(main, host, dir)
		stop.call()
		return
	if main.args.get("as") == "list":
		await list(main, wait, press)
		stop.call()
		return
	if host:
		await wait.call(1.3)
		await shot.call("1-home")
		main.menu.show_sheet("host")
		await wait.call(0.2)
		await shot.call("2-who")
		main.menu.show_sheet("settings")
		await wait.call(0.2)
		await shot.call("2-settings")
		main.menu.open_world(main.args.has("public"))
		w.turn = deg_to_rad(-20)
		print("host: ", main.net.state)
		if main.args.has("public"):
			while main.net.code == "":
				await wait.call(0.2)
		while main.net.players.size() < 2:
			await wait.call(0.1)
		main.net.say("Welcome! The lake is down there.")
		await wait.call(4.0)
		print("the guest is %.1f m away, sees flags %d" % [main.friends.head(2).distance_to(w.position), main.friends.flags_of(2)])
		var to: Vector3 = main.friends.head(2) - w.cam.position
		w.turn = atan2(-to.x, -to.z)
		await wait.call(0.3)
		await shot.call("3-guest")
		press.call(KEY_TAB, true)
		await wait.call(0.4)
		await shot.call("4-players")
		press.call(KEY_TAB, false)
		press.call(KEY_ESCAPE, true)
		press.call(KEY_ESCAPE, false)
		await wait.call(0.5)
		await shot.call("5-menu")
		await wait.call(2.0)
		main.net.stop()
		await wait.call(1.0)
		stop.call()
		return
	main.menu.show_sheet("join")
	await wait.call(2.5)
	await shot.call("1-join")
	var there: String = main.args.get("with", "127.0.0.1")
	if there == "public":
		while main.menu.public_list.is_empty():
			await wait.call(0.3)
	if there == "public":
		await shot.call("1-public")
		there = main.menu.public_list[0].code
	main.menu.go_to(there)
	while main.net.state != "visiting":
		await main.get_tree().process_frame
	# speaks with a made tone: no microphone is touched in a test
	print("guest is in as %d, clock %.1f" % [main.net.me, main.time])
	w.position += Vector3(1.6, 0.4, -4.4)
	w.turn = deg_to_rad(170)
	await wait.call(0.6)
	main.net.say("What a view!")
	main.voice.on = true
	var t := 0.0
	var n := 0
	while main.net.state == "visiting":
		await main.get_tree().process_frame
		t += main.get_process_delta_time()
		while n * 0.02 < t:
			n += 1
			var s := PackedVector2Array()
			s.resize(320)
			for i in 320:
				s[i] = Vector2.ONE * 0.2 * sin((n * 320 + i) * 0.09)
				main.voice.utter(s)
		if n == 60:
			await shot.call("2-host")
	await wait.call(1.0)
	print("guest after the end: %s, menu page %s, says: %s" % [main.net.state, main.menu.now, main.menu.word.text])
	await shot.call("3-end")
	stop.call()


func list(main: Node3D, wait: Callable, press: Callable) -> void:
	var net: Node = main.net
	var w: Node3D = main.walker
	main.menu.who.text = "Mara"
	main.play()
	await wait.call(1.5)
	var only: PackedStringArray = main.args.get("only", "").split(",", false)
	var shot := func(n: String, sun: float, red: bool) -> void:
		if not only.is_empty() and not n in only:
			return
		main.day.fixed = sun
		var x: float = main.OUT.x if red else 0.0
		var z: float = main.OUT.z
		w.position = Vector3(x, main.ground_at(x, z) + 0.1, z)
		w.reset_physics_interpolation()
		w.turn = deg_to_rad(-20)
		await wait.call(0.3)
		press.call(KEY_TAB, true)
		await wait.call(0.7)
		await RenderingServer.frame_post_draw
		main.get_viewport().get_texture().get_image().save_png("%s/list-%s.png" % [main.args.meet, n])
		press.call(KEY_TAB, false)
		await wait.call(0.2)
		print("list %s: %d players, hidden again: %s" % [n, net.players.size(), not main.panel.list.visible])
	var fill := func(many: int) -> void:
		var names := ["Ilo", "Wanderer of the West", "Teo", "Sanna", "WWWWWWWWWWWWWWWWWWWW", "Bo"]
		for id in range(2, many + 1):
			net.players[id] = {"name": names[id - 2] if id < 8 else "Friend %d" % id, "ping": [34, 118, 240, 460, -1, 61][id % 6]}
			var at := Vector3(sin(id * 2.0), 0, cos(id * 2.0)) * 9.0 * id * id
			if id % 5 == 0:
				at += main.IN
			main.friends.moved(id, Time.get_ticks_msec(), at, 0.0, 0.0, [0, 1, 3][id % 3], Vector3(0, 0, [0, 1, 3, 8][id % 4]))
	await shot.call("alone", 130.0, false)
	net.my_name = "Mara"
	net.host(false, int(main.args.get("port", "24877")))
	fill.call(7)
	main.ritual.holds = 2
	await shot.call("day", 130.0, false)
	await shot.call("sunset", 176.0, false)
	await shot.call("night", 250.0, false)
	await shot.call("red", 130.0, true)
	fill.call(24)
	net.me = 2
	await shot.call("24", 40.0, false)
	fill.call(70)
	await shot.call("70", 90.0, false)
	var cost := [0.0, 0.0]  # milliseconds a picture without and with the list, in turns, so that both have the same conditions
	for i in 8:
		press.call(KEY_TAB, i % 2 == 1)
		await wait.call(0.3)
		var was := Time.get_ticks_usec()
		for f in 60:
			await main.get_tree().process_frame
		cost[i % 2] += (Time.get_ticks_usec() - was) / 1000.0 / 240.0
	press.call(KEY_TAB, false)
	print("a picture takes %.2f ms, with the list of 64 lines %.2f ms" % cost)
	net.me = 1
	net.stop()
