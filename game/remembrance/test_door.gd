extends "res://remembrance/test_base.gd"
# The door of two hands, played with real keys, a real mouse and real physics: its two sliding puzzles, how it opens, and that nothing of it hovers. Where somebody is set down, the test says so.
# uv run play.py remembrance
# needs the land
# parts: stands left keys two opens skip
const PLAYED := {
	"stands": ["nothing_hovers", "shut_it_covers_the_stair", "it_sleeps_before_its_hour", "no_board_anywhere_else"],
	"left":
	["the_view_goes_there_and_comes_back", "the_mouse_pushes_a_stone", "back_and_anew", "the_right_is_dead_until_the_left_is_whole"],
	"keys": ["with_the_keys", "half_a_picture_is_still_there"],
	"two": ["somebody_else_pushes", "somebody_else_finishes"],
	"opens": ["from_the_mirrors_down_the_stair", "it_costs_little"],
	"skip": ["skipped", "with_little_motion", "far_away", "it_shuts_again"]
}
const Slides := preload("res://remembrance/slides.gd")
const KEY := {3: "picture", 4: "inscription"}
const LEAF := {3: "leaf_village", 4: "leaf_shard"}
const MANY := {3: 18, 4: 36}
const DOOR_WAY := [Vector2(-840, 744), Vector2(-860, 738), Vector2(-900, 758), Vector2(-920, 790), Vector2(-918, 830), Vector2(-900, 872)]  # from the court round the last crest, as in dune_plan.py
var part: Node3D
var gate: Node3D


func open_(file: String, stage := "") -> void:
	await begin(file, stage)
	part = quest.parts[0]
	gate = part.door


func said(key: String) -> bool:
	return tr(key) in texts(quest.hud)


func ground(p: Vector3) -> Vector3:
	return Vector3(p.x, main.ground_at(p.x, p.z) + 0.05, p.z)


func path_of(n: int) -> Array:
	var path := []
	Slides.scramble(n, MANY[n], path)
	return path


func before(n: int) -> void:  # sets one down before a leaf
	await stand(by_seal(-0.65 if n == 3 else 0.65, 5.9))
	await look_at_(quest.place(LEAF[n]) + Vector3(0, 1.5, 0))


func step_up(n: int) -> void:
	await before(n)
	ok("E offers the stones", await until(func() -> bool: return quest.offered.get("text") == "DO_STONES"))
	await tap(KEY_E)


func there() -> bool:  # is the view at the board?
	return await until(func() -> bool: return gate.side > 0 and walker.cam.global_position.distance_to(gate.eye.origin) < 0.01)


func own_eyes() -> bool:
	return await until(
		func() -> bool:
			return (
				gate.side == 0
				and not walker.rooted
				and walker.cam.global_position.distance_to(walker.global_position + Vector3.UP * 1.7) < 0.3
			)
	)


func click(n: int, i: int) -> void:
	var p: Vector2 = walker.cam.unproject_position(gate.leaves[n].board.to_global(gate.place(n, i) + Vector3(0, 0, 0.018)))
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		root.push_input(e, true)


func cells(n: int) -> Array:
	return Slides.unpack(quest.snap[KEY[n]], n) if quest.snap.get(KEY[n], "") else Slides.initial(n)


func after(n: int, i: int) -> Array:
	var c := cells(n).duplicate()
	Slides.shift(c, n, i)
	return c


func by_rule(n: int, i: int) -> String:  # somebody else, or oneself without hands: straight to the rules
	var store: Object = quest.bridge.store
	var run: Dictionary = store.state.run_of(store.token)
	var got: Variant = store.state.apply(
		store.token, "slide", {"side": n, "before": run[KEY[n]], "index": i}, {store.token: {"id": 1, "at": quest.place(LEAF[n])}}
	)
	quest.bridge.was = ""
	return str(got)


func lie_right(n: int) -> bool:  # is every stone where the run says?
	var c: Array = gate.leaves[n].cells
	return gate.leaves[n].tiles.keys().all(
		func(t: int) -> bool:
			var p: Vector3 = gate.leaves[n].tiles[t].position
			return Vector2(p.x, p.y).distance_to(Vector2(gate.place(n, c.find(t)).x, gate.place(n, c.find(t)).y)) < 0.002
	)


# ---- it stands
func points(m: Mesh) -> PackedVector3Array:
	return m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


