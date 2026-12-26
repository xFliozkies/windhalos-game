extends Node
# What the developer tool can do, page by page (tool.gd). A new command: one line in the function of its page.
const Gestures := preload("../figure/gestures.gd")
const LOOKS := ["res://look.json", "res://look_red.json"]
const PARTNER := 99
var dev: CanvasLayer
var main: Node3D
var flies := false
var haste := 4.0  # times as fast as running, while flying
var clear := false  # everything but the world is hidden
var hidden := {}
var partner := {}  # {at, speed, turn, does, since}: a made-up second player, to try things on
var changed := {}  # look file: {section: {key: value}}, not saved yet
var land := 0  # which of the two looks is being changed
var section := "sun"
var times := PackedFloat32Array()  # milliseconds of the last frames
var graph: Control
var speaker := AudioStreamPlayer.new()
var shape: MeshInstance3D  # the ring that shows how far a blow reaches


func _init(d: CanvasLayer) -> void:
	dev = d
	main = d.main


func _ready() -> void:
	process_priority = -10
	add_child(speaker)
	speaker.bus = "Sounds" if AudioServer.get_bus_index("Sounds") >= 0 else "Master"
	main.words.struck.connect(_struck)
	_go()
	_sky()
	_words()
	_look()
	_sound()
	_measure()
	dev.act("Log", "clear log", "forgets what stands here", func() -> void: _forget(), true)
	dev.act(
		"Log",
		"copy log",
		"all of it, for an agent",
		func() -> void:
			DisplayServer.clipboard_set("\n".join(dev.ear.list().map(func(e: Array) -> String: return "%dx %s" % [e[1], e[0]]))),
		true
	)


# ---- Go: places, flying, pictures
func _go() -> void:
	var names: Array = main.VIEWS.keys()
	dev.pick(
		"Go",
		"go",
		"a place, or x:z:eye:turn:tilt as the pictures take it",
		["shard"] + names.filter(func(n: String) -> bool: return not n in ["grass", "left", "right", "back", "near"]),
		go
	)
	dev.toggle("Go", "fly", "through everything, where one looks. Space up, Shift faster", func() -> bool: return flies, fly)
	dev.number("Go", "fly speed", "times as fast as running", 0.2, 60.0, func() -> float: return haste, func(v: float) -> void: haste = v)
	dev.act("Go", "copy place", "for --views, go and reports", copy_place, true)
	dev.toggle("Go", "hide all", "only the world: no hands, no words, no writing", func() -> bool: return clear, hide_all, true)
	dev.act("Go", "picture", "a clean PNG into the folder for pictures", picture, true)
	dev.act("Go", "start again", "a new day, the God Shard is full of light", func() -> void: main.play())


func go(where: String) -> String:
	var v: Array
	if where == "shard":
		var h: Vector3 = main.storm.heart
		v = [h.x, h.z + 14.0, 1.7, 0.0, 0.0]
	elif main.VIEWS.has(where) or where.count(":") == 4:
		v = main.view(where)
	else:
		return "No place: %s" % where
	var w: CharacterBody3D = main.walker
	var high: float = v[2] - 1.7
	if high > 5.0 and not flies:
		fly(true)
	w.velocity = Vector3.ZERO
	w.position = Vector3(v[0], main.ground_at(v[0], v[1]) + 0.05 + (high if high > 5.0 else 0.0), v[1])
	w.step_y = w.position.y
	w.turn = deg_to_rad(v[3])
	w.tilt = deg_to_rad(v[4])
	w.reset_physics_interpolation()
	return "go " + where


func fly(on: bool) -> void:
	flies = on
	main.walker.set_physics_process(not on)
	main.walker.velocity = Vector3.ZERO


func _physics_process(dt: float) -> void:
	var w: CharacterBody3D = main.walker
	if not flies or w == null:
		return
	var b := Basis.from_euler(Vector3(w.tilt, w.turn, 0))
	var way: Vector3 = (
		b * Vector3(w.key(KEY_D) - w.key(KEY_A), 0, w.key(KEY_S) - w.key(KEY_W)) + Vector3.UP * (w.key(KEY_SPACE) - w.key(KEY_CTRL))
	)
	var there: Vector3 = main.through(w.position)
	if there != w.position:
		w.position = there
		w.reset_physics_interpolation()
	w.position += way.limit_length(1.0) * w.RUN * haste * (4.0 if w.key(KEY_SHIFT) > 0.0 else 1.0) * dt / maxf(Engine.time_scale, 0.01)


