extends "res://remembrance/test_base.gd".Tour
# Pictures of the ways between the parts, in the running game: from the hands of the guardian through the gate into the city, out by the arch, and from the oasis in and out again.
# --quest-tour DIR --part journey, also with --quality low, --calm, --sun 270. It tells how long the slowest picture of each step took.

# --walk [--legs azhara,veyrath,dunes,oasis,court,door] [--longest 1500]: the desert in one piece instead, from the book to the open stair, on real keys. Nobody is set down;
# only T makes the hour. In each picture it looks whether the view jumps and whether the feet leave the sand. A picture every 40 metres
const LOOKS := 40.0
var gone := 0.0  # metres walked since the last picture
var name_ := ""  # of the leg
var number := 0
var faults := 0
var cam := Vector3.INF
var busiest := 0
var frames_: Array[float] = []
var last := 0
var after := 0
var built := 0


func see() -> void:
	if main.args.has("walk"):
		await walk()
		return
	await begin("guardian")
	var gift: Node3D = quest.get_node("gift")
	var city: Node3D = quest.get_node("kingdom")
	await below(0.6, -73.0, Vector3(0, 2.4, -84))
	await long(KEY_E)
	await wait(2.5)
	await shot("j1-gift")
	await tap(KEY_E)
	await until(func() -> bool: return gift.gate.open)
	await below(2.1, -87.0, Vector3(0, 1.5, -90.5))
	await wait(0.5)
	await shot("j2-gate")
	fresh("the gift")
	await below(0.0, -88.2, Vector3(0, 1.3, -90.5))
	tell("before the gate E offers %s" % quest.offered.get("text", "FAULT, nothing"))
	await tap(KEY_E)
	await arrives(city, true)
	fresh("through the gate into the city")
	await wait(0.4)
	await shot("j3-city")
	walker.turn += PI
	await wait(0.4)
	await shot("j4-arch")
	fresh("in the city")
	tell("at the arch E offers %s" % quest.offered.get("text", "FAULT, nothing"))
	await tap(KEY_E)
	await arrives(city, false)
	fresh("out by the arch")
	await wait(0.4)
	await shot("j5-before-the-gate")
	var stone: Vector3 = quest.get_node("desert").stone_at()
	await stand(stone + Vector3(-9.0, 0, 5.0), 0.0)
	await look_at_(stone + Vector3.UP * 0.4)
	await wait(0.6)
	await shot("j6-stone-far")
	await stand(stone + Vector3(-2.2, 0, 0), 0.0)
	await look_at_(stone + Vector3.UP * 0.4)
	fresh("at the oasis")
	await shot("j7-stone")
	tell("at the stone E offers %s" % quest.offered.get("text", "FAULT, nothing"))
	await tap(KEY_E)
	await arrives(city, true)
	fresh("from the oasis into the city")
	await wait(0.4)
	await shot("j8-city")
	quest.journal.back()  # what the button of the journal does
	await arrives(city, false)
	fresh("home to the oasis")
	await wait(0.4)
	await shot("j9-oasis")
	tell("on the bank again: %s" % fine(main.space_at(walker.position) == 2 and walker.position.distance_to(stone) < 3.5))


func arrives(city: Node3D, there: bool) -> void:
	await until(func() -> bool: return quest.State.in_room(walker.position, "kingdom") == there and city.goes == "")
	tell("%s: %s" % ["in the city" if there else "out of it", fine(quest.State.in_room(walker.position, "kingdom") == there)])


func until(good: Callable) -> void:
	var end := Time.get_ticks_msec() + 9000
	while not good.call() and Time.get_ticks_msec() < end:
		await main.get_tree().process_frame


func below(x: float, z: float, to: Vector3) -> void:
	await stand(main.SANCTUARY + Vector3(x, 0, z), 0.0)
	await look_at_(main.SANCTUARY + to)


