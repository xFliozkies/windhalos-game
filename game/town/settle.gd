extends RefCounted
# Puts the town into the world: the houses of town/towns.json (made by tools/town/layout.py), the ground worn bare round them, and the paths between them.
const Town := preload("town.gd")
const Spots := preload("res://spots.gd")
const LIST := "res://town/towns.json"
const GAP := 1.0  # metres that must stay free between two houses, with everything that belongs to them


# homes: [plan, x, z, turn in degrees, color of the plaster, household]. Houses are joined beside the game; finish() waits for them
static func begin(main: Node3D, into: Node, homes: Array, paths := []) -> Town:
	var town := Town.new(main)
	into.add_child(town)
	var bare := bare_of(main)
	for i in homes.size():
		one(main, town, bare, homes[i], i)
	finish(main, bare, paths)
	return town


static func begin_slowly(main: Node3D, into: Node, homes: Array, paths := []) -> Town:  # the same behind the loading picture, which goes on moving meanwhile
	var town := Town.new(main)
	into.add_child(town)
	var bare := bare_of(main)
	for i in homes.size():
		await main.breathe()
		one(main, town, bare, homes[i], i)
	await main.breathe()
	finish(main, bare, paths)
	return town


static func bare_of(main: Node3D) -> Image:
	return main.sheets[0].fine_grows.get_image() as Image if main.sheets[0].has("fine_grows") else null


static func one(main: Node3D, town: Town, bare: Image, q: Array, i: int) -> void:
	var house := town.put(q[0], place_for(main, town, q), i, q[4] if q.size() > 4 else "", q[5] if q.size() > 5 else {})
	if bare:
		wear(main, town, bare, house)


static func finish(main: Node3D, bare: Image, paths: Array) -> void:
	if bare:
		for p: Dictionary in paths:
			tread(main, bare, p.line, p.half)
		bare.generate_mipmaps()
		main.sheets[0].fine_grows.update(bare)
		main.maps[main.LAND + "fine_grows"] = Spots.of(bare)


static func place_for(main: Node3D, all: Town, q: Array) -> Transform3D:  # the floor lies a little over the highest ground below the house
	var at := Transform3D(Basis(Vector3.UP, deg_to_rad(q[3])), Vector3(q[1], 0, q[2]))
	var top := -1e6
	for f: Array in all.plan(q[0]).pieces:
		if f[0].begins_with("floor_") and absf(f[2]) < 0.1:
			for x: float in [-1.0, 0.0, 1.0]:
				for z: float in [-1.0, 0.0, 1.0]:
					var p := at * (Vector3(f[1], 0, f[3]) + Vector3(x, 0, z) * (Town.Kit.half + 0.3))
					top = maxf(top, main.ground_at(p.x, p.z))
	at.origin.y = top + 0.16
	return at


# below a house nothing grows, and where one steps out many feet have gone
static func wear(main: Node3D, town: Town, into: Image, one: Dictionary) -> void:
	var g: Dictionary = main.place.fine
	var at: Transform3D = one.at
	var i0 := roundi((at.origin.x - g.x) / g.s)
	var j0 := roundi((at.origin.z - g.z) / g.s)
	var half: float = Town.Kit.half
	var far := 26
	var worked := []  # kilns and heaps beside the house, and where one stands before them: [middle, half its size]
	for q: Array in one.yard:
		var e: Dictionary = town.kit.pieces[q[0]]
		if e.has("lamp") or q[0].ends_with("_heap") or q[0] == "firewood_stack":
			var r: Array = e.get("foot", [-0.6, 0.6, -0.5, 0.5])
			var ahead := 0.9 if e.has("lamp") else 0.0
			worked.append(
				[
					Town.Kit.place(q) * Vector3((r[0] + r[1]) / 2.0, 0, (r[2] + r[3]) / 2.0 + ahead),
					maxf(r[1] - r[0], r[3] - r[2]) / 2.0 + ahead
				]
			)
	for j in range(j0 - far, j0 + far + 1):
		for i in range(i0 - far, i0 + far + 1):
			var p: Vector3 = one.back * Vector3(g.x + i * g.s, at.origin.y, g.z + j * g.s)
			var out := 99.0
			for f: Array in one.floors:
				out = minf(out, Vector2(maxf(absf(p.x - f[1]) - half, 0.0), maxf(absf(p.z - f[3]) - half, 0.0)).length())
			var worn := 1.0 - smoothstep(0.15, 0.75, out)
			for e: Array in one.ends:
				var way: Vector3 = e[1]
				var o: Vector3 = p - e[0]
				var ahead := o.dot(way)
				var beside := absf(o.dot(Vector3(way.z, 0, -way.x)))
				if ahead > -2.2:
					var wide := 1.1 + 0.10 * maxf(ahead, 0.0)
					worn = maxf(worn, (1.0 - smoothstep(0.7, 2.0, beside / wide)) * (1.0 - smoothstep(0.5, 5.5, ahead)))
			for w: Array in worked:
				worn = maxf(worn, 1.0 - smoothstep(0.5, 1.9, Vector2(p.x - w[0].x, p.z - w[0].z).length() - w[1]))
			if worn > 0.0:
				rub(into, i, j, worn)


