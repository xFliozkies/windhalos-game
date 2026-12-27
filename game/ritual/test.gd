extends RefCounted
# uv run play.py --rite DIR [--part body|mine|film|breaks|again|absorb|stands|friend|cost|strike|throw|smooth|price|sounds|oddsounds]: a player with real keys looks down at themself, jumps, takes the light of the stone; a made-up friend does the same beside them. Pictures go to DIR
const Ritual := preload("ritual.gd")
const G := Ritual.Gestures
const MINE := 77  # the keys of this test. Others come from somebody who types while its window has the focus: then the test says nothing
var main: Node3D
var dir := ""
var down := {}
var mouse := {}


func press(k: Key, on: bool) -> void:
	down[k] = on
	var e := InputEventKey.new()
	e.device = MINE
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
	for i in main.words.LIST.size():
		if main.words.chosen == n:
			return
		scroll()
		await main.get_tree().process_frame
		await main.get_tree().process_frame


func until(t: float) -> void:  # the hands have come so far
	while main.ritual.t < t:
		await main.get_tree().process_frame
		hold()


func write_word() -> void:  # picks the word, waits for the seals, holds the left button until the word is written
	await word("mul")
	while main.ritual.t < G.SEALS or main.ritual.s > 0.0:
		await main.get_tree().process_frame
	click(MOUSE_BUTTON_LEFT, true)
	await until(G.HELD)


func pull(on: bool) -> void:  # absorbs: the word is written, flies into the stone, and then the left button is held again
	if on:
		await write_word()
		click(MOUSE_BUTTON_LEFT, false)
		await until(G.STANDS)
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
	main.get_window().window_input.connect(
		func(e: InputEvent) -> void:
			if e is InputEventKey and e.device != MINE and not e.echo:
				print("RITE a real key came in, the test does not count (t %.2f)" % main.ritual.t)
	)
	main.walker.begin()
	main.net.state = "alone"
	var part: String = main.args.get("part", "body,mine,friend")
	if "body" in part:
		await body()
	if "mine" in part:
		await mine()
	if "film" in part:
		await film(14.5, 0)
	if "breaks" in part:
		await film(5.0, 1)
	if "again" in part:
		await again(int(main.args.get("held", 1)))
	if "absorb" in part:
		await absorb()
	if "friend" in part:
		await friend()
	if "stands" in part:
		await stands()
	if "strike" in part:
		await strike()
	if "smooth" in part:
		await smooth()
	if "throw" in part:
		await throw_film()
	if "price" in part:
		await price()
	if "sounds" in part:
		await sounds("odd" in part)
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
	while main.ritual.t > G.STANDS or main.ritual.s > 0.0:
		await main.get_tree().process_frame
	await wait(0.5)
	print("RITE let go early: t %.2f, stone gray %s, light left %.2f" % [main.ritual.t, main.net.gray, main.storm.left])
	await word("pan")
	await wait(0.5)
	await word("mul")
	for t: float in [0.3, 0.6, 0.95, 1.2, 1.4, 1.8, 2.3, 2.45, 2.9, 3.1, 3.2, 3.4, 3.6]:  # the seals
		await until(t)
		await shot("mine-00-seal-%04.2f" % t)
	await wait(0.8)
	await shot("mine-00-waits")
	click(MOUSE_BUTTON_LEFT, true)
	for t: float in [3.85, 4.1, 4.4, G.HELD]:  # the word
		await until(t)
		await shot("mine-00-word-%04.2f" % t)
	await wait(1.0)
	await shot("mine-00-word-held")
	click(MOUSE_BUTTON_LEFT, false)
	for t: float in [4.87, 4.97, 5.07, 5.15, 5.21, 5.35, 5.55, G.STANDS]:
		await until(t)
		await shot("mine-00-word-%04.2f" % t)
	await wait(1.5)
	await shot("mine-00-word-stands")
	click(MOUSE_BUTTON_LEFT, true)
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
	await word("mul")
	await until(G.SEALS)
	click(MOUSE_BUTTON_LEFT, true)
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
	await wait(0.4)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.8)
	ok.call("let go before the word is written: ready again", r.t == G.SEALS and r.cut == 0.0)
	click(MOUSE_BUTTON_LEFT, true)
	click(MOUSE_BUTTON_RIGHT, true)
	await wait(0.6)
	ok.call("it writes itself, not faster with the right button: t %.2f" % r.t, absf(r.t - G.SEALS - 0.6) < 0.12)
	await wait(1.4)
	await shot("absorb-held")
	print("RITE at %s, floor %s, turn %.2f, may take %s" % [w.position - r.stone.global_position, w.is_on_floor(), w.turn, r.can_take()])
	ok.call("held, the word waits in the hands, and one can walk", r.t == G.HELD and not w.rooted and r.cut == 0.0)
	scroll()
	await wait(0.2)
	ok.call("the wheel stands still meanwhile", main.words.chosen == "mul" and r.t == G.HELD)
	w.turn += PI
	await wait(0.2)
	await shot("absorb-turned")
	click(MOUSE_BUTTON_LEFT, false)
	click(MOUSE_BUTTON_RIGHT, false)
	await wait(0.8)
	ok.call("let go with the back to the stone: it goes out", r.t == G.SEALS and r.cut == 0.0)
	w.turn -= PI
	await write_word()
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.2)
	ok.call("let go: it flies by itself: t %.2f" % r.t, r.t > G.HELD and r.t < G.STANDS and w.rooted)
	await wait(2.5)
	await shot("absorb-stands")
	print(
		(
			"RITE at %s, floor %s, turn %.2f, may take %s, word %s"
			% [w.position - r.stone.global_position, w.is_on_floor(), w.turn, r.can_take(), r.stone.word.origin - r.stone.global_position]
		)
	)
	ok.call("it stands in the stone, no light comes yet", r.t == G.STANDS and r.cut == 1.0 and not w.rooted and main.storm.left == 1.0)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(3.0)
	ok.call("the second click, held: the light comes: t %.2f" % r.t, r.t > G.LIGHT + 2.0 and w.rooted)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(2.0)
	await shot("absorb-back")
	ok.call("let go early: the light goes back, the word stays", r.t == G.STANDS and r.cut == 1.0 and not main.net.gray and r.holds == 0)
	press(KEY_S, true)
	await wait(2.0)
	press(KEY_S, false)
	await wait(1.2)
	ok.call("who walks away loses the word: t %.2f, cut %.2f" % [r.t, r.cut], r.t == G.SEALS and r.cut == 0.0)
	put(p.x, p.z, 0, 4)
	await wait(0.5)
	await write_word()
	click(MOUSE_BUTTON_LEFT, false)
	await until(G.STANDS)
	await word("pan")
	await wait(1.5)
	ok.call("the wheel puts it away: t %.2f, cut %.2f" % [r.t, r.cut], r.t == 0.0 and r.cut == 0.0)
	await write_word()
	click(MOUSE_BUTTON_LEFT, false)
	await until(G.STANDS)
	r.stood = Ritual.STAYS - 1.0
	await wait(2.0)
	ok.call("after %d s the word goes out by itself" % Ritual.STAYS, r.t == G.SEALS and r.cut == 0.0)
	await word("pan")
	await wait(1.0)


