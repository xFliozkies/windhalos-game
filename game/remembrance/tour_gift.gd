extends "res://remembrance/test_base.gd".Tour
# Pictures of the guardian's gift: uv run play.py --quest-tour DIR --part gift [--quality low] [--calm] [--gift poses,scene,rooms,cost]
# loaded: with --quest kingdom, as it stands after loading. fades: how it comes with little motion. poses: the figure from 2, 5 and 15 m in each of them. scene: as it is played. flow: the same without pictures, says when one was slow. rooms: before and after. cost: how long a picture takes. Each part by itself, a tour ends after 150 seconds.
const LOOKS := [["2m", 2.0, 25.0], ["5m", 5.0, -30.0], ["15m", 15.0, 8.0]]  # metres from the figure, degrees to the side


func see() -> void:
	var wanted: String = main.args.get("gift", "scene")
	for p: String in wanted.split(","):
		await call(p)


var own: Array[float] = []  # milliseconds the quest itself took in each picture. What other programs do hardly touches it
var worst := []


func clock() -> void:
	super()
	if not quest.is_processing():  # in flow() it is called from here
		var began := Time.get_ticks_usec()
		quest._process(main.get_process_delta_time())
		own.append((Time.get_ticks_usec() - began) / 1000.0)
		if own[-1] > 4.0:
			worst.append("%.1f at t %.2f, since %.2f, z %.0f" % [own[-1], gift().t, gift().since, gift().me().z])


func told(what: String) -> void:
	var sum := 0.0
	for x in own:
		sum += x
	tell(
		(
			"%s: the quest took %.2f ms in the middle and %.1f ms at most, of %d pictures"
			% [what, sum / maxi(own.size(), 1), own.max(), own.size()]
		)
	)
	tell("  over 4 ms: %s" % [worst.slice(0, 8)])
	own.clear()
	worst.clear()
	fresh(what)


func under(x: float, z: float, to: Vector3, y := 0.05) -> void:  # y: metres over the floor, for pictures
	var s: Vector3 = main.SANCTUARY
	walker.position = s + Vector3(x, y, z)
	walker.velocity = Vector3.ZERO
	walker.step_y = walker.position.y
	walker.reset_physics_interpolation()
	await wait(0.2)
	await look_at_(s + to)


func gift() -> Node3D:
	return quest.get_node("gift")


func poses() -> void:
	await begin("guardian")
	var g := gift()
	await under(0.0, -66.0, Vector3(0, 2.0, -84))
	await wait(0.5)
	g.t = 1e3  # no scene, only the figure
	quest.hud.hide()
	for pose: String in ["wake", "kneel", "offer", "rest"]:
		g.trial.aligned = 1.0
		g.figure.be(pose)
		g.figure.show_(1.0)
		for l: Array in LOOKS:
			var a: float = deg_to_rad(l[2])
			var at: Vector3 = g.STANDS + Vector3(sin(a), 0, cos(a)) * (float(l[1]) + 1.2)
			await under(at.x, at.z, g.STANDS + Vector3(0, 2.9 if pose == "wake" else 2.2, 0.4))
			await shot("%s-%s" % [pose, l[0]])
	var back: Vector3 = g.STANDS + Vector3(2.6, 0, -2.2)
	await under(back.x, back.z, g.STANDS + Vector3(0, 2.2, 0))
	await shot("rest-behind")


func fades() -> void:
	await begin("guardian")
	var g := gift()
	await under(1.6, -78.6, g.STANDS + Vector3(0, 2.2, 0.4))
	await wait(0.5)
	g.t = 1e3
	quest.hud.hide()
	for much: float in [0.2, 0.5, 0.97, 1.0]:
		g.figure.be("offer")
		g.figure.show_(much)
		await wait(0.2)
		await shot("fade-%.2f" % much)


func loaded() -> void:  # with --quest kingdom: as it stands after the loading picture, nothing told anew
	var g := gift()
	tell("restored: %s" % fine(g.glow == 1.0 and g.gate.open and g.figure.pose == "rest" and g.figure.visible))
	tell("the stone at the oasis is there: %s" % fine(quest.get_node("desert").back.node.visible))
	await under(3.0, -76.0, Vector3(0, 2.0, -86))
	await wait(3.5)
	await shot("loaded")


func scene() -> void:
	await begin("guardian")
	var g := gift()
	await under(0.6, -73.0, Vector3(0, 2.4, -84))
	slow = 0.0
	var last := 0.0
	for s: float in [0.8, 2.6, 4.0, 5.6, 7.6, 9.4, 11.0, 13.0]:
		await wait(maxf(s - last, 0.05))
		last = s
		fresh("scene at %.1f s, pose %s" % [g.t, g.figure.pose])
		await shot("s%04.1f" % s)
	var end := Time.get_ticks_msec() + 9000
	while not g.offered and Time.get_ticks_msec() < end:
		await wait(0.1)
	await go(main.SANCTUARY + Vector3(0, 0, -80.5))
	await look_at_(main.SANCTUARY + g.trial.REST_AT + Vector3.UP * 0.6)
	tell("F offers: %s" % quest.offered.get("text", "FAULT, nothing"))
	await shot("t1-hands")
	fresh("walked to the hands")
	await tap(KEY_F)
	await wait(0.3)
	await shot("t2-taken")
	await wait(1.6)
	await shot("t3-page")
	tell("stage %s, rewarded %s" % [quest.snap.stage, quest.snap.mine.rewarded])
	await tap(KEY_F)
	await under(4.2, -80.0, Vector3(0, 1.8, -90))
	fresh("the gift")
	for k in 4:
		await wait(0.9)
		await shot("u%d-gate" % k)
	fresh("the gate")
	await under(1.6, -87.4, Vector3(0, 1.4, -89.6))
	await shot("u5-gate-near")
	await under(0.3, -68.0, Vector3(0, 2.4, -84))
	await wait(3.0)
	await shot("u6-whole")
	fresh("the restored room")


