extends RefCounted
## Cuts the new God Shard into the shards of light that put it together: long ones with slanted ends, as a crystal breaks.
## They fit without a gap. Joined, they are the God Shard itself; nothing is drawn beforehand and nothing is left over.
## A body is an Array of faces, each [Plane that looks outward, PackedVector3Array corners].


## body: what is cut. axis: its long side. count: about how many pieces. from: the seed of the dice.
## Returns for every piece [body, middle, volume].
static func cut(body: Array, axis: Vector3, count: int, from: int) -> Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = from
	var beside := axis.cross(Vector3.BACK).normalized()
	var goal: float = weigh(body)[1] / count / 1.05
	var done: Array = []
	var open: Array = [body]
	while not open.is_empty():
		var one: Array = open.pop_back()
		var what := weigh(one)
		if what[1] < goal * (0.55 + 2.2 * pow(dice.randf(), 2.5)):
			done.append([one, what[0], what[1]])
			continue
		var wide := 0.0
		var side := beside
		var first := dice.randf() * PI
		for i in 6:
			var way := beside.rotated(axis, first + i * PI / 6.0)
			var e := extent(one, way)
			if e > wide:
				wide = e
				side = way
		var n := (side + axis * dice.randf_range(-0.16, 0.16)).normalized()  # along the shard: splinters
		if extent(one, axis) > wide * 2.7:  # and across it, slanted: that gives them their points
			var a := dice.randf_range(0.85, 1.18)
			var lean := side.rotated(axis, dice.randf_range(-0.9, 0.9)) * sin(a) * (1.0 if dice.randf() < 0.5 else -1.0)
			n = (axis * cos(a) + lean).normalized()
		var at: Vector3 = what[0] + n * extent(one, n) * dice.randf_range(-0.12, 0.12)
		for half: Array in split(one, Plane(n, at)):
			if half.size() > 3:
				open.append(half)
	return done


## The two halves of a body.
static func split(body: Array, by: Plane) -> Array:
	var below: Array = []
	var above: Array = []
	var u := by.normal.cross(Vector3.UP if absf(by.normal.y) < 0.9 else Vector3.RIGHT).normalized() * 9.0
	var w := by.normal.cross(u)
	var m := by.normal * by.d
	var wall := PackedVector3Array([m + u + w, m + u - w, m - u - w, m - u + w])
	for f: Array in body:
		wall = Geometry3D.clip_polygon(wall, f[0])
		var a := Geometry3D.clip_polygon(f[1], by)
		if a.size() > 2:
			below.append([f[0], a])
		var b := Geometry3D.clip_polygon(f[1], -by)
		if b.size() > 2:
			above.append([f[0], b])
	if wall.size() < 3:
		return [body, []]
	below.append([by, wall])
	above.append([-by, wall])
	return [below, above]


## [its middle, its volume]
static func weigh(body: Array) -> Array:
	var inside := Vector3.ZERO
	var count := 0
	for f: Array in body:
		for p: Vector3 in f[1]:
			inside += p
			count += 1
	inside /= count
	var volume := 0.0
	var middle := Vector3.ZERO
	for f: Array in body:
		var g: PackedVector3Array = f[1]
		for i in range(2, g.size()):
			var v := absf((g[0] - inside).dot((g[i - 1] - inside).cross(g[i] - inside))) / 6.0
			volume += v
			middle += v * (inside + g[0] + g[i - 1] + g[i]) * 0.25
	return [middle / maxf(volume, 1e-9), volume]


static func extent(body: Array, way: Vector3) -> float:
	var low := INF
	var high := -INF
	for f: Array in body:
		for p: Vector3 in f[1]:
			var x := p.dot(way)
			low = minf(low, x)
			high = maxf(high, x)
	return high - low


## All pieces in one surface, where they lie in the shard. UV.x: number of the piece, UV.y: how far the next edge of this facet is.
static func mesh(all: Array) -> Array:
	var v := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	for k in all.size():
		for f: Array in all[k][0]:
			var n: Vector3 = (f[0] as Plane).normal
			var g: PackedVector3Array = f[1]
			var c := Vector3.ZERO
			for p in g:
				c += p / g.size()
			for i in g.size():
				var a := g[i]
				var b := g[(i + 1) % g.size()]
				if a.distance_squared_to(b) < 1e-8:
					continue
				if (a - c).cross(b - c).dot(n) > 0.0:  # Godot wants the front clockwise
					var other := a
					a = b
					b = other
				var far := (a - c).cross(b - c).length() / a.distance_to(b)
				v.append_array([c, a, b])
				normals.append_array([n, n, n])
				uv.append_array([Vector2(k, far), Vector2(k, 0.0), Vector2(k, 0.0)])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_TEX_UV] = uv
	return a
