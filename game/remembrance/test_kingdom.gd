extends "res://remembrance/test_base.gd"
# The Kingdom Remembered, stage 10, played with real keys and real physics: through the market, over the bridge, along the garden, into the dome, to the children, out by the arch, and in again.
# uv run play.py remembrance
# needs the land
# parts: whole again apart cross edge water
const PLAYED := {
	"whole": ["the_way_through_the_city"],
	"again": ["out_into_the_present_and_in_again"],
	"apart": ["its_day_is_its_own", "it_is_made_of_something", "from_the_oasis_and_back_there", "with_little_motion"],
	"cross": ["across_the_city"],
	"edge": ["nobody_gets_out_at_the_edge"],
	"water": ["through_the_water"]
}
var city: Node3D
var least := 99.0


func chosen(which: String) -> Array:
	var out := []
	for p: String in PLAYED:
		if which in ["", p]:
			out.append_array(PLAYED[p].map(func(n: String) -> String: return "test_" + n))
	return out


func open_(file: String, stage := "") -> void:
	await begin(file, stage)
	city = quest.parts[quest.PARTS.find("kingdom")]


func here() -> Vector3:
	return walker.position - main.SANCTUARY


func inside() -> bool:
	return quest.State.in_room(walker.position, "kingdom")


func still(p: Vector3) -> Vector3:  # a place of the city on its ground
	return main.SANCTUARY + Vector3(p.x, main.ground_at(p.x, p.z + main.SANCTUARY.z) + 0.05, p.z)


func way(path: Array, near := 0.4) -> bool:  # on foot from point to point: [x, z]
	press(KEY_SHIFT, true)
	for q: Array in path:
		if not await go(main.SANCTUARY + Vector3(q[0], 0, q[1]), near, 16.0):
			print("    stands at %.2v, wanted %s" % [here(), q])
			press(KEY_SHIFT, false)
			return false
	press(KEY_SHIFT, false)
	return true


func arrive() -> bool:
	return await until(func() -> bool: return inside() and not walker.rooted)


# ---- the tests
func test_the_way_through_the_city() -> void:
	await open_("whole.json", "kingdom")
	var p: Vector3 = quest.start()
	ok("--quest kingdom begins in the city", quest.State.in_room(p, "kingdom"))
	main.day = load("res://day.gd").new(main)  # play() sets its hour
	main.menu.page = Control.new()  # and closes this
	main.play()
	main.menu.page.free()
	main.day = null
	walker.held = false
	await frames(20)
	ok("looking into the city", absf(angle_difference(walker.turn, -PI / 2.0)) < 0.05)
	ok(
		"one stands on its ground (%.2v)" % here(),
		walker.is_on_floor() and here().distance_to(quest.place("kingdom_entry") - main.SANCTUARY) < 0.6
	)
	ok("down the steps into the market", await way([[136, 0], [143, 0], [152, 0]]))
	ok("on its ground (%.2f m)" % here().y, absf(here().y - quest.place("market").y) < 0.15)
	ok("to the children", await way([[155, 7], [156, 9]]))
	var first: Vector3 = city.children[0].global_position
	ok(
		"two of them, near where quest.json says",
		city.children.size() == 2 and first.distance_to(quest.place("hoop_children")) < 9.0 and city.children[0].visible
	)
	ok("they stop when one comes near, and look at one", await until(func() -> bool: return city.met > 0.5))
	ok("back and over the bridge", await way([[156, 5], [159, 0], [166, 0]]))
	ok("high over the water (%.2f m)" % here().y, here().y > 2.0)
	ok("on into the garden", await way([[173, 0], [176, -5], [176, -10], [178, -17]]))
	ok("along its path to the dome", await way([[187, -19.5], [195, -18.5], [195, -11.5]]))
	ok("up beside it (%.2f m)" % here().y, absf(here().y - quest.place("dome").y) < 0.15)
	ok("round to its door and in", await way([[186, -11.5], [184.6, 0], [189, 0]]))
	ok("one stands under the dome", Vector2(here().x - 195, here().z).length() < 7.0)
	ok("and out of it again to the market", await way([[184.6, 0], [180, 0], [173, 0], [166, 0], [152, 0]]))


