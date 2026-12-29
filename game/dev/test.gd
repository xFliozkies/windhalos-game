extends "../ritual/test.gd"


# uv run play.py --devtest DIR: opens the palette of the developer tool with real keys and the mouse, chooses, tunes, runs commands and looks whether they did it. Pictures go to DIR, which must exist
# --part late: what is made only while one plays. --part levels: changes the graphics setting while the game runs. --part passages: is the land behind the crack and the arches there in time (lands.gd)? --part ground: is land and rock always solid where the player comes (firm.gd)? --part places: photographs all places again for the palette (dev/places). --part looks: only pictures of the palette, by day, by night and in the red land
func run(m: Node3D) -> void:
	main = m
	dir = main.args.devtest
	main.walker.begin()
	main.net.state = "alone"
	main.play(1)
	await wait(0.5)
	var d: CanvasLayer = main.dev
	match main.args.get("part", ""):
		"places":
			await places(d)
		"looks":
			await looks(d)
		"run":
			await load("res://dev/run.gd").new().run(main)
		"ground":
			await load("res://dev/ground.gd").new().run(main)
		"passages":
			await load("res://dev/passages.gd").new().run(main)
		"levels":
			await load("res://dev/levels.gd").new().run(main)
		"late":
			await load("res://dev/late.gd").new().run(main)
		"hide":
			await load("res://dev/hide.gd").new().run(main)
		"cost":
			await load("res://dev/cost.gd").new().run(main)
		_:
			await palette(d)
			await commands(d)
	main.get_tree().quit()


func places(d: CanvasLayer) -> void:
	d.run("hour 9.5")
	d.run("hold the sun on")
	d.run("hide all on")
	var names: Array = d.Parts.PLACES.keys()
	if main.args.has("all"):
		names = main.VIEWS.keys()
	for n: String in names:
		d.run("go " + n)
		await wait(1.2)
		await RenderingServer.frame_post_draw
		var i: Image = main.get_viewport().get_texture().get_image()
		var wide := i.get_height() * 16 / 9
		i = i.get_region(Rect2i((i.get_width() - wide) / 2, 0, wide, i.get_height()))
		i.resize(512, 288, Image.INTERPOLATE_LANCZOS)
		i.save_jpg(dir.path_join(n + ".jpg"), 0.86)
	print("DEV pass  %d places" % names.size())


func tap(k: Key) -> void:
	press(k, true)
	press(k, false)
	await wait(0.05)


func looks(d: CanvasLayer) -> void:
	for l: Array in [
		["day", "start", 9.0], ["noon", "start", 13.0], ["dusk", "pond", 18.0], ["night", "start", 23.0], ["red", "red_plain", 15.0]
	]:
		d.run("go " + l[1])
		d.run("hour %f" % l[2])
		await wait(1.0)
		for t: Array in [["", 0], ["tp ", 4], ["give ", 1], ["time", 0]]:
			if l[0] != "day" and t[0] != "":
				continue
			d.show_palette(t[0])
			d.palette.step(t[1])
			await wait(0.5)
			await shot("%s-%s" % [l[0], t[0].strip_edges() if t[0] else "first"])
			d.close()
		if l[0] == "red":
			d.show_palette("look ")
			await wait(0.4)
			await shot("red-look")
			d.close()
			d.show_palette("look red air far")
			d.palette.enter()
			await wait(0.3)
			await shot("red-color")
			d.close()
	d.run("hour 17.4")
	d.show_palette("hour")
	d.palette.enter()
	await wait(0.4)
	await shot("dial-hour")
	d.close()
	press(KEY_TAB, true)
	await wait(0.5)
	await shot("players")  # the same plate: both must go together
	press(KEY_TAB, false)
	d.run("fps on")
	d.say("tak mor: turn the mouse wheel")
	await wait(1.2)
	await shot("corner")


