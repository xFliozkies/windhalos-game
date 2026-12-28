extends RefCounted
# The commands about players, with two copies of the game: uv run play.py --meet DIR --as host --part commands, and at the same time the same with --as guest. Pictures go to DIR, which must exist and be empty
# The host is Mara, the guest is "Ilo of the West": a name of several words. They tell each other by files in DIR what is done.
const Gestures := preload("../figure/gestures.gd")
var main: Node3D
var dir := ""
var fails := 0


func ok(what: String, good: bool) -> void:
	fails += 0 if good else 1
	print("PAIR %s  %s" % ["pass" if good else "FAIL", what])


func wait(s: float) -> void:
	await main.get_tree().create_timer(s).timeout


func done(n: String) -> void:
	FileAccess.open(dir.path_join(n), FileAccess.WRITE).store_string("1")


func until(what: String, is_so: Callable, most := 25.0) -> void:
	var t := 0.0
	while not is_so.call() and t < most:
		await wait(0.1)
		t += 0.1
	ok("%s (%.1f s)" % [what, t], is_so.call())
	if not is_so.call():  # the rest would only wait for it
		print("PAIR stops here")
		main.get_tree().quit(1)
		await main.get_tree().create_timer(1e6).timeout


func other(n: String) -> void:
	await until("the other one: " + n, func() -> bool: return FileAccess.file_exists(dir.path_join(n)))


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	main.get_viewport().get_texture().get_image().save_png(dir.path_join(n + ".png"))


func run(m: Node3D, host: bool, dir_: String) -> void:
	main = m
	dir = dir_
	main.menu.who.text = "Mara" if host else "Ilo of the West"
	if host:
		await hosts()
	else:
		await visits()
	print("PAIR " + ("All good." if fails == 0 else "%d faults." % fails))


func picture(t: String, n: String) -> void:
	main.dev.show_palette(t)
	await wait(0.6)
	await shot(n)
	main.dev.close()
	await wait(0.2)


