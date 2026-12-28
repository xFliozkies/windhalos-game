extends "res://remembrance/test_base.gd"
# Remembrance in the desert, stages 1 to 5, played with real keys and real physics. Between far places one is set down; each test says where.
# uv run play.py remembrance
# needs the land
# parts: azhara veyrath dunes oasis arch mirrors opening skip moved way
const PLAYED := {
	"azhara": ["the_house_of_the_archivist", "it_stays_open_after_a_new_start"],
	"veyrath": ["the_children", "three_pieces_in_three_houses", "the_table_of_the_elder", "a_new_journey_begins_from_the_beginning"],
	"dunes": ["what_the_sand_does_not_tell_too_early", "from_marker_to_marker", "with_little_motion"],
	"oasis": ["the_water_is_silent_too_early", "moon_star_sun", "again_out_of_the_journal"],
	"arch": ["round_every_stone", "a_mirror_turns_in_the_hand"],
	"mirrors": ["in_their_order", "somebody_else_turns_one"],
	"opening": ["the_dial", "the_seal_opens_once"],
	"skip": ["skipped"],
	"moved": ["an_old_journey_is_set_on_safe_sand", "the_paintings_are_lit"],
	"way": ["on_foot_from_veyrath_to_the_door"]
}
const DOOR_WAY := [Vector2(-840, 744), Vector2(-860, 738), Vector2(-900, 758), Vector2(-920, 790), Vector2(-918, 830), Vector2(-900, 872)]  # from the court round the last crest, as in dune_plan.py
const Vision := preload("res://remembrance/vision.gd")
var part: Node3D


func open_(file: String, stage := "") -> void:
	await begin(file, stage)
	part = quest.parts[0]


func in_(h: Transform3D, x: float, z: float) -> Vector3:  # in the frame of a house, on the ground
	var p := h * Vector3(x, 0, z)
	return at(p.x, p.z)


func use(what: String, p: Vector3, text: String) -> bool:  # looks there and presses E
	await until(func() -> bool: return Vector2(walker.velocity.x, walker.velocity.z).length() < 0.05, 2.0)  # or one would glide past it
	await look_at_(p)
	same(what, quest.offered.get("text"), text)
	if quest.offered.get("text") != text:
		var hit := walker.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(walker.cam.global_position, p, main.ROCK)
		)
		print("    from %.2v to %.2v, in between: %s" % [walker.cam.global_position, p, hit.get("position", "nothing")])
	if quest.offered.get("text") != text:
		return false
	await tap(KEY_E)
	return true


func said(key: String) -> bool:
	return tr(key) in texts(quest.hud)