# The word strikes the stone and waits there. Start these three with the same step for every frame, then each run shows the same moments: GODOT --path game --fixed-fps 100 -- --rite DIR --part strike [--ahead SECONDS of the day]
func throw_word() -> void:  # it hangs in the hands; from here on every run has the same clock
	main.ritual.again()
	main.ritual.holds = 0
	var p := stone_side()
	put(p.x, p.z, 0, 4)
	await wait(1.0)
	await write_word()
	main.time = 40.0
	main.day.ahead = float(main.args.get("ahead", "0"))
	await wait(1.0)


func still(t: float) -> void:  # the world stands still at this second
	while main.ritual.t < t - 0.015:
		await main.get_tree().process_frame
	Engine.time_scale = 0.0
	await main.get_tree().process_frame
	await main.get_tree().process_frame


func from_sides(n: String) -> void:  # through the player's eyes, from the side at 5 and 15 m, from the front at 2 m, and from behind
	var stone: MeshInstance3D = main.ritual.stone
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = main.walker.cam.fov
	cam.near = main.walker.cam.near
	cam.far = main.walker.cam.far
	var middle := stone.global_transform * Ritual.RitualLight.MIDDLE
	var out: Vector3 = stone.word.basis.z if stone.word != Transform3D.IDENTITY else Vector3.BACK
	out = (out * Vector3(1, 0, 1)).normalized()
	await shot("strike-%s-eyes" % n)
	for v: Array in [["side05", 55.0, 5.0], ["side15", 55.0, 15.0], ["front02", 12.0, 2.6], ["back06", 160.0, 6.0]]:
		var at: Vector3 = middle + out.rotated(Vector3.UP, deg_to_rad(v[1])) * v[2]
		at.y = maxf(main.ritual._ground(at.x, at.z) + 1.6, middle.y - 0.6)
		cam.look_at_from_position(at, middle)
		cam.make_current()
		await main.get_tree().process_frame
		await shot("strike-%s-%s" % [n, v[0]])
	main.walker.cam.make_current()
	cam.queue_free()
	Engine.time_scale = 1.0