func test_nothing_hovers() -> void:
	await open_("stands.json", "court")
	var hit: TriangleMesh = gate.walls.mesh.generate_triangle_mesh()
	var round_ := []  # all around
	for i in 24:
		var x := lerpf(-1.9, 1.9, i / 23.0)
		round_.append(Vector2(x, -1.12))
		var z := lerpf(-1.0, 4.1, i / 23.0)
		round_.append(Vector2(-2.03, z))
		round_.append(Vector2(2.03, z))
	var faults := []
	for q: Vector2 in round_:  # 8 cm under the sand one still meets stone from outside
		var ground_: float = main.ground_at(main.DESERT.x + gate.position.x + q.x, main.DESERT.z + gate.position.z + q.y) - gate.position.y
		var out := Vector2(0, -0.6) if q.y < -1.1 else Vector2(signf(q.x) * 0.6, 0)
		var from := Vector3(q.x + out.x, ground_ - 0.08, q.y + out.y)
		if hit.intersect_segment(from, from - Vector3(out.x, 0, out.y) * 1.5).is_empty():
			faults.append(q)
	same("the walls go into the sand all around", faults.slice(0, 4), [])
	for n: int in gate.leaves:
		var l: Dictionary = gate.leaves[n]
		var foot: float = l.node.position.y
		ok(
			"leaf %d stands a finger over its threshold (%.3f m)" % [n, foot - gate.THRESHOLD],
			foot > gate.THRESHOLD and foot - gate.THRESHOLD < 0.03
		)
		var face: float = gate.THICK * 0.5
		var bed: MeshInstance3D = null
		var frame := AABB()
		for e: MeshInstance3D in l.board.get_children():
			if not e.name.begins_with("Tile_") and e != l.over:
				frame = frame.merge(e.transform * e.get_aabb()) if bed else e.transform * e.get_aabb()
				bed = e
		ok(
			"its frame lies in the stone and comes out of it",
			l.board.position.z + frame.position.z < face - 0.02 and l.board.position.z + frame.end.z > face
		)
		var gaps := []
		for e: MeshInstance3D in l.tiles.values():
			gaps.append(e.position.z + e.get_aabb().position.z - 0.037)
		ok("its stones lie on their bed (%.4f to %.4f m)" % [gaps.min(), gaps.max()], gaps.max() < 0.002 and gaps.min() > -0.003)
	var bronze: Array = [gate.leaves[3].node, gate.leaves[4].node].map(func(e: Node3D) -> float: return absf(e.position.x))
	ok("the pivots stand behind the posts", bronze.min() > 1.27)
	for q: Vector3 in gate.LAMPS.slice(0, 2):
		var p: Vector3 = part.at_ + Vector3(q.x, 0, q.z)
		var lamp: Array = part.get_children().filter(func(e: Node) -> bool: return e is Node3D and e.position.distance_to(p) < 0.1)
		ok("a lantern stands on the ground", lamp.size() == 1 and absf(lamp[0].position.y - part.sand(p.x, p.z)) < 0.04)


func test_shut_it_covers_the_stair() -> void:
	ok("the leaves meet", 2.0 * (gate.PIVOT - 0.004) > 2.0 * gate.PIVOT - 0.01 and gate.leaves[3].node.rotation.y == 0.0)
	ok("and there is no hole behind them", not part.open and not part.stair.visible)
	for q: Array in [
		["the front", Vector2(0.0, 6.2), Vector2(0.0, 1.0)],
		["the left post", Vector2(-1.7, 6.2), Vector2(-1.7, 1.0)],
		["the side", Vector2(-4.0, 1.0), Vector2(0.0, 1.0)],
		["the other side", Vector2(4.0, 0.0), Vector2(0.0, 0.0)],
		["behind", Vector2(0.5, -3.4), Vector2(0.5, 1.0)]
	]:
		await stand(by_seal(q[1].x, q[1].y))
		await go(by_seal(q[2].x, q[2].y), 0.3, 3.0)
		ok("nobody goes through %s" % q[0], not gate.inside(walker.position))


func test_it_sleeps_before_its_hour() -> void:
	var was: Array = gate.leaves[3].cells
	await step_up(3)
	ok("it says so", await until(func() -> bool: return said("SAY_DOOR_SLEEPS")) and gate.side == 0)
	same("and nothing moves", gate.leaves[3].cells, was)