# ---- Azhara
func test_the_house_of_the_archivist() -> void:
	await open_("azhara.json")
	var known: Dictionary = main.read("res://materials/materials.json").materials
	var made: Dictionary = quest.State.quest.script_made
	for piece in ["walls", "roof", "tower", "porch", "vault", "trims", "altar"]:
		var key := "church_" + str(piece)
		var mesh := part.shell.get_node_or_null(key) as MeshInstance3D
		ok(key + " is visible", mesh != null and mesh.mesh != null and mesh.mesh.get_surface_count() > 0)
		var recipe: Dictionary = made.get(key, {})
		var costs: Dictionary = recipe.get("made_of", {})
		ok(key + " has a craft", not recipe.get("craft", {}).is_empty())
		ok(
			key + " uses known materials",
			not costs.is_empty() and costs.keys().all(func(k: String) -> bool: return known.has(k) and costs[k] > 0)
		)
	for q: Array in [["wall_3", "Village"], ["wall_4", "Shard"]]:
		var hangs: Array = part.shell.find_children("*", "MeshInstance3D", true, false).filter(
			func(e: MeshInstance3D) -> bool:
				return e.mesh and q[1] in e.mesh.get_meta("made", []) and e.global_position.distance_to(quest.place(q[0])) < 1.5
		)
		same("the painting of the %s hangs in the church" % q[1], hangs.size(), 1)
	var h: Transform3D = part.house("house_a", part.spot("archivist_house"))
	await stand(in_(h, 0.9, 9.0), h.basis.get_euler().y)
	await go(in_(h, 0.9, 1.0), 0.25, 5.0)
	ok("the door is shut", (h.affine_inverse() * (walker.position - main.DESERT)).z > 2.9)
	await go(in_(h, 0.9, 4.6))
	await use("it asks to be opened", main.DESERT + h * Vector3(0.9, 1.15, 2.9), "DO_OPEN")
	ok("one walks in", await go(in_(h, 0.6, 0.5)) and await go(in_(h, 0.55, -0.72)))
	var desk := Transform3D(Basis(Vector3.UP, part.turned("desk")), part.spot("desk"))
	await use("the map", main.DESERT + desk * Vector3(-0.52, 0.86, 0.18), "DO_LOOK")
	ok("its page says where the counting begins", said("MAP_NOTE"))
	ok("and it is drawn", quest.hud.card.find_children("*", "Control", true, false).any(func(c: Node) -> bool: return c is Vision.Map))
	await tap(KEY_E)
	ok("E closes it", not quest.hud.card.visible)
	await go(in_(h, 1.3, -0.72))
	await use("the letter", main.DESERT + desk * Vector3(0.62, 0.86, 0.30), "DO_READ")
	ok("is read", said("SCROLL_NOTE"))
	await tap(KEY_E)
	same("nothing has begun yet", quest.snap.stage, "idle")
	ok("and out again", await go(in_(h, 0.9, 1.0)) and await go(in_(h, 0.9, 6.0)))
	await stand(at(320, -70))
	ok("walk from the plaza up the central lane", await go(at(320, -125), 0.45, 30.0))
	ok("walk under the belfry into the church", await go(at(320, -134), 0.45, 8.0))
	await church()
	await stand(quest.place("tablet") + Vector3(0, 0.05, 1.3))
	await use("the tablet", quest.place("tablet") + Vector3.UP * 1.09, "DO_READ")
	ok("begins the journey", await until(func() -> bool: return quest.snap.stage == "tablet"))
	ok("the archivist speaks", await until(func() -> bool: return said("ARCHIVIST_1")))
	ok("one line after the other", await until(func() -> bool: return said("ARCHIVIST_3"), 12.0))
	await tap(KEY_E)
	ok("both stand in the journal", quest.kept.has("KEPT_MAP") and quest.kept.has("VOICE_ARCHIVIST"))
	ok("leave through the church doors", await go(quest.place("church") + Vector3(0, 0.05, 11)))


func test_it_stays_open_after_a_new_start() -> void:
	await open_("azhara.json")
	var h: Transform3D = part.house("house_a", part.spot("archivist_house"))
	same("the stage", quest.snap.stage, "tablet")
	await stand(in_(h, 0.9, 6.0), h.basis.get_euler().y)
	await frames(60)
	ok("the door stands open", await go(in_(h, 0.9, 0.5)))
	ok("the voice does not speak by itself", not said("ARCHIVIST_1"))
	ok("but can be called up", quest.kept.has("VOICE_ARCHIVIST") and quest.kept.has("KEPT_MAP"))


# ---- Veyrath. Set down before the village, and before each house
func test_the_children() -> void:
	await open_("veyrath.json", "tablet")
	var heard := []
	var note := func(line: String) -> void: heard.append(line)
	quest.audio.sounded.connect(note)
	await stand(at(-808, 236.4), PI / 2.0)
	ok("one walks through the broken arch", await go(at(-824, 236.4)))
	ok("a bell tells of it", "SOUND_BELL" in heard)
	quest.audio.sounded.disconnect(note)
	await stand(main.DESERT + part.ways.left[1] + (part.ways.left[1] - part.ways.left[3]).normalized() * 9.0 + Vector3.UP * 0.1)
	ok("two children run with a hoop", await until(quest.people.playing))
	ok("one reads that they laugh", await until(func() -> bool: return said("SOUND_HOOP")))
	var goal: Vector3 = quest.people.path.sample_baked(100.0)
	ok("towards a house that hides something", part.ways.values().any(func(w: Array) -> bool: return goal.distance_to(w[3]) < 0.1))
	ok("they appear", await until(func() -> bool: return quest.people.seen > 0.5))
	var one: Node3D = quest.people.children[0]
	await stand(main.DESERT + Vector3(one.position.x, 0, one.position.z) + Vector3(2.0, one.position.y + 0.05, 0))
	ok("whoever comes near sees them fade", await until(func() -> bool: return not quest.people.playing()))


func room_of(f: String) -> Transform3D:
	return part.house(part.HOME[f], part.spot("fragment_" + f))


