extends "res://remembrance/test_base.gd"
# The stone in the canyon and the court of mirrors, played with real keys and real physics, under a sun that the test sets. The rules alone: test_state.gd
# uv run play.py remembrance
# needs the land
# parts: canyon hand light wait scene walk
const PLAYED := {
	"canyon": ["the_carved_stone_shows_the_way"],
	"hand": ["round_every_stone", "a_mirror_turns_in_the_hand", "somebody_else_turns_one"],
	"light": ["the_wrong_hour", "in_their_order"],
	"wait": ["aimed_at_night_caught_at_noon"],
	"scene":
	[
		"the_real_scene_lets_the_light_through",
		"what_one_sees_is_the_rule",
		"a_beam_ends_where_it_meets_the_sand",
		"the_dial_tells_the_window",
		"it_costs_little"
	],
	"walk": ["from_the_water_to_a_woken_door"]
}
const NEAR := 0.45  # degrees a hand can aim
var part: Node3D
var court: Node3D
var sky := {}
var rules: GDScript


func open_(file: String, stage := "", hour := 12.0) -> void:
	await begin(file, stage)
	part = quest.parts[0]
	court = part.court
	rules = load("res://remembrance/state.gd")
	at_hour(hour)
	quest.bridge.sky = func() -> Dictionary: return sky


func at_hour(h: float) -> void:
	var a := deg_to_rad((h - 6.0) * 15.0)
	var noon: Vector3 = rules.noon().to
	sky = {"hour": h, "to": Vector3(cos(a), noon.y * sin(a), noon.z * sin(a))}


func ground(p: Vector3) -> Vector3:
	return Vector3(p.x, main.ground_at(p.x, p.z) + 0.05, p.z)


func said(key: String) -> bool:
	return tr(key) in texts(quest.hud)


func latched(w: String) -> bool:
	return quest.snap.obelisks[w].latched


func before(w: String) -> void:
	var to: Vector3 = rules.cup(w) - rules.pivot(w)
	to.y = 0.0
	await stand(ground(quest.place("obelisk_" + w) - to.normalized().rotated(Vector3.UP, 0.4) * 1.9))
	await look_at_(rules.pivot(w) - Vector3.UP * 0.3)


func turn_until(off: Callable, right: Key, left: Key) -> void:  # holds the key until what is missing has become small
	Engine.time_scale = 1.0  # as in the game, or one picture would turn it past its place
	Engine.physics_ticks_per_second = 120
	var end := Time.get_ticks_msec() + 30000
	while absf(off.call()) > NEAR and Time.get_ticks_msec() < end:
		var k := right if off.call() > 0.0 else left
		press(k, true)
		while signf(off.call()) == (1.0 if k == right else -1.0) and absf(off.call()) > NEAR and Time.get_ticks_msec() < end:
			await process_frame
		press(k, false)
		await process_frame
	Engine.time_scale = FASTER
	Engine.physics_ticks_per_second = 120 * FASTER


func aim(w: String, to_sun: Vector3) -> void:  # takes it and turns it with the keys. It stays in the hand
	await before(w)
	same("%s: one may take hold of it" % w, quest.offered.get("text"), "DO_TURN")
	await tap(KEY_E)
	var to: Vector2 = rules.aim(w, to_sun)
	var o: Dictionary = court.mirrors[w]
	await turn_until(func() -> float: return wrapf(to.x - o.yaw, -180.0, 180.0), KEY_D, KEY_A)
	await turn_until(func() -> float: return to.y - o.pitch, KEY_W, KEY_S)


# ---- the canyon
func test_the_carved_stone_shows_the_way() -> void:
	await open_("canyon.json", "oasis")
	await stand(ground(quest.place("bare_stone") + Vector3(0, 0, -1.8)))
	await look_at_(quest.place("bare_stone") + Vector3.UP * 1.0)
	same("one may look at the bare stone", quest.offered.get("text"), "DO_LOOK")
	await tap(KEY_E)
	ok("there is nothing on it", said("SAY_BARE_STONE") and quest.snap.stage == "oasis")
	await stand(ground(quest.place("reading_stone") + Vector3(0, 0, -1.8)))
	await look_at_(quest.place("reading_stone") + Vector3.UP * 1.1)
	same("the other one can be read", quest.offered.get("text"), "DO_READ")
	await tap(KEY_E)
	ok("its page opens", await until(func() -> bool: return said("CANYON_NOTE")))
	same("and the way goes on", quest.snap.stage, "court")
	await tap(KEY_E)
	await tap(KEY_J)
	ok("the journal keeps it", tr("KEPT_CANYON") in texts(quest.journal))
	await tap(KEY_J)
	var free := true
	for n: String in ["bare_stone", "reading_stone"]:
		for q: Vector2 in [Vector2(-1.4, -1.0), Vector2(1.4, -1.0)]:
			free = free and await go(ground(quest.place(n) + Vector3(q.x, 0, q.y)), 0.4, 8.0)
	ok("neither holds one fast", free)


