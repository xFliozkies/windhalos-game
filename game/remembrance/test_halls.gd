extends "res://remembrance/test_base.gd"
# Remembrance under the sand, stages 6 to 8, played with real keys and real physics: hall, echo chamber, trial. Where somebody is set down, the test says so.
# uv run play.py remembrance
# needs the land
# parts: whole hall echo forgives trial sign cross
const PLAYED := {
	"whole": ["from_the_foot_of_the_stair_to_the_true_light"],
	"hall": ["the_paintings_say_nothing", "wrong_ways_with_paintings", "the_door_stands_open_after_loading"],
	"echo": ["the_balcony_shows_the_order", "an_echo_is_left_and_let_go", "saved_in_the_middle", "over_the_rail"],
	"forgives": ["wrong_plates_and_the_bowl", "whoever_leaves_takes_the_echoes_along", "with_little_motion"],
	"trial": ["false_lights", "the_true_one_waits"],
	"sign": ["the_seven_are_the_same", "the_sign_is_asked_for", "nobody_stays_behind_a_shut_door"],
	"cross": ["across_the_hall", "across_the_chamber", "across_the_trial"]
}
const NAMES := ["moon", "star", "sun", "water"]
var hall: Node3D
var echo: Node3D
var trial: Node3D


func open_(file: String, stage := "") -> void:
	await begin(file, stage)
	hall = quest.parts[2]
	echo = quest.parts[3]
	trial = quest.parts[4]


func below(x: float, z: float, y := 0.0) -> Vector3:  # from the middle of the sanctuary
	return main.SANCTUARY + Vector3(x, y + 0.05, z)


func way(path: Array, near := 0.3) -> bool:  # on foot from point to point: [x, z]
	for q: Array in path:
		if not await go(below(q[0], q[1]), near, 14.0):
			print("    stands at %.2v, wanted %s" % [walker.position - main.SANCTUARY, q])
			return false
	return true


func said(key: String) -> bool:
	return tr(key) in texts(quest.hud)


func use(what: String, p: Vector3, text: String) -> bool:  # looks there and presses E
	await until(func() -> bool: return Vector2(walker.velocity.x, walker.velocity.z).length() < 0.05, 2.0)
	await look_at_(p)
	same(what, quest.offered.get("text"), text)
	if quest.offered.get("text") != text:
		print("    from %.2v to %.2v" % [walker.cam.global_position - main.SANCTUARY, p - main.SANCTUARY])
		return false
	await tap(KEY_E)
	return true


# ---- the hall
func picture(slot: int) -> Vector3:
	return below(hall.WIDE - 0.4, hall.PLACES[slot], 1.85)


func before(slot: int) -> bool:  # on foot to a painting, along the aisle
	return await way([[8.2, hall.PLACES[slot]]], 0.35)


func take(slot: int) -> void:
	await before(slot)
	await use("one looks at it", picture(slot), "DO_LOOK")
	await use("and takes it", picture(slot), "DO_TAKE")


func hang_right() -> void:  # exchanges until the story is told
	for i in 4:
		var want: String = quest.State.quest.murals[i]
		if quest.snap.murals[i] == want:
			continue
		await take(quest.snap.murals.find(want))
		await before(i)
		await use("exchanges them", picture(i), "DO_SWAP")
		ok("%s hangs there" % want, await until(func() -> bool: return quest.snap.murals[i] == want))


# ---- the chamber
func plate(n: String) -> Vector3:
	return quest.place("plate_" + n)


func to_plate(n: String) -> bool:
	var p: Vector3 = plate(n) - main.SANCTUARY
	return await way([[p.x, p.z]], 0.25)


func live_on(n: String) -> bool:
	return main.net.me in quest.snap.plates[n].live


func leave_here(n: String) -> void:
	ok("on %s" % n, await to_plate(n) and await until(func() -> bool: return live_on(n)))
	await until(func() -> bool: return quest.offered.get("text") == "DO_LEAVE_ECHO")
	same("one may leave an echo", quest.offered.get("text"), "DO_LEAVE_ECHO")
	await tap(KEY_E)
	ok("it stays", await until(func() -> bool: return quest.snap.plates[n].echo == main.net.me))


func solve_alone() -> void:
	for n: String in NAMES.slice(0, 3):
		await leave_here(n)
	ok("and stands on the fourth", await to_plate("water"))
	ok("all four are held", await until(func() -> bool: return quest.snap.echo_solved, 6.0))