# ---- the desert on foot
func watch() -> void:
	var now := Time.get_ticks_usec()
	var here: Vector3 = walker.cam.global_position
	if quest.busy > busiest:  # where the quest itself needed longer than ever before
		busiest = quest.busy
		if busiest > 3000:
			tell(
				(
					"%s: the quest needed %.1f ms, %d pictures after a saved one, at %.1v, stage %s, offered %s"
					% [
						name_,
						busiest / 1000.0,
						after,
						walker.position - main.DESERT,
						quest.snap.get("stage", ""),
						quest.offered.get("text", "")
					]
				)
			)
	if last and cam.is_finite():
		var dt := (now - last) / 1e6
		frames_.append(dt * 1000.0)
		if dt > 0.030:
			tell(
				(
					"%s: a picture of %.0f ms, number %d of this leg and %d after a saved one, at %.1v; most in the last second: scripts %.0f, physics %.0f, drawing %.0f, card %.0f, new pipelines %d"
					% [
						name_,
						dt * 1000.0,
						frames_.size(),
						after,
						walker.position - main.DESERT,
						Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
						Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
						RenderingServer.viewport_get_measured_render_time_cpu(main.get_viewport().get_viewport_rid()),
						RenderingServer.viewport_get_measured_render_time_gpu(main.get_viewport().get_viewport_rid()),
						pipelines() - built
					]
				)
			)
		built = pipelines()
		var far := here.distance_to(cam) if after > 3 else 0.0  # right after a picture was saved the view catches up
		after += 1
		var feet: Vector3 = walker.position
		if far > 1000.0:  # into another space
			far = 0.0
		if far > 0.35 + 12.0 * dt and not walker.rooted and quest.parts[0].door.side == 0:
			wrong("the view jumps %.2f m in %.0f ms" % [far, dt * 1000.0])
		if name_ in ["dunes", "oasis", "court"] and feet.y - main.ground_at(feet.x, feet.z) > 0.45 and walker.is_on_floor():
			wrong("%.2f m over the sand" % (feet.y - main.ground_at(feet.x, feet.z)))
		gone += Vector2(here.x - cam.x, here.z - cam.z).length()
	cam = here
	last = now


func pipelines() -> int:  # compiled while playing: each may hold a picture
	return (
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)
		+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE)
		+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)
	)


func wrong(what: String) -> void:
	faults += 1
	if faults < 30:
		tell("FAULT, %s: %s at %.1v" % [name_, what, walker.position - main.DESERT])


func look(n := "") -> void:
	await shot("w%03d-%s%s" % [number, name_, n])
	number += 1
	gone = 0.0
	last = 0
	after = 0


func at(x: float, z: float) -> Vector3:
	return main.DESERT + Vector3(x, 0, z)


func on(to: Vector3, near := 0.5, seconds := 60.0, run := false) -> bool:  # W, and Shift
	var end := Time.get_ticks_msec() + seconds * 1000.0
	var there := false
	var best := INF
	var since := Time.get_ticks_msec()
	var asides := 0
	walker.tilt = -0.08
	while Time.get_ticks_msec() < end:
		var d := Vector2(to.x - walker.position.x, to.z - walker.position.z)
		if d.length() < near:
			there = true
			break
		if d.length() < best - 0.2:
			best = d.length()
			since = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - since > 1500:  # something stands there: some steps aside, as one does, further each time
			asides += 1
			if asides > 8:
				break
			var off := (1.0 if asides % 2 else -1.0) * PI * 0.42
			var until_ := Time.get_ticks_msec() + 700 + asides * 350
			while Time.get_ticks_msec() < until_:
				press(KEY_W, true)
				walker.turn = atan2(-(to.x - walker.position.x), -(to.z - walker.position.z)) + off
				await walker.get_tree().process_frame
			best = INF
			since = Time.get_ticks_msec()
		press(KEY_W, true)
		press(KEY_SHIFT, run and d.length() > 3.0)
		steer(d)
		await walker.get_tree().process_frame
		if gone > LOOKS:
			await look()
	press(KEY_W, false)
	press(KEY_SHIFT, false)
	if asides:
		tell("%s: %d times round something before %.1v" % [name_, asides, to - main.DESERT])
	if not there:
		wrong("stuck on the way to %.1v" % (to - main.DESERT))
	await wait(0.25)
	return there


