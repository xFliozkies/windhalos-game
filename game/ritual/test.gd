extends RefCounted
# uv run play.py --rite DIR [--part body|mine|film|breaks|again|friend|cost]: a player with real keys looks down at themself, jumps, takes the light of the stone; a made-up friend does the same beside them. Pictures go to DIR
const Ritual := preload("ritual.gd")
var main: Node3D
var dir := ""
var down := {}
var mouse := {}


func press(k: Key, on: bool) -> void:
	down[k] = on
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = on
	Input.parse_input_event(e)


func click(b: MouseButton, on: bool) -> void:
	mouse[b] = on
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = on
	e.button_mask = (1 if mouse.get(MOUSE_BUTTON_LEFT, false) else 0) | (2 if mouse.get(MOUSE_BUTTON_RIGHT, false) else 0)
	e.position = Vector2(300, 200)
	Input.parse_input_event(e)


func scroll(by := 1) -> void:
	for on: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN if by > 0 else MOUSE_BUTTON_WHEEL_UP
		e.pressed = on
		e.position = Vector2(300, 200)
		Input.parse_input_event(e)


func word(n: String) -> void:  # turns the wheel until it stands there
	for i in 5:
		if main.words.chosen == n:
			return
		scroll()
		await main.get_tree().process_frame
		await main.get_tree().process_frame


func pull(on: bool) -> void:  # absorbs: picks the word, waits for the seals, holds the left button
	if on:
		await word("mul")
		while main.ritual.t < Ritual.Gestures.SEALS or main.ritual.s > 0.0:
			await main.get_tree().process_frame
	click(MOUSE_BUTTON_LEFT, on)


func wait(s: float) -> void:  # a window without the focus lets go of all keys
	var t := 0.0
	while t < s:
		for k: Key in down:
			if down[k] and not Input.is_physical_key_pressed(k):
				press(k, true)
		await main.get_tree().process_frame
		t += main.get_process_delta_time()


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	main.get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, n], 0.93)


func put(x: float, z: float, turn: float, tilt := 0.0) -> void:
	var w: CharacterBody3D = main.walker
	w.velocity = Vector3.ZERO
	w.position = Vector3(x, main.ground_at(x, z) + 0.05, z)
	w.step_y = w.position.y
	w.turn = deg_to_rad(turn)
	w.tilt = deg_to_rad(tilt)
	w.reset_physics_interpolation()


func run(m: Node3D) -> void:
	main = m
	dir = main.args.rite
	main.walker.begin()
	main.net.state = "alone"
	var part: String = main.args.get("part", "body,mine,friend")
	if "body" in part:
		await body()
	if "mine" in part:
		await mine()
	if "film" in part:
		await film(19.5, 0)
	if "breaks" in part:
		await film(10.5, 1)
	if "again" in part:
		await again(int(main.args.get("held", 1)))
	if "absorb" in part:
		await absorb()
	if "friend" in part:
		await friend()
	if "cost" in part:
		await cost()
	main.get_tree().quit()


func body() -> void:
	main.play(1)
	await wait(0.6)
	await shot("start")
	put(0, 4, 0)
	await wait(1.0)
	for tilt: int in [0, -45, -65, -85, -89]:
		main.walker.tilt = deg_to_rad(tilt)
		await wait(0.5)
		await shot("body-%02d" % -tilt)
	put(0, 4, 60, -30)  # the sun behind: one's own shadow on the grass
	await wait(0.6)
	await shot("body-shadow")
	for q: Array in [["forward", [KEY_W]], ["side", [KEY_D]], ["back", [KEY_S]], ["run", [KEY_W, KEY_SHIFT]]]:
		put(0, 4, 0, -62)
		for k: Key in q[1]:
			press(k, true)
		await wait(0.9)
		await shot("body-" + q[0])
		for k: Key in q[1]:
			press(k, false)
	put(0, 4, 0, -62)
	await wait(0.4)
	press(KEY_SPACE, true)
	await wait(0.35)
	await shot("body-jump")
	press(KEY_SPACE, false)
	await wait(0.8)


func stone_side() -> Vector3:
	var h: Vector3 = main.storm.heart
	return Vector3(h.x, 0.0, h.z + 6.6)