# ---- the hand
func test_round_every_stone() -> void:
	await open_("hand.json", "court")
	for n: String in ["obelisk_moon", "obelisk_star", "obelisk_sun", "cup_moon", "cup_star", "cup_sun", "sun_dial"]:
		var c: Vector3 = quest.place(n) - main.DESERT
		var faults := []
		for i in 9:
			var a := i * TAU / 8.0
			var p := at(c.x + cos(a) * 1.5, c.z + sin(a) * 1.5)
			if i == 0:
				await stand(p)
			elif not await go(p, 0.3, 4.0):
				faults.append(i)
		same("once round %s" % n, faults, [])


func test_a_mirror_turns_in_the_hand() -> void:
	var start: float = quest.snap.obelisks.moon.yaw
	await before("moon")
	var stood := walker.position
	await tap(KEY_E)
	ok("the keys stand beside it", tr("KEYS_MIRROR") in texts(quest.hud))
	ok("at noon nobody speaks of time", not said("KEYS_WAIT"))
	Engine.time_scale = 1.0
	press(KEY_D, true)
	await create_timer(0.2).timeout
	press(KEY_D, false)
	var first := absf(wrapf(court.mirrors.moon.yaw - start, -180.0, 180.0))
	ok("a short touch turns it finely: %.2f degrees" % first, first > 0.1 and first < 1.5)
	press(KEY_D, true)
	await create_timer(1.5).timeout
	press(KEY_D, false)
	Engine.time_scale = FASTER
	ok("a long one far", absf(wrapf(court.mirrors.moon.yaw - start, -180.0, 180.0)) > 12.0)
	ok("the feet stand still", walker.position.distance_to(stood) < 0.05)
	same("the rules hear nothing of it yet", quest.snap.obelisks.moon.yaw, start)
	await tap(KEY_E)
	ok("until one lets go", await until(func() -> bool: return absf(quest.snap.obelisks.moon.yaw - court.mirrors.moon.yaw) < 0.02))
	ok("the light passes by", await until(func() -> bool: return said("SAY_NOT_ALIGNED")) and not latched("moon"))
	ok("one can walk again", await go(ground(quest.place("obelisk_moon") + Vector3(-1.5, 0, -2.5)), 0.4, 4.0))
	await before("moon")
	await tap(KEY_E)
	main.menu.open = true
	walker.held = true
	await frames(3)
	ok("the menu takes it out of the hand", quest.hands.is_empty() and not walker.rooted)
	main.menu.open = false
	walker.held = false


func test_somebody_else_turns_one() -> void:
	var from: float = court.mirrors.star.yaw
	quest.bridge.store.state.runs.values()[0].obelisks.star.yaw = fposmod(from + 60.0, 360.0)
	quest.bridge.was = ""
	await until(func() -> bool: return quest.snap.obelisks.star.yaw != from)
	var o: Dictionary = court.mirrors.star
	var gone := wrapf(o.yaw - from, -180.0, 180.0)
	ok("one sees it glide, not jump (%.1f)" % gone, gone < 59.0)
	ok("to where it stands now", await until(func() -> bool: return absf(wrapf(o.yaw - from, -180.0, 180.0) - 60.0) < 0.1))


# ---- the light
func test_the_wrong_hour() -> void:
	await open_("light.json", "court", 10.0)
	await before("moon")
	await tap(KEY_E)
	ok("in the wrong hour the hand reads how time runs faster", said("KEYS_WAIT"))
	await tap(KEY_E)
	await aim("moon", sky.to)
	ok("the light lies in the cup", court.mirrors.moon.cup == "moon" and court.mirrors.moon.beam.visible)
	ok("and that is said once only", not said("KEYS_WAIT"))
	await tap(KEY_E)
	ok("the cup stays cold", await until(func() -> bool: return said("SAY_WRONG_HOUR")) and court.woken.moon == 0.0)
	await create_timer(4.0).timeout
	ok("however long it lies there", not latched("moon"))
	at_hour(23.0)
	await frames(4)
	ok("at night no light", court.mirrors.values().all(func(o: Dictionary) -> bool: return not o.beam.visible))
	await before("moon")
	await tap(KEY_E)
	await tap(KEY_E)
	ok("dull bronze", await until(func() -> bool: return said("SAY_TOO_DARK")))


