extends "../ritual/test.gd"
# uv run play.py --devtest DIR --part late --quality low: looks at whatever is made only while one plays: near bushes, the leaf of a door and of a shutter once somebody moves it, letters of a new size, the void.
# On a chip without free memory just these are missing (players, 2026-12-28: only their shadows were left). Pictures go to DIR; every picture must show the thing.


func run(m: Node3D) -> void:
	main = m
	dir = main.args.devtest
	var w: CharacterBody3D = main.walker
	main.dev.run("hour 9")
	main.dev.run("hold the sun on")
	for l: Array in [["bush-far", -60.0], ["bush-near", -8.0]]:
		var bush := bush_near(Vector2(300, -160))
		stand(bush + Vector2(0, -float(l[1])), 0.0, -8.0)
		await wait(1.5)
		await shot("late-" + l[0])
	for l: Array in [["door", 343.0, -195.0, 0.0], ["shutter", 342.0, -194.0, 101.0]]:
		stand(Vector2(l[1], l[2]), l[3], -12.0 if l[0] == "door" else -2.0)
		await wait(1.5)
		await shot("late-%s-before" % l[0])
		var d: Dictionary = main.town_hands.find(w.cam.global_position, -w.cam.global_basis.z)
		print("LATE %s at hand: %s" % [l[0], d.get("name", "nothing")])
		if not d.is_empty():
			main.town.leaves.want(d, 0.0 if d.to > 0.5 else 1.0)
			await wait(0.6)
			await shot("late-%s-moving" % l[0])
			await wait(2.0)
			await shot("late-%s-after" % l[0])
	press(KEY_F, true)
	await wait(2.5)
	await shot("late-void")
	press(KEY_F, false)
	await wait(2.0)
	main.menu.show_menu()
	await wait(1.0)
	await shot("late-menu")
	print("LATE card %.0f MB" % (RenderingServer.get_rendering_device().get_memory_usage(RenderingDevice.MEMORY_TOTAL) / 1e6))


func stand(at: Vector2, turn: float, tilt: float) -> void:
	var w: CharacterBody3D = main.walker
	w.position = Vector3(at.x, main.ground_at(at.x, at.y) + 0.1, at.y)
	w.turn = deg_to_rad(turn)
	w.tilt = deg_to_rad(tilt)


func bush_near(to: Vector2) -> Vector2:  # the heather that stands nearest
	var all: PackedFloat32Array = main.things.plants[0].raw.to_float32_array()
	var best := Vector2(1e6, 1e6)
	for i in range(0, all.size(), 12):
		var p := Vector2(all[i + 3], all[i + 11])
		if p.distance_squared_to(to) < best.distance_squared_to(to):
			best = p
	return best