func mine() -> void:
	var p := stone_side()
	put(p.x, p.z, 0, 4)
	await wait(1.5)
	await shot("mine-00-before")
	print(
		(
			"RITE stone %.1f m away, may take %s"
			% [main.walker.position.distance_to(main.ritual.stone.global_position), main.ritual.can_take()]
		)
	)
	await pull(true)
	await wait(5.0 + Ritual.LIGHT)
	print("RITE before letting go: t %.2f" % main.ritual.t)
	pull(false)
	await wait(0.2)
	print("RITE just after: t %.2f, key %s" % [main.ritual.t, Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)])
	await shot("mine-01-goes-back")
	await wait(2.6)
	print("RITE let go early: t %.2f, stone gray %s, light left %.2f" % [main.ritual.t, main.net.gray, main.storm.left])
	await word("pan")
	await wait(0.5)
	await word("mul")
	for t: float in [
		0.3, 0.6, 0.95, 1.2, 1.4, 1.8, 2.3, 2.45, 2.9, 3.1, 3.2, 3.4, 3.6, 4.0, 4.45, 4.75, 4.87, 4.97, 5.07, 5.15, 5.21, 5.35, 5.65
	]:  # the seals and the word
		if t > 3.6 and not mouse.get(MOUSE_BUTTON_LEFT, false):
			await wait(0.8)
			await shot("mine-00-waits")
			click(MOUSE_BUTTON_LEFT, true)
		while main.ritual.t < t:
			await main.get_tree().process_frame
			hold()
		await shot("mine-00-seal-%04.2f" % t)
	for t: float in [0.4, 1.6, 3.2, 5.6, 7.8, 9.2, 10.8, 11.8, 13.2]:
		while main.ritual.t < t + Ritual.LIGHT:
			await wait(0.0)
			await main.get_tree().process_frame
			hold()
		await shot("mine-%04.1f" % t)
	await wait(1.0)
	await shot("mine-14-done")
	pull(false)
	for i in 4:
		await wait(0.6)
		await shot("mine-15-sinks-%d" % i)
	await wait(0.8)
	print(
		(
			"RITE done: holds %d, stone gray %s, light left %.2f, may take again %s"
			% [main.ritual.holds, main.net.gray, main.storm.left, main.ritual.can_take()]
		)
	)
	press(KEY_E, true)
	await wait(2.4)
	await shot("mine-16-out")
	main.walker.tilt = -1.0
	await wait(0.3)
	await shot("mine-17-out-down")
	press(KEY_E, false)
	await wait(3.0)
	main.walker.tilt = 0.0
	await wait(0.5)
	await shot("mine-18-word")
	main.walker.position += (main.ritual.stone.global_position - main.walker.position) * Vector3(0.45, 0, 0.45)
	await wait(0.8)
	await shot("mine-19-word-near")
	print("RITE the word: %s" % main.ritual.stone.word)
	print("RITE own shard is in again: s %.2f, hands %s" % [main.ritual.s, main.me.hands.visible])


