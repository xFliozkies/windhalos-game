extends RefCounted


# A test with pictures: two copies of the game meet. --meet DIR --as host | guest [--with ADDRESS or code]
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
	main.get_tree().create_timer(70.0).timeout.connect(stop)
	main.menu.who.text = "Mara" if host else "Ilo"
	main.menu.show_home()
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
	if main.Lands.then.is_empty():
		main.menu.go_to(there)
	else:  # the second half, when the host was in another land than we were
		print("guest: now in the land of the host, ", main.Lands.now)
		main.arrive()
	while main.net.state != "visiting":
		await main.get_tree().process_frame
		if not is_instance_valid(main) or main.is_queued_for_deletion():
			return  # on the way to the land of the host: there the test begins anew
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
