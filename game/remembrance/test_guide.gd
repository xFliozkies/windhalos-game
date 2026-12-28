extends "res://remembrance/test_base.gd"
# The one who goes ahead over the dunes, followed on real feet from Veyrath to the water. In each picture its feet, its way and what stands beside it are measured anew.
# uv run play.py remembrance
# needs the land
# parts: walking running standing away reload
const PLAYED := {
	"walking": ["on_foot_from_the_first_marker_to_the_water"],
	"running": ["somebody_runs_ahead_of_it"],
	"standing": ["somebody_stands_still_in_the_middle"],
	"away": ["somebody_walks_away_and_comes_back", "it_goes_when_nobody_wants_it"],
	"reload": ["each_leg_begins_again_after_loading"]
}
var guide: Node3D
var seen := {}  # the worst of everything, see watch()
var before := [{}, {}]
var query := PhysicsShapeQueryParameters3D.new()


func open_(file: String, stage := "") -> void:
	await begin(file, stage)
	guide = quest.guide
	seen = {"pictures": 0, "stood": 0, "off": 0.0, "slid": 0.0, "steep": 0.0, "stuck": [], "jump": 0.0, "at": Vector3.INF, "apart": 0.0}
	before = [{}, {}]
	var ball := SphereShape3D.new()
	ball.radius = 0.3
	query.shape = ball
	query.collision_mask = main.ROCK
	if not process_frame.is_connected(watch):
		process_frame.connect(watch)


func sand(p: Vector3) -> float:  # what one sees: two flat triangles in each square metre (land/mesh.py, tris())
	var x := floorf(p.x)
	var z := floorf(p.z)
	var u := p.x - x
	var v := p.z - z
	var h := func(i: float, j: float) -> float: return main.ground_at(x + i + main.DESERT.x, z + j + main.DESERT.z)
	if u + v < 1.0:
		return h.call(0.0, 0.0) * (1.0 - u - v) + h.call(1.0, 0.0) * u + h.call(0.0, 1.0) * v
	return h.call(1.0, 1.0) * (u + v - 1.0) + h.call(0.0, 1.0) * (1.0 - u) + h.call(1.0, 0.0) * (1.0 - v)


func watch() -> void:
	if guide == null or not is_instance_valid(guide) or guide.true_ == null or guide.true_.seen < 0.5 or guide.true_.line.is_empty():
		before = [{}, {}]
		seen.at = Vector3.INF
		return
	var g: Node3D = guide.true_
	seen.pictures += 1
	var at_: Vector3 = g.at(g.s)
	if seen.at.is_finite():
		seen.jump = maxf(seen.jump, at_.distance_to(seen.at))
	seen.at = at_
	seen.steep = maxf(
		seen.steep, absf(rad_to_deg(atan(g.at(g.s + 0.5).y - g.at(g.s - 0.5).y))) if g.s > 1.0 and g.s < g.line.size() - 2.0 else 0.0
	)
	var host: Dictionary = quest.bridge.store.state.guides.get(quest.snap.id, {})
	if not host.is_empty() and host.leg == guide.leg:
		seen.apart = maxf(seen.apart, absf(host.s - g.s))
	query.transform = Transform3D(Basis(), at_ + main.DESERT + Vector3.UP * 0.9)
	var hits := walker.get_world_3d().direct_space_state.intersect_shape(query, 1)
	if not hits.is_empty():
		seen.stuck.append("%.1v" % at_)
	for f in 2:
		var foot: Dictionary = g.feet[f]
		var boot: Node3D = g.parts["BootL" if f == 0 else "BootR"]
		var j := floori((g.s / guide.STEP - f + guide.REST) / 2.0)
		var stands: bool = foot.get("walks", false) and g.walking(f).down
		if stands:
			var sole: Vector3 = boot.transform * Vector3(0, -guide.ANKLE, 0.13 if foot.tip > 0.0 else -0.09)
			seen.off = maxf(seen.off, absf(sole.y - sand(sole)))
			seen.stood += 1
			if before[f].get("j", -1) == j:
				seen.slid = maxf(seen.slid, (foot.at as Vector3).distance_to(before[f].at))
		before[f] = {"j": j, "at": foot.at} if stands else {}