func steer(d: Vector2) -> void:  # by the time and not by the picture: with few of them it would circle round a near point for ever
	walker.turn = lerp_angle(walker.turn, atan2(-d.x, -d.y), 1.0 - exp(-walker.get_process_delta_time() * 25.0))


func path(points: Array, run := false) -> void:
	for p: Vector3 in points:
		await on(p, 0.35 if not run else 1.2, 90.0, run)


func use(p: Vector3, text: String) -> void:  # looks there, E
	await look_at_(p)
	await wait(0.15)
	if quest.offered.get("text") != text:
		wrong("E offers %s instead of %s" % [quest.offered.get("text", "nothing"), text])
		await gives_up()  # nothing after it can be right
	await tap(KEY_E)


func stage(n: String) -> void:
	await until(func() -> bool: return quest.snap.get("stage") == n)
	tell("%s: the stage is %s: %s" % [name_, quest.snap.get("stage"), fine(quest.snap.get("stage") == n)])
	if quest.snap.get("stage") != n:  # the rest would only walk about
		await gives_up()


func gives_up() -> void:
	await look("-fault")
	main.get_tree().quit()
	await wait(9.0)


func until_hour(h: float) -> void:  # T
	var end := Time.get_ticks_msec() + 90000
	while absf(wrapf(main.day.hour() - h, -12.0, 12.0)) > 0.3 and Time.get_ticks_msec() < end:
		press(KEY_T, true)
		await main.get_tree().process_frame
	press(KEY_T, false)
	tell("it is %.1f o'clock" % main.day.hour())


func clear_page() -> void:
	if quest.hud.card.visible:
		await tap(KEY_E)


func walk() -> void:
	RenderingServer.viewport_set_measure_render_time(main.get_viewport().get_viewport_rid(), true)
	var part: Node3D = quest.parts[0]
	var legs: PackedStringArray = (main.args.get("legs", "azhara,veyrath,dunes,oasis,court,door") as String).split(",")
	if legs[0] != "azhara":  # to look at one leg alone it begins where the one before has ended
		var starts := {
			"veyrath": ["tablet", quest.place("church") + Vector3(0, 0, 5)],
			"dunes": ["dunes", home("elder_table", 0.9, 5.5)],
			"oasis": ["oasis", quest.place("bank")],
			"court": ["court", quest.place("oasis") + Vector3(-1, 0, 13)],
			"door": ["seal", quest.place("court") + Vector3(-2, 0, -4)]
		}
		await begin(starts[legs[0]][0])
		await stand(starts[legs[0]][1], 0.0)
		await wait(2.0)
	main.get_tree().process_frame.connect(watch)
	for n: String in legs:
		name_ = n
		frames_.clear()
		last = 0
		var from := Time.get_ticks_msec()
		match n:
			"azhara":
				await walk_azhara()
			"veyrath":
				await walk_veyrath(part)
			"dunes":
				await walk_dunes()
			"oasis":
				await walk_oasis()
			"court":
				await walk_court(part)
			"door":
				await walk_door(part)
		frames_.sort()
		var many_ := frames_.size()
		tell(
			(
				"%s took %.0f s; pictures %.1f ms in the middle, 95 of 100 under %.1f, 99 under %.1f, worst %.1f"
				% [
					n,
					(Time.get_ticks_msec() - from) / 1000.0,
					frames_[many_ / 2],
					frames_[many_ * 95 / 100],
					frames_[many_ * 99 / 100],
					frames_[-1]
				]
			)
		)
	main.get_tree().process_frame.disconnect(watch)
	tell("the whole way without a jump, a floating step or a stop: %s (%d)" % [fine(faults == 0), faults])