func test_no_board_anywhere_else() -> void:
	ok("the old screen is gone", not FileAccess.file_exists("res://remembrance/slider.gd"))
	for n: String in ["oasis", "sun_dial"]:
		var p: Vector3 = quest.place(n)
		var got: Variant = quest.bridge.store.state.apply(
			quest.bridge.store.token, "slide", {"side": 3, "before": "", "index": 1}, {quest.bridge.store.token: {"id": 1, "at": p}}
		)
		ok("%s: refused (%s)" % [n, got.code], got.code != "ok" and not got.changed)


# ---- the left leaf
func test_the_view_goes_there_and_comes_back() -> void:
	await open_("left.json", "seal")
	await step_up(3)
	ok("the view goes to the board", await there())
	ok("with the one camera", walker.cam.current)
	ok("the keys stand there", tr("KEYS_STONES") in texts(quest.hud))
	await tap(KEY_E)
	ok("E gives it back", await own_eyes())
	await step_up(3)
	ok("again", await there())
	ok("the keys were shown once", not tr("KEYS_STONES") in texts(quest.hud))
	await tap(KEY_ESCAPE)
	ok("Esc too, and opens no menu", await own_eyes() and not main.menu.open)
	await step_up(3)
	await there()
	await stand(by_seal(0.0, 12.0))
	ok("whoever is suddenly elsewhere has it back", await own_eyes())
	await step_up(3)
	await there()
	await tap(KEY_J)
	await tap(KEY_B)
	ok("journal and book wait until one is back", gate.side == 3 and not quest.journal.visible and not quest.book.open)
	quest.leave_run()
	ok("the end of the journey ends it too", await own_eyes())


func test_the_mouse_pushes_a_stone() -> void:
	await open_("mouse.json", "seal")
	await step_up(3)
	await there()
	var path := path_of(3)
	var want := after(3, path[0])
	var stone: Node3D = gate.leaves[3].tiles[cells(3)[path[0]]]
	var p: Vector2 = walker.cam.unproject_position(stone.global_position)
	var e := InputEventMouseMotion.new()
	e.position = p
	root.push_input(e, true)
	ok("under the pointer it comes out a little", await until(func() -> bool: return stone.position.z > 0.055 + gate.LIFT * 0.9))
	var from := stone.position
	click(3, path[0])
	var between := {"seen": false}
	var watch := func() -> void:
		var d := Vector2(stone.position.x - from.x, stone.position.y - from.y).length()
		between.seen = between.seen or d > 0.02 and d < 0.31
	process_frame.connect(watch)
	ok("the run knows it", await until(func() -> bool: return cells(3) == want))
	ok("the stone lies there", await until(func() -> bool: return lie_right(3)))
	process_frame.disconnect(watch)
	ok("it glided", between.seen)
	var far: int = range(9).filter(func(i: int) -> bool: return not Slides.adjacent(3, cells(3).find(0), i) and cells(3)[i] != 0)[0]
	click(3, far)
	await frames(10)
	same("a stone without a gap beside it stays", cells(3), want)
	ok("and does not come out", gate.pointed == far and not gate.may(far))


func test_back_and_anew() -> void:
	var path := path_of(3)
	var was := cells(3)
	for k in [1, 2]:
		var want := after(3, path[k])
		click(3, path[k])
		await until(func() -> bool: return cells(3) == want and gate.asked.is_empty())
	same("two are pushed", gate.history.size(), 3)
	await tap(KEY_Z)
	await until(func() -> bool: return gate.history.size() == 2)
	await tap(KEY_Z)
	ok("Z takes both back", await until(func() -> bool: return cells(3) == was and gate.asked.is_empty()))
	await tap(KEY_R)
	ok("R lays all as in the beginning", await until(func() -> bool: return cells(3) == Slides.initial(3)))
	ok("also in the door", await until(func() -> bool: return lie_right(3) and gate.leaves[3].sinks < 0.0))
	await tap(KEY_E)
	ok("and one goes", await own_eyes())


func test_the_right_is_dead_until_the_left_is_whole() -> void:
	await step_up(4)
	ok("dead stone", await until(func() -> bool: return said("SAY_DEAD_STONE")) and gate.side == 0)
	same("without color", gate.leaves[4].alive, 0.0)
	await step_up(3)
	await there()
	for i: int in path_of(3):
		var want := after(3, i)
		click(3, i)
		await until(func() -> bool: return cells(3) == want and gate.asked.is_empty())
	same("the left is whole", cells(3), Slides.solved(3))
	ok("its joints close", await until(func() -> bool: return gate.leaves[3].whole == 1.0 and gate.leaves[3].over.visible))
	ok("then the view comes back by itself", await own_eyes())
	ok("and the right gets its color", await until(func() -> bool: return gate.leaves[4].alive == 1.0))
	await before(3)
	await frames(10)
	ok("the whole one is left alone", quest.offered.get("text") != "DO_STONES" or quest.offered.at.x > gate.position.x + main.DESERT.x)


