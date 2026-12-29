extends RefCounted
# The shapes of the desert, made by code once and shared by everything: a ball for dust, a handful of small stones, tubes for whirlwinds and light, a wave, broken rock round a hole, the shard of Memory.
# assets.gd builds them on its own thread (make()). How they move and look say the shaders beside this file.
const Look := {
	"puff": preload("puff.gdshader"),
	"grit": preload("grit.gdshader"),
	"wave": preload("wave.gdshader"),
	"zone": preload("zone.gdshader"),
	"wall": preload("wall.gdshader"),
	"whirl": preload("whirl.gdshader"),
	"ray": preload("ray.gdshader"),
	"sun": preload("sun.gdshader"),
	"memory": preload("memory.gdshader"),
	"aura": preload("aura.gdshader"),
	"serpent": preload("serpent.gdshader"),
	"sky": preload("skylight.gdshader")
}
# what one sees: [mesh, shader, its values]
const THINGS := {
	"dust": ["ball", "puff", {}],
	"veil": ["ball", "puff", {"thick": 0.42, "frays": 1.0}],
	"pillar-1": ["tube-tall", "sky", {"tint": Vector3(1.0, 0.86, 0.55), "power": 0.95}],
	"pillar-2": ["tube-tall", "sky", {"tint": Vector3(1.0, 0.58, 0.18), "power": 0.42}],
	"sky-sign": ["sky-sign", "sky", {"kind": 1}],
	"shafts": ["shafts", "sky", {"kind": 2, "power": 0.42}],
	"smoke": ["ball", "puff", {"tint": Vector3(0.62, 0.52, 0.46), "thick": 0.7}],
	"grains": ["grit", "grit", {}],
	"embers": ["grit", "grit", {"glows": 1.0}],
	"flare": ["ball", "ray", {"hard": 1.6, "power": 1.4}],
	"funnel-1": ["tube", "whirl", {"foot": 0.10, "top": 0.62, "fast": 1.9, "dense": 1.6}],
	"funnel-2": ["tube", "whirl", {"foot": 0.18, "top": 0.86, "fast": 1.35, "dense": 1.1, "shift": 0.37}],
	"funnel-3": ["tube", "whirl", {"foot": 0.30, "top": 1.15, "fast": 0.9, "dense": 0.5, "shift": 0.71}],
	"spout-1": ["tube", "whirl", {"foot": 0.75, "top": 1.0, "fast": 0.25, "dense": 1.3}],
	"spout-2": ["tube", "whirl", {"foot": 0.95, "top": 1.45, "fast": 0.4, "dense": 0.8, "shift": 0.5}],
	"beam-1": ["tube-straight", "ray", {"tint": Vector3(1.0, 0.90, 0.62), "hard": 0.8, "power": 0.75, "runs": 1.3}],
	"beam-2": ["tube-straight", "ray", {"tint": Vector3(1.0, 0.56, 0.16), "hard": 1.3, "power": 0.75, "runs": 0.8}],
	"beam-3": ["tube-straight", "ray", {"tint": Vector3(1.0, 0.34, 0.06), "hard": 2.2, "power": 0.45, "runs": 0.5}],
	"sun": ["ball", "sun", {}],
	"corona": ["ball", "ray", {"tint": Vector3(1.0, 0.45, 0.10), "hard": 3.0, "power": 0.9}],
	"hoop": ["hoop", "memory", {}],
	"band": ["band", "memory", {}],
	"notches": ["notches", "memory", {}],
	"crystal": ["crystal", "memory", {"clear": 1.0}],
	"aura-1": ["tube", "aura", {"fast": 1.0}],
	"aura-2": ["tube", "aura", {"fast": 0.7, "shift": 0.43}]
}
# what lies on the land, in a box round the place: the number zone.gdshader knows it by, and how early it is drawn
const LIES := {"desert": [0, -40], "steps": [4, -36], "crater": [2, -34], "hot": [3, -33], "cracks": [5, -32], "quicksand": [1, -31]}
const BOX := 16.0  # metres such a box is high