func walk_azhara() -> void:  # the only place where one is set down: before the church
	await stand(quest.place("church") + Vector3(0, 0, 14), 0.0)
	await wait(2.0)
	await until_hour(8.0)
	last = 0
	await look("-church")
	await path([quest.place("church") + Vector3(0, 0, 4)])
	await on(quest.place("lectern") + Vector3(0.2, 0, 1.5), 0.7)
	await use(quest.place("lectern") + Vector3.UP * 1.0, "DO_TAKE_BOOK")
	await wait(1.0)
	await look("-book")
	await tap(KEY_B)
	await on(quest.place("tablet") + Vector3(0, 0, 1.6), 0.7)
	await use(quest.place("tablet") + Vector3.UP * 1.09, "DO_READ")
	await stage("tablet")
	await wait(1.0)
	await look("-tablet")
	await clear_page()


func walk_veyrath(part: Node3D) -> void:
	await path([quest.place("church") + Vector3(0, 0, 5), quest.place("church") + Vector3(0, 0, 14), at(320, -100), at(322, -64)])
	var way: Array = main.dune.place.ways[2]
	var back_ := []
	for i in range(way.size() - 1, -1, -12):
		var p := at(way[i][0], way[i][1]) if way[i] is Array else at(way[i].x, way[i].y)
		back_.append(p)
	await path(back_, true)
	if main.args.has("trodden"):  # only the way itself, from Azhara through the great arch
		return
	await path([at(-120, 236), at(-300, 236), at(-500, 236), at(-700, 236), at(-800, 236.4), at(-826, 236.4)], true)
	var inside := {
		"center": [[-2.6, 7.5], [-2.6, 2.4], [-1.2, 1.6], [2.4, 1.6], [2.9, -1.0], [3.1, -2.3]],
		"right": [[-0.5, 5.0], [-0.5, 1.0], [1.45, 0.0], [1.5, -0.75]],
		"left": [[-1.2, 6.0], [-1.2, 1.6], [1.9, -0.2], [2.5, -1.35]]
	}
	for f: String in inside:
		var points: Array = inside[f].map(func(q: Array) -> Vector3: return home(f, q[0], q[1]))
		await path([at(-845, 238), points[0]] if f != "center" else [points[0]])
		await path(points.slice(1))
		var h: Transform3D = part.house(part.HOME[f], part.spot("fragment_" + f))
		if f == "center":
			await use(main.DESERT + h * Vector3(3.2, 0.5, -3.3), "DO_OPEN")
			await wait(1.0)
		await use(main.DESERT + part.rests[f].hidden.origin, "DO_TAKE")
		await wait(0.4)
		tell("%s is %s: %s" % [f, quest.snap.fragments[f], fine(quest.snap.fragments[f] == "found")])
		points.reverse()
		await path(points.slice(1))
	await path([at(-845, 238), home("elder_table", 0.9, 5.5), home("elder_table", 0.9, 1.5), home("elder_table", 0.0, -0.25)])
	for f: String in ["right", "left", "center"]:
		await use(main.DESERT + part.rests[f].found.origin, "DO_TAKE")
		await use(main.DESERT + part.rests[f].placed.origin, "DO_PLACE")
		await wait(0.6)
	await stage("dunes")
	await look("-table")
	await clear_page()
	await path([home("elder_table", 0.9, 1.5), home("elder_table", 0.9, 5.5)])


func leaves_veyrath(first: Vector3) -> void:
	await path([at(-831, 234), at(-823, 241), at(-818, 250), at(-818, 281), at(-836, 305)], true)
	await on(first + Vector3(-0.8, 0, -1.8), 0.35)  # as near as E reaches