func palette(d: CanvasLayer) -> void:
	var p: Control = d.palette
	await tap(KEY_F1)
	await wait(0.3)
	ok("F1 opens the palette, nobody walks meanwhile", p.visible and main.menu.typing)
	ok(
		"six things first: %s" % [p.items.slice(0, 7).map(func(i: Dictionary) -> String: return i.get("line", "|"))],
		p.items[6].has("heading")
	)
	await tap(KEY_F1)
	await wait(0.2)
	ok("F1 closes it", not d.is_open() and not main.menu.typing)
	for t: Array in [
		["teleport", "tp"],
		["time", "hour"],
		["noclip", "fly"],
		["perfor", "fps"],
		["enemy", "partner"],
		["slow", "speed"],
		["skill", "give"],
		["screensh", "picture"],
		["summon", "dragon"],
		["dragon la", "dragon lands"],
		["dragon kn", "dragon knows me"],
		["hour 21", "hour 21"],
		["give tak m", "give tak mor"],
		["go villa", "tp red_village"],
		["tp villa", "tp red_village"],
		["kick", "kick"],
		["give hammer", "give hammer stone"]
	]:
		var o: Array = d.offers(t[0])
		ok("%s finds %s" % [t[0], o[0].line if o else "nothing"], not o.is_empty() and o[0].line == t[1])
	ok("nonsense finds nothing", d.offers("xqzzy").is_empty())
	for n: String in d.Parts.PLACES:
		if d.palette.picture("res://dev/places/%s.jpg" % n) == null:
			ok("a photograph of " + n, false)
	for n: String in d.commands:
		if not p.ICONS.has(d.commands[n].icon):
			ok("a drawing for " + n, false)
	# with the mouse
	d.show_palette()
	await wait(0.4)
	var was: bool = d.parts.flies
	var n := 0
	while p.items[n].get("line", "") != "fly":
		n += 1
	hand(p.list, p.rects[n].get_center())
	await wait(0.2)
	ok("a click switches flying, and the palette stays", d.parts.flies != was and p.visible)
	hand(p.list, p.rects[n].get_center())
	await wait(0.2)
	hand(p.list, p.rects[0].get_center())
	await wait(0.3)
	d.run("go pond")
	ok("a click on places shows their pictures", p.cards and p.inside == "tp")
	hand(p.list, p.rects[d.Parts.PLACES.keys().find("start")].get_center())
	await wait(0.3)
	ok(
		"a click on one goes there, and one plays on",
		not d.is_open() and Vector2(main.walker.position.x, main.walker.position.z).length() < 1.0
	)
	# the slim line
	d.run("hour 9")
	d.show_palette("time")
	await key(KEY_ENTER)
	await wait(0.2)
	ok("the hour opens the slim line and the palette is gone", d.dial.visible and not p.visible)
	for i in 20:
		await key(KEY_RIGHT)
	var h: float = main.day.hour()
	ok("arrows move the sun: %.2f" % h, h > 10.5)
	await key(KEY_ESCAPE)
	await wait(0.2)
	ok("Esc brings back what it was: %.2f" % main.day.hour(), absf(main.day.hour() - 9.0) < 0.2 and not d.is_open() and not main.menu.open)
	d.tune(d.item("hour").dial)
	await wait(0.1)
	var r: Rect2 = d.dial.line(0)
	hand(d.dial, r.position + Vector2(r.size.x * 0.5, 6))
	await key(KEY_ENTER)
	await wait(0.1)
	ok("the mouse sets it, Enter keeps it: %.2f" % main.day.hour(), absf(main.day.hour() - 12.0) < 0.2 and not d.is_open())
	# a color
	d.show_palette("look highland sky low")
	await key(KEY_ENTER)
	await wait(0.1)
	var c: String = main.look.sky.low
	for i in 10:
		await key(KEY_RIGHT)
	ok("a color changes: %s to %s" % [c, main.look.sky.low], d.dial.visible and main.look.sky.low != c)
	await key(KEY_ENTER)
	ok("then saving stands first", d.offers("look ")[0].line == "save look")
	d.run("undo look")
	ok("undo: " + main.look.sky.low, main.look.sky.low == c)


func hand(on: Control, p: Vector2) -> void:  # a real click of the mouse
	var at: Vector2 = on.get_global_transform_with_canvas() * p * main.get_window().content_scale_factor  # also in a window that is not 1080 high
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	Input.parse_input_event(m)
	for down_: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down_
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)


func ok(what: String, good: bool) -> void:
	print("DEV %s  %s" % ["pass" if good else "FAIL", what])