static func _surface(points: PackedVector3Array, more: Dictionary, index := PackedInt32Array()) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	for k: int in more:
		a[k] = more[k]
	if index:
		a[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func sheet(round_: int, up: int, bow: Callable) -> ArrayMesh:  # a sheet closed to a ring: bow(round, up), both 0 to 1, says where a point lies
	var points := PackedVector3Array()
	var out := PackedVector3Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	for j in up + 1:
		for i in round_ + 1:
			var u := float(i) / round_
			points.append(bow.call(u, float(j) / up))
			out.append(Vector3(cos(u * TAU), 0, sin(u * TAU)))
			uv.append(Vector2(u, float(j) / up))
	for j in up:
		for i in round_:
			var q := j * (round_ + 1) + i
			index.append_array([q, q + 1, q + round_ + 1, q + 1, q + round_ + 2, q + round_ + 1])
	return _surface(points, {Mesh.ARRAY_NORMAL: out, Mesh.ARRAY_TEX_UV: uv}, index)


static func _facets(all: Array, colors := PackedColorArray()) -> ArrayMesh:  # triangles, three points each, every one with a side of its own
	var points := PackedVector3Array(all)
	var out := PackedVector3Array()
	for i in range(0, points.size(), 3):
		var n := (points[i + 2] - points[i]).cross(points[i + 1] - points[i]).normalized()
		out.append_array([n, n, n])
	var more := {Mesh.ARRAY_NORMAL: out}
	if colors:
		more[Mesh.ARRAY_COLOR] = colors
	return _surface(points, more)


static func _stone(luck: RandomNumberGenerator, size: Vector3, at: Transform3D) -> Array:  # one broken stone: eight sides, no two alike
	var c := []
	for v: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		c.append(at * ((v + Vector3(luck.randf_range(-0.35, 0.35), luck.randf_range(-0.35, 0.35), luck.randf_range(-0.35, 0.35))) * size))
	var out := []
	for x in 2:
		for y in 2:
			for z in 2:
				var t := [c[x], c[2 + y], c[4 + z]]
				if (x + y + z) % 2 == 0:
					t.reverse()
				out.append_array(t)
	return out


static func grit() -> ArrayMesh:  # COLOR: where each of them flies, and a number of its own
	var luck := RandomNumberGenerator.new()
	luck.seed = 11
	var all := []
	var colors := PackedColorArray()
	for i in 16:
		var way := Vector3(luck.randf_range(-1, 1), luck.randf_range(-1, 1), luck.randf_range(-1, 1)).limit_length(1.0)
		var stone := _stone(luck, Vector3.ONE, Transform3D.IDENTITY)
		all.append_array(stone)
		for k in stone.size():
			colors.append(Color(way.x * 0.5 + 0.5, way.y * 0.5 + 0.5, way.z * 0.5 + 0.5, (i + 0.5) / 16.0))
	return _facets(all, colors)


static func rim() -> ArrayMesh:  # the rock that a blow has pushed up round its hole: slabs that lean outward
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	var all := []
	for i in 26:
		var a := i * TAU / 26.0 + luck.randf_range(-0.1, 0.1)
		var b := (
			Basis(Vector3.UP, -a) * Basis(Vector3.BACK, luck.randf_range(-0.95, -0.35)) * Basis(Vector3.UP, luck.randf_range(-0.5, 0.5))
		)
		var size := Vector3(0.05, luck.randf_range(0.10, 0.24), luck.randf_range(0.08, 0.16)) * luck.randf_range(0.7, 1.2)
		var far := luck.randf_range(0.80, 1.02)
		all.append_array(_stone(luck, size, Transform3D(b, Vector3(cos(a) * far, size.y * 0.25, sin(a) * far))))
	return _facets(all)


static func crystal() -> ArrayMesh:  # 1 high, six sides, broken points
	var luck := RandomNumberGenerator.new()
	luck.seed = 3
	var low := []
	var high := []
	for i in 6:
		var a := i * TAU / 6.0
		var r := 0.21 * luck.randf_range(0.8, 1.15)
		low.append(Vector3(cos(a) * r, luck.randf_range(-0.20, -0.08), sin(a) * r))
		high.append(Vector3(cos(a) * r * 0.86, luck.randf_range(0.10, 0.24), sin(a) * r * 0.86))
	var foot := Vector3(0.03, -0.5, -0.02)
	var top := Vector3(-0.03, 0.5, 0.02)
	var all := []
	for i in 6:
		var k := (i + 1) % 6
		all.append_array([foot, low[i], low[k], low[i], high[i], high[k], low[i], high[k], low[k], high[i], top, high[k]])
	return _facets(all)


static func notches() -> ArrayMesh:  # small stones of gold that stand out of a ring, like the marks of a sundial
	var all := []
	var luck := RandomNumberGenerator.new()
	luck.seed = 8
	for i in 24:
		var a := i * TAU / 24.0
		var size := Vector3(0.050 if i % 4 == 0 else 0.022, 0.022, 0.012)
		all.append_array(_stone(luck, size, Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0.0, sin(a)))))
	return _facets(all)