func here() -> String:
	var w: CharacterBody3D = main.walker
	var by: Vector3 = main.IN if main.within(w.position) else Vector3.ZERO
	var high: float = w.position.y - main.ground_at(w.position.x, w.position.z) + 1.7
	return (
		"%.1f:%.1f:%.1f:%.0f:%.0f" % [w.position.x, w.position.z, maxf(high, 1.7), rad_to_deg(wrapf(w.turn, -PI, PI)), rad_to_deg(w.tilt)]
		+ (" (on the island, x %.0f z %.0f from its middle)" % [w.position.x - by.x, w.position.z - by.z] if by != Vector3.ZERO else "")
	)


func copy_place() -> String:
	var p := here().get_slice(" ", 0)
	DisplayServer.clipboard_set(p)
	return "Copied: " + p


func hide_all(on: bool) -> void:
	clear = on
	for n: Node in [main.menu, main.panel, main.me, main.words.wheel, main.ritual.hint, main.walker.note, main.walker.rate]:
		if on:
			hidden[n] = n.visible
			n.visible = false
		elif hidden.has(n):
			n.visible = hidden[n]


func picture() -> String:
	var was := clear
	if not was:
		hide_all(true)
	dev.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Windhalos")
	DirAccess.make_dir_recursive_absolute(folder)
	var file := folder.path_join("%s.png" % Time.get_datetime_string_from_system().replace(":", "-"))
	var image := get_viewport().get_texture().get_image()
	WorkerThreadPool.add_task(func() -> void: image.save_png(file))
	dev.visible = true
	if not was:
		hide_all(false)
	dev.say(file)
	return file


# ---- Sky: hour, speed, wind
func _sky() -> void:
	dev.number("Sky", "hour", "of the day", 0.0, 24.0, func() -> float: return main.day.hour(), hour)
	dev.toggle(
		"Sky",
		"hold the sun",
		"it stays where it is",
		func() -> bool: return main.day.fixed >= 0.0,
		func(on: bool) -> void: main.day.fixed = main.day.angle if on else -1.0
	)
	dev.number(
		"Sky",
		"speed",
		"of the whole game: 0.1 to look at an effect, 4 to wait less",
		0.05,
		4.0,
		func() -> float: return Engine.time_scale,
		func(v: float) -> void: Engine.time_scale = v
	)
	dev.number(
		"Sky",
		"wind",
		"how hard it blows",
		0.0,
		3.0,
		func() -> float: return main.look.wind.strength,
		func(v: float) -> void: main.look.wind.strength = v
	)


func hour(h: float) -> void:
	var a := fposmod((h - 6.0) * 15.0, 360.0)
	if main.day.fixed >= 0.0:
		main.day.fixed = a
		return
	var by: float = main.day.day.minutes_of_light * 60.0
	var night: float = main.day.day.minutes_of_night * 60.0
	var to := a / 180.0 * by if a < 180.0 else by + (a - 180.0) / 180.0 * night
	main.day.ahead = to - main.time - main.day.day.start / 180.0 * by


# ---- Words: shards, skills without seals, somebody to try them on
func _words() -> void:
	dev.number(
		"Words",
		"shards",
		"of light the player holds",
		0,
		12,
		func() -> float: return main.ritual.holds,
		func(v: float) -> void: main.ritual.holds = int(v)
	)
	dev.pick("Words", "give", "a skill for the mouse wheel, without a God Shard", ["all"] + skills(), give)
	dev.act("Words", "clear", "takes back what was given", take_back)
	dev.pick("Words", "word", "in the hands at once, without seals", main.words.LIST.keys(), word)
	dev.act("Words", "storm", "rin rag stands in the sky, the lightning is yours", storm)
	dev.act("Words", "calm", "ends the storm, and hands of stone are hands again", func() -> void: main.words.forget())
	dev.act("Words", "fill the shard", "the God Shard has its light again", func() -> void: main.ritual.again())
	dev.pick(
		"Words",
		"partner",
		"a second player before you: stands, makes a word, or goes",
		["stands", "tak", "rin rag", "tak mor", "goes"],
		act_partner
	)