func strike() -> void:
	await throw_word()
	click(MOUSE_BUTTON_LEFT, false)
	for t: float in [4.62, 4.95, 5.12, 5.17, 5.22, 5.35, 5.50, G.STANDS]:
		await still(t)
		print("STRIKE wanted %.2f, is %.3f" % [t, main.ritual.t])
		await from_sides("%.2f" % t)
	for s: float in [2.0, 10.0]:
		while main.ritual.stood < s:
			await main.get_tree().process_frame
		Engine.time_scale = 0.0
		await main.get_tree().process_frame
		await from_sides("5.70-after-%02d" % s)
	click(MOUSE_BUTTON_LEFT, true)
	for t: float in [5.80, 5.95, 6.10]:
		await still(t)
		print("STRIKE wanted %.2f, is %.3f" % [t, main.ritual.t])
		await from_sides("%.2f" % t)


func throw_film() -> void:  # ten seconds: written, held, thrown, asleep, and the second click. --side: seen from beside the player
	main.ritual.again()
	main.ritual.holds = 0
	var p := stone_side()
	put(p.x, p.z, 0, 4)
	await word("mul")
	while main.ritual.t < G.SEALS:
		await main.get_tree().process_frame
	var cam := Camera3D.new()
	main.add_child(cam)
	if main.args.has("side"):
		cam.fov = main.walker.cam.fov
		cam.far = main.walker.cam.far
		var middle: Vector3 = main.ritual.stone.global_transform * Ritual.RitualLight.MIDDLE
		var at := middle + Vector3(4.2, 0.0, 3.4)
		at.y = main.ritual._ground(at.x, at.z) + 1.7
		cam.look_at_from_position(at, middle)
		cam.make_current()
	await wait(0.5)
	print("STRIKE the film begins at picture %d" % Engine.get_process_frames())
	click(MOUSE_BUTTON_LEFT, true)
	await until(G.HELD)
	await wait(0.6)
	click(MOUSE_BUTTON_LEFT, false)
	await until(G.STANDS)
	await wait(5.0)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(2.4)


func smooth() -> void:  # how much the picture changes from one frame to the next, while t stands still, goes on, runs back, and the word goes out
	await throw_word()
	var log := FileAccess.open(dir + "/smooth.csv", FileAccess.WRITE)
	log.store_line("clock,t,mean,most,cut,hot")
	click(MOUSE_BUTTON_LEFT, false)
	var old := PackedByteArray()
	for i in 1300:
		if i == 300:
			click(MOUSE_BUTTON_LEFT, true)
		if i == 420:
			click(MOUSE_BUTTON_LEFT, false)
		if i == 800:
			word("pan")
		await RenderingServer.frame_post_draw
		var im: Image = main.get_viewport().get_texture().get_image()
		im = im.get_region(Rect2i(im.get_width() / 4, 0, im.get_width() / 2, im.get_height() * 3 / 4))
		im.convert(Image.FORMAT_L8)
		im.resize(64, 54, Image.INTERPOLATE_TRILINEAR)
		var now := im.get_data()
		var sum := 0.0
		var most := 0
		for k in now.size():
			sum += now[k]
			if old.size():
				most = maxi(most, absi(now[k] - old[k]))
		old = now
		log.store_line("%.3f,%.3f,%.3f,%d,%.3f,%.3f" % [main.time, main.ritual.t, sum / now.size(), most, main.ritual.cut, main.ritual.hot])
		await main.get_tree().process_frame


func price() -> void:  # milliseconds on the card while the word flies, strikes and waits. The world stands still at each second
	var id: RID = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await throw_word()
	click(MOUSE_BUTTON_LEFT, false)
	for t: float in [4.62, 5.12, 5.18, 5.25, 5.35, 5.50, G.STANDS]:
		await still(t)
		for near: bool in [false, true]:
			var cam := Camera3D.new()
			main.add_child(cam)
			if near:  # the stone fills the picture
				cam.fov = main.walker.cam.fov
				cam.far = main.walker.cam.far
				var middle: Vector3 = main.ritual.stone.global_transform * Ritual.RitualLight.MIDDLE
				var out: Vector3 = main.ritual.stone.word.basis.z.normalized()
				cam.look_at_from_position(middle + out * 2.2, middle)
				cam.make_current()
			var all := []
			for i in 170:
				await main.get_tree().process_frame
				if i >= 10:
					all.append(RenderingServer.viewport_get_measured_render_time_gpu(id))
			all.sort()
			print("PRICE t %.2f %-9s card %.3f ms, slow tenth %.3f" % [t, "near" if near else "eyes", all[80], all[144]])
			main.walker.cam.make_current()
			cam.queue_free()
		Engine.time_scale = 1.0