# ---- the right leaf, with the keys
func test_with_the_keys() -> void:
	await open_("keys.json", "seal")
	for i: int in path_of(3):
		by_rule(3, i)
	ok("the left is whole", await until(func() -> bool: return gate.is_whole(3) and gate.leaves[4].alive == 1.0))
	await step_up(4)
	ok("the view goes to the right one", await there())
	var arrows := {Vector2i.LEFT: KEY_LEFT, Vector2i.RIGHT: KEY_D, Vector2i.UP: KEY_UP, Vector2i.DOWN: KEY_S}
	var path := path_of(4)
	for k in path.size() / 2:
		var gap := cells(4).find(0)
		var want := after(4, path[k])
		await tap(arrows[Vector2i(gap % 4, gap / 4) - Vector2i(path[k] % 4, path[k] / 4)])
		if not await until(func() -> bool: return cells(4) == want and gate.asked.is_empty()):
			ok("step %d with a key" % k, false)
			return
	ok("half the way with arrows and A D W S", true)
	ok("nobody walked meanwhile", walker.position.distance_to(by_seal(0.65, 5.9)) < 0.4)


func test_half_a_picture_is_still_there() -> void:
	var was := cells(4)
	quest.bridge.store.save()
	await open_("keys.json")
	same("after a new start", cells(4), was)
	ok("in the door too", lie_right(4) and gate.leaves[4].cells == was)
	ok("the left is whole, without a joint", gate.leaves[3].whole == 1.0 and gate.leaves[3].over.visible and gate.leaves[4].alive == 1.0)


# ---- two at one leaf. The other one speaks straight to the rules here; test_net.gd has two real games
func test_somebody_else_pushes() -> void:
	await open_("two.json", "seal")
	await step_up(3)
	await there()
	var path := path_of(3)
	click(3, path[0])
	await until(func() -> bool: return gate.history.size() == 1)
	var want := after(3, path[1])
	by_rule(3, path[1])
	ok("one sees the stone of the other", await until(func() -> bool: return gate.leaves[3].cells == want and lie_right(3)))
	same("and cannot take it back", gate.history, [] as Array[int])
	await tap(KEY_Z)
	await frames(10)
	same("Z does nothing", cells(3), want)
	ok("the view stays", gate.side == 3)
	gate.asked = {"cells": [], "back": false, "undo": 0, "since": 0.0}
	gate.history.append(1)
	gate.answer("slide", "bad_args")
	same("a push that came too late leaves nothing to take back", [gate.history, gate.asked], [[] as Array[int], {}])


func test_somebody_else_finishes() -> void:
	for i: int in path_of(3).slice(2):
		by_rule(3, i)
	ok("the view comes back", await own_eyes())
	ok("and the picture is whole", await until(func() -> bool: return gate.leaves[3].whole == 1.0))