func skills() -> Array:  # those that must be won
	return main.words.LIST.keys().filter(func(n: String) -> bool: return main.words.LIST[n][1] > 0)


func give(n: String) -> String:
	if n != "all" and not n in skills():
		return "No skill: %s   (%s)" % [n, ", ".join(["all"] + skills())]
	for one: String in skills() if n == "all" else [n]:
		main.words.given[one] = true
	return "%s: turn the mouse wheel" % (", ".join(skills()) if n == "all" else n)


func take_back() -> String:
	var w: Node3D = main.words
	w.given.clear()
	if not w.known_to_them(w.chosen):
		w.forget()
		w.away()
		w.gather = 0.0
		w.charge = 0.0
	return "Only what they have won themselves"


func word(n: String) -> String:
	var w: Node3D = main.words
	if not w.LIST.has(n):
		return "No word: " + n
	w.given[n] = true
	if w.wake.heavy():
		w.forget()
	w.away()
	w.gather = 0.0
	w.charge = 0.0
	w.chosen = n
	w.turned = 99.0
	w.known = true
	if n == "tak":
		w.made = n
		w.gather = Gestures.SEALED
	elif n == "rin rag":
		w.wake.y = Gestures.SEALS
	else:
		for g in w.graves:
			if g.title == n:
				g.forget()
				g.y = Gestures.SEALS
	if n == "mul":
		main.ritual.t = Gestures.SEALS
	return n


func storm() -> void:
	var w: CharacterBody3D = main.walker
	var k: Node3D = main.words.wake
	k.forget()
	main.words.given[k.NAME] = true
	main.words.away()
	main.words.gather = 0.0
	main.words.chosen = k.NAME
	main.words.turned = 99.0
	var to := Vector3(-sin(w.turn), 0, -cos(w.turn))
	var v := [k.BEGIN, w.position, atan2(to.x, to.z), randi() & 0x7fffffff, main.time]
	k.begin(0, v[1], to, v[3], v[4] - Gestures.DONE - 0.05)
	k.y = Gestures.WIELDS


func act_partner(does: String) -> String:
	if does == "goes":
		partner.clear()
		main.friends.drop(PARTNER)
		main.net.players.erase(PARTNER)
		return "gone"
	if partner.is_empty():
		var w: CharacterBody3D = main.walker
		var to := Vector3(-sin(w.turn), 0, -cos(w.turn))
		var at := w.position + to * 7.0
		at.y = main.ground_at(at.x, at.z)
		main.net.players[PARTNER] = {"name": "Partner", "ping": 0}
		partner = {"at": at, "speed": Vector3.ZERO, "turn": w.turn + PI}
	if not does in ["stands", "tak", "rin rag", "tak mor"]:
		return "The partner can: stands, tak, rin rag, tak mor, goes"
	partner.does = does
	partner.since = 0.0
	partner.did = false
	return "partner " + does


func _struck(foot: Vector3, reaches: float, least: float, most: float, up: float) -> void:  # a word of anybody: the partner feels it as a player would
	_ring(foot, reaches)
	if partner.is_empty():
		return
	var off: Vector3 = partner.at - foot
	var near := 1.0 - off.length() / reaches
	if near > 0.0:
		off.y = 0.0
		partner.speed = (
			(off.normalized() if off.length() > 0.2 else Vector3.RIGHT) * lerpf(least, most, near) + Vector3.UP * up * (0.55 + 0.45 * near)
		)
		dev.say("The partner is hit, %.1f m from the middle" % off.length())