static func shafts() -> ArrayMesh:  # rays that fall out of a circle in the sky: seven slim cones, 1 high, their tops on it
	var points := PackedVector3Array()
	var out := PackedVector3Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	var luck := RandomNumberGenerator.new()
	luck.seed = 21
	for i in 7:
		var a := i * TAU / 7.0 + luck.randf_range(-0.25, 0.25)
		var top := Vector3(cos(a), 0, sin(a)) * luck.randf_range(0.55, 1.0)
		var foot := top * luck.randf_range(1.15, 1.45) + Vector3.DOWN * luck.randf_range(0.7, 1.0)
		var thick := luck.randf_range(0.03, 0.06)
		var first := points.size()
		for k in 13:
			var w := k * TAU / 12.0
			var way := Vector3(cos(w), 0, sin(w))
			for low in 2:
				points.append((foot if low else top) + way * thick * (2.4 if low else 1.0))
				out.append(way)
				uv.append(Vector2(k / 12.0 + i * 0.37, low))
		for k in 12:
			var q := first + k * 2
			index.append_array([q, q + 1, q + 2, q + 2, q + 1, q + 3])
	return _surface(points, {Mesh.ARRAY_NORMAL: out, Mesh.ARRAY_TEX_UV: uv}, index)


static func _hoop(wide: float, thick: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = wide - thick
	m.outer_radius = wide + thick
	m.rings = 64
	m.ring_segments = 8
	return m


static func make() -> Dictionary:  # name: [mesh, material]
	var ball := SphereMesh.new()
	ball.radial_segments = 24
	ball.rings = 12
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE * 2.0
	var meshes := {
		"tube-tall": sheet(28, 24, func(u: float, v: float) -> Vector3: return Vector3(cos(u * TAU), v, sin(u * TAU))),
		"sky-sign": flat,
		"shafts": shafts(),
		"ball": ball,
		"grit": grit(),
		"tube": sheet(28, 18, func(u: float, v: float) -> Vector3: return Vector3(cos(u * TAU), v, sin(u * TAU))),
		"tube-straight": sheet(28, 1, func(u: float, v: float) -> Vector3: return Vector3(cos(u * TAU), v, sin(u * TAU))),
		"hoop": _hoop(1.0, 0.012),
		"band": _hoop(1.0, 0.030),
		"notches": notches(),
		"crystal": crystal()
	}
	var out := {}
	for k: String in THINGS:
		var m := ShaderMaterial.new()
		m.shader = Look[THINGS[k][1]]
		for n: String in THINGS[k][2]:
			m.set_shader_parameter(n, THINGS[k][2][n])
		out[k] = [meshes[THINGS[k][0]], m]
	return out


static func on_land(key: String, ring: Shader) -> Array:  # name of something that follows the land: [mesh, material]. effects.gd gives every map of heights its own copy
	var m := ShaderMaterial.new()
	if key == "wave":
		m.shader = Look.wave
		return [sheet(56, 9, func(u: float, _v: float) -> Vector3: return Vector3(cos(u * TAU), 0, sin(u * TAU))), m]
	if key.begins_with("wall"):
		m.shader = Look.wall
		var i := int(key.right(1))
		m.set_shader_parameter("fast", [0.05, 0.033][i])
		m.set_shader_parameter("shift", i * 0.41)
		m.set_shader_parameter("high", [11.0, 15.0][i])
		return [sheet(72, 6, func(u: float, _v: float) -> Vector3: return Vector3(cos(u * TAU), 0, sin(u * TAU))), m]
	var box := BoxMesh.new()
	box.size = Vector3(2.0, BOX, 2.0)
	if ring:
		m.shader = ring
		m.render_priority = 120
		m.set_shader_parameter("hostile", key == "warning")
		return [box, m]
	m.shader = Look.zone
	m.set_shader_parameter("kind", LIES[key][0])
	m.render_priority = LIES[key][1]
	if key == "desert":
		box.size.y = 80.0
	return [box, m]