func flow() -> void:  # saving a picture holds the game up, so here there is none
	await begin("guardian")
	var g := gift()
	await under(0.6, -73.0, Vector3(0, 2.4, -84))
	was = 0
	fresh("before")
	quest.set_process(false)
	var end := Time.get_ticks_msec() + 25000
	while not g.offered and Time.get_ticks_msec() < end:
		await wait(0.1)
	told("the scene")
	await go(main.SANCTUARY + Vector3(0, 0, -80.5))
	await look_at_(main.SANCTUARY + g.trial.REST_AT + Vector3.UP * 0.6)
	await tap(KEY_F)
	await wait(2.5)
	await tap(KEY_F)
	told("the gift")
	await under(4.2, -80.0, Vector3(0, 1.8, -90))
	await wait(7.0)
	told("gate and light")
	for i in 2:
		for q: Array in [[0.0, -66.0], [0.0, -57.0], [0.0, -44.0], [0.0, -27.0], [0.0, -15.0], [0.0, 0.0]]:
			await under(q[0], q[1], Vector3(0, 1.6, q[1] - 8.0))
			await wait(1.6)
		told("through all rooms, round %d" % (i + 1))
	quest.set_process(true)


func rooms() -> void:
	var places := [
		["vestibule", 2.4, 2.6, Vector3(-1, 1.0, -4)],
		["hall", 0.6, -5.6, Vector3(-1.0, 1.8, -20)],
		["hall2", -4.0, -24.0, Vector3(6.0, 1.6, -12)],
		["echo", 3.0, -31.6, Vector3(-3, 1.2, -48)],
		["echo2", -8.0, -55.0, Vector3(6, 1.6, -40)],
		["trial", 1.4, -64.0, Vector3(-2, 2.0, -84)],
		["trial2", -11.0, -84.0, Vector3(6, 1.6, -72)]
	]
	for stage: String in ["guardian", "kingdom"]:
		quest.hud.hide()
		await stand(quest.place("stair_top") + Vector3(0, 0, 3), 0.0)
		await begin(stage)
		for q: Array in places:
			await under(q[1], q[2], q[3])
			if stage == "guardian":
				gift().t = -1.0
				gift().figure.show_(0.0)
			await wait(3.2 if stage == "kingdom" else 0.2)
			await shot("%s-%s" % [q[0], "before" if stage == "guardian" else "after"])
	await stand(gift_stone() + Vector3(-1.9, 0, 1.0), 0.0)
	await look_at_(gift_stone() + Vector3.UP * 0.3)
	quest.hud.show()
	await wait(0.4)
	await shot("oasis-near")
	tell("at the oasis F offers: %s" % quest.offered.get("text", "FAULT, nothing"))
	await stand(gift_stone() + Vector3(-7.0, 0, 6.0), 0.0)
	await look_at_(gift_stone() + Vector3.UP * 0.3)
	await shot("oasis-far")


func gift_stone() -> Vector3:
	return quest.get_node("desert").stone_at()


func cost() -> void:  # on the graphics card. In turns with and without the figure, six times each, and the best of them: a laptop is not always equally fast
	RenderingServer.viewport_set_measure_render_time(main.get_viewport().get_viewport_rid(), true)
	tell("window %s, %s" % [main.get_viewport().get_visible_rect().size, main.level])
	await begin("guardian")
	await under(0.0, -66.0, Vector3(0, 2.0, -84))
	gift().t = 1e3
	gift().figure.be("offer")
	for q: Array in [["18 m", -66.0, 1.0], ["3 m", -80.6, 1.0], ["3 m, half faded", -80.6, 0.5]]:
		gift().figure.show_(q[2])
		await under(0.0, q[1], Vector3(0, 2.0, -84))
		var with := 99.0
		var without := 99.0
		for i in 6:
			gift().figure.show_(q[2])
			with = minf(with, await card())
			gift().figure.show_(0.0)
			without = minf(without, await card())
		tell("guardian from %s: %.2f ms, without it %.2f ms, so it takes %.2f ms" % [q[0], with, without, with - without])
	await stand(quest.place("stair_top") + Vector3(0, 0, 3), 0.0)
	await begin("kingdom")
	for q: Array in [["vestibule", 2.4, 2.6, -4.0], ["hall", 0.6, -5.6, -20.0], ["echo", 3.0, -31.6, -48.0], ["trial", 1.4, -64.0, -84.0]]:
		await under(q[1], q[2], Vector3(0, 1.8, q[3]))
		await wait(3.0)
		var whole := 99.0
		for i in 6:
			whole = minf(whole, await card())
		tell("%s restored, the whole picture: %.2f ms" % [q[0], whole])


func card() -> float:  # milliseconds, over 40 pictures
	var sum := 0.0
	for k in 45:
		await RenderingServer.frame_post_draw
		if k >= 5:
			sum += RenderingServer.viewport_get_measured_render_time_gpu(main.get_viewport().get_viewport_rid())
	return sum / 40.0