func _ring(foot: Vector3, reaches: float) -> void:  # how far the blow reached, while the panel is open
	if not dev.open:
		return
	if shape == null:
		shape = MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.985
		t.outer_radius = 1.0
		t.rings = 64
		shape.mesh = t
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.85, 0.4)
		m.no_depth_test = true
		shape.material_override = m
		shape.top_level = true
		add_child(shape)
	shape.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * reaches), foot + Vector3.UP * 0.2)
	shape.visible = true
	get_tree().create_timer(2.5).timeout.connect(func() -> void: shape.visible = false)


func _partner(dt: float) -> void:
	var p := partner
	p.since += dt
	var under: float = main.ground_at(p.at.x, p.at.z)
	if p.speed != Vector3.ZERO:
		p.speed.y -= 13.0 * dt
		p.at += p.speed * dt
		under = main.ground_at(p.at.x, p.at.z)
		if p.at.y <= under and p.speed.y < 0.0:
			p.speed = p.speed.move_toward(Vector3.ZERO, 34.0 * dt) * Vector3(1, 0, 1)
	p.at.y = maxf(p.at.y, under)
	var x: float = p.since
	var now := 0.0
	var to := Vector3(sin(p.turn), 0, cos(p.turn)) * -1.0
	if p.does == "tak":
		if x < Gestures.SEALED:
			now = Gestures.GATHERS + maxf(x, 0.01)
		elif x < 2.4:
			now = clampf((x - Gestures.SEALED) / 2.0, 0.02, 0.7)
		elif x < 2.86:
			now = 1.0 + x - 2.4
			if not p.did:
				p.did = true
				var goal: Vector3 = p.at + to * 8.5  # beside whoever stands seven metres before them
				goal.y = main.ground_at(goal.x, goal.z)
				main.net.thrown.emit(PARTNER, goal, Vector3.UP, 0.7)
	elif p.does == "rin rag":
		var k: Node3D = main.words.wake
		if x < Gestures.SEALS:
			now = Gestures.CALLS + maxf(x, 0.01)
		elif x < Gestures.SEALS + 1.0:
			now = Gestures.CALLS + Gestures.SPEAKS + x - Gestures.SEALS
		else:
			if not p.did:
				p.did = true
				k.forget()
				main.net.waked.emit(PARTNER, [k.BEGIN, p.at, atan2(to.x, to.z), 5, main.time])
				p.next = 0
			var s: float = k.since()
			if k.caller == PARTNER and s >= 0.0:
				if s < Gestures.DONE:
					now = Gestures.CALLS + Gestures.RISES + s
				elif s < k.LAST + 0.4:
					var at: float = 6.0 + p.next * 2.0  # every two seconds a bolt at the feet of the player
					var till := at - s
					now = (
						Gestures.CALLS
						+ (Gestures.FALLS + k.LEAD - till if till < k.LEAD else Gestures.WIELDS + clampf(2.0 - till, 0.0, 0.99))
					)
					if till < k.LEAD and not k.strikes.has(p.next) and p.next < 5:
						main.net.waked.emit(PARTNER, [k.STRIKE, p.next, main.walker.position, at])
					if till < -0.2:
						p.next += 1
	elif p.does == "tak mor":
		var g: Node3D = main.words.graves[0]
		if x < Gestures.SEALS:
			now = g.base + maxf(x, 0.01)
		elif x < Gestures.SEALS + 1.0:
			now = g.base + Gestures.SPEAKS + x - Gestures.SEALS
		else:
			if not p.did:
				p.did = true
				p.next = 0
				main.words.forget()
				main.net.waked.emit(PARTNER, [g.BEGIN, p.at, p.turn, 5, main.time])
			var s: float = g.since()
			if g.caller == PARTNER and s >= 0.0:
				now = g.base + Gestures.RISES + s if s < g.DONE else 0.0
				if s > g.LOCKS and p.next == 0:
					p.next = 1
					main.net.waked.emit(PARTNER, [g.TEAR, p.turn])
	main.friends.moved(PARTNER, Time.get_ticks_msec(), p.at, p.turn, 0.0, 0 if p.at.y - under < 0.1 else 4, Vector3.ZERO, now)


