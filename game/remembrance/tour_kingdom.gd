extends "res://remembrance/test_base.gd".Tour
# Pictures of the kingdom remembered from many sides, near and far, and what it costs.
# uv run play.py --quest-tour DIR --part kingdom [--quality low] [--calm] [--quest-save FILE] [--only gate,dome | --only cost | --only ways]
const SEEN := {  # name: x, z, height of the feet (-1: the ground), what one looks at
	"01-entry": [130.0, 0.0, -1.0, Vector3(190, 6.5, 0)],
	"02-market": [139.0, 0.5, -1.0, Vector3(170, 3.6, -1)],
	"03-stall": [148.6, -2.0, -1.0, Vector3(148.4, 2.0, -7)],
	"04-north-houses": [146.0, -10.0, -1.0, Vector3(143, 4.4, -23)],
	"05-south-houses": [150.0, 9.0, -1.0, Vector3(143, 4.2, 23)],
	"06-children": [151.6, 6.6, -1.0, Vector3(156, 1.8, 13)],
	"07-quay": [159.6, 9.0, -1.0, Vector3(166, 2.0, -6)],
	"08-falls": [166.0, 0.0, 2.5, Vector3(166, 4.2, -30)],
	"09-south-gate": [166.0, 0.0, 2.5, Vector3(166, 3.0, 28)],
	"10-water": [165.0, 14.0, 0.0, Vector3(166, 1.6, 0)],
	"11-garden": [176.0, -3.0, -1.0, Vector3(182, 2.6, -24)],
	"12-dome": [178.0, 6.0, -1.0, Vector3(195, 9.5, 0)],
	"13-dome-door": [184.4, 0.0, -1.0, Vector3(195, 4.4, 0)],
	"14-under-the-dome": [190.2, 1.8, -1.0, Vector3(197, 8.6, -1.5)],
	"15-ceiling": [192.6, 0.6, -1.0, Vector3(194.6, 14.0, 0.2)],
	"16-east": [208.6, -4.0, -1.0, Vector3(260, 0.0, 16)],
	"17-back": [182.6, 0.0, -1.0, Vector3(130, 5.0, 0)],
	"18-arch": [133.0, 0.8, -1.0, Vector3(126, 4.4, 0)],
	"19-north-garden": [203.0, -19.6, -1.0, Vector3(176, 4.0, -26)],
	"20-wall-near": [142.0, -20.6, -1.0, Vector3(140, 2.8, -22.6)],
	"21-flowers-near": [177.4, -21.4, -1.0, Vector3(178.2, 2.6, -25)],
	"22-dome-near": [195.0, -9.4, -1.0, Vector3(193.2, 5.0, -7.9)]
}


func see() -> void:
	var only: PackedStringArray = (main.args.get("only", "") as String).split(",", false)
	await wait(2.6)
	tell("the fade is gone, one stands at %.1v" % (walker.position - main.SANCTUARY))
	if "asleep" in only:
		await asleep()
		return
	if "cost" in only:
		await cost()
		return
	if "ways" in only:
		await ways()
		return
	for n: String in SEEN:
		if not only.is_empty() and not Array(only).any(func(o: String) -> bool: return o in n):
			continue
		var q: Array = SEEN[n]
		await at_(q)
		await shot("k" + n)
	fresh("round the city")


func at_(q: Array) -> void:
	var y: float = q[2] if q[2] >= 0.0 else main.ground_at(q[0] + main.SANCTUARY.x, q[1] + main.SANCTUARY.z)
	await under(q[0], q[1], q[3], y)


func ways() -> void:  # in, out, and in again, as one sees it
	var city: Node3D = quest.parts[quest.PARTS.find("kingdom")]
	tell("its people walk while one is there: %s" % fine(await steps(city) > 0))
	slow = 0.0
	city.back()
	await wait(0.45)
	await shot("w1-fade")
	fresh("the light comes")
	await wait(2.4)
	fresh("out")
	await shot("w2-present")
	tell("in the trial: %s" % fine(quest.State.in_room(walker.position, "trial")))
	tell("and sleep while nobody is there: %s" % fine(await steps(city) == 0))  # unseen they once cost 2 to 3 ms in every frame, everywhere
	slow = 0.0
	city.enter()
	await wait(1.4)
	fresh("in again")
	await shot("w3-light")
	await wait(1.6)
	fresh("and the light goes")
	await shot("w4-again")
	tell("in the city: %s" % fine(quest.State.in_room(walker.position, "kingdom")))


func cost() -> void:
	main.get_window().size = Vector2i(1920, 1080)
	await wait(1.0)
	var port: RID = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port, true)
	for n: String in ["01-entry", "08-falls", "12-dome", "17-back"]:
		await at_(SEEN[n])
		await wait(0.3)
		tell(
			(
				"%s: %.2f ms of the processor for drawing, %d pieces, %d thousand triangles"
				% [
					n,
					RenderingServer.viewport_get_measured_render_time_cpu(port),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000
				]
			)
		)
		await measure(n, port)


func steps(city: Node3D) -> int:  # how many of its people go on with their movement
	var then := {}
	for p: AnimationPlayer in city.shell.find_children("*", "AnimationPlayer", true, false):
		then[p] = p.current_animation_position
	await wait(0.25)
	return then.keys().filter(func(p: AnimationPlayer) -> bool: return p.current_animation_position != then[p]).size()


func asleep() -> void:  # --only asleep, with --quest and without: right after the loading
	var city: Node3D = quest.parts[quest.PARTS.find("kingdom")]
	tell(
		(
			"after the loading its people sleep: %s, %d of them"
			% [fine(await steps(city) == 0), city.shell.find_children("*", "AnimationPlayer", true, false).size()]
		)
	)