# ---- the trial
func true_slot() -> int:
	return trial.slot_of(quest.snap.get("reflect_mask", 0))


func to_stone(slot: int) -> bool:
	var a: float = trial.angle(slot)
	return await way([[sin(a) * 6.6, -77.0 - cos(a) * 6.6]], 0.35)


func touch(slot: int, text := "DO_TOUCH") -> void:
	await to_stone(slot)
	await use("one touches it", trial.home(slot) + main.SANCTUARY + Vector3.UP * 0.45, text)


# ---- the tests
func test_from_the_foot_of_the_stair_to_the_true_light() -> void:  # set down once, at the foot of the stair
	await open_("whole.json", "hall")
	await stand(quest.place("stair_foot") + Vector3(0, 0.05, 0.6))
	await go(quest.place("stair_foot") + Vector3(0, 0, -4.0))
	same("through the dark door", main.space_at(walker.position), 3)
	ok("through the vestibule into the hall", await way([[0, 2.5], [0, -7.5], [4.2, -8.0], [8.2, -8.0]]))
	ok("the sun door is shut", not hall.doors[0].open)
	await hang_right()
	ok("the hall is open", await until(func() -> bool: return quest.snap.hall_open))
	ok("the archivist comes", await until(func() -> bool: return hall.ghost.visible))
	ok("and the door swings open", await until(func() -> bool: return hall.doors[0].open))
	ok("one reads of it", await until(func() -> bool: return said("SOUND_DOOR")))
	ok("on foot into the chamber", await way([[8.2, -23.0], [4.4, -23.0], [0.2, -26.5], [0.2, -32.0]]))
	ok("up to the balcony", await way([[0, -34.6], [12.6, -34.6], [12.6, -31.0], [2.0, -31.2]]))
	ok("one stands up there (%.1f m)" % walker.position.y, walker.position.y > 2.4)
	ok("it shows the order", await until(func() -> bool: return echo.showing > 0.0))
	ok("down on the other side", await way([[-6.0, -31.0], [-12.6, -31.0], [-12.6, -34.6], [-6.5, -36.8]]))
	await solve_alone()
	ok("the door is open", await until(func() -> bool: return echo.doors[0].open))
	ok("on foot into the trial", await way([[0, -52.0], [0.2, -56.5], [0.2, -66.0]]))
	ok("something whispers", await until(func() -> bool: return said("WHISPER_LIGHT")))
	ok("the water answers under one", await until(func() -> bool: return true_slot() >= 0))
	await way([[0, -75.0]])
	await touch((true_slot() + 2) % 7)
	ok("only sand", await until(func() -> bool: return said("SAY_FALSE_SHARD")))
	await touch(true_slot())
	ok("this one is real", await until(func() -> bool: return quest.snap.stage == "guardian"))
	ok(
		"and all the way back into the desert",
		await way([[0, -70.0], [0, -60.0], [0.2, -54.0], [0, -44.0], [0.2, -27.0], [0, -10.0], [0, 2.0], [0, 9.0]])
	)
	same("outside", main.space_at(walker.position), 2)


func test_the_paintings_say_nothing() -> void:  # set down in the hall
	await open_("hall.json", "hall")
	await stand(below(0, -7.0))
	await way([[4.2, -8.0]])
	var was: Array = quest.snap.murals.duplicate()
	var told := []
	for i in 4:
		await before(i)
		await use("one looks", picture(i), "DO_LOOK")
		ok("a page about what is painted", said("MURAL_" + was[i].to_upper()))
		var words := texts(quest.hud).to_lower()
		for sign_: String in ["wrong", "right place", "first", "last", "second", "third"]:
			if sign_ in words:
				told.append(sign_)
		await use("takes it", picture(i), "DO_TAKE")
		same("it is in the hand", hall.taken, was[i])
		await use("and puts it back", picture(i), "DO_PUT_BACK")
	same("no page says what is wrong", told, [])
	same("nothing has changed", quest.snap.murals, was)
	ok("the door is shut: nobody gets through", not await go(below(0, -29.5), 0.3, 6.0))