# ---- Look: the values of look.json, live
func _look() -> void:
	dev.act("Look", "save look", "writes what was changed here into look.json and look_red.json", save_look)
	dev.act("Look", "undo look", "back to the files", undo_look)
	dev.pick("Look", "set", "a value by name: set highland sun energy 1.3", ["highland sun energy 1.16", "red air distance 900"], set_look)


func set_look(t: String) -> String:
	var w := t.split(" ", false)
	if w.size() != 4 or not w[0] in ["highland", "red"]:
		return "set highland|red SECTION KEY VALUE"
	var l: Dictionary = main.look if w[0] == "highland" else main.look_red
	if not l.has(w[1]) or not l[w[1]].has(w[2]):
		return "Not in the file: %s %s" % [w[1], w[2]]
	var v: Variant = w[3] if l[w[1]][w[2]] is String else w[3].to_float()
	if v is String and not Color.html_is_valid(v):
		return "Not a color: " + v
	put_look(0 if w[0] == "highland" else 1, w[1], w[2], v)
	return t


func put_look(land_: int, part: String, key: String, v: Variant) -> void:
	var l: Dictionary = [main.look, main.look_red][land_]
	l[part][key] = v
	changed.get_or_add(LOOKS[land_], {}).get_or_add(part, {})[key] = v
	_apply(main.look, main.look_red)


func _apply(l: Dictionary, r: Dictionary) -> void:  # it makes a new day: the hour stays
	var d: RefCounted = main.day
	main.apply(l, r)
	main.day.ahead = d.ahead
	main.day.fixed = d.fixed
	main.day.gloom = d.gloom
	main.day.tell(main.time)


func undo_look() -> void:
	changed.clear()
	_apply(main.read(LOOKS[0]), main.read(LOOKS[1]))
	dev.show_page.call_deferred(dev.page)


func save_look() -> String:  # only the changed values, so that the rest of the file stays as somebody has written it
	var done := 0
	for file: String in changed:
		var s := FileAccess.get_file_as_string(file)
		for part: String in changed[file]:
			for key: String in changed[file][part]:
				var v: Variant = changed[file][part][key]
				var re := RegEx.create_from_string('(\\n "%s": \\{[^}]*?"%s": )("[^"]*"|[-0-9.e]+)' % [part, key])
				var hit := re.search(s)
				if hit:
					s = s.substr(0, hit.get_start(2)) + ('"%s"' % v if v is String else String.num(v, 4)) + s.substr(hit.get_end(2))
					done += 1
				else:
					return "Not found in %s: %s %s. Nothing of this file is saved" % [file, part, key]
		var f := FileAccess.open(file, FileAccess.WRITE)
		if f == null:
			return "Cannot write " + file
		f.store_string(s)
	changed.clear()
	return "%d values saved" % done


func _look_page(sheet: VBoxContainer) -> void:
	for k: Array in [
		[["highland", "red"], ["highland", "red"][land], func(o: String) -> void: land = 0 if o == "highland" else 1],
		[[main.look, main.look_red][land].keys(), section, func(o: String) -> void: section = o]
	]:
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 16)
		flow.add_theme_constant_override("v_separation", 0)
		for o: String in k[0]:
			var b: Button = main.menu.choice(o, 18)
			if o == k[1]:
				b.add_theme_color_override("font_color", dev.GOLD)
			b.pressed.connect(
				func() -> void:
					k[2].call(o)
					dev.show_page("Look")
			)
			flow.add_child(b)
		sheet.add_child(flow)
	var l: Dictionary = [main.look, main.look_red][land]
	if not l.has(section):
		section = l.keys()[0]
	var values: Variant = l[section]
	if not values is Dictionary:
		return
	for key: String in values:
		var v: Variant = values[key]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var n: Label = dev.text(key, 20)
		n.custom_minimum_size.x = 170
		row.add_child(n)
		if v is String and Color.html_is_valid(v):
			var c := ColorPickerButton.new()
			c.custom_minimum_size = Vector2(110, 30)
			c.color = Color(v)
			c.edit_alpha = false
			c.focus_mode = Control.FOCUS_NONE
			c.color_changed.connect(func(x: Color) -> void: put_look(land, section, key, "#" + x.to_html(false)))
			row.add_child(c)
		elif v is float:
			var top := maxf(absf(v) * 3.0, 1.0)
			var s: HSlider = dev.slider(-top if v < 0.0 else 0.0, top)
			s.value = v
			var t: Label = dev.text(String.num(v, 4), 18)
			s.value_changed.connect(
				func(x: float) -> void:
					t.text = String.num(x, 3)
					put_look(land, section, key, x)
			)
			row.add_child(s)
			row.add_child(t)
		else:
			row.add_child(dev.text(str(v), 16, Color(dev.INK, 0.5)))
		sheet.add_child(row)