func walk_dunes() -> void:
	var g: Node3D = quest.guide
	var first: Vector3 = quest.place("marker_0")
	# out of the village between its houses and yards
	if not main.args.has("from"):
		await leaves_veyrath(first)
	var begins := int(main.args.get("from", 0))  # --from 4: only from that marker on
	if begins > 0:
		quest.bridge.store.state.run_of(quest.bridge.store.token).cairn = begins
		quest.bridge.was = ""
		await until(func() -> bool: return quest.snap.cairn == begins)
		var stone: Vector3 = quest.place("marker_%d" % begins)
		await stand(stone + (quest.State.on_way(begins - 1, 1e6) - stone).normalized() * 1.9, 0.0)
	for i in range(begins, int(quest.State.quest.markers)):
		var m: Vector3 = quest.place("marker_%d" % i)
		await use(m + Vector3.UP * 0.95, "DO_GUST")
		await wait(1.6)
		await look("-called%d" % i)
		var end := Time.get_ticks_msec() + 120000
		var whole: float = quest.State.long(i)
		var shown_ := 0
		var walks_ := 0
		var lost_ := 0
		while Time.get_ticks_msec() < end and g.leg == i:
			var done: float = g.true_.s
			if g.leg == i and g.there and done > 5.0:  # it walks: then one also has to see it
				walks_ += 1
				var mantle: Node3D = g.true_.parts.Mantle
				var off: float = mantle.global_position.distance_to(main.DESERT + g.true_.at(done))
				if not mantle.is_visible_in_tree() or g.true_.seen < 0.9 or g.marks.is_empty() or off > 2.5:
					lost_ += 1
					if lost_ % 300 == 1:
						tell(
							(
								"leg %d at %.1f m: drawn %s, seen %.2f, %d prints, %.1f m from its place, state %d"
								% [i, done, mantle.is_visible_in_tree(), g.true_.seen, g.marks.size(), off, g.state]
							)
						)
			if done > whole - 1.0:
				break
			var eyes: Vector3 = main.DESERT + g.true_.at(done) - walker.position
			var apart := Vector2(eyes.x, eyes.z).length()  # who comes nearer stands in it, and sees nothing
			press(KEY_W, apart > 3.6)
			press(KEY_SHIFT, apart > 7.0)
			steer(Vector2(eyes.x, eyes.z))
			walker.tilt = -0.10
			await main.get_tree().process_frame
			if done > whole * (0.3 + 0.3 * shown_) and shown_ < 3:
				shown_ += 1
				var chest: Vector3 = main.DESERT + g.true_.at(g.true_.s) + Vector3.UP * 1.1
				var cam_: Camera3D = main.get_viewport().get_camera_3d()
				tell(
					(
						"leg %d at %.1f m: it is %.1f m from the eye, on the screen at %.0v of %.0v, behind the eye %s; mantle at %.1v, me at %.1v, turn %.0f"
						% [
							i,
							done,
							chest.distance_to(cam_.global_position),
							cam_.unproject_position(chest),
							main.get_viewport().get_visible_rect().size,
							cam_.is_position_behind(chest),
							g.true_.parts.Mantle.global_position - main.DESERT,
							walker.position - main.DESERT,
							rad_to_deg(walker.turn)
						]
					)
				)
				await look("-leg%d" % i)
		press(KEY_W, false)
		press(KEY_SHIFT, false)
		tell("leg %d: it came to %.0f of %.0f m: %s" % [i, g.true_.s, whole, fine(g.true_.s > whole - 2.0)])
		tell("leg %d: it could not be seen in %d of %d pictures: %s" % [i, lost_, walks_, fine(lost_ == 0 and walks_ > 0)])
		if g.true_.s <= whole - 2.0:
			break  # nothing after it can be right
		var next: Vector3 = quest.place(quest.State.cairn(i + 1))
		await on(next + (walker.position - next).normalized() * Vector3(1, 0, 1) * 1.9, 0.5, 30.0)


func walk_oasis() -> void:
	await on(quest.place("oasis") + Vector3(-1.0, 0, 13.0), 0.6)
	await look_at_(quest.place("oasis") + Vector3(0, 0, 3))
	await look("-water")
	await use(quest.place("oasis") + Vector3(0, 0, 3), "DO_LOOK")
	await stage("oasis")
	for i in 5:
		await wait(2.2)
		await look("-sign%d" % i)
	while quest.vision.t >= 0.0:
		await wait(0.2)