func press_tab(on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_TAB
	e.keycode = KEY_TAB
	e.pressed = on
	Input.parse_input_event(e)


func point(on: Control, p: Vector2, click: bool) -> void:
	var at: Vector2 = on.get_global_transform_with_canvas() * p * main.get_window().content_scale_factor
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	Input.parse_input_event(m)
	for down: bool in [true, false] if click else []:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
	await wait(0.3)


func hosts() -> void:
	var d: CanvasLayer = main.dev
	var w: CharacterBody3D = main.walker
	var net: Node = main.net
	main.menu.open_world(false)
	await until("a guest is here", func() -> bool: return net.guests().size() == 1)
	var id: int = net.guests()[0]
	await until("their token is known", func() -> bool: return main.remembrance.bridge.tokens.has(id))
	await wait(1.0)
	await picture("", "palette-first")
	await picture("give ", "palette-give")
	await picture("give Ilo of the West ", "palette-give-ilo")
	await picture("tp ", "palette-tp")
	await picture("kick ", "palette-kick")
	print("PAIR says ", d.run("/give ilo of the west tak mor"))
	print("PAIR says ", d.run("/give Ilo of the West hammer stone 3"))
	print("PAIR says ", d.run("/give @a take"))
	ok("everybody is me too", main.words.given.has("take") and not main.words.given.has("tak mor"))
	done("given")
	await other("has")
	print("PAIR says ", d.run("/clear Ilo of the West"))
	await other("cleared")
	d.run("/tp pond")
	await wait(1.5)
	print("PAIR says ", d.run("/tp Ilo of the West me"))
	await until("the guest stands beside me", func() -> bool: return net.players[id].at.distance_to(w.position) < 3.0)
	await wait(1.0)
	var to: Vector3 = main.friends.head(id) - w.cam.position
	w.turn = atan2(-to.x, -to.z)
	await wait(0.4)
	await shot("beside")
	print("PAIR says ", d.run("/tp Ilo of the West start"))
	await until("the guest is at the start", func() -> bool: return Vector2(net.players[id].at.x, net.players[id].at.z).length() < 3.0)
	print("PAIR says ", d.run("/tp Ilo of the West"))
	await wait(0.5)
	ok("I am with them: %.1f m" % net.players[id].at.distance_to(w.position), net.players[id].at.distance_to(w.position) < 3.0)
	# a God Shard, and the right to use commands
	print("PAIR says ", d.run("/give Ilo of the West god shard"))
	await until("they hold one", func() -> bool: return main.friends.rite_of(id).z == 1.0)
	print("PAIR says ", d.run("/op Ilo of the West"))
	d.run("/tp pond")
	done("op")
	await until("I got ren from the guest", func() -> bool: return main.words.given.has("ren"))
	await until("the guest came to me by themselves", func() -> bool: return net.players[id].at.distance_to(w.position) < 3.0)
	await other("tried")
	ok("they cannot make others op", not d.parts.others.trusted.has(net.me))
	print("PAIR says ", d.run("/deop Ilo of the West"))
	done("deop")
	await other("refused")
	ok("and now nothing any more", not main.words.given.has("tak"))
	# the God Shard: I take its light, for the guest it stays full
	d.run("/tp shard")
	d.run("/tp Ilo of the West me")
	await wait(1.5)
	d.run("/tp shard")
	w.position.z -= 7.0
	w.position.y = main.ground_at(w.position.x, w.position.z) + 0.1
	net.gray = true
	await wait(1.0)
	ok("my stone is gray", main.storm.left < 0.05)
	await shot("stone-host")
	done("gray")
	await other("full")
	done("again")
	await until("a guest draws the light: my stone stays gray", func() -> bool: return FileAccess.file_exists(dir.path_join("drew")))
	print("PAIR says ", d.run("/kick Ilo of the West a test, nothing else"))
	await until("they are out", func() -> bool: return net.guests().is_empty())
	await until("and come back", func() -> bool: return net.guests().size() == 1 and main.remembrance.bridge.tokens.size() == 1)
	# banned with the mouse, in the list of players
	press_tab(true)
	await wait(0.6)
	var list: Control = main.panel.list
	var l: Control = list.lines[net.guests()[0]]
	await point(list, l.position + Vector2(200, l.size.y * 0.5), false)
	await shot("list-point")
	await point(list, l.position + Vector2(l.size.x - 30.0, l.size.y * 0.5), true)
	ok("one click only asks", net.guests().size() == 1 and list.sure.size() == 2)
	await shot("list-sure")
	await point(list, l.position + Vector2(100, l.size.y * 0.5), true)
	ok("a click elsewhere forgets it", list.sure.is_empty())
	await point(list, l.position + Vector2(l.size.x - 30.0, l.size.y * 0.5), true)
	await point(list, l.position + Vector2(l.size.x - 30.0, l.size.y * 0.5), true)
	ok("the second click bans", net.guests().is_empty() and main.bans.list.size() == 1)
	press_tab(false)
	await other("banned")
	ok("nobody is here", net.guests().is_empty())
	await picture("unban ", "palette-unban")
	press_tab(true)
	await wait(0.6)
	await point(list, Vector2(list.wide - 60.0, list._below(0) + 15.0), false)
	await shot("list-banned")
	await point(list, Vector2(list.wide - 60.0, list._below(0) + 15.0), true)
	ok("and let in again with the mouse", main.bans.list.is_empty())
	press_tab(false)
	await wait(0.4)
	ok("no word was thrown meanwhile, and the mouse is not free any more", not list.points and not w.armed)
	done("pardoned")
	await until("and in again", func() -> bool: return net.guests().size() == 1)
	await wait(4.0)
	ok("and stays", net.guests().size() == 1)
	done("end")
	await wait(1.0)


func visits() -> void:
	var w: CharacterBody3D = main.walker
	var net: Node = main.net
	var given: Dictionary = main.words.given
	await wait(3.0)
	await goes_in()
	await other("given")
	await until(
		"skills and things are here",
		func() -> bool: return given.has("tak mor") and given.has("take") and main.hom.inside.get("hammer_stone", 0) == 3
	)
	await shot("guest-gifts")
	ok("a guest gives nothing: " + main.dev.run("/give all"), not given.has("ren"))
	done("has")
	await until("and taken back", func() -> bool: return given.is_empty())
	done("cleared")
	await other("op")
	await until("I hold a God Shard and may use commands", func() -> bool: return net.may and main.ritual.holds == 1)
	main.dev.run("/give Mara ren")
	main.dev.run("/tp Mara")
	main.dev.run("/op Mara")
	await wait(1.0)
	await picture("give ", "guest-op-give")
	done("tried")
	await other("deop")
	await until("no longer", func() -> bool: return not net.may)
	net.command("give Mara tak")  # a changed game asks all the same
	await wait(0.6)
	done("refused")
	await other("gray")
	ok("for me the stone is full", not net.gray and main.storm.left > 0.95)
	await shot("stone-guest")
	done("full")
	await other("again")
	w.position = main.ritual.stone.global_position + Vector3(0, 0, 6.5)
	w.position.y = main.ground_at(w.position.x, w.position.z) + 0.1
	w.turn = 0.0
	await wait(0.5)
	ok("and I can take it", main.ritual.can_take())
	done("drew")
	var why := []
	net.ended.connect(func(t: String) -> void: why.append(t))
	await until("sent out", func() -> bool: return net.state == "alone")
	print("PAIR why ", why)
	ok("and know why", why.size() == 1 and "a test, nothing else" in why[0])
	await wait(0.5)
	await shot("guest-out")
	await wait(1.5)
	await goes_in()
	await until("banned", func() -> bool: return net.state == "alone")
	await wait(1.5)
	main.menu.go_to("127.0.0.1")
	await until("out at once: %s" % [why], func() -> bool: return why.size() == 3 and "banned" in why[2], 12.0)
	done("banned")
	await other("pardoned")
	await wait(1.0)
	await goes_in()
	await other("end")
	ok("still here", net.state == "visiting" or why.size() == 4)


func goes_in() -> void:
	main.menu.go_to("127.0.0.1")
	await until("in the world of Mara", func() -> bool: return main.net.state == "visiting")