func test_wrong_ways_with_paintings() -> void:
	await way([[0.0, -20.5], [4.4, -23.0], [8.2, -23.0]])
	var want: Array = quest.State.quest.murals
	var was: Array = quest.snap.murals.duplicate()
	# they hang by chance, and one order in 23 is solved by exchanging the last two: then another one is taken
	var other := 1 if was[0] == want[0] and was[1] == want[1] else 2
	await take(3)
	await before(other)
	await use("exchanges two", picture(other), "DO_SWAP")
	ok(
		"they hang the other way round",
		await until(func() -> bool: return quest.snap.murals[other] == was[3] and quest.snap.murals[3] == was[other])
	)
	ok("they slide to their places", await until(func() -> bool: return absf(hall.boards[was[3]].z - hall.PLACES[other]) < 0.06))
	await use("the other one", picture(other), "DO_LOOK")
	await tap(KEY_E)
	await before(3)
	await use("and back", picture(3), "DO_SWAP")
	ok("as before", await until(func() -> bool: return quest.snap.murals == was))
	await take(3)
	await way([[4.4, -23.0], [0, -15.0], [0, 1.0]])
	same("whoever goes away with it has nothing in the hand", hall.taken, "")
	await way([[0, -7.5], [4.2, -8.0], [8.2, -8.0]])
	if quest.snap.murals[0] != want[0]:
		await take(quest.snap.murals.find(want[0]))
		await before(0)
		await use("the first", picture(0), "DO_SWAP")
		await until(func() -> bool: return quest.snap.murals[0] == want[0])
	was = quest.snap.murals.duplicate()
	quest.bridge.store.finish()
	await open_("hall.json")
	same("saved and loaded in the middle", quest.snap.murals, was)
	ok("each hangs where it hung", range(4).all(func(i: int) -> bool: return is_equal_approx(hall.boards[was[i]].z, hall.PLACES[i])))
	main.menu.kept.calm = true
	await stand(below(8.2, -8.0))
	await hang_right()
	ok("with little motion the door is simply open", await until(func() -> bool: return hall.doors[0].open))
	main.menu.kept.calm = false
	ok("the scene ends", await until(func() -> bool: return hall.scene < 0.0))


func test_the_door_stands_open_after_loading() -> void:
	var known: Dictionary = main.read("res://materials/materials.json").materials
	var made: Dictionary = quest.State.quest.script_made
	ok(
		"what only the script builds says what it is made of",
		made.values().all(func(m: Dictionary) -> bool: return m.made_of.keys().all(func(k: String) -> bool: return known.has(k)))
	)
	await open_("hall.json")
	same("the stage", quest.snap.stage, "echo")
	ok("no scene", hall.scene < 0.0 and hall.doors[0].open)
	await stand(below(0, -20.0))
	ok("one walks through", await way([[0.2, -26.5], [0.2, -32.0]]))


func test_the_balcony_shows_the_order() -> void:  # set down before the door of the chamber
	await open_("echo.json", "echo")
	await stand(below(0.2, -26.0))
	await way([[0.2, -32.0], [0, -34.6]])
	ok("below nothing is shown", echo.showing < 0.0)
	await way([[12.6, -34.6], [12.6, -31.0]])
	var heard := []
	var note := func(line: String) -> void: heard.append(line)
	quest.audio.sounded.connect(note)
	await way([[2.0, -31.2]])
	var seen := []
	await until(
		func() -> bool:
			for n: String in NAMES:
				if echo.plates[n].sign and echo.plates[n].sign.visible and not n in seen:
					seen.append(n)
			return seen.size() == 4 and echo.showing < 0.0,
		15.0
	)
	same("one sign after the other", seen, NAMES)
	same(
		"each with its note, also in writing",
		heard.filter(func(l: String) -> bool: return "NOTE" in l),
		NAMES.map(func(n: String) -> String: return "SOUND_NOTE_" + n.to_upper())
	)
	await frames(30)
	ok("not again by itself", echo.showing < 0.0)
	await way([[-2.6, -31.4]])
	await use("the bell shows it again", below(-2.9, -32.9, 4.05), "DO_SHOW_AGAIN")
	ok("from the beginning", await until(func() -> bool: return echo.showing > 0.0))
	quest.audio.sounded.disconnect(note)


func test_an_echo_is_left_and_let_go() -> void:
	await way([[-6.0, -31.0], [-12.6, -31.0], [-12.6, -34.6], [-6.5, -36.8]])
	await leave_here("moon")
	ok("one is told how it works", await until(func() -> bool: return said("REHEARSE_1")))
	ok("one sees oneself there", await until(func() -> bool: return echo.plates.moon.body.visible))
	await until(func() -> bool: return quest.offered.get("text") == "DO_DISMISS_ECHO")
	same("the same key lets it go", quest.offered.get("text"), "DO_DISMISS_ECHO")
	await tap(KEY_E)
	ok("it is gone", await until(func() -> bool: return quest.snap.plates.moon.echo == 0))
	await leave_here("moon")
	await way([[0, -41.0]])
	ok("the plate stays down behind one", quest.snap.plates.moon.echo == main.net.me and not live_on("moon") and echo.plates.moon.held)
	await way([[0.5, -40.0]])
	same("beside a plate nothing is offered", quest.offered, {})