func test_out_into_the_present_and_in_again() -> void:
	await open_("again.json", "kingdom")
	await stand(still(Vector3(152, 0, 0)))
	await frames(4)
	ok("up to the arch", await way([[143, 0], [136, 0], [129.4, 0]]))
	var heard := []
	city.left_.connect(func() -> void: heard.append("left"))
	city.entered.connect(func() -> void: heard.append("entered"))
	await look_at_(quest.place("return_arch") + Vector3.UP * 1.5)
	same("the arch says where it leads", quest.offered.get("text"), "DO_RETURN")
	await tap(KEY_F)
	ok(
		"the present: before the gate in the trial",
		await until(func() -> bool: return quest.State.in_room(walker.position, "trial") and not walker.rooted)
	)
	ok("on its floor (%.2v)" % here(), here().distance_to(quest.place("kingdom_gate") - main.SANCTUARY) < 4.0 and absf(here().y) < 0.12)
	ok("the city is not drawn there", not city.shell.visible)
	city.enter()
	ok("in again", await arrive())
	ok("at the entry", walker.position.distance_to(quest.place("kingdom_entry")) < 0.6)
	ok("looking into the city", absf(angle_difference(walker.turn, -PI / 2.0)) < 0.1)
	same("both were told", heard, ["left", "entered"])
	ok("on foot through the light of the arch", await go(quest.place("return_arch") + Vector3(-0.6, 0, 0), 0.3, 6.0) or not inside())
	ok("one is outside too", await until(func() -> bool: return not inside() and not walker.rooted))
	same("the stage is what it was", quest.snap.stage, "kingdom")
	await open_("whole.json")
	city.enter()
	ok("whoever comes back later finds it again", await arrive())


func test_its_day_is_its_own() -> void:
	await open_("apart.json", "kingdom")
	var s: Vector3 = main.SANCTUARY
	same(
		"only the city has a sky",
		[
			main.golden_at(s + Vector3(152, 0, 0)),
			main.golden_at(s + Vector3(0, 0, -80)),
			main.golden_at(main.DESERT),
			main.golden_at(Vector3.ZERO)
		],
		[true, false, false, false]
	)
	same("the rooms below are as level as before", [main.ground_at(0, s.z - 80), main.floor_at(150, s.z)], [0.0, 0.0])
	main.day = load("res://day.gd").new(main)
	main.sun = DirectionalLight3D.new()
	root.add_child(main.sun)
	main.mats.sky = ShaderMaterial.new()
	var got := {}
	for where: String in ["trial", "city"]:
		for hour: float in [90.0, 250.0]:
			main.day.ahead = 0.0
			main.day.fixed = hour
			main.space = 3
			main.golden = where == "city"
			main.sand = 1.0 if main.golden else 0.0
			main.day.tell(0.0)
			got["%s %d" % [where, hour]] = [main.sun.visible, main.sun.light_energy, main.sun.light_color, main.day.angle, main.day.clock()]
	same("no sun in the trial, by day nor by night", [got["trial 90"][0], got["trial 250"][0]], [false, false])
	ok("a warm sun in the city", got["city 90"][0] and got["city 90"][1] > 1.0 and got["city 90"][2].r > got["city 90"][2].b)
	same("the same one at night", got["city 250"].slice(0, 3), got["city 90"].slice(0, 3))
	same("the clock goes on as outside", [got["city 90"][3], got["city 250"][3], got["city 250"][4]], [90.0, 250.0, got["trial 250"][4]])
	main.sun.free()
	main.sun = null
	main.day = null
	main.golden = false
	main.sand = 0.0
	main.space = 0
	main.mats.erase("sky")


func test_it_is_made_of_something() -> void:
	var known: Dictionary = main.read("res://materials/materials.json").materials
	var made: Dictionary = quest.State.quest.script_made
	var faults := []
	for n: String in city.STANDS_IN:
		if not made.has(n) or made[n].made_of.is_empty() or not made[n].made_of.keys().all(func(k: String) -> bool: return known.has(k)):
			faults.append(n)
	same("everything only the script builds has its row", faults, [])
	var words: Dictionary = main.read("res://remembrance/strings_kingdom.json").en
	same("its words have their own names", words.keys().filter(func(k: String) -> bool: return not k.begins_with("KINGDOM_")), [])
	ok("there are some", words.size() > 0)


func test_from_the_oasis_and_back_there() -> void:
	var there: Vector3 = quest.place("oasis") + Vector3(3.0, 0, 14.0)
	there.y = main.ground_at(there.x, there.z) + 0.05
	await stand(there)
	city.enter()
	ok("into the city", await arrive())
	city.back()
	ok("and back beside the oasis", await until(func() -> bool: return main.space_at(walker.position) == 2 and not walker.rooted))
	var bank: Vector3 = quest.place("oasis") + Vector3(-19.5, 0, -4)
	bank.y = main.ground_at(bank.x, bank.z)
	ok("on the bank, before the small stone (%.2f m off)" % walker.position.distance_to(bank), walker.position.distance_to(bank) < 0.5)
	ok("looking at it", absf(angle_difference(walker.turn, -PI / 2.0)) < 0.1)
	same("from there the rules let one in again", quest.State.quest.reach.visit_kingdom, 22)
	ok("the stone is near enough", walker.position.distance_to(quest.place("oasis")) < 22.0)
	city.enter()
	city.enter()
	ok("twice does no harm", await arrive())