func test_three_pieces_in_three_houses() -> void:
	# waypoints in the frame of the house: before the door, through it, to the piece
	var way := {
		"left": [[-1.2, 6.0], [-1.2, 1.6], [1.9, -0.2], [2.5, -1.35]],
		"center": [[-2.6, 7.5], [-2.6, 2.4], [-1.2, 1.6], [2.4, 1.6], [2.9, -1.0], [3.1, -2.3]],
		"right": [[-0.5, 5.0], [-0.5, 1.0], [1.45, 0.0], [1.5, -0.75]]
	}
	for f: String in way:
		var h := room_of(f)
		var path: Array = way[f].map(func(q: Array) -> Vector3: return in_(h, q[0], q[1]))
		await stand(path[0])
		var there := true
		for p: Vector3 in path.slice(1):
			there = there and await go(p, 0.25, 6.0)
		ok("%s: one walks in to it (stands at %.1v)" % [f, h.affine_inverse() * (walker.position - main.DESERT)], there)
		var it: Vector3 = main.DESERT + part.rests[f].hidden.origin
		if f == "center":
			await use("the chest is shut", main.DESERT + h * Vector3(3.2, 0.5, -3.3), "DO_OPEN")
			await frames(30)
		await use("%s: the piece" % f, it, "DO_TAKE")
		ok("%s: is found" % f, await until(func() -> bool: return quest.snap.fragments[f] == "found"))
		await frames(4)
		ok("%s: nothing is left there" % f, quest.offered.get("text") != "DO_TAKE")
		path.reverse()
		there = true
		for p: Vector3 in path.slice(1):
			there = there and await go(p, 0.25, 6.0)
		ok("%s: and out again (stands at %.1v)" % [f, h.affine_inverse() * (walker.position - main.DESERT)], there)
		if f == "center":
			await open_("veyrath.json")
			same("saved and loaded in between", quest.snap.fragments, {"left": "found", "center": "found", "right": "hidden"})
			ok("the hour cannot be read on the piece alone", not inked())


func inked() -> bool:  # does the middle piece show what is written on it?
	var e: MeshInstance3D = part.parts.center
	return e.get_surface_override_material(e.mesh.get_meta("made").find("Ink")) == quest.kit.mats.desert.Ink


func test_the_table_of_the_elder() -> void:
	var h: Transform3D = part.house("house_a", part.spot("elder_table"))
	await stand(in_(h, 0.9, 5.5))
	ok("one walks in", await go(in_(h, 0.9, 1.5)) and await go(in_(h, 0.0, -0.25)))
	await frames(20)
	await use(
		"a note lies there",
		main.DESERT + (Transform3D(Basis(Vector3.UP, part.turned("elder_table")), part.spot("elder_table")) * Vector3(-0.74, 0.88, -0.18)),
		"DO_READ"
	)
	ok("and says where children sleep", said("TABLE_NOTE"))
	await tap(KEY_E)
	var loose := func(f: String) -> Vector3: return main.DESERT + part.rests[f].found.origin
	var slot := func(f: String) -> Vector3: return main.DESERT + part.rests[f].placed.origin
	await use("one takes a piece", loose.call("right"), "DO_TAKE")
	await use("sets it in the wrong place", slot.call("left"), "DO_PLACE")
	ok("that says so", await until(func() -> bool: return said("SAY_WRONG_FRAGMENT")))
	same("and nothing is lost", [quest.snap.fragments.right, part.piece], ["found", ""])
	for f: String in ["right", "left", "center"]:
		await use("takes %s" % f, loose.call(f), "DO_TAKE")
		await use("sets it where it belongs", slot.call(f), "DO_PLACE")
		ok("it holds", await until(func() -> bool: return quest.snap.fragments[f] == "placed"))
		if f == "left":
			await open_("veyrath.json")
			same("saved and loaded with two of them", quest.snap.fragments, {"left": "placed", "center": "found", "right": "placed"})
			await stand(in_(h, 0.0, -0.25))
			await frames(6)
	ok("the hour stands there", await until(func() -> bool: return said("TIME_INSCRIPTION")))
	same("the way goes on", quest.snap.stage, "dunes")
	ok("the drawing is in the journal", quest.kept.has("KEPT_SKETCH"))
	await tap(KEY_E)
	await use("it can be read again", slot.call("center"), "DO_READ")
	await tap(KEY_E)
	ok("and out again", await go(in_(h, 0.9, 1.5)) and await go(in_(h, 0.9, 5.5)))
	ok("together they show the hour", await until(inked))


