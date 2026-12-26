extends RefCounted
# The God Shard of a player as it can break: the same body as in the ritual (ritual/ritual_light.gd), cut into PIECES. As long as they lie together one sees one shard; the cracks run exactly where it will break.
# UV.x: number of the piece, UV.y: how far the next edge of this facet is. UV2.x: from which wound on that edge is a crack, 0 to 1, below 0: a real edge of the shard; UV2.y: 1 on a broken face, inside.
# CUSTOM0: middle of the piece, and its luck
const Pieces := preload("../ritual/pieces.gd")
const RitualLight := preload("../ritual/ritual_light.gd")
const PIECES := 30
static var mesh: ArrayMesh
static var sides: PackedVector4Array
static var _raw := []


static func prepare() -> void:  # may run beside the game
	if not _raw.is_empty():
		return
	var planes := RitualLight._sides()
	var faces := RitualLight._faces(planes)
	var body := []
	for k in planes.size():
		body.append([planes[k], faces[k]])
		sides.append(Vector4(planes[k].normal.x, planes[k].normal.y, planes[k].normal.z, planes[k].d))
	var all := Pieces.cut(body, RitualLight.AXIS, PIECES, 41)
	var cuts: Array[Plane] = []  # every break once, in the order in which it cracks: those that cross the whole shard come last, the wound begins small
	var large := []
	for one: Array in all:
		for f: Array in one[0]:
			if _real(f[0], planes):
				continue
			var k := _find(f[0], cuts)
			if k < 0:
				cuts.append(f[0])
				large.append(0.0)
				k = cuts.size() - 1
			large[k] += _area(f[1])
	var order := range(cuts.size())
	order.sort_custom(func(a: int, b: int) -> bool: return large[a] < large[b])
	var when := {}
	for i in order.size():
		when[order[i]] = 0.72 * i / maxf(order.size() - 1.0, 1.0)
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	var v := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var own := PackedFloat32Array()
	for k in all.size():
		var middle: Vector3 = all[k][1]
		var chance := luck.randf()
		for f: Array in all[k][0]:
			var n: Vector3 = (f[0] as Plane).normal
			var inside := 0.0 if _real(f[0], planes) else 1.0
			var g: PackedVector3Array = f[1]
			var c := Vector3.ZERO
			for p in g:
				c += p / g.size()
			for i in g.size():
				var a := g[i]
				var b := g[(i + 1) % g.size()]
				if a.distance_squared_to(b) < 1e-8:
					continue
				var opens := _edge(a, b, f[0], all[k][0], planes, cuts, when)
				if (a - c).cross(b - c).dot(n) > 0.0:  # Godot wants the front clockwise
					var other := a
					a = b
					b = other
				var far := (a - c).cross(b - c).length() / a.distance_to(b)
				v.append_array([c, a, b])
				normals.append_array([n, n, n])
				uv.append_array([Vector2(k, far), Vector2(k, 0.0), Vector2(k, 0.0)])
				for j in 3:
					uv2.append(Vector2(opens, inside))
					own.append_array([middle.x, middle.y, middle.z, chance])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_CUSTOM0] = own
	_raw = a


static func made() -> ArrayMesh:  # only in the main thread
	if mesh == null:
		prepare()
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(
			Mesh.PRIMITIVE_TRIANGLES, _raw, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		)
		mesh.custom_aabb = AABB(Vector3.ONE * -12.0, Vector3.ONE * 24.0)  # broken, they fly
	return mesh


static func _same(a: Plane, b: Plane) -> bool:
	return a.normal.dot(b.normal) > 0.9999 and absf(a.d - b.d) < 1e-3 or a.normal.dot(b.normal) < -0.9999 and absf(a.d + b.d) < 1e-3


static func _real(p: Plane, planes: Array[Plane]) -> bool:
	return planes.any(func(q: Plane) -> bool: return _same(p, q))


static func _find(p: Plane, cuts: Array[Plane]) -> int:
	for i in cuts.size():
		if _same(p, cuts[i]):
			return i
	return -1


static func _area(g: PackedVector3Array) -> float:
	var out := 0.0
	for i in range(2, g.size()):
		out += (g[i - 1] - g[0]).cross(g[i] - g[0]).length() * 0.5
	return out


# Which other face of this piece meets this one along a, b? If the shard has broken there, the edge is a crack
static func _edge(a: Vector3, b: Vector3, own: Plane, faces: Array, planes: Array[Plane], cuts: Array[Plane], when: Dictionary) -> float:
	for f: Array in faces:
		var p: Plane = f[0]
		if _same(p, own) or absf(p.distance_to(a)) > 1e-3 or absf(p.distance_to(b)) > 1e-3:
			continue
		if _real(p, planes):
			return -1.0
		return when[_find(p, cuts)]
	return -1.0