func absorb() -> void:  # the rules of the word that absorbs
	var r: Node3D = main.ritual
	var w: CharacterBody3D = main.walker
	main.ritual.again()
	main.ritual.holds = 0
	var ok := func(what: String, good: bool) -> void: print("RITE %s  %s" % ["pass" if good else "FAIL", what])
	put(0, 4, 0, -4)
	await word("mul")
	await wait(1.5)
	press(KEY_W, true)
	await wait(1.0)
	ok.call("one can walk while the hands make the seals: t %.2f" % r.t, w.velocity.length() > 2.0 and r.t > 1.5)
	press(KEY_W, false)
	await word("pan")
	await wait(1.5)
	ok.call("broken off, the hands go back: t %.2f" % r.t, r.t == 0.0 and not main.me.hands.visible)
	await pull(true)
	await wait(0.6)
	await shot("absorb-far")
	ok.call("far from a stone the click does nothing", r.t == Ritual.Gestures.SEALS and not w.rooted)
	pull(false)
	var p := stone_side()
	put(p.x, p.z, 0, 4)
	click(MOUSE_BUTTON_RIGHT, true)
	await wait(0.8)
	click(MOUSE_BUTTON_RIGHT, false)
	ok.call("the right button does nothing", r.t == Ritual.Gestures.SEALS and main.words.charge == 0.0)
	await shot("absorb-ready")
	press(KEY_E, true)
	await wait(0.8)
	press(KEY_E, false)
	ok.call("E does not absorb any more", r.t == Ritual.Gestures.SEALS and r.s == 0.0)
	click(MOUSE_BUTTON_LEFT, true)
	click(MOUSE_BUTTON_RIGHT, true)
	await wait(1.0)
	ok.call("the left one absorbs, not faster with the right one: t %.2f" % r.t, absf(r.t - 4.6) < 0.12 and w.rooted)
	scroll()
	await wait(0.2)
	ok.call("the wheel stands still meanwhile", main.words.chosen == "mul" and r.t > 4.7)
	click(MOUSE_BUTTON_LEFT, false)
	click(MOUSE_BUTTON_RIGHT, false)
	await wait(1.0)
	ok.call("let go early: ready again, the light stays in the stone", r.t == Ritual.Gestures.SEALS and not main.net.gray and r.holds == 0)
	await word("pan")
	await wait(1.0)


func film(long: float, held: int) -> void:  # nothing but the ritual, to be filmed with its sound: GODOT --path game --write-movie FILE.avi --fixed-fps 60 -- --rite DIR --part film
	main.ritual.again()
	main.ritual.holds = held
	var p := stone_side()
	put(p.x, p.z, 0, 4)
	await wait(2.0)
	print("FILM E pressed at %.2f s" % (Engine.get_process_frames() / 60.0))
	await word("mul")
	await wait(long)
	print("FILM E let go at %.2f s, t %.2f" % [Engine.get_process_frames() / 60.0, main.ritual.t])
	await word("pan")
	await wait(4.5)


func again(held := 1) -> void:  # a further shard, and whoever lets go in the middle of the seals. held: how many they have already
	main.ritual.again()
	main.ritual.holds = held
	var r: Node3D = main.ritual
	var p := stone_side()
	put(p.x, p.z, 0, 4)
	await wait(1.0)
	await pull(true)
	while r.t < 2.0:
		await main.get_tree().process_frame
		hold()
	pull(false)
	await wait(1.6)
	print("RITE let go in the seals: t %.2f, s %.2f, hands %s, light %s" % [r.t, r.s, main.me.hands.visible, r.mine.light.visible])
	await pull(true)
	while r.t < 5.45:  # and in the middle of the word
		await main.get_tree().process_frame
		hold()
	pull(false)
	await shot("again-word-back")
	await wait(2.6)
	await shot("again-word-gone")
	print("RITE let go in the word: t %.2f, cut %.2f, glows %.2f" % [r.t, r.cut, r.hot])
	await pull(true)
	while r.t < 3.7:
		await main.get_tree().process_frame
		hold()
	print("RITE a further shard, in the seals: s %.2f, must be 0" % r.s)
	for t: float in [0.7, 2.0, 4.6, 6.6, 7.4, 8.0, 9.0, 9.7, 10.4, 11.9]:
		while r.t < t + Ritual.LIGHT:
			await main.get_tree().process_frame
			hold()
		await shot("again-%04.1f" % t)
	await wait(0.5)
	pull(false)
	await wait(3.2)
	print("RITE a further shard: holds %d, t %.2f, s %.2f" % [r.holds, r.t, r.s])


func hold() -> void:
	for k: Key in down:
		if down[k] and not Input.is_physical_key_pressed(k):
			press(k, true)