func test_in_their_order() -> void:
	await open_("order.json", "court")
	await aim("star", sky.to)
	await tap(KEY_E)
	ok("the star first: another sign comes before", await until(func() -> bool: return said("SAY_WRONG_ORDER")))
	ok("it is not taken", not latched("star"))
	for w: String in rules.quest.obelisks.order:
		if w != "star":  # that one stands right since before
			await aim(w, sky.to)
		ok("%s holds" % w, await until(func() -> bool: return latched(w)))
		ok("and the hand is free", await until(func() -> bool: return quest.hands.is_empty()))
		ok("its cup wakes", await until(func() -> bool: return court.woken[w] == 1.0))
		await before(w)
		same("nobody can turn it any more", quest.offered.get("text"), null)
		if w == "moon":
			await open_("order.json")
			ok("saved and loaded in between", latched("moon"))
			ok("the star, already aimed, follows by itself", await until(func() -> bool: return latched("star")))
	same("the door is awake", quest.snap.stage, "seal")


func test_aimed_at_night_caught_at_noon() -> void:
	await open_("wait.json", "court", 1.0)
	var noon: Vector3 = rules.noon().to
	for w: String in rules.quest.obelisks.order:
		await aim(w, noon)
		await tap(KEY_E)
		await until(func() -> bool: return absf(quest.snap.obelisks[w].yaw - court.mirrors[w].yaw) < 0.02)
	await stand(by_seal(3.0, 9.0))
	await create_timer(4.0).timeout
	ok("the night takes nothing", not latched("moon"))
	at_hour(10.9)
	await create_timer(4.0).timeout
	ok("nor the morning", not latched("moon"))
	at_hour(12.0)
	ok("noon does, far from everybody", await until(func() -> bool: return latched("moon") and latched("star") and latched("sun"), 12.0))
	same("and the door wakes", quest.snap.stage, "seal")


# ---- the scene as it stands there
func open_way(from: Vector3, way: Vector3, far: float) -> float:  # how far a ray comes, against all one can bump into and the sand
	var ask := PhysicsRayQueryParameters3D.create(from + way * 0.75, from + way * far, main.ROCK)
	var hit := walker.get_world_3d().direct_space_state.intersect_ray(ask)
	var t := 0.8
	while t < far:
		var p := from + way * t
		if p.y < main.ground_at(p.x, p.z):
			return t
		t += 0.1
	return far if hit.is_empty() else from.distance_to(hit.position)


func test_the_real_scene_lets_the_light_through() -> void:
	await open_("scene.json", "court")
	await stand(ground(quest.place("court") + Vector3(4.5, 0, 0)))
	await frames(4)
	var faults := []
	var most := 0.0
	for w: String in rules.quest.obelisks.order:
		var from: Vector3 = rules.pivot(w)
		var to: Vector3 = rules.cup(w) - from
		for i in 13:
			at_hour(11.0 + i / 6.0 - (0.001 if i == 12 else 0.0))
			var q: Vector2 = rules.aim(w, sky.to)
			most = maxf(most, absf(q.y))
			if rules.light(w, q.x, q.y, sky) != "ok":
				faults.append("%s at %.2f: %s" % [w, sky.hour, rules.light(w, q.x, q.y, sky)])
			if open_way(from, sky.to, 60.0) < 59.9:
				faults.append("%s at %.2f: something stands before the sun" % [w, sky.hour])
		if open_way(from, to.normalized(), to.length() - 0.6) < to.length() - 0.61:
			faults.append("%s: something stands before the cup" % w)
	same("from 11 to 13 all three see the sun and their cup", faults, [])
	ok(
		"within reach of the hand (%.1f of %d degrees)" % [most, rules.quest.obelisks.pitch_most],
		most < rules.quest.obelisks.pitch_most - 5.0
	)