func test_saved_in_the_middle() -> void:
	await leave_here("star")
	quest.bridge.store.finish()
	await open_("echo.json")
	same("what was right remains", quest.snap.echo_step, 2)
	same("the echoes do not", NAMES.map(func(n: String) -> int: return quest.snap.plates[n].echo), [0, 0, 0, 0])
	await stand(below(0, -41.0))
	await solve_alone()
	ok("the way on is open", await until(func() -> bool: return echo.doors[0].open))
	await open_("echo.json")
	ok("and after loading too", echo.doors[0].open and quest.snap.stage == "trial")


func test_wrong_plates_and_the_bowl() -> void:  # set down in the chamber
	await open_("forgives.json", "echo")
	await stand(below(0, -36.5))
	await way([[0, -41.0], [0, -45.0]])
	await to_plate("water")
	ok("a wrong plate says so", await until(func() -> bool: return said("SAY_WRONG_PLATE")))
	ok("with a muffled note", said("SOUND_NOTE_WRONG"))
	same("nothing is lost", quest.snap.echo_step, 0)
	await way([[0, -45.0]])
	await leave_here("moon")
	await leave_here("sun")
	same("an echo may stand on a wrong one", quest.snap.echo_step, 1)
	await leave_here("star")
	same("what was right counts", quest.snap.echo_step, 2)
	ok("to the fourth", await to_plate("water") and await until(func() -> bool: return live_on("water")))
	await until(func() -> bool: return quest.offered.get("text") == "DO_LEAVE_ECHO")
	await tap(KEY_E)
	ok("three are as many as one can hold", await until(func() -> bool: return said("SAY_NO_MORE_ECHOES")))
	await frames(90)
	same("all held in a wrong order opens nothing", quest.snap.echo_solved, false)
	await way([[0, -44.0], [-1.0, -36.0], [-6.7, -35.9]])
	await use("the bowl", quest.place("echo_reset") + Vector3.UP * 1.1, "DO_RESET")
	ok(
		"stills everything",
		await until(
			func() -> bool: return quest.snap.echo_step == 0 and NAMES.all(func(n: String) -> bool: return quest.snap.plates[n].echo == 0)
		)
	)
	await tap(KEY_E)
	await frames(10)
	same("twice does no harm", quest.snap.stage, "echo")


func test_whoever_leaves_takes_the_echoes_along() -> void:
	await way([[-6.5, -36.8]])
	await leave_here("moon")
	ok("back into the hall", await way([[0, -36.0], [0.2, -30.0], [0.2, -25.0]]))
	ok("the echo is gone", await until(func() -> bool: return quest.snap.plates.moon.echo == 0))
	same("what was right remains", quest.snap.echo_step, 1)
	ok("and in again", await way([[0.2, -30.0], [0, -35.0], [0, -41.0]]))


func test_with_little_motion() -> void:
	main.menu.kept.calm = true
	echo.begin_show()
	var moved := []
	await until(
		func() -> bool:
			for c: Node3D in echo.chimes:
				if absf(c.get_node("Bell_1").rotation.x) > 0.001:
					moved.append(1)
			for n: String in NAMES:
				if echo.plates[n].sign.visible and not is_equal_approx(echo.plates[n].sign.scale.x, 1.0):
					moved.append(2)
			return echo.showing < 0.0,
		15.0
	)
	same("nothing swings and nothing grows", moved, [])
	same("the water stands", echo.water.get_shader_parameter("still"), 1.0)
	await solve_alone()
	main.menu.kept.calm = false