func test_a_new_journey_begins_from_the_beginning() -> void:
	quest.leave_run()
	await until(func() -> bool: return quest.snap.id == "")
	await stand(quest.place("tablet") + Vector3(0, 0.05, 1.3))
	same("the book stays one's own", quest.snap.mine.book, true)
	ok("the tablet is available again", part.parts.stone.visible)
	quest.do("examine_tablet")
	ok("begins", await until(func() -> bool: return quest.snap.stage == "tablet"))
	same(
		"everything is hidden again, also the lid is shut",
		[part.lies("left"), part.lies("center"), part.lies("right"), part.lid],
		["hidden", "hidden", "hidden", false]
	)


# ---- the dunes. Set down at the first marker; from there to the water one walks
func test_what_the_sand_does_not_tell_too_early() -> void:
	await open_("early.json", "tablet")
	await stand(quest.place("marker_0") + Vector3(-2.0, 0.1, 0))
	await use("one may ask", quest.place("marker_0") + Vector3.UP * 0.95, "DO_GUST")
	ok("but it does not answer yet", await until(func() -> bool: return said("SAY_TOO_EARLY")))
	same("nothing is uncovered", Array(part.trail).all(func(p: Vector4) -> bool: return p.w == 0.0), true)


func test_from_marker_to_marker() -> void:
	await open_("dunes.json", "dunes")
	for i in 6:
		var a: Vector3 = quest.place("marker_%d" % i)
		var b: Vector3 = main.DESERT + part.goal(i)
		var on := (b - a).normalized()
		var before := a - on * 1.9 + on.cross(Vector3.UP) * 0.9
		if i == 0:
			await stand(at(before.x - main.DESERT.x, before.z - main.DESERT.z))
		else:
			ok("on foot to marker %d" % i, await go(before, 0.4, 55.0))
		await use("it calls the wind", a + Vector3.UP * 0.95, "DO_GUST")
		ok("one reads of it", await until(func() -> bool: return said("SOUND_GUST")))
		ok("steps come out of the sand", await until(func() -> bool: return part.trail[i].w > 1.0))
		var from_here := func(w: Dictionary) -> bool: return w.s > 0.0 and w.from.distance_to(part.spot("marker_%d" % i)) < 2.5
		ok("somebody goes ahead, and somebody else elsewhere", quest.people.walkers.all(from_here))
		if i == 1:
			await until(func() -> bool: return not quest.people.walkers[1].busy)
			ok("the false one is gone first", quest.people.walkers[0].busy or quest.people.walkers[0].s > 7.5)
			var was: float = part.gusts.get(1, 99.0)
			await tap(KEY_E)
			ok("as often as one likes", await until(func() -> bool: return part.gusts.get(1, 99.0) < was))
		if i == 3:
			await open_("dunes.json")
			same("saved and loaded in between", quest.snap.stage, "dunes")
	ok("the trail ends at the water", quest.State.to_shore(main.DESERT + part.goal(5)) < 4.0)
	ok("there one arrives", await go(main.DESERT + part.goal(5), 1.2, 55.0))


func test_with_little_motion() -> void:
	main.menu.kept.calm = true
	part.bare()
	quest.people.away()
	await stand(quest.place("marker_2") + Vector3(-2.0, 0.1, 0.6))
	await use("the same without the storm", quest.place("marker_2") + Vector3.UP * 0.95, "DO_GUST")
	ok(
		"the whole piece of the trail grows out of the sand",
		await until(func() -> bool: return part.trail[2].z > 0.5 and part.trail[2].z < 1.0 and part.trail[2].w > 9.0)
	)
	ok("no sand flies", not part.parts.gust.visible)
	var p: Vector3 = quest.people.walkers[0].body.position
	await frames(20)
	ok("nobody runs", quest.people.walkers[0].body.position.is_equal_approx(p))
	main.menu.kept.calm = false


# ---- the oasis. Set down at the bank
func test_the_water_is_silent_too_early() -> void:
	await open_("early.json", "veyrath")
	await stand(ground(quest.place("oasis") + Vector3(-19.5, 0, 2.5)))
	await use("one looks into it", quest.place("oasis") + Vector3(-10, 0, 1), "DO_LOOK")
	ok("and it says nothing yet", await until(func() -> bool: return said("SAY_TOO_EARLY")) and quest.vision.t < 0.0)


