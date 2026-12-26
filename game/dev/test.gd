extends "../ritual/test.gd"


# uv run play.py --devtest DIR: opens every page of the developer tool with a real key, runs commands and looks whether they did it. Pictures go to DIR, which must exist
func run(m: Node3D) -> void:
	main = m
	dir = main.args.devtest
	main.walker.begin()
	main.net.state = "alone"
	main.play(1)
	await wait(0.5)
	var d: CanvasLayer = main.dev
	press(KEY_F1, true)
	press(KEY_F1, false)
	await wait(0.3)
	ok("F1 opens it", d.open and d.box.visible)
	for p: String in d.PAGES:
		d.show_page(p)
		await wait(0.5)
		await shot("page-" + p)
	await commands(d)
	press(KEY_F1, true)
	press(KEY_F1, false)
	await wait(0.2)
	ok("F1 closes it", not d.open and not d.box.visible)
	main.get_tree().quit()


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
	d.run("set red air distance 500")
	await wait(0.1)
	ok(
		"a changed look keeps the hour: %.2f, %.0f" % [main.day.hour(), main.look_red.air.distance],
		absf(main.day.hour() - 21.5) < 0.1 and main.look_red.air.distance == 500.0
	)
	d.run("undo look")
	ok("and back: %.0f" % main.look_red.air.distance, main.look_red.air.distance != 500.0)
	var file: String = d.parts.LOOKS[1]
	var before := FileAccess.get_file_as_string(file)
	d.run("set red air distance 1234")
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
	d.run("speed 0.25")
	ok("speed", Engine.time_scale == 0.25)
	d.run("speed 1")
	ok("a sound: " + d.run("play words/omen.wav"), d.parts.speaker.playing)
	main.net.state = "visiting"
	ok("a guest changes nothing: " + d.run("hour 5"), absf(main.day.hour() - 5.0) > 1.0)
	main.net.state = "alone"
	push_warning("a warning on purpose")
	ok("the log hears warnings", d.ear.list().any(func(e: Array) -> bool: return "on purpose" in e[0]))
	print("DEV numbers\n" + d.run("numbers"))