func friend() -> void:  # a friend who is only made of messages
	main.ritual.again()
	main.ritual.holds = 0
	var p := stone_side()
	put(p.x + 3.0, p.z + 0.6, 62, -4)
	var at := Vector3(p.x, main.ground_at(p.x, p.z), p.z)
	main.net.players[2] = {"name": "Mara", "ping": 0}
	var t := -1.0
	var s := 0.0
	var step := 0
	var marks := [0.1, 0.8, 1.4, 1.95, 2.45, 2.95, 4.55, 5.05, 5.45, 7.55, 9.0, 13.3, 15.5, 17.2]
	while t < 17.0:
		t += main.get_process_delta_time()
		main.friends.moved(2, Time.get_ticks_msec(), at, 0.0, 0.0, 0, Vector3(maxf(t, 0.0), 0.0, 0))
		await main.get_tree().process_frame
		if step < marks.size() and t > marks[step]:
			await shot("friend-%04.1f" % marks[step])
			step += 1
	s = 2.3
	step = 0
	while s > 0.0:
		s = maxf(s - main.get_process_delta_time(), 0.0)
		main.friends.moved(2, Time.get_ticks_msec(), at, 0.0, 0.0, 0, Vector3(0.0, s, 1))
		await main.get_tree().process_frame
		if step < 2 and s < [1.5, 0.8][step]:
			await shot("friend-sinks-%d" % step)
			step += 1
	# walks, runs, jumps, from the side
	t = 0.0
	put(6, 0, 90, -4)
	for q: Array in [
		["walk", 1.4, 0.0, 0],
		["jog", 4.2, 0.0, 0],
		["run", 7.6, 0.0, 0],
		["side", 4.2, PI * 0.5, 0],
		["back", 4.2, PI, 0],
		["jump", 4.2, 0.0, 4]
	]:
		t = 0.0
		var z := 2.6 if q[2] < 1.0 else 0.0
		while t < 1.2:
			var d := main.get_process_delta_time() as float
			t += d
			var way: Vector3 = Vector3(0, 0, -1).rotated(Vector3.UP, q[2]) * q[1] * (t - 1.05)
			var y := 0.5 if q[3] and t > 0.7 else 0.0
			main.friends.moved(
				2,
				Time.get_ticks_msec(),
				Vector3(way.x, main.ground_at(way.x, way.z) + y, way.z),
				0.0,
				q[1],
				q[3] if t > 0.7 else 0,
				Vector3.ZERO
			)
			await main.get_tree().process_frame
		await shot("friend-" + q[0])
		main.friends.all[2].rows.clear()


func cost() -> void:  # milliseconds on the card and of the script, at the stone
	var id: RID = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var p := stone_side()
	put(p.x, p.z, 0, 4)
	var gpu := func(n: String) -> void:
		var all := []
		var cpu := 0.0
		for i in 90:
			await main.get_tree().process_frame
			all.append(RenderingServer.viewport_get_measured_render_time_gpu(id))
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(id)
		all.sort()
		print(
			(
				"COST %-28s card %.2f ms, slow tenth %.2f, drawing on the processor %.2f ms, whole picture %.2f ms"
				% [n, all[45], all[81], cpu / 90.0, 1000.0 / Engine.get_frames_per_second()]
			)
		)
	await wait(1.5)
	main.me.visible = false
	await gpu.call("without a body")
	main.me.visible = true
	await gpu.call("with the own body")
	main.walker.tilt = -1.1
	await gpu.call("looking down at it")
	main.walker.tilt = 0.07
	for who in range(2, 7):  # five friends, all before one's eyes
		main.net.players[who] = {"name": "Friend %d" % who, "ping": 0}
	var tell := func() -> void:
		for who in range(2, 7):
			var x := p.x + (who - 4) * 1.1
			main.friends.moved(who, Time.get_ticks_msec(), Vector3(x, main.ground_at(x, p.z - 3.0), p.z - 3.0), 0.0, 0.0, 0, Vector3.ZERO)
	main.get_tree().process_frame.connect(tell)
	await wait(1.0)
	await gpu.call("five friends 3 m away")
	await shot("cost-five")
	main.get_tree().process_frame.disconnect(tell)
	for who in range(2, 7):
		main.net.players.erase(who)
		main.friends.moved(who, Time.get_ticks_msec(), Vector3(900, 0, 900), 0.0, 0.0, 0, Vector3.ZERO)
	await wait(0.5)
	await pull(true)
	for t: float in [-3.0, -0.85, 1.6, 5.6, 7.2, 8.6, 10.0, 11.6]:
		while main.ritual.t < t + Ritual.LIGHT:
			await main.get_tree().process_frame
			hold()
		await gpu.call("ritual from %.1f s" % main.ritual.t)
	pull(false)