func commands(d: CanvasLayer) -> void:
	var w: CharacterBody3D = main.walker
	ok("an unknown word says so: " + d.run("hourr 3"), d.run("hourr 3").begins_with("No command"))
	d.run("go red_plain")
	await wait(0.3)
	ok("go into the red land, share %.2f" % main.share, main.share > 0.9 and main.within(w.position))
	d.run("go 0:4:1.7:0:-8")
	await wait(0.2)
	ok("go x:z", Vector2(w.position.x, w.position.z - 4.0).length() < 0.3)
	d.run("hour 21.5")
	await wait(0.2)
	ok("hour: %.2f" % main.day.hour(), absf(main.day.hour() - 21.5) < 0.1)
	d.run("look red air distance 500")
	await wait(0.1)
	ok(
		"a changed look keeps the hour: %.2f, %.0f" % [main.day.hour(), main.look_red.air.distance],
		absf(main.day.hour() - 21.5) < 0.1 and main.look_red.air.distance == 500.0
	)
	d.run("undo look")
	ok("and back: %.0f" % main.look_red.air.distance, main.look_red.air.distance != 500.0)
	var file: String = d.parts.LOOKS[1]
	var before := FileAccess.get_file_as_string(file)
	d.run("look red air distance 1234")
	var said: String = d.run("save look")
	var after := FileAccess.get_file_as_string(file)
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(before)
	f.close()
	var old := before.split("\n")
	var fresh := after.split("\n")
	var other := 0
	for i in mini(old.size(), fresh.size()):
		other += int(old[i] != fresh[i])
	ok(
		"%s, %d line of the file is different" % [said, other],
		other == 1 and old.size() == fresh.size() and main.read(file).air.distance != 1234.0 and "1234" in after
	)
	d.run("undo look")
	await d.many("shards 3, wind 0.5")
	ok("several commands as from the command line", main.ritual.holds == 3 and main.look.wind.strength == 0.5)
	d.run("wind 1")
	d.run("hour 12")
	d.run("fly on")
	var high: float = w.position.y
	press(KEY_SPACE, true)
	await wait(0.5)
	press(KEY_SPACE, false)
	ok("fly: %.1f m up" % (w.position.y - high), w.position.y - high > 5.0)
	d.run("fly off")
	await wait(2.0)
	ok("and down again", w.is_on_floor() and w.is_physics_processing())
	d.run("go 0:4:1.7:0:-8")
	await slash(d)
	d.run("word tak")
	await wait(0.3)
	ok("tak is ready without seals: %.1f, shards %d" % [main.words.state(), main.ritual.holds], main.words.state() == 3.0)
	d.run("word rin rag")
	await wait(0.3)
	ok("rin rag as well: %.2f" % main.words.wake.y, absf(main.words.wake.y - 3.6) < 0.01)
	d.run("partner stands")
	await wait(0.5)
	var at: Vector3 = d.parts.partner.at
	d.run("storm")
	await wait(0.4)
	ok("the lightning is theirs at once", main.words.wake.wields() and main.words.wake.y >= 16.0)
	main.words.wake.land(0, at + Vector3(1, 0, 0), main.words.wake.since() + 1.0)
	await wait(1.1)
	await shot("partner-hit")
	await wait(1.4)
	ok("the partner is thrown %.1f m" % at.distance_to(d.parts.partner.at), at.distance_to(d.parts.partner.at) > 2.0)
	d.run("calm")
	ok("calm", main.words.wake.began < 0.0 and not main.words.wake.heavy())
	var stood: Vector3 = w.position
	d.run("partner goes")
	d.run("partner tak")
	await wait(4.2)
	ok("tak of the partner pushes this player %.1f m" % stood.distance_to(w.position), stood.distance_to(w.position) > 0.5)
	d.run("partner rin rag")
	await wait(9.2)
	await shot("partner-storm")
	stood = w.position
	await wait(3.5)
	ok("the storm of the partner throws this player %.1f m" % stood.distance_to(w.position), stood.distance_to(w.position) > 2.0)
	d.run("partner goes")
	d.run("calm")
	d.run("go start")
	d.show_palette("dragon ")
	await wait(0.4)
	await shot("dragon")
	d.close()
	ok("the dragon is not there by itself", main.dragon.visits.role == 0 and not main.dragon.visible)
	var says: String = d.run("dragon lands")
	for i in 60:
		if main.dragon.visits.role != 3:
			await wait(0.5)
	ok("dragon lands: %s, %.1f m from me" % [says, main.dragon.walk.place.distance_to(w.position)], main.dragon.visits.role == 3)
	d.run("dragon goes")
	await wait(4.0)
	ok("dragon goes", main.dragon.walk.flies())
	d.run("speed 0.25")
	ok("speed", Engine.time_scale == 0.25)
	d.run("speed 1")
	ok("a sound: " + d.run("play words/omen.wav"), d.parts.speaker.playing)
	ok("store: " + d.run("store hammer stone"), main.hom.inside.get("hammer_stone", 0) == 1)
	ok("an unknown thing says so: " + d.run("store hammmer"), main.hom.inside.size() == 1 and d.wrong)
	ok("five of it: " + d.run("give me hammer_stone 5"), main.hom.inside.get("hammer_stone", 0) == 6)
	d.run("give god shard")
	ok("a God Shard: %d" % main.ritual.holds, main.ritual.holds == 1 and d.parts.skills().all(main.words.known_to_them))
	main.ritual.holds = 0
	d.allowed = false
	await tap(KEY_F1)
	await types(d, "/")
	ok("as players have it, neither F1 nor / opens anything", not d.is_open())
	d.allowed = true
	d.run("tp 12 -8")
	ok("tp x z", Vector2(w.position.x - 12.0, w.position.z + 8.0).length() < 0.3)
	ok("tp nowhere: " + d.run("tp xqzzy"), d.wrong)
	ok("nobody to kick: " + d.run("kick Ilo"), d.wrong)
	ok("a comma in a sentence parts nothing", d.apart("kick Ilo, rude, very").size() == 1 and d.apart("go pond, hour 21").size() == 2)
	main.hom.inside.clear()
	d.close()
	d.run("go -3:4.5")
	await wait(1.0)
	ok("make: " + d.run("make stone axe"), main.craft.on() and main.hom.inside.is_empty())
	await wait(2.6)
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	Input.parse_input_event(button)
	await wait(0.6)
	ok("and the hands begin: %.2f" % main.craft.s, main.craft.s > 0.2)
	button = button.duplicate()
	button.pressed = false
	Input.parse_input_event(button)
	await tap(KEY_W)
	await wait(2.6)
	ok("W stands up, the work waits", not main.craft.on() and main.craft.begun.has("stone_axe"))
	main.net.state = "visiting"
	ok("a guest changes nothing: " + d.run("hour 5"), absf(main.day.hour() - 5.0) > 1.0)
	main.net.state = "alone"
	push_warning("a warning on purpose")
	ok("the log hears warnings", d.ear.list().any(func(e: Array) -> bool: return "on purpose" in e[0]))
	print("DEV numbers\n" + d.run("numbers"))