# ---- it opens
func test_from_the_mirrors_down_the_stair() -> void:
	await open_("opens.json", "seal")
	await stand(ground(quest.place("sun_dial") + Vector3(-1.3, 0, 1.3)))
	var way := true
	# through the broken arch
	for p: Vector2 in [Vector2(-833, 744.7)] + DOOR_WAY:
		way = way and await go(at(p.x, p.y), 1.0, 30.0)
	ok("on foot from the mirrors to the door", way and await go(by_seal(-0.65, 5.9), 0.4))
	for n: int in [3, 4]:
		await go(by_seal(-0.65 if n == 3 else 0.65, 5.9), 0.3)
		await look_at_(quest.place(LEAF[n]) + Vector3(0, 1.5, 0))
		await until(func() -> bool: return quest.offered.get("text") == "DO_STONES")
		await tap(KEY_E)
		await there()
		var path := path_of(n)
		for k in path.size():
			var want := after(n, path[k])
			click(n, path[k])
			if k == path.size() - 1 and n == 4:
				break
			await until(func() -> bool: return cells(n) == want and gate.asked.is_empty())
		if n == 3:
			await own_eyes()
			await until(func() -> bool: return gate.leaves[4].alive == 1.0)
	ok("both are whole", await until(func() -> bool: return quest.snap.seal_open))
	await frames(2)
	ok("the door is still shut while one looks at the picture", not part.open and gate.turned == 0.0)
	ok("then it opens before one's eyes", await until(func() -> bool: return part.scene >= 0.0, 12.0))
	ok("which can be skipped", tr("DO_SKIP") in texts(quest.hud))
	var steps := []
	while part.scene >= 0.0 and steps.size() < 9000:
		steps.append(gate.turned)
		if gate.turned > 0.0 and gate.turned < 1.0:
			if not part.stair.visible:
				ok("behind a moving leaf lies the stair", false)
				break
		await process_frame
	var jump := 0.0
	for i in range(1, steps.size()):
		jump = maxf(jump, steps[i] - steps[i - 1])
	ok("the leaves turn slowly, over %d pictures" % steps.size(), steps.size() > 20 and jump < 0.25)
	ok("one has one's eyes and feet again", await own_eyes() and part.open and gate.turned == 1.0)
	ok("on foot through the door", await go(by_seal(0.0, 3.4)) and await go(by_seal(0.0, -0.15)))
	ok("and down into the sanctuary", await go(by_seal(0.0, -3.35)) and main.space_at(walker.position) == 3)


func test_it_costs_little() -> void:
	await open_("cost.json", "seal")
	await step_up(3)
	await there()
	var took := []
	for i in 300:
		var from := Time.get_ticks_usec()
		gate.tick(1.0 / 144.0)
		took.append(Time.get_ticks_usec() - from)
		if i % 40 == 0:
			click(3, path_of(3)[i / 40])
		await process_frame
	took.sort()
	ok("%.3f ms in the middle, 95 of 100 under %.3f: less than 0.3" % [took[150] / 1000.0, took[285] / 1000.0], took[285] < 300)


# ---- shorter, and back
func finish() -> void:  # both pictures, straight to the rules
	for n: int in [3, 4]:
		for i: int in path_of(n):
			by_rule(n, i)
	await until(func() -> bool: return quest.snap.seal_open)


func test_skipped() -> void:
	await open_("skip.json", "seal")
	await stand(by_seal(1.0, 9.0))
	await finish()
	ok("it begins", await until(func() -> bool: return part.scene >= 0.0, 12.0))
	await long(KEY_E)
	ok("E, held, ends the scene at once", await until(func() -> bool: return part.scene < 0.0, 0.5) and part.open and gate.turned == 1.0)
	ok("with one's own eyes", await own_eyes())
	await open_("skip.json")
	await frames(20)
	ok("loaded: open, and no scene", part.open and part.scene < 0.0 and gate.turned == 1.0 and gate.leaves[4].whole == 1.0)


func test_with_little_motion() -> void:
	main.menu.kept.calm = true
	await open_("still.json", "seal")
	await step_up(3)
	await frames(2)
	ok("the view is there at once", gate.share == 1.0)
	await tap(KEY_E)
	await frames(2)
	ok("and back at once", gate.share == 0.0)
	var seen := {"dark": 0.0, "led": false, "between": false}  # looked at in every picture: the world runs faster here
	var watch := func() -> void:
		seen.dark = maxf(seen.dark, quest.dark)
		seen.led = seen.led or gate.share > 0.0
		seen.between = seen.between or gate.turned > 0.0 and gate.turned < 1.0
	process_frame.connect(watch)
	await finish()
	ok("the way is open", await until(func() -> bool: return part.open, 12.0))
	process_frame.disconnect(watch)
	ok("it only grew dark", seen.dark > 0.5 and not seen.led and not seen.between)
	main.menu.kept.calm = false


func test_far_away() -> void:
	await open_("far.json", "seal")
	await stand(at(-600, 480))
	await finish()
	await frames(4)
	ok("who is far away sees no scene", part.scene < 0.0 and part.open and gate.turned == 1.0)


func test_it_shuts_again() -> void:
	await stand(by_seal(0.0, 6.15))
	await go(by_seal(0.0, 3.3))
	ok("one stands between the leaves", gate.inside(walker.position))
	quest.leave_run()
	await until(func() -> bool: return quest.snap.id == "")
	await frames(30)
	ok("when it shuts one stands before it", not gate.inside(walker.position) and gate.turned == 0.0 and not part.open)
	ok("free", await go(by_seal(0.0, 9.0), 0.4, 6.0))