func test_moon_star_sun() -> void:
	await open_("oasis.json", "dunes")
	await stand(ground(quest.place("oasis") + Vector3(-19.5, 0, 2.5)))
	await look_at_(quest.place("oasis") + Vector3(-30, 6, 0))
	same("nothing in the sky", quest.offered, {})
	await use("one looks into the water", quest.place("oasis") + Vector3(-10, 0, 1), "DO_LOOK")
	ok("the image opens", quest.journal.visible)
	var path := []
	quest.State.Slides.scramble(3, 18, path)
	var before_slide: Array = quest.journal.previous.duplicate()
	quest.journal.push_tile(path[0])
	await frames(3)
	quest.journal.undo_tile()
	await frames(3)
	same("undo restores the picture", quest.journal.previous, before_slide)
	for index in path:
		quest.journal.push_tile(index)
		await frames(3)
	ok("it answers", await until(func() -> bool: return quest.vision.t >= 0.0))
	var heard := []
	var note := func(line: String) -> void: heard.append(line)
	quest.audio.sounded.connect(note)
	await until(func() -> bool: return quest.vision.strength(quest.vision.t, 0) > 0.5)
	var s: Vector4 = quest.vision.shows(quest.vision.t)
	ok("first only the moon", s.x > 0.5 and s.y == 0.0 and s.z == 0.0)
	await until(func() -> bool: return quest.vision.strength(quest.vision.t, 1) > 0.5)
	s = quest.vision.shows(quest.vision.t)
	ok("then the star with it", s.x > 0.9 and s.y > 0.5 and s.z == 0.0)
	await until(func() -> bool: return quest.vision.strength(quest.vision.t, 2) > 0.9)
	s = quest.vision.shows(quest.vision.t)
	ok("then all three", s.x > 0.9 and s.y > 0.9 and s.z > 0.9)
	same("each with its note, also in writing", heard, ["SOUND_NOTE_MOON", "SOUND_NOTE_STAR", "SOUND_NOTE_SUN"])
	quest.audio.sounded.disconnect(note)
	same("the stage", quest.snap.stage, "oasis")
	ok("it passes", await until(func() -> bool: return quest.vision.t < 0.0, 12.0))
	await use("E shows it again", quest.place("oasis") + Vector3(-10, 0, 1), "DO_SHOW_AGAIN")
	ok("from the beginning", await until(func() -> bool: return quest.vision.t >= 0.0 and quest.vision.t < 5.0))


func test_again_out_of_the_journal() -> void:
	await open_("oasis.json")
	same("loaded: it does not begin by itself", quest.vision.t, -1.0)
	await stand(ground(quest.place("court") + Vector3(-12, 0, 0)))
	await tap(KEY_J)
	ok("it stands there", tr("KEPT_VISION") in texts(quest.journal))
	quest.kept.KEPT_VISION.call()
	await frames(4)
	ok("and shows the picture, far from the water", quest.hud.card.visible and not quest.journal.visible and said("VISION_NOTE"))
	await tap(KEY_E)
	ok("E closes it", not quest.hud.card.visible)


# ---- the court. Set down beside each stone
func test_round_every_stone() -> void:
	await open_("arch.json", "oasis")
	for n: String in ["obelisk_moon", "obelisk_star", "obelisk_sun", "sun_dial"]:
		var c: Vector3 = quest.place(n) - main.DESERT
		var faults := []
		for i in 9:
			var a := i * TAU / 8.0
			var p := at(c.x + cos(a) * 1.7, c.z + sin(a) * 1.7)
			if i == 0:
				await stand(p)
			elif not await go(p, 0.3, 4.0):
				faults.append(i)
		same("once round %s" % n, faults, [])
	await stand(by_seal(0.0, 6.15))
	ok("over the closed seal", await go(by_seal(0.0, -4.35), 0.3, 9.0))


func before(w: String) -> void:
	var to: Vector3 = quest.place("receivers") - quest.place("obelisk_" + w)
	to.y = 0.0
	var p: Vector3 = quest.place("obelisk_" + w) - main.DESERT + to.normalized().rotated(Vector3.UP, 0.9) * 1.8
	await stand(at(p.x, p.z))
	await look_at_(quest.place("obelisk_" + w) + Vector3.UP * 1.4)