func walk_court(part: Node3D) -> void:
	await clear_page()
	var way: Array = main.dune.place.routes.court
	await path(way.slice(0, 6).map(func(q: Array) -> Vector3: return at(q[0], q[1] - 1.5)), true)
	await path([quest.place("reading_stone") + Vector3(0.3, 0, -2.0)])
	await use(quest.place("reading_stone") + Vector3.UP * 1.1, "DO_READ")
	await stage("court")
	await wait(0.4)
	await clear_page()
	await path(way.slice(6).map(func(q: Array) -> Vector3: return at(q[0], q[1])), true)
	await until_hour(12.0)
	await wait(0.4)
	for w: String in ["moon", "star", "sun"]:
		var rules: GDScript = quest.State
		var from: Vector3 = rules.pivot(w)
		await path([from + (from - rules.cup(w)).normalized() * Vector3(1, 0, 1) * 1.9 + Vector3(0.9, 0, 0)])
		await look_at_(from - Vector3.UP * 0.3)
		await wait(0.3)
		await tap(KEY_E)
		var o: Dictionary = part.court.mirrors[w]
		for axis: Array in [["yaw", KEY_A, KEY_D], ["pitch", KEY_W, KEY_S]]:
			var end := Time.get_ticks_msec() + 40000
			var grows := 0.0  # which key makes it larger, one tries
			while Time.get_ticks_msec() < end:
				var sun: Vector3 = quest.bridge.sun().to
				var t: Vector3 = (sun + (rules.cup(w) - from).normalized()).normalized()
				var goal := rad_to_deg(atan2(t.x, t.z)) if axis[0] == "yaw" else rad_to_deg(asin(t.y))
				var off := wrapf(goal - o[axis[0]], -180.0, 180.0)
				if absf(off) < 0.35:
					break
				if grows == 0.0:
					var before: float = o[axis[0]]
					press(axis[1], true)
					await wait(0.12)
					press(axis[1], false)
					grows = signf(wrapf(o[axis[0]] - before, -180.0, 180.0))
					continue
				var k: Key = axis[1] if off * grows > 0.0 else axis[2]
				press(k, true)
				await wait(clampf(absf(off) / 60.0, 0.02, 1.2))
				press(k, false)
				await main.get_tree().process_frame
		await wait(0.5)
		await look("-" + w)
		await tap(KEY_E)
		await wait(1.0)
		tell("%s has light: %s" % [w, fine(quest.snap.obelisks[w].latched)])
	await stage("seal")


func walk_door(part: Node3D) -> void:
	var way: Array = main.dune.place.routes.door
	await path([quest.place("court") + Vector3(-9, 0, 2)])
	await path(way.slice(1, 6).map(func(q: Array) -> Vector3: return at(q[0], q[1])), true)
	await path([quest.place("solar_seal") + Vector3(-2, 0, 14)], true)
	var gate: Node3D = part.door
	for n: int in [3, 4]:
		var seat: Vector3 = quest.place("leaf_village" if n == 3 else "leaf_shard")
		await path([seat + Vector3(0, 0, 1.9)])
		await use(seat + Vector3(0, 1.5, -0.1), "DO_STONES")
		await wait(1.0)
		var undo := []
		gate.Slides.scramble(n, 18 if n == 3 else 36, undo)
		await look("-leaf%d" % n)
		for k: int in undo:
			click(n, k)
			await wait(0.34)
		await wait(3.5)
	while part.scene < 0.0 and not part.open:
		await main.get_tree().process_frame
	await wait(3.6)
	await look("-opens")
	await until(func() -> bool: return part.open and not walker.rooted)
	await wait(0.4)
	await path([quest.place("stair_top") + Vector3(0, 0, 2.0), quest.place("stair_top") + Vector3(0, 0, -0.6)])
	walker.tilt = -0.4
	await look("-stair")
	press(KEY_W, true)
	await until(func() -> bool: return main.space_at(walker.position) != 2)
	press(KEY_W, false)
	await wait(0.6)
	tell("down the stair and in: %s" % fine(quest.State.in_room(walker.position, "vestibule")))
	await look("-below")