func test_false_lights() -> void:  # set down at the door of the trial
	await open_("trial.json", "trial")
	await stand(below(0, -64.0))
	ok("a whisper, also in writing", await until(func() -> bool: return said("WHISPER_LIGHT")) and quest.kept.has("VOICE_WHISPER"))
	await until(func() -> bool: return true_slot() >= 0)
	await way([[1.0, -64.0]])
	await use("the stone says it again", below(2.0, -65.0, 1.0), "DO_LISTEN")
	await way([[0, -75.0]])
	var it := true_slot()
	var first := (it + 1) % 7
	await touch(first)
	ok("it falls to sand", await until(func() -> bool: return not trial.stones[first].node.visible and trial.stones[first].sand.visible))
	ok("a memory of two children", await until(func() -> bool: return trial.children[0].visible))
	ok("it says so", await until(func() -> bool: return said("SAY_FALSE_SHARD")))
	same("meanwhile there is nothing to touch", quest.offered, {})
	ok("it comes back", await until(func() -> bool: return trial.stones[first].node.visible, 12.0))
	ok("the children are gone", await until(func() -> bool: return not trial.children[0].visible))
	for slot in 7:
		if slot != it:
			await touch(slot)
	same("all the false ones open nothing", [quest.snap.stage, true_slot()], ["trial", it])
	quest.bridge.store.finish()
	await open_("trial.json")
	await stand(below(0, -75.0))
	await until(func() -> bool: return true_slot() >= 0)
	same("saved and loaded: it is the same one", true_slot(), it)


func test_the_true_one_waits() -> void:
	var it := true_slot()
	await touch(it)
	ok("found", await until(func() -> bool: return quest.snap.stage == "guardian"))
	ok(
		"the others fade",
		await until(func() -> bool: return trial.stones.all(func(s: Dictionary) -> bool: return s.slot == it or not s.node.visible))
	)
	ok(
		"it goes before the rings",
		await until(func() -> bool: return trial.stones[it].node.position.distance_to(trial.REST_AT) < 0.2, 12.0)
	)
	ok("and is not touched again", not trial.waits() and not trial.mirage.visible)
	await open_("trial.json")
	await stand(below(0, -70.0))
	await frames(20)
	var left: Array = trial.stones.filter(func(s: Dictionary) -> bool: return s.node.visible)
	ok("after loading one stands there and nothing else", left.size() == 1 and left[0].node.position.distance_to(trial.REST_AT) < 0.2)


func test_the_seven_are_the_same() -> void:
	await open_("sign.json", "trial")
	await stand(below(0, -26.0))
	await frames(10)
	same("outside of the room nobody is told", quest.snap.get("reflect_mask", 0), 0)
	await stand(below(0, -77.0))
	await until(func() -> bool: return true_slot() >= 0)
	await frames(10)
	var it := true_slot()
	var faults := []
	var mesh: Mesh = trial.stones[0].node.get_node("Body").mesh
	for s: Dictionary in trial.stones:
		var n: Node3D = s.node
		var e: MeshInstance3D = n.get_node("Body")
		var turned: float = absf(angle_difference(n.rotation.y, -trial.angle(s.slot)))
		var far := Vector2(n.position.x, n.position.z + 77.0).length()
		var glow: Variant = e.get_instance_shader_parameter(&"woken")
		if (
			e.mesh != mesh
			or turned > 0.001
			or absf(far - 9.0) > 0.02
			or not is_equal_approx(n.scale.x, trial.STONE)
			or glow != null
			or n.find_children("*", "Light3D", true, false).size()
		):
			faults.append(s.slot)
		if not is_equal_approx(n.position.y, trial.stones[0].node.position.y):
			faults.append(s.slot)
	same("one mesh, one size, one height, one distance, one light", faults, [])
	var offers := {}
	for slot in 7:
		await to_stone(slot)
		await look_at_(trial.home(slot) + main.SANCTUARY + Vector3.UP * 0.45)
		offers[texts(quest.hud).split("\n")[1] if false else quest.offered.get("text")] = true
	same("one prompt", offers.keys(), ["DO_TOUCH"])
	ok("only the water knows", trial.mirage.visible and trial.mirage.position.distance_to(trial.home(it)) < 0.1)
	var names := {}
	for s: Dictionary in trial.stones:
		names[str(s.node.name).rstrip("0123456789@").lstrip("@")] = true
	ok("no name gives it away", names.size() == 1 or not str(trial.stones[it].node.name) in ["True", "Real"])


func test_the_sign_is_asked_for() -> void:
	ok("not there by itself", not trial.sign_.visible)
	await tap(KEY_J)
	var b := func() -> Button:
		for x: Button in quest.journal.right.find_children("*", "Button", true, false):
			if x.text in [tr("SIGN_OFF"), tr("SIGN_ON")]:
				return x
		return null
	ok("the journal has it, switched off", b.call() != null and b.call().text == tr("SIGN_OFF"))
	b.call().pressed.emit()
	await frames(2)
	ok("switched on", b.call().text == tr("SIGN_ON"))
	await tap(KEY_J)
	ok("now a sign lies on the water", await until(func() -> bool: return trial.sign_.visible))
	ok("where the answer is", trial.sign_.position.distance_to(trial.spot("shard_%d" % true_slot())) < 0.2)
	ok("and one hears and reads of it", await until(func() -> bool: return said("SOUND_ANSWER"), 10.0))
	main.menu.kept.erase("sign")
	await frames(3)
	ok("and off again", not trial.sign_.visible)