static func rub(into: Image, i: int, j: int, worn: float) -> void:
	var c := into.get_pixel(i, j)
	c.g = maxf(c.g, worn)
	c.b *= 1.0 - worn
	into.set_pixel(i, j, c)


# a path of the town. Its rim wanders a little: feet draw no straight lines
static func tread(main: Node3D, into: Image, line: Array, half: float) -> void:
	var g: Dictionary = main.place.fine
	var most := {}
	for k in line.size() - 1:
		var a := Vector2(line[k][0], line[k][1])
		var b := Vector2(line[k + 1][0], line[k + 1][1])
		var low := a.min(b) - Vector2.ONE * (half + 2.0)
		var high := a.max(b) + Vector2.ONE * (half + 2.0)
		for j in range(floori((low.y - g.z) / g.s), ceili((high.y - g.z) / g.s) + 1):
			for i in range(floori((low.x - g.x) / g.s), ceili((high.x - g.x) / g.s) + 1):
				var p := Vector2(g.x + i * g.s, g.z + j * g.s)
				var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
				var rim := half + 0.45 * sin(p.x * 0.61 + p.y * 0.37) + 0.3 * sin(p.y * 1.13 - p.x * 0.47)
				var worn := 1.0 - smoothstep(rim - 0.6, rim + 0.9, d)
				if worn > most.get(Vector2i(i, j), 0.0):
					most[Vector2i(i, j)] = worn
	for at: Vector2i in most:
		rub(into, at.x, at.y, most[at])


# ---------- do houses touch? ----------
static func outline(town: Town, one: Dictionary) -> PackedVector2Array:  # all that belongs to a house, seen from above: walls, roof, porch, steps, sheds, wood piles
	var box: AABB = town.made[one.name].box
	for level: Array in one.front.shell:
		for m: Mesh in level:
			if m:
				box = box.merge(m.get_aabb())
	var r := PackedVector2Array()
	for c: Vector3 in [box.position, Vector3(box.end.x, 0, box.position.z), box.end, Vector3(box.position.x, 0, box.end.z)]:
		var p: Vector3 = one.at * Vector3(c.x, 0, c.z)
		r.append(Vector2(p.x, p.z))
	return r


static func room(a: PackedVector2Array, b: PackedVector2Array) -> float:  # metres between two outlines; below zero: they overlap
	var best := -1e6
	for q: PackedVector2Array in [a, b]:
		for i in 4:
			var n := (q[(i + 1) % 4] - q[i]).normalized().orthogonal()
			var u := Vector2(1e9, -1e9)
			var v := Vector2(1e9, -1e9)
			for p in a:
				u = Vector2(minf(u.x, p.dot(n)), maxf(u.y, p.dot(n)))
			for p in b:
				v = Vector2(minf(v.x, p.dot(n)), maxf(v.y, p.dot(n)))
			best = maxf(best, maxf(v.x - u.y, u.x - v.y))
	return best


static func touching(town: Town) -> Array[String]:  # houses that stand in each other's way
	var all: Array = town.standing.map(func(one: Dictionary) -> PackedVector2Array: return outline(town, one))
	var out: Array[String] = []
	for i in all.size():
		for k in i:
			var free := room(all[i], all[k])
			if free < GAP:
				var a: Vector3 = town.standing[i].at.origin
				var b: Vector3 = town.standing[k].at.origin
				out.append(
					(
						"%s at %.0f, %.0f and %s at %.0f, %.0f: only %.1f m between them"
						% [town.standing[i].name, a.x, a.z, town.standing[k].name, b.x, b.z, free]
					)
				)
	return out