func types(d: CanvasLayer, t: String) -> void:
	for c in t:
		var e := InputEventKey.new()
		e.unicode = c.unicode_at(0)
		e.keycode = (KEY_SPACE if c == " " else c.to_upper().unicode_at(0)) as Key
		e.pressed = true
		Input.parse_input_event(e)
		await main.get_tree().process_frame
	await wait(0.1)
	print("DEV typed %s, the line says %s" % [t, d.palette.line.text])


func key(k: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await main.get_tree().process_frame


func slash(d: CanvasLayer) -> void:  # "/" with real keys: skills without a God Shard
	var words: Node3D = main.words
	main.ritual.holds = 0
	words.away()
	scroll()
	scroll()
	await wait(0.1)
	ok("without a God Shard the wheel knows two places", words.chosen == "pan")
	await types(d, "/")
	ok("/ opens the same palette", d.is_open() and main.menu.typing)
	await shot("slash-0")
	await types(d, "gi")
	ok("it knows what could come: " + d.palette.items[0].line, d.palette.items[0].line == "give")
	await key(KEY_TAB)
	ok(
		"Tab writes it, and now the skills stand there: %d" % d.palette.items.size(),
		d.palette.line.text == "give " and d.palette.items.size() == d.parts.skills().size() + main.hom.Goods.list.size() + 3
	)
	await shot("slash-1")
	await types(d, "tak m")
	await key(KEY_TAB)
	await key(KEY_ENTER)
	await wait(0.2)
	ok(
		"Enter gives tak mor and one plays on",
		words.given.has("tak mor") and not d.is_open() and not main.menu.typing and main.ritual.holds == 0
	)
	await shot("slash-2")
	scroll(-1)
	scroll(-1)
	await wait(0.1)
	ok("the wheel has it: " + words.chosen, words.chosen == "tak mor" or words.chosen == "mul")
	d.run("/clear")
	words.away()
	await types(d, "/")
	await key(KEY_ESCAPE)
	await wait(0.2)
	ok("Esc closes it, not the game", not d.is_open() and not main.menu.open and not main.menu.typing)
	await types(d, "/")
	await key(KEY_UP)
	ok("arrow up: what was typed before: " + d.palette.line.text, d.palette.line.text.strip_edges() == "give tak mor")
	await key(KEY_ESCAPE)
	await wait(0.2)
	d.run("/give all")
	ok("give all", d.parts.skills().all(words.known_to_them))
	d.run("/clear")
	ok("clear", words.given.is_empty() and words.chosen == "pan")
	main.net.state = "visiting"
	ok("a guest gives themselves nothing: " + d.run("/give all"), words.given.is_empty())
	main.net.state = "alone"