func judge(what: String) -> void:
	process_frame.disconnect(watch)
	print("  %s: %s" % [what, seen])
	ok("%s: many pictures were looked at" % what, seen.pictures > 200 and seen.stood > 200)
	ok("its feet are on the sand one sees, %.1f cm off at most" % (seen.off * 100.0), seen.off < 0.05)
	ok("and do not slide, %.1f cm at most" % (seen.slid * 100.0), seen.slid < 0.01)
	ok("never steeper than %.1f degrees" % seen.steep, seen.steep <= 22.0)
	same("through no stone, house or trunk", seen.stuck.slice(0, 3), [])
	ok("never further than %.2f m from where the host has it" % seen.apart, seen.apart < 1.0)
	same("nobody can bump into it", guide.find_children("*", "CollisionObject3D", true, false).size(), 0)


func calls(i: int) -> void:
	var stone: Vector3 = quest.place("marker_%d" % i)
	var aside: Vector3 = quest.State.on_way(i, 0.0) - stone
	await go(stone + Vector3(aside.x, 0, aside.z).normalized() * 2.0, 0.4, 20.0)
	await until(func() -> bool: return Vector2(walker.velocity.x, walker.velocity.z).length() < 0.05, 2.0)
	await look_at_(quest.place("marker_%d" % i) + Vector3.UP * 0.95)
	await tap(KEY_E)
	if quest.offered.is_empty():
		print(
			(
				"    nothing is offered at %.1v, the stone at %.1v, snap %s"
				% [
					walker.position - main.DESERT,
					stone - main.DESERT,
					[quest.snap.cairn, quest.hud.card.visible, walker.held, main.menu.open]
				]
			)
		)
	ok("leg %d: it comes" % i, await until(func() -> bool: return guide.there and guide.leg == i))


func behind(good: Callable, seconds: float, near := 4.0) -> bool:  # walks after it until good
	var end := Engine.get_physics_frames() + int(seconds * 120)
	while not good.call() and Engine.get_physics_frames() < end:
		var to: Vector3 = guide.true_.at(guide.true_.s) + main.DESERT - walker.position
		walker.turn = atan2(-to.x, -to.z)
		press(KEY_W, Vector2(to.x, to.z).length() > near)
		await physics_frame
	press(KEY_W, false)
	return good.call()


func reached(i: int) -> Callable:
	return func() -> bool: return quest.snap.cairn > i


func test_on_foot_from_the_first_marker_to_the_water() -> void:
	await open_("walk.json", "dunes")
	await stand(quest.State.on_way(0, 0.0) + Vector3(0, 0.1, -3.0))
	for i in 6:
		await calls(i)
		ok("leg %d: it leads to the end" % i, await behind(func() -> bool: return guide.state & 2, 110.0))
		await go(quest.place(quest.State.cairn(i + 1)), 2.2, 9.0)
		ok("and there stands the next stone", await until(reached(i)))
	ok("the last one is the water", quest.State.to_shore(walker.position) < quest.State.quest.reach.inspect_oasis)
	same("the book says so", quest.task(), tr("EXPEDITION_FOLIO_TASK_WATER"))
	judge("walking")


func test_somebody_runs_ahead_of_it() -> void:
	await open_("run.json", "dunes")
	await stand(quest.State.on_way(0, 0.0) + Vector3(0, 0.1, -3.0))
	for i in 3:
		await calls(i)
		await until(func() -> bool: return guide.true_.s > 6.0)
		press(KEY_SHIFT, true)
		var ok_ := true
		for m in range(12, int(quest.State.long(i)), 6):
			ok_ = ok_ and await go(quest.State.on_way(i, m), 1.5, 8.0)
		press(KEY_SHIFT, false)
		ok_ = ok_ and await go(quest.State.on_way(i, quest.State.long(i)), 1.5, 8.0)
		ok("leg %d: whoever runs is there first" % i, ok_ and await until(reached(i)))
		ok("and it still comes after", await until(func() -> bool: return guide.state & 2, 80.0))
	judge("running")