func stands() -> void:  # wherever one comes to rest near the stone, the word can be thrown
	var w: CharacterBody3D = main.walker
	var p := stone_side()
	var bad := 0
	for i in 40:
		put(p.x + (i % 8 - 3.5) * 0.5, p.z - (i / 8) * 0.6, 0, 4)
		await wait(0.5)
		var from := w.position
		var may := 0
		for k in 30:
			await main.get_tree().process_frame
			may += int(main.ritual.can_take())
		if may < 30 or from.distance_to(w.position) > 0.02:
			bad += 1
			print(
				(
					"RITE may %d of 30 at %s, moved %.2f, floor %s, speed %s"
					% [may, w.position - main.ritual.stone.global_position, from.distance_to(w.position), w.is_on_floor(), w.velocity]
				)
			)
	print("RITE places where it trembles: %d of 40" % bad)


func film(long: float, held: int) -> void:  # nothing but the ritual, to be filmed with its sound: GODOT --path game --write-movie FILE.avi --fixed-fps 60 -- --rite DIR --part film
	main.ritual.again()
	main.ritual.holds = held
	var p := stone_side()
	put(p.x, p.z, 0, 4)
	await wait(2.0)
	print("FILM the wheel turns at %.2f s" % (Engine.get_process_frames() / 60.0))
	await write_word()
	await wait(1.0)
	click(MOUSE_BUTTON_LEFT, false)
	await until(G.STANDS)
	await wait(1.5)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(long)
	click(MOUSE_BUTTON_LEFT, false)
	print("FILM let go at %.2f s, t %.2f" % [Engine.get_process_frames() / 60.0, main.ritual.t])
	await word("pan")
	await wait(4.5)


func sounds(odd: bool) -> void:  # only the word, for its sound, filmed like film() but without a picture: written, held, thrown, waiting, put away. odd (--part oddsounds): let go early, thrown at once. strike.csv says which t each picture had
	var log_ := FileAccess.open(dir + "/strike.csv", FileAccess.WRITE)
	var note := func() -> void: log_.store_line("%d,%.4f" % [Engine.get_process_frames(), main.ritual.t])
	var says := func(what: String) -> void: print("STRIKE %.2f s: %s" % [Engine.get_process_frames() / 60.0, what])
	main.get_viewport().disable_3d = true
	main.get_tree().process_frame.connect(note)
	main.ritual.again()
	main.ritual.holds = 0
	var p := stone_side()
	put(p.x, p.z, 0, 4)
	await wait(1.0)
	await word("mul")
	await until(G.SEALS)
	click(MOUSE_BUTTON_LEFT, true)
	if odd:
		await wait(0.6)
		says.call("lets go before it is written")
		click(MOUSE_BUTTON_LEFT, false)
		await wait(1.6)
	await write_word()
	if not odd:
		await wait(4.0)
	says.call("throws")
	click(MOUSE_BUTTON_LEFT, false)
	await until(G.STANDS)
	if odd:
		says.call("clicks at once, lets the light go after 1.8 s")
		click(MOUSE_BUTTON_LEFT, true)
		await wait(1.8)
		click(MOUSE_BUTTON_LEFT, false)
		await wait(3.5)
		says.call("only touches the button")
		click(MOUSE_BUTTON_LEFT, true)
		await wait(0.18)
		click(MOUSE_BUTTON_LEFT, false)
		await wait(2.0)
	else:
		await wait(9.0)
	says.call("puts the word away")
	await word("pan")
	await wait(2.0)
	main.get_tree().process_frame.disconnect(note)
	log_.close()


func again(held := 1) -> void:  # a further shard, and whoever lets go in the middle of the seals. held: how many they have already
	main.ritual.again()
	main.ritual.holds = held
	var r: Node3D = main.ritual
	var p := stone_side()
	put(p.x, p.z, 0, 4)
	await wait(1.0)
	await word("mul")
	await until(2.0)
	await word("pan")
	await wait(1.6)
	print("RITE put away in the seals: t %.2f, s %.2f, hands %s, light %s" % [r.t, r.s, main.me.hands.visible, r.mine.light.visible])
	await write_word()
	click(MOUSE_BUTTON_LEFT, false)
	await until(G.STANDS)
	await word("pan")
	await shot("again-word-back")
	await wait(2.6)
	await shot("again-word-gone")
	print("RITE put away with the word in the stone: t %.2f, cut %.2f, glows %.2f" % [r.t, r.cut, r.hot])
	await pull(true)
	print("RITE a further shard, before its light: s %.2f, must be 0" % r.s)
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
	var rest := {G.SEALS: 0.5, G.HELD: 1.0, G.STANDS: 1.5}  # there they wait
	while t < 17.0:
		var next := t + main.get_process_delta_time()
		for at_: float in rest:
			if next >= at_ and rest[at_] > 0.0:
				rest[at_] -= next - t
				next = at_
				break
		t = next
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
