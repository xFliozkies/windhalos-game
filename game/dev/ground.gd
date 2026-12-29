extends RefCounted
# uv run play.py --devtest DIR --part ground: land and rock are solid only near the player (firm.gd). Does anybody ever come where they are not yet?
# The player is thrown to places all over the four lands, runs from there, flies fast over the land, and goes through the crack and the arches.
const PLACES := 60
var main: Node3D
var bad := 0


func steps(n: int) -> void:
	for i in n:
		await main.get_tree().physics_frame


func ray(from: Vector3, to: Vector3) -> Dictionary:
	return main.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, 1 | main.ROCK, [main.walker.get_rid()])
	)


func fault(what: String) -> void:
	bad += 1
	print("GROUND fault: ", what)


func stands(what: String) -> void:  # there must be something to stand on just here
	var w: CharacterBody3D = main.walker
	var p := w.position
	if ray(p + Vector3.UP * 1.0, p + Vector3.DOWN * 3.0).is_empty():
		fault("%s: nothing below %s" % [what, p.round()])


func run(m: Node3D) -> void:
	main = m
	var w: CharacterBody3D = main.walker
	var firm: Node3D = main.things.firm
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var most := 0
	var worst := 0.0
	for i in PLACES:  # thrown there, as by a command
		var f: Dictionary = [main.place.fine, main.red.fine, main.sands.fine][i % 3]
		var p := Vector3.ZERO
		while true:
			p = Vector3(r.randf_range(f.x + 60.0, f.x + f.nx - 60.0), 0, r.randf_range(f.z + 60.0, f.z + f.nz - 60.0))
			if main.grid(p.z).z == f.z and main.floor_at(p.x, p.z) > -100.0:
				break
		p.y = main.ground_at(p.x, p.z) + 0.1
		w.position = p
		w.velocity = Vector3.ZERO
		var t := Time.get_ticks_usec()
		await steps(1)
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		await steps(1)
		stands("thrown")
		await steps(8)
		if w.position.distance_to(p) > 3.0 and w.position.y < p.y - 3.0:
			fault("fell from %s to %s" % [p.round(), w.position.round()])
		most = maxi(most, firm.pieces.filter(func(q: Object) -> bool: return q.step == 3).size())
	print("GROUND %d places, the longest step there %.0f ms, at most %d of %d pieces solid" % [PLACES, worst, most, firm.pieces.size()])
	var late := 0
	for way: Array in [
		[Vector3(-600, 0, -900), Vector3(3000, 0, -1200)],
		[Vector3(-600, 0, -3500), Vector3(900, 0, -2700)],
		[Vector3(-900, 0, 3300), Vector3(900, 0, 4900)]
	]:  # 60 m a second, faster than the dragon
		var n := int(way[0].distance_to(way[1]) / 0.5)
		for i in n:
			var p: Vector3 = way[0].lerp(way[1], i / float(n))
			p.y = maxf(main.ground_at(p.x, p.z), 0.0) + 20.0  # over the void not down in it: from there the game fetches people back
			w.position = p
			w.velocity = Vector3.ZERO
			var before: int = firm.waited
			await steps(1 if i else 60)
			if firm.waited > before and i > 0:
				late += 1
				print("GROUND waited at %s, step %d: %s" % [p.round(), i, firm.last])
			if i % 20 == 0 and main.floor_at(p.x, p.z) > -100.0 and ray(p, p + Vector3.DOWN * 60.0).is_empty():
				fault("flying: nothing below %s" % p.round())
	print("GROUND flown over, waited for a piece %d times" % late)
	if late:
		fault("a piece was not ready in time")
	for g in 2:  # through both arches and the crack, there and back
		var a: Dictionary = main.gates[g]
		w.position = Vector3(a.x + 25.0, main.ground_at(a.x + 25.0, a.z) + 0.1, a.z)
		await steps(240)
		var before: int = firm.waited
		w.position = Vector3(main.gates[1 - g].x, main.gates[1 - g].y + 0.1, main.gates[1 - g].z)
		await steps(3)
		stands("arch")
		if firm.waited > before:
			fault("behind arch %d the land was not ready" % g)
	var f: float = main.red.fog[1]
	var q := Vector3(main.crack_at(f), 0, f)
	for there: Vector3 in [q + main.OUT - main.IN + Vector3(0, 0, 4), q + Vector3(0, 0, -4)]:
		w.position = Vector3(there.x, main.ground_at(there.x, there.z) + 0.1, there.z)
		await steps(300)
		var before: int = firm.waited
		var other: Vector3 = w.position + (main.OUT - main.IN if main.within(w.position) else main.IN - main.OUT)
		other.y = main.ground_at(other.x, other.z) + 0.1
		w.position = other
		await steps(3)
		stands("crack")
		if firm.waited > before:
			fault("behind the crack the land was not ready")
	print("GROUND %s" % ("All good." if bad == 0 else "%d faults." % bad))