func test_what_one_sees_is_the_rule() -> void:
	var worst := 0.0
	var faults := []
	for h: float in [11.0, 12.0, 12.99]:
		at_hour(h)
		for w: String in rules.quest.obelisks.order:
			var o: Dictionary = court.mirrors[w]
			o.held = 0.0  # so that nothing pulls it back
			var good: Vector2 = rules.aim(w, sky.to)
			for off: Vector2 in [Vector2.ZERO, Vector2(1.0, 0.3), Vector2(-0.8, -0.7), Vector2(0, 1.2), Vector2(9, 2), Vector2(-50, -20)]:
				o.yaw = good.x + off.x
				o.pitch = good.y + off.y
				await frames(8)  # half a light in a picture, and there are three
				var says: String = rules.light(w, o.yaw, o.pitch, sky)
				if (says == "ok") != (o.beam.visible and o.cup == w):
					faults.append([w, h, off, says, o.cup])
				if says == "ok":
					var way: Vector3 = rules.thrown(rules.normal(o.yaw, o.pitch), sky.to)
					var hit: Vector3 = rules.pivot(w) + way * rules.meets(rules.pivot(w), way, "obelisk_" + w).far
					var e: Vector4 = o.beam.material_override.get_shader_parameter("end")
					worst = maxf(worst, hit.distance_to(Vector3(e.x, e.y, e.z)))
				var glass: Vector3 = o.face.global_basis.z.normalized()
				if glass.distance_to(rules.normal(o.yaw, o.pitch)) > 0.001:
					faults.append(["the glass looks elsewhere", w, glass])
				if o.face.global_position.distance_to(rules.pivot(w)) > 0.02:
					faults.append(["the glass turns elsewhere", w, o.face.global_position - rules.pivot(w)])
			o.erase("held")
	same("cup or no cup, the beam and the rule agree", faults, [])
	ok("within %.1f cm at the cup" % (worst * 100.0), worst < 0.05)


class Counted:  # the sand of the desert, and how often one has asked for it
	extends Node3D
	var of: Node3D
	var asked := 0
	var under := Callable()  # another ground than the real one

	func sand(x: float, z: float) -> float:
		asked += 1
		return under.call(x, z) if under.is_valid() else of.sand(x, z)


func test_a_beam_ends_where_it_meets_the_sand() -> void:  # and soon: one that grazed it once asked for the ground hundreds of times in one picture
	var counted := Counted.new()
	counted.of = part
	court.part = counted
	var most := 0
	var worst := 0.0
	var ways := 0
	var skims := 0
	for w: String in rules.quest.obelisks.order:
		var from: Vector3 = rules.pivot(w) - main.DESERT
		for turn: int in range(0, 360, 6):
			for up: float in [-24.0, -12.0, -8.0, -6.0, -5.0, -4.0, -3.5, -3.0, -2.5, -2.0, -1.5, -1.0, -0.5, 0.0, 1.0, 3.0]:
				var way := Vector3.BACK.rotated(Vector3.RIGHT, deg_to_rad(-up)).rotated(Vector3.UP, deg_to_rad(turn))
				counted.asked = 0
				var hit: Array = court.meets(from, way, w)
				most = maxi(most, counted.asked)
				ways += 1
				if hit[1] != "sand":
					continue
				var t := 0.8  # the slow way: each centimetre
				while part.sand(from.x + way.x * t, from.z + way.z * t) < from.y + way.y * t - 0.02:
					t += 0.01
				var off := absf(from.distance_to(hit[0]) - t)
				if off > 0.05:  # a ripple lower than a finger that it only brushed
					skims += 1
				else:
					worst = maxf(worst, off)
				if off > 0.05:
					var deep := 0.0
					while t < from.distance_to(hit[0]) - 0.05:
						deep = maxf(deep, part.sand(from.x + way.x * t, from.z + way.z * t) - (from.y + way.y * t))
						t += 0.01
					ok("%s, turned %d, %.1f up: it went through %.1f cm of sand" % [w, turn, up, deep * 100.0], deep < 0.01)
	ok("%d beams, the ground asked for %d times at most in one picture, less than 130" % [ways, most], most < 130)
	var eye: Vector3 = rules.pivot("moon") - main.DESERT
	var up_ := Vector3(cos(0.2), sin(0.2), 0.0)  # and the worst ground there could be: a slope three centimetres below the beam, all the way
	counted.under = func(x: float, _z: float) -> float: return eye.y + (x - eye.x) * tan(0.2) - 0.03
	counted.asked = 0
	same("along a slope it goes on into the sky", court.meets(eye, up_, "moon")[1], "sky")
	ok("and has asked for the ground %d times, less than 130" % counted.asked, counted.asked < 130)
	court.part = part
	counted.free()
	ok("at the right place within %.1f cm, %d brushed a ripple" % [worst * 100.0, skims], worst < 0.05)


