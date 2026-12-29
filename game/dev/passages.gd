extends RefCounted
# uv run play.py --devtest DIR --part passages: runs through the crack and through the arch and back, as a player does. Is the land behind them on the card in time (lands.gd),
# does any picture take long while it comes and goes, and how much does the card hold in each land?
var main: Node3D
var bad := 0
var gaps: Array[float] = []  # from one picture to the next, ms
var since := 0


func fault(what: String) -> void:
	bad += 1
	print("PASSAGE fault: ", what)


func card() -> float:
	return RenderingServer.get_rendering_device().get_memory_usage(RenderingDevice.MEMORY_TOTAL) / 1e6


func complete(space: int) -> bool:
	return main.lands.all_of(main.lands.lands[space]).all(func(e: MeshInstance3D) -> bool: return e.mesh != null)


func steps() -> String:
	var out := ""
	for i in 3:
		out += "%s %s  " % [["highland", "island", "desert"][i], ["here", "going", "away", "reading", "coming"][main.lands.lands[i].step]]
	return out


# at a run along these points; -> the longest work of the game for one picture, in ms
func along(points: Array, speed := 7.0) -> float:
	var w: CharacterBody3D = main.walker
	var worst := 0.0
	var id: RID = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	for i in range(1, points.size()):
		var a: Vector3 = points[i - 1]
		var b: Vector3 = points[i]
		var gone := 0.0
		while gone < a.distance_to(b):
			var p := a.move_toward(b, gone)
			w.position = Vector3(p.x, main.ground_at(p.x, p.z) + 0.05, p.z)
			w.velocity = Vector3.ZERO
			await main.get_tree().process_frame
			gone += speed * main.get_process_delta_time()
			var work: float = RenderingServer.viewport_get_measured_render_time_cpu(id) + RenderingServer.get_frame_setup_time_cpu()
			var now := Time.get_ticks_usec()
			gaps.append((now - since) / 1000.0)
			since = now
			if work > worst:
				worst = work
	return worst


func run(m: Node3D) -> void:
	main = m
	main.walker.set_physics_process(false)
	var f: float = main.red.fog[1]
	var crack: Vector3 = Vector3(main.crack_at(f), 0, f)
	var out_: Vector3 = crack + main.OUT - main.IN
	var arch := [Vector3(main.gates[0].x, 0, main.gates[0].z), Vector3(main.gates[1].x, 0, main.gates[1].z)]
	var legs := [
		["to the arch", [Vector3.ZERO, arch[0]], 2],
		["into the desert", [arch[1], arch[1] + Vector3(0, 0, 260)], -1],
		["back to the arch", [arch[1] + Vector3(0, 0, 260), arch[1]], 0],
		["home", [arch[0], Vector3(60, 0, 0)], -1],
		["to the crack", [out_ + Vector3(0, 0, 420), out_], 1],
		["onto the island", [crack, crack + Vector3(0, 0, -420)], -1],
		["back to the crack", [crack + Vector3(0, 0, -420), crack], 0]
	]
	for speed: float in [float(main.args.get("speed", "7"))]:
		for l: Array in legs:
			main.walker.position = l[1][0]
			for i in 5:
				await main.get_tree().process_frame
			var before: int = main.lands.waited
			gaps.clear()
			since = Time.get_ticks_usec()
			var worst := await along(l[1], speed)
			gaps.sort()
			print(
				(
					"PASSAGE %2.0f m/s, %-18s card %4.0f MB, drawing at most %.1f ms, pictures: middle %.1f, longest %.0f %.0f %.0f ms, %s"
					% [speed, l[0], card(), worst, gaps[gaps.size() / 2], gaps[-1], gaps[-2], gaps[-3], steps()]
				)
			)
			if main.lands.waited > before:
				fault("the game waited for a land")
			if not complete(main.space_at(main.walker.position)):
				fault("pieces are missing where the player is")
			if l[2] >= 0 and not complete(l[2]):
				fault("the land behind the passage is not there yet")
	print("PASSAGE %s" % ("All good." if bad == 0 else "%d faults." % bad))