# ---- Sound: every file by itself, and how loud the parts of the mix are
func _sound() -> void:
	dev.pick("Sound", "play", "a sound by itself, as its file is", _files("res://sound"), play_sound, true)
	dev.act("Sound", "silence", "ends it", func() -> void: speaker.stop(), true)


func _files(from: String, under := "") -> Array:
	var out := []
	for d in DirAccess.get_directories_at(from.path_join(under)):
		out += _files(from, under.path_join(d))
	for f in DirAccess.get_files_at(from.path_join(under)):
		if f.get_extension() in ["wav", "ogg", "mp3"]:
			out.append(under.path_join(f))
	return out


func play_sound(n: String) -> String:
	var file := "res://sound".path_join(n)
	if not FileAccess.file_exists(file):
		return "No sound: " + n
	match n.get_extension():
		"wav":
			speaker.stream = AudioStreamWAV.load_from_file(file)
		"ogg":
			speaker.stream = AudioStreamOggVorbis.load_from_file(file)
		"mp3":
			speaker.stream = AudioStreamMP3.load_from_file(file)
	speaker.play()
	return "%s   %.2f s" % [n, speaker.stream.get_length()]


func _sound_page(sheet: VBoxContainer) -> void:
	for i in AudioServer.bus_count:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var n: Label = dev.text(AudioServer.get_bus_name(i), 20)
		n.custom_minimum_size.x = 170
		row.add_child(n)
		var s: HSlider = dev.slider(-60.0, 12.0, 190.0)
		s.value = AudioServer.get_bus_volume_db(i)
		s.value_changed.connect(func(x: float) -> void: AudioServer.set_bus_volume_db(i, x))
		row.add_child(s)
		var t: Label = dev.text("", 18, Color(dev.INK, 0.8))
		row.add_child(t)
		dev.watching.append(
			func() -> void:
				t.text = (
					"%.0f dB, peak %.0f" % [AudioServer.get_bus_volume_db(i), maxf(AudioServer.get_bus_peak_volume_left_db(i, 0), -99.0)]
				)
		)
		sheet.add_child(row)


# ---- Measure: what a frame costs, and what each part of the world costs: switch it off
func _measure() -> void:
	dev.pick(
		"Measure",
		"graphics",
		"the setting of the menu, not kept",
		["low", "medium", "high"],
		func(l: String) -> String: return _quality(l),
		true
	)
	dev.pick("Measure", "draw", "how the picture is drawn", ["normal", "plain", "light", "overdraw"], _draw_as, true)
	for q: Array in [
		["meadow", "the grass"],
		["things", "trees, bushes, stones"],
		["village", "the ruins"],
		["flora", "plants of the red land"],
		["storm", "bolts and rain of the red land"],
		["friends", "other players"]
	]:
		dev.toggle(
			"Measure",
			"show " + q[0],
			q[1],
			func() -> bool: return main.get(q[0]) != null and main.get(q[0]).visible,
			func(on: bool) -> void: main.get(q[0]).visible = on,
			true
		)
	dev.toggle(
		"Measure",
		"shadows",
		"of the sun and the moon",
		func() -> bool: return main.sun.shadow_enabled,
		func(on: bool) -> void: main.sun.shadow_enabled = on,
		true
	)
	dev.toggle(
		"Measure",
		"vsync",
		"off: as fast as it can",
		func() -> bool: return DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED,
		func(on: bool) -> void: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED),
		true
	)
	dev.act("Measure", "numbers", "what a frame costs now", numbers, true)