func test_the_dial_tells_the_window() -> void:  # where the tip of its shadow falls, against the two cuts
	var top: Vector3 = court.dial_at() + main.DESERT + Vector3(0, 1.45, -0.055).rotated(Vector3.UP, deg_to_rad(180.0)) * court.DIAL
	var plate: float = court.dial_at().y + 1.1 * court.DIAL + 0.010
	var cuts: MeshInstance3D = court.laid_cuts
	for i in 2:
		at_hour(rules.quest.light.window[i])
		var tip: Vector3 = top - sky.to * ((top.y - plate) / sky.to.y)
		var near := INF
		for p: Vector3 in cuts.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			near = minf(near, Vector2(tip.x, tip.z).distance_to(Vector2((cuts.global_transform * p).x, (cuts.global_transform * p).z)))
		ok("the tip lies at a cut, %.1f cm" % (near * 100.0), near < 0.03)


func test_it_costs_little() -> void:  # without a picture the engine sleeps between two frames and all is slow after it: the tail counts in the game itself, --part court_cost. Three times, and the quietest counts: whatever else runs on this computer only adds
	await stand(ground(quest.place("court") + Vector3(4.5, 0, 0)))
	Engine.time_scale = 1.0  # and at the pace of the game: eight times as many steps of the world between two pictures push all it needs out of the cache
	Engine.physics_ticks_per_second = 120
	var best := [INF, INF]
	for round_ in 3:
		var took := []
		for i in 240:
			at_hour(11.0 + i / 400.0)  # the sun runs, as with T held, and one mirror turns
			court.mirrors.moon.held = 0.0
			court.mirrors.moon.yaw += 0.2
			var sun: Dictionary = quest.bridge.sun()
			var from := Time.get_ticks_usec()
			court.tick(1.0 / 144.0)
			rules.light("moon", court.mirrors.moon.yaw, court.mirrors.moon.pitch, sun)  # and what the host asks
			took.append(Time.get_ticks_usec() - from)
			await process_frame
		took.sort()
		if took[228] < best[1]:
			best = [took[120], took[228]]
	Engine.time_scale = FASTER
	Engine.physics_ticks_per_second = 120 * FASTER
	court.mirrors.moon.erase("held")
	ok("%.3f ms in the middle, 95 of 100 under %.3f: less than 0.3" % [best[0] / 1000.0, best[1] / 1000.0], best[0] < 300)


# ---- all of it, on foot and with the keys
func test_from_the_water_to_a_woken_door() -> void:
	await open_("walk.json", "dunes")
	quest.bridge.store.state.run_of(quest.bridge.store.token).cairn = 6  # the way there is walked in test_guide.gd
	quest.bridge.was = ""
	await until(func() -> bool: return quest.snap.cairn == 6)
	await stand(ground(quest.place("oasis") + Vector3(-19.5, 0, 2.5)))
	await look_at_(quest.place("oasis") + Vector3(-10, 0, 1))
	await tap(KEY_E)
	ok("the water shows its signs", await until(func() -> bool: return quest.snap.stage == "oasis"))
	await until(func() -> bool: return quest.vision.t < 0.0, 20.0)
	var way: Array = main.dune.place.routes.court
	var faults := []
	var read := false
	for q: Array in way.slice(4):
		if not read and q[0] < -715.0:
			read = true
			await go(ground(quest.place("reading_stone") + Vector3(0, 0, -1.8)), 0.4, 20.0)
			await look_at_(quest.place("reading_stone") + Vector3.UP * 1.1)
			await tap(KEY_E)
			ok("the stone shows the way on", await until(func() -> bool: return quest.snap.stage == "court" and said("CANYON_NOTE")))
			await tap(KEY_E)
		if not await go(at(q[0], q[1]), 1.0, 60.0):
			faults.append(q)
	same("on foot into the court", faults, [])
	for w: String in rules.quest.obelisks.order:
		await aim(w, sky.to)
		ok("%s holds" % w, await until(func() -> bool: return latched(w)))
	same("the third wakes the door", quest.snap.stage, "seal")