func test_with_little_motion() -> void:
	main.menu.kept.calm = true
	await stand(still(Vector3(150, 0, 2)))
	await frames(30)
	var was: Array = city.children.map(func(b: Node3D) -> Vector3: return b.global_position)
	var folk: Array = city.citizens.map(func(c: Dictionary) -> Vector3: return c.body.global_position)
	await frames(60)
	same("the children stand", city.children.map(func(b: Node3D) -> Vector3: return b.global_position), was)
	same("and everybody else", city.citizens.map(func(c: Dictionary) -> Vector3: return c.body.global_position), folk)
	main.menu.kept.calm = false


# ---- across the city in many directions. Set down at each beginning
func across(a: Vector2, b: Vector2) -> bool:  # like a player who only pushes on and steps aside when it goes no further
	await stand(still(Vector3(a.x, 0, a.y)))
	var end := Engine.get_physics_frames() + 120 * 75
	var last := walker.position
	var side := 1.0
	var there := false
	var n := 0
	var aside := 0
	var tries := 0
	press(KEY_W, true)
	press(KEY_SHIFT, true)
	while not there and Engine.get_physics_frames() < end:
		var d := Vector2(b.x - walker.position.x, b.y + main.SANCTUARY.z - walker.position.z)
		there = d.length() < 1.0
		n += 1
		if n % 30 == 0:
			if walker.position.distance_to(last) < 0.5 and aside <= 0:
				tries += 1
				aside = 60 + 45 * (tries % 5)
				side = -side if tries % 3 == 0 else side
			last = walker.position
		aside -= 1
		walker.turn = atan2(-d.x, -d.y) + (side * 1.75 if aside > 0 else 0.0)
		await physics_frame
		least = minf(least, here().y)
	press(KEY_W, false)
	press(KEY_SHIFT, false)
	if not there:
		print("    from %.1v to %.1v: stuck at %.2v" % [a, b, here()])
	return there


func test_across_the_city() -> void:
	await open_("cross.json", "kingdom")
	var points := [
		Vector2(130, 0),
		Vector2(141, -20),
		Vector2(157, 18),
		Vector2(159.5, -18),
		Vector2(141, 18),
		Vector2(174, -22),
		Vector2(174, 20),
		Vector2(190, -20),
		Vector2(207, 10),
		Vector2(195, 3.5),
		Vector2(190, 19)
	]
	var faults := 0
	var n := 0
	for i in points.size():
		for k in [(i + 3) % points.size(), (i + 7) % points.size()]:
			n += 1
			faults += 0 if await across(points[i], points[k]) else 1
	same("%d ways across, nobody gets stuck" % n, faults, 0)
	ok("nobody fell (lowest %.2f m)" % least, least > -0.05)


func test_nobody_gets_out_at_the_edge() -> void:  # runs and jumps against it all round
	await open_("edge.json", "kingdom")
	var r: Dictionary = quest.State.quest.rooms.kingdom
	var out := []
	for i in 20:
		var a := i * TAU / 20.0
		var from: Vector3 = [Vector3(131, 0, 0), Vector3(150, 0, 0), Vector3(174, 0, 3), Vector3(186, 0, -18.5)][i % 4]
		await stand(still(from))
		press(KEY_W, true)
		press(KEY_SHIFT, true)
		press(KEY_SPACE, true)
		var way_ := a
		for t in 120 * 7:
			if t % 160 == 159:  # along the edge a little, and against it once more
				way_ = a + [0.9, -0.9, 0.4, -0.5, 0.0][t / 160 % 5]
			walker.turn = way_
			await physics_frame
			var p := here()
			least = minf(least, p.y)
			if inside() and (p.x > r.x[1] - 6 or absf(p.z) > r.z[1] - 11.0 or p.y > 5.5):
				out.append("%.1v" % p)
				break
		for k: Key in [KEY_W, KEY_SHIFT, KEY_SPACE]:
			press(k, false)
		await frames(2)
		if not inside():  # through the arch, that is the way out
			await until(func() -> bool: return not walker.rooted)
	same("nobody climbs over it", out, [])
	ok("nor falls (lowest %.2f m)" % least, least > -0.05)


func test_through_the_water() -> void:
	await open_("water.json", "kingdom")
	for z: float in [-20.0, -9.0, 9.0, 20.0, 0.0]:
		await stand(still(Vector3(166, 0, z)) if z != 0.0 else main.SANCTUARY + Vector3(166, 0.05, 0))
		ok("one stands in it at %d (%.2f m)" % [z, here().y], absf(here().y) < 0.1)
		if z == 0.0:
			ok("and walks through below the bridge", await way([[166, 8], [166, -8]], 0.5))
		ok("out on one side", await way([[159.5 if absf(z) > 1.0 else 166.0, z if z != 0.0 else -8.0]], 0.5))
		if absf(z) > 1.0:
			ok("and through to the other", await way([[172.6, z]], 0.5))