func _quality(l: String) -> String:
	if not l in ["low", "medium", "high"]:
		return "low, medium or high"
	main.quality(l)
	return l


func _draw_as(n: String) -> String:
	var all := {
		"normal": Viewport.DEBUG_DRAW_DISABLED,
		"plain": Viewport.DEBUG_DRAW_UNSHADED,
		"light": Viewport.DEBUG_DRAW_LIGHTING,
		"overdraw": Viewport.DEBUG_DRAW_OVERDRAW
	}
	if not all.has(n):
		return "One of: " + ", ".join(all.keys())
	get_viewport().debug_draw = all[n]
	return n


func numbers() -> String:
	var id := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	var sorted := times.duplicate()
	sorted.sort()
	var worst: float = sorted[sorted.size() * 99 / 100] if sorted.size() > 10 else 0.0
	var w: CharacterBody3D = main.walker
	return (
		"%d FPS, 1 of 100 frames longer than %.1f ms\ncard %.2f ms, processor %.2f ms, of it scripts %.2f, physics %.2f\n%d draw calls, %.2f million triangles, %.0f MB on the card, %d nodes\nday %s, storm %.1f s, red %.0f %%, %s\nplace %s"
		% [
			Engine.get_frames_per_second(),
			worst,
			RenderingServer.viewport_get_measured_render_time_gpu(id),
			RenderingServer.viewport_get_measured_render_time_cpu(id),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			main.day.clock(),
			main.words.wake.since(),
			main.share * 100.0,
			"alone" if main.net.state == "alone" else "%s, %d players" % [main.net.state, main.net.players.size()],
			here()
		]
	)


func _measure_page(sheet: VBoxContainer) -> void:
	graph = Control.new()
	graph.custom_minimum_size = Vector2(0, 90)
	graph.draw.connect(_draw_graph)
	sheet.add_child(graph)
	sheet.move_child(graph, 0)
	var t: Label = dev.text("", 18, dev.INK, true)
	sheet.add_child(t)
	sheet.move_child(t, 1)
	dev.watching.append(func() -> void: t.text = numbers())


func _draw_graph() -> void:  # the last frames; the line is 144 FPS
	var size := graph.size
	for i in times.size():
		var x := size.x * i / 300.0
		var y := minf(times[i] / 25.0, 1.0) * size.y
		graph.draw_line(Vector2(x, size.y), Vector2(x, size.y - y), dev.GOLD if times[i] > 13.9 else Color(dev.INK, 0.5), 1.5)
	var goal := size.y * (1.0 - 6.94 / 25.0)
	graph.draw_line(Vector2(0, goal), Vector2(size.x, goal), Color(dev.INK, 0.35), 1.0)


# ---- Log
func _forget() -> void:
	dev.ear.lock.lock()
	dev.ear.all.clear()
	dev.ear.lock.unlock()


func _log_page(sheet: VBoxContainer) -> void:
	var t: Label = dev.text("", 16, dev.INK, true)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = dev.WIDE - 70
	sheet.add_child(t)
	dev.watching.append(
		func() -> void:
			var l: Array = dev.ear.list()
			l.reverse()
			t.text = (
				"\n\n".join(l.slice(0, 40).map(func(e: Array) -> String: return ("%d x  " % e[1] if e[1] > 1 else "") + e[0]))
				if l
				else "No errors and no warnings."
			)
	)


# ---- for the panel
func more(page: String, sheet: VBoxContainer) -> void:
	match page:
		"Go":
			var t: Label = dev.text("", 18, Color(dev.INK, 0.8), true)
			sheet.add_child(t)
			dev.watching.append(func() -> void: t.text = here())
		"Look":
			_look_page(sheet)
		"Sound":
			_sound_page(sheet)
		"Measure":
			_measure_page(sheet)
		"Log":
			_log_page(sheet)


func leave() -> void:
	graph = null
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)


func _process(dt: float) -> void:
	times.append(dt / maxf(Engine.time_scale, 0.001) * 1000.0)
	if times.size() > 300:
		times = times.slice(times.size() - 300)
	if graph:
		graph.queue_redraw()
	if not partner.is_empty():
		_partner(dt)