func test_somebody_stands_still_in_the_middle() -> void:
	await open_("stand.json", "dunes")
	await stand(quest.State.on_way(0, 0.0) + Vector3(0, 0.1, -3.0))
	await calls(0)
	await behind(func() -> bool: return guide.true_.s > 60.0, 60.0)
	ok("it stops", await until(func() -> bool: return guide.idle > 1.0, 12.0))
	var far: float = (guide.true_.at(guide.true_.s) + main.DESERT).distance_to(walker.position)
	ok("%.1f m ahead" % far, far > 11.0 and far < 15.5)
	var s: float = guide.true_.s
	ok("it turns round to whoever stands there", await until(func() -> bool: return looks() < 0.2, 6.0))
	ok("after a while it points on", await until(func() -> bool: return guide.true_.arm > 0.95, 9.0))
	await wait_(8.0)
	ok("and does not go on alone", absf(guide.true_.s - s) < 0.3)
	ok("until one comes", await behind(func() -> bool: return guide.true_.s > s + 20.0, 30.0))
	judge("standing")


func looks() -> float:  # radians between its front and the player
	var g: Node3D = guide.true_
	return absf(wrapf(guide.turn_to(g.at(g.s) + main.DESERT, walker.position) - g.face, -PI, PI))


func wait_(seconds: float) -> void:  # of the game
	await create_timer(seconds).timeout


func test_somebody_walks_away_and_comes_back() -> void:
	await open_("away.json", "dunes")
	await stand(quest.State.on_way(0, 0.0) + Vector3(0, 0.1, -3.0))
	await calls(0)
	await behind(func() -> bool: return guide.true_.s > 50.0, 60.0)
	var there := walker.position
	await go(there + Vector3(-24, 0, -12), 0.6, 12.0)
	ok("it waits", guide.there and guide.true_.v < 0.1)
	var s: float = guide.true_.s
	await go(there, 0.6, 12.0)
	ok("and goes on with whoever comes back", await behind(func() -> bool: return guide.true_.s > s + 15.0, 30.0))
	judge("away and back")


func test_it_goes_when_nobody_wants_it() -> void:
	await stand(quest.place("elder_table") + Vector3(0, 0.1, 3.0))
	ok("nobody near for long: it is gone", await until(func() -> bool: return not guide.there and not guide.true_.visible, 60.0))
	ok("and at last its steps", await until(func() -> bool: return guide.marks.is_empty(), 40.0))
	await stand(quest.State.on_way(0, 0.0) + Vector3(0, 0.1, -3.0))
	await calls(0)
	ok("at the stone one calls it again", guide.true_.s < 3.0)
	quest.do("leave_run")
	ok("without a journey there is no guide", await until(func() -> bool: return not guide.true_.visible and guide.marks.is_empty()))


func test_each_leg_begins_again_after_loading() -> void:
	await open_("reload.json", "dunes")
	for i in 6:
		await stand(quest.State.on_way(i, 0.0) + Vector3(0, 0.1, -0.6))
		quest.do("request_gust", {"marker": i})
		await until(func() -> bool: return guide.there and guide.true_.s > 1.0)
		process_frame.disconnect(watch)
		await open_("reload.json")
		same(
			"in the middle of leg %d the game is closed: the last stone is kept" % i,
			[quest.snap.stage, quest.snap.cairn, guide.there],
			["dunes", i, false]
		)
		quest.do("request_gust", {"marker": i})
		ok("and from there one is led again", await until(func() -> bool: return guide.there and guide.leg == i and guide.true_.s > 1.0))
		await stand(quest.place(quest.State.cairn(i + 1)) + Vector3(1.6, 0.1, 0.6))
		ok("to the next", await until(reached(i)))
	process_frame.disconnect(watch)