func turn_until(off: Callable, right: Key, left: Key, near: float) -> void:  # holds the key until what is missing has become small
	Engine.time_scale = 1.0  # as in the game, or one picture would turn it past its place
	Engine.physics_ticks_per_second = 120
	var end := Time.get_ticks_msec() + 40000
	while absf(off.call()) > near and Time.get_ticks_msec() < end:
		var k := right if off.call() > 0.0 else left
		press(k, true)
		while signf(off.call()) == (1.0 if k == right else -1.0) and absf(off.call()) > near and Time.get_ticks_msec() < end:
			await process_frame
		press(k, false)
	Engine.time_scale = FASTER
	Engine.physics_ticks_per_second = 120 * FASTER


func turn_(w: String, yaw: float, pitch: float) -> void:  # with the keys, until it stands there
	var o: Dictionary = part.mirrors[w]
	await turn_until(func() -> float: return wrapf(yaw - o.yaw, -180.0, 180.0), KEY_D, KEY_A, 2.5)
	await turn_until(func() -> float: return pitch - o.pitch, KEY_W, KEY_S, 2.5)


func test_a_mirror_turns_in_the_hand() -> void:
	await before("moon")
	same("one may take hold of it", quest.offered.get("text"), "DO_TURN")
	var stood := walker.position
	await tap(KEY_E)
	ok("the keys stand beside it", tr("KEYS_MIRROR") in texts(quest.hud))
	press(KEY_D, true)
	await frames(30)
	press(KEY_D, false)
	ok("it turns", absf(wrapf(part.mirrors.moon.yaw - 60.0, -180.0, 180.0)) > 3.0)
	ok("the feet stand still", walker.position.distance_to(stood) < 0.05)
	same("the rules hear nothing of it yet", quest.snap.obelisks.moon.yaw, 60.0)
	await tap(KEY_E)
	ok(
		"until one lets go",
		await until(
			func() -> bool: return absf(quest.snap.obelisks.moon.yaw - part.mirrors.moon.yaw) < 0.2 and quest.snap.obelisks.moon.yaw != 60.0
		)
	)
	ok("the light passes by", await until(func() -> bool: return said("SAY_NOT_ALIGNED")))
	ok("and it stays as it is", not quest.snap.obelisks.moon.latched)
	ok("one can walk again", await go(ground(quest.place("obelisk_moon") + Vector3(2.5, 0, -2.5)), 0.4, 4.0))
	await before("moon")
	await tap(KEY_E)
	main.menu.open = true
	walker.held = true
	await frames(3)
	ok("the menu takes it out of the hand", quest.hands.is_empty() and not walker.rooted)
	main.menu.open = false
	walker.held = false


func test_in_their_order() -> void:
	await open_("arch.json", "oasis")
	var q: Dictionary = quest.State.quest.obelisks
	await before("star")
	await tap(KEY_E)
	await turn_("star", q.star.yaw, q.star.pitch)
	await tap(KEY_E)
	ok("the star first: another sign comes before", await until(func() -> bool: return said("SAY_WRONG_ORDER")))
	ok("it is not taken", not quest.snap.obelisks.star.latched)
	for w: String in q.order:
		await before(w)
		await tap(KEY_E)
		await turn_(w, q[w].yaw, q[w].pitch)
		await tap(KEY_E)
		ok("%s holds" % w, await until(func() -> bool: return quest.snap.obelisks[w].latched))
		await frames(8)
		ok(
			"%s: its light goes to the round shield" % w,
			part.mirrors[w].beam.visible and ends(part.mirrors[w].beam).distance_to(shield()) < 0.7
		)
		await before(w)
		same("and nobody can turn it any more", quest.offered.get("text"), null)
		if w == "moon":
			await open_("arch.json")
			same("saved and loaded in between", [quest.snap.obelisks.moon.latched, quest.snap.obelisks.star.latched], [true, false])
	same("only the hour is missing", quest.snap.stage, "seal")


func shield() -> Vector3:  # the middle of the round shield all lights go to
	return quest.place("receivers") + Vector3.UP * part.CUP


func ground(p: Vector3) -> Vector3:
	return Vector3(p.x, main.ground_at(p.x, p.z) + 0.05, p.z)


func ends(m: MeshInstance3D) -> Vector3:
	var e: Vector4 = m.material_override.get_shader_parameter("end")
	return Vector3(e.x, e.y, e.z)