func test_over_the_rail() -> void:  # asked by the QA of 2026-12-27: whoever jumps off the balcony, or tries to, is not stuck and not hurt
	await open_("rail.json", "echo")
	var down := 0
	for x: float in [-7.0, -2.0, 3.0, 8.0]:
		await stand(below(x, -31.0, 2.65))
		press(KEY_SPACE, true)
		await go(below(x, -39.0), 0.5, 5.0)
		press(KEY_SPACE, false)
		await frames(30)
		var p: Vector3 = walker.position - main.SANCTUARY
		print("    from x %.0f to %.2v" % [x, p])
		down += 1 if p.y < 1.0 else 0
		ok("stands on something", walker.is_on_floor() and p.y > -0.7 and p.y < 2.8)
		if p.y > 1.0:
			ok("still up there, and down by the stair", await way([[8.0 if x > 0.0 else 2.0, -31.2], [12.6, -31.0], [12.6, -34.6]]))
		ok("and walks on", await go(below(0.0, -35.0), 0.6, 12.0))
	print("    %d of 4 came over it" % down)


func test_nobody_stays_behind_a_shut_door() -> void:
	quest.leave_run()
	await until(func() -> bool: return quest.snap.id == "")
	ok("whoever leaves the journey stands outside", await until(func() -> bool: return main.space_at(walker.position) == 2))
	await open_("shut.json", "hall")
	await stand(below(0, -44.0))
	quest.bridge.was = ""
	ok("also whoever has not yet opened the door", await until(func() -> bool: return main.space_at(walker.position) == 2))


# ---- across each room, in many directions. Set down at each beginning
func across(a: Vector2, b: Vector2) -> bool:  # like a player who only pushes on and steps aside when it goes no further
	await stand(below(a.x, a.y))
	var end := Engine.get_physics_frames() + 120 * 40
	var last := walker.position
	var side := 1.0
	press(KEY_W, true)
	var there := false
	var n := 0
	var aside := 0
	while not there and Engine.get_physics_frames() < end:
		var d := Vector2(b.x - walker.position.x, b.y + main.SANCTUARY.z - walker.position.z)
		there = d.length() < 0.8
		n += 1
		if n % 30 == 0:
			if walker.position.distance_to(last) < 0.35 and aside <= 0:
				aside = 70
				side = -side if n % 120 == 0 else side
			last = walker.position
		aside -= 1
		walker.turn = atan2(-d.x, -d.y) + (side * 1.75 if aside > 0 else 0.0)
		await physics_frame
	press(KEY_W, false)
	if not there:
		print("    from %.1v to %.1v: stuck at %.2v" % [a, b, walker.position - main.SANCTUARY])
	return there


func many(points: Array) -> void:
	var faults := 0
	var n := 0
	for i in points.size():
		for k in points.size():
			if i != k and (i + k) % 2 == 1:
				n += 1
				faults += 0 if await across(points[i], points[k]) else 1
	same("%d ways across, nobody gets stuck" % n, faults, 0)


func test_across_the_hall() -> void:
	await open_("cross.json", "guardian")
	await many(
		[
			Vector2(8.6, -6.0),
			Vector2(-7.7, -26.5),
			Vector2(0, -6.5),
			Vector2(8.6, -26.5),
			Vector2(-7.7, -15.0),
			Vector2(8.6, -15.0),
			Vector2(0, -26.0)
		]
	)


func test_across_the_chamber() -> void:
	await many(
		[
			Vector2(0, -34.2),
			Vector2(12.8, -56.8),
			Vector2(-12.8, -34.5),
			Vector2(-12.8, -56.8),
			Vector2(12.8, -34.5),
			Vector2(0, -56.8),
			Vector2(0, -44)
		]
	)


func test_across_the_trial() -> void:
	await many(
		[
			Vector2(0, -64),
			Vector2(14.8, -90.8),
			Vector2(-14.8, -63.5),
			Vector2(-14.8, -90.8),
			Vector2(14.8, -63.5),
			Vector2(0, -88.6),
			Vector2(0, -80)
		]
	)