func test_somebody_else_turns_one() -> void:
	await open_("other.json", "oasis")
	await stand(ground(quest.place("court") + Vector3(-3, 0, -5)))
	quest.bridge.store.state.runs.values()[0].obelisks.star.yaw = 90.0
	quest.bridge.was = ""
	await until(func() -> bool: return quest.snap.obelisks.star.yaw == 90.0)
	var o: Dictionary = part.mirrors.star
	ok("one sees it glide, not jump", o.yaw > 91.0 and o.yaw < 200.1)
	ok("to where it stands now", await until(func() -> bool: return absf(o.yaw - 90.0) < 0.5))


# ---- the dial and the seal
func set_dial(to: float) -> void:
	await stand(ground(quest.place("sun_dial") + Vector3(-1.3, 0, 1.3)))
	await look_at_(quest.place("sun_dial") + Vector3.UP * 0.95)
	await tap(KEY_E)
	await turn_until(func() -> float: return wrapf(to - part.dial, -720.0, 720.0), KEY_D, KEY_A, 3.0)
	await tap(KEY_E)


func test_the_dial() -> void:
	await open_("dial.json", "seal")
	same(
		"loaded with three mirrors that stand right",
		quest.snap.obelisks.values().map(func(o: Dictionary) -> bool: return o.latched),
		[true, true, true]
	)
	await set_dial(1020.0)
	ok("at another hour the light passes by", await until(func() -> bool: return said("SAY_WRONG_TIME")))
	same("the dial stays so", quest.snap.dial_minutes, 1020)
	same("the seal is shut", [quest.snap.seal_open, part.open], [false, false])
	await frames(10)
	ok("one sees the beam beside the shield", part.ray.beam.visible and ends(part.ray.beam).distance_to(shield()) > 1.0)


func test_the_seal_opens_once() -> void:
	await set_dial(1050.0)
	ok("17:30: it opens", await until(func() -> bool: return quest.snap.seal_open))
	await frames(2)
	ok("with a scene", part.scene >= 0.0 and tr("DO_SKIP") in texts(quest.hud))
	ok("in the dark the view goes over the crest to the seal", await until(func() -> bool: return part.film.current) and quest.dark > 0.5)
	ok("while the stair is still shut", not part.open)
	ok("that ends by itself", await until(func() -> bool: return part.scene < 0.0, 12.0))
	ok("one looks with one's own eyes again and can walk", walker.cam.current and not walker.rooted and part.open)
	ok("the beam has reached the shield", ends(part.ray.beam).distance_to(shield()) < 0.7)
	var way := true
	for p: Vector2 in DOOR_WAY:
		way = way and await go(at(p.x, p.y), 1.0, 30.0)
	ok("on foot from the dial to the stair", way and await go(by_seal(0.0, 5.85)))
	ok("and down", await go(by_seal(0.0, -0.15)) and walker.position.y < quest.place("solar_seal").y - 1.57)
	await open_("dial.json")
	await frames(20)
	ok("loaded: open, and no scene", part.open and part.scene < 0.0 and not part.film.current)
	ok("the seal lies beside", part.parts.seal.position.distance_to(part.spot("solar_seal")) > 3.0)


func test_skipped() -> void:
	await open_("skip.json", "seal")
	await set_dial(1050.0)
	await until(func() -> bool: return part.scene >= 0.0)
	await long(KEY_E)
	await frames(3)
	ok("E, held, ends the scene at once", part.scene < 0.0 and part.open and walker.cam.current and not walker.rooted)
	main.menu.kept.calm = true
	await open_("still.json", "seal")
	var seen := {"dark": 0.0, "film": false}  # looked at in every picture: here the world runs faster, and the scene can be over before set_dial() comes back
	var watch := func() -> void:
		seen.dark = maxf(seen.dark, quest.dark)
		seen.film = seen.film or part.film.current
	process_frame.connect(watch)
	await set_dial(1050.0)
	ok("with little motion it only grows dark", await until(func() -> bool: return seen.dark > 0.5) and not seen.film)
	process_frame.disconnect(watch)
	ok("and then the way is open", await until(func() -> bool: return part.open))
	main.menu.kept.calm = false
	await open_("far.json", "seal")
	await stand(at(-600, 480))
	quest.bridge.store.state.apply(
		quest.bridge.store.token, "set_sundial", {"minutes": 1050}, {quest.bridge.store.token: {"id": 1, "at": quest.place("sun_dial")}}
	)
	quest._told(quest.bridge.store.state.snapshot(quest.bridge.store.token, {}))
	quest._event({"what": "seal_opened", "who": 1})
	ok("who is far away sees no scene", part.scene < 0.0 and part.open)


# ---- a journey from before 2026-12-28, when oasis, court and stair lay elsewhere
func test_an_old_journey_is_set_on_safe_sand() -> void:
	var all: Array = load("res://remembrance/state.gd").quest.stages
	var old := [Vector2(117.4, 145.3), Vector2(117.4, 149.0), Vector2(-49.5, 182.0), Vector2(-30, 186), Vector2(111, 148)]
	for i in all.size():
		await open_("old-%s.json" % all[i], all[i])
		var wanted: Vector3 = part.anchor()
		var q: Vector2 = old[i % old.size()]
		quest.bridge.store.state._me(quest.bridge.store.token).relocate = true
		quest.bridge.was = ""
		await stand(at(q.x, q.y))
		ok("%s: moved" % all[i], await until(func() -> bool: return part.settled))
		var now: Vector3 = walker.position - main.DESERT
		ok("%s: to the last place earned (%.1f m)" % [all[i], now.distance_to(wanted)], now.distance_to(wanted) < 8.0)
		await frames(20)
		now = walker.position - main.DESERT
		ok("%s: dry, free and on the ground" % all[i], part.stands_free(now) and main.depth_at(walker.position.x, walker.position.z) < 0.01)
		ok("%s: the rules know it" % all[i], await until(func() -> bool: return not quest.snap.mine.get("relocate", false)))
	await open_("old-else.json", "oasis")
	quest.bridge.store.state._me(quest.bridge.store.token).relocate = true
	quest.bridge.was = ""
	var there := at(-846, 275)
	await stand(there)
	await until(func() -> bool: return part.settled)
	ok("who stands well elsewhere stays there", walker.position.distance_to(there) < 0.5)
	await open_("new.json", "oasis")
	await stand(at(117.4, 149.0))
	await frames(20)
	ok("and a new journey is never moved", not part.settled and walker.position.distance_to(at(117.4, 149.0)) < 0.5)


func test_the_paintings_are_lit() -> void:
	await open_("lit.json", "tablet")
	var light := {}
	for e: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
		var made: PackedStringArray = e.mesh.get_meta("made", PackedStringArray())
		for n: String in ["Village", "Shard"]:
			if n in made and str(e.get_path()).contains("Mural"):
				light[n] = e.get_instance_shader_parameter(&"open")
	same("both, and more than what hangs beside them", light, {"Village": part.LIT, "Shard": part.LIT})


func test_on_foot_from_veyrath_to_the_door() -> void:  # over the ways of dune_plan.py: markers, canyon, court, door
	await open_("way.json", "oasis")
	var routes: Dictionary = main.dune.place.routes
	var faults := []
	var was := {"p": Vector3.INF, "steps": 0}
	var watch := func() -> void:
		var p := walker.position
		var before: Vector3 = was.p
		was.p = p
		was.steps += 1
		var over: float = p.y - main.ground_at(p.x, p.z)
		if absf(over) > 0.25:
			faults.append("%.2f m over the sand at %.1v" % [over, p - main.DESERT])
		if before.is_finite() and (absf(p.y - before.y) > 0.3 or before.distance_to(p) > 0.6):
			faults.append("a jump from %.2v to %.2v" % [before, p])
	await stand(at(routes.guide[0][0], routes.guide[0][1] - 5.0))
	await frames(10)
	physics_frame.connect(watch)
	for n: String in ["guide", "court", "door"]:
		var way: Array = routes[n]
		for i in way.size():
			var here := Vector2(way[i][0], way[i][1])
			var from := Vector2(way[maxi(i - 1, 0)][0], way[maxi(i - 1, 0)][1])
			var to := Vector2(way[mini(i + 1, way.size() - 1)][0], way[mini(i + 1, way.size() - 1)][1])
			var aside := here + (to - from).normalized().orthogonal() * 1.6  # the markers stand on the way
			if not await go(at(aside.x, aside.y), 0.8, 90.0):
				faults.append("%s: stuck before %s, at %.1v" % [n, here, walker.position - main.DESERT])
				break
	physics_frame.disconnect(watch)
	ok("many steps were looked at (%d)" % was.steps, was.steps > 1000)
	same("feet on the ground all the way", faults.slice(0, 5), [])
	ok("and one stands before the door", walker.position.distance_to(quest.place("solar_seal")) < 25.0)
