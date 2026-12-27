extends Node3D
# Everything that stands on the land: stones, the lone tree, heather, the pond. Places come from data/things.json and data/heather_places.bin (make/places.py).
const FLOATS := (
	(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
)
const FLOATS1 := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
# half length and width of each stone
const FOOT := {"03": Vector2(0.75, 0.40), "04": Vector2(0.84, 0.79), "05": Vector2(1.12, 0.81), "big": Vector2(0.82, 0.95)}
var main: Node3D
var list := {}
var stones := []
var spots := PackedVector2Array()
var rocks := {}
var tree: Node3D
var wood := []  # its trunk and limbs, near and far
var shade: MeshInstance3D  # what throws the shadow of its crown
var trunk: CollisionShape3D  # what one cannot walk through
var made := {}  # sprays and side shoots: name of the file, its mesh
var pieces := {}  # number of a cell in back0.json: its MultiMeshes (craft/pull.gd takes a branch out)
var solid := []

var outer := Node3D.new()  # what stands in the land outside, and what stands on the island
var inner := Node3D.new()
var into := false  # where put() puts things at the moment


func setup(m: Node3D) -> void:
	main = m
	add_child(outer)
	add_child(inner)
	read()
	for s: Dictionary in stones:
		spots.append(Vector2(s.x, s.z))
	var t := Time.get_ticks_msec()
	await rock()
	await main.breathe()
	var a := Time.get_ticks_msec()
	lone_tree()
	await main.breathe()
	var b := Time.get_ticks_msec()
	bushes("heather", "data/heather.png", 2, 80.0)
	await main.breathe()
	bushes("juniper", "data/juniper.png", 5, 150.0)
	await main.breathe()
	var c := Time.get_ticks_msec()
	water()
	await main.breathe()
	flowers()
	print("stones %d ms, tree %d ms, heather %d ms" % [a - t, b - a, c - b])


func read() -> void:
	list = main.read(main.LAND + "things.json")
	stones = list.stones
	for s: Dictionary in main.read(main.ISLAND + "things.json").stones:
		s.x += main.IN.x
		s.z += main.IN.z
		s.foot[0] += main.IN.x
		s.foot[1] += main.IN.z
		stones.append(s)


func mat(n: String, shader: String, textures: Dictionary, values := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	main.mats[n] = m
	for k: String in textures:
		m.set_shader_parameter(k, main.picture("res://" + textures[k]))
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	return m


func put(n: GeometryInstance3D, m: Material, at: Transform3D, shadow := 1, end := 0.0, begin := 0.0) -> GeometryInstance3D:
	n.material_override = m
	n.transform = at
	n.cast_shadow = shadow as GeometryInstance3D.ShadowCastingSetting
	n.visibility_range_end = end
	n.visibility_range_begin = begin
	(inner if into else outer).add_child(n)
	return n


static func read_rock(path: String) -> GLTFState:
	var st := GLTFState.new()
	GLTFDocument.new().append_from_file(path, st)
	(st.get_meshes()[0].mesh as ImporterMesh).generate_lods(25, 60, [])
	return st


func rock() -> void:
	var grain := {"grain_n": "assets/rocks/normal.png", "grain_v": "assets/rocks/variation.png"}
	var first: ShaderMaterial
	var kinds: Array = FOOT.keys()
	var read_ones: Array = await main.asides(
		kinds.map(func(k: String) -> Callable: return read_rock.bind(ProjectSettings.globalize_path("res://assets/rocks/%s/low.glb" % k)))
	)
	for k: String in kinds:
		var st: GLTFState = read_ones[kinds.find(k)]
		var im: ImporterMesh = st.get_meshes()[0].mesh
		var d := "assets/rocks/%s/" % k
		var tex := {"base": d + "base.png", "relief": d + "normal.png", "ao": d + "ao.png"}
		if first == null:
			tex.merge(grain)
		var m := mat("stone_" + k, "stone", tex)
		if first == null:
			first = m
		else:
			for g: String in grain:
				m.set_shader_parameter(g, first.get_shader_parameter(g))
		rocks[k] = [im.get_mesh(), m]
		await main.breathe()
	for s: Dictionary in stones:
		var z: float = s.size
		var b := Basis(Vector3(1, 0, 0), s.lean[0]) * Basis(Vector3(0, 0, 1), s.lean[1]) * Basis(Vector3.UP, s.turn)
		var n := MeshInstance3D.new()
		n.mesh = rocks[s.kind][0]
		into = s.z < main.LINE
		put(
			n,
			rocks[s.kind][1],
			Transform3D(b.scaled(Vector3.ONE * z), Vector3(s.x, s.y - s.sink, s.z)),
			1 if z > 0.3 else 0,
			160.0 + 700.0 * z * z
		)
	into = false


# leaves: 19 or 24 numbers a point; wood: 21. tall: how much the tree is drawn upwards; wood is stretched, leaves only move
func points(file: String, each: int, tall := 1.0) -> ArrayMesh:
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rows(file, each, tall), [], {}, {21: FLOATS, 24: FLOATS1}.get(each, 0))
	return out


static func rows(file: String, each: int, tall := 1.0) -> Array:  # the same as numbers (craft/timber.gd cuts the wood)
	var f := FileAccess.open("res://assets/tree/" + file, FileAccess.READ)
	var n := f.get_32()
	var m := f.get_32()
	var d := f.get_buffer(n * each * 4).to_float32_array()
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_INDEX] = f.get_buffer(m * 4).to_int32_array()
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var t := PackedFloat32Array()
	var uv := PackedVector2Array()
	var u2 := PackedVector2Array()
	var c := PackedColorArray()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	v.resize(n)
	nn.resize(n)
	uv.resize(n)
	if tall != 1.0:
		if each == 24 and n % 4 == 0 and "leaves" in file:
			for i in range(0, n, 4):
				var y := (d[i * each + 1] + d[(i + 1) * each + 1] + d[(i + 2) * each + 1] + d[(i + 3) * each + 1]) * 0.25 * (tall - 1.0)
				for e in 4:
					d[(i + e) * each + 1] += y
					d[(i + e) * each + 17] *= tall
		else:
			for i in n:
				var o := i * each
				d[o + 1] *= tall
				var q := Vector3(d[o + 3], d[o + 4] / tall, d[o + 5]).normalized()
				d[o + 3] = q.x
				d[o + 4] = q.y
				d[o + 5] = q.z
	for i in n:
		var o := i * each
		v[i] = Vector3(d[o], d[o + 1], d[o + 2])
		nn[i] = Vector3(d[o + 3], d[o + 4], d[o + 5])
		t.append_array(d.slice(o + 6, o + 10))
		uv[i] = Vector2(d[o + 10], d[o + 11])
		if each == 21:
			u2.append(Vector2(d[o + 12], d[o + 13]))
			c0.append_array(d.slice(o + 14, o + 18))
			c1.append_array(d.slice(o + 18, o + 21))
		else:
			c.append(Color(d[o + 12], d[o + 13], d[o + 14], d[o + 15]))
			if each == 24:
				c1.append_array(d.slice(o + 16, o + 20))
	s[Mesh.ARRAY_VERTEX] = v
	s[Mesh.ARRAY_NORMAL] = nn
	s[Mesh.ARRAY_TANGENT] = t
	s[Mesh.ARRAY_TEX_UV] = uv
	if each == 21:
		s[Mesh.ARRAY_TEX_UV2] = u2
		s[Mesh.ARRAY_CUSTOM0] = c0
		s[Mesh.ARRAY_CUSTOM1] = c1
	else:
		s[Mesh.ARRAY_COLOR] = c
		if each == 24:
			s[Mesh.ARRAY_CUSTOM1] = c1
	return s


func lone_tree() -> void:
	var p: Dictionary = list.tree
	if main.args.has("turn"):
		p.turn = float(main.args.turn)
	var z: float = p.size
	var tall: float = p.get("tall", 1.0)
	var at := Transform3D(Basis(Vector3.UP, p.turn).scaled(Vector3.ONE * z), Vector3(p.x, p.y, p.z))
	tree = Node3D.new()
	tree.transform = at
	add_child(tree)
	var bark := {
		"bake": "assets/tree/bg_bake.png",
		"bark_ch": "assets/tree/bark_ch.png",
		"bark_n": "assets/tree/bark_n.png",
		"bark_ar": "assets/tree/bark_ar.png"
	}
	var skin := mat("bark", "bark", bark)
	var bough := mat("bark_thin", "bark", {}, {"plain": true})
	for k: String in bark:
		bough.set_shader_parameter(k, skin.get_shader_parameter(k))
	for l in 2:
		var n := MeshInstance3D.new()
		n.mesh = points("bg%d.bin" % l, 21, tall)
		n.extra_cull_margin = 1.5
		put(n, skin, at, 1, [70.0, 0.0][l], [0.0, 70.0][l])
		wood.append(n)
	var leaf := {"detail": "assets/tree/leaf_detail.png", "relief": "assets/tree/leaf_normal.png"}
	var near := mat("leaves_near", "leaves", leaf, {"fade": Vector4(-2, -1, 8, 11)})
	var mid := mat("leaves_mid", "leaves", {}, {"fade": Vector4(8, 11, 34, 40)})
	var far := mat("leaves_far", "leaves_far", {}, {"fade": Vector4(34, 40, 9000, 9001)})
	var middle := at * Vector3(0, 7 * tall, 0)
	for m: ShaderMaterial in [near, mid, far]:
		m.set_shader_parameter("middle", middle)
		for k: String in leaf:
			m.set_shader_parameter(k, near.get_shader_parameter(k))
	var plan: Dictionary = main.read("res://assets/tree/back0.json")
	var raw := FileAccess.get_file_as_bytes("res://assets/tree/back0.bin")
	for k: int in plan.cells.size():
		var q: Dictionary = plan.cells[k]
		if q.what == "thin":
			continue
		for l in [0, 1] if q.what == "spray" else [2]:
			var f: String = ["spray%d", "spray_low%d", "bough_low_%s"][l] % (int(q.kind) if q.what == "spray" else q.kind)
			if not made.has(f):
				made[f] = points(f + ".bin", 19)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = made[f]
			mm.instance_count = int(q.n)
			var b := raw.slice(int(q.at), int(q.at) + int(q.n) * 64).to_float32_array()
			for i in int(q.n):
				b[i * 16 + 7] *= tall
			mm.buffer = b
			pieces.get_or_add(k, []).append(mm)
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.extra_cull_margin = 0.5
			var r: float = (q.reach + 0.5) * z * tall
			put(n, [near, mid, bough][l], at * Transform3D(Basis(), Vector3(q.mid[0], q.mid[1] * tall, q.mid[2])), 0, 60.0 + r)
			if l < 2:
				leaves.append([n, l, r])
	var crown := MeshInstance3D.new()
	crown.mesh = points("back0_leaves0.bin", 24, tall)
	crown.extra_cull_margin = 1.0
	put(crown, far, at, 0)
	leaves.append([crown, 2, 13.0 * z * tall])
	var fine := MeshInstance3D.new()
	fine.mesh = small_leaves()
	fine.extra_cull_margin = 1.0
	put(fine, far, at, 0)
	leaves.append([fine, 2, 13.0 * z * tall])
	crowns = [crown, fine]
	shade = MeshInstance3D.new()
	shade.mesh = points("back0_shade0.bin", 24, tall)
	put(shade, mat("leaf_shadow", "leaf_shadow", {"detail": "assets/tree/card_detail.png"}), at, 3)


# heather and juniper. The finest bushes are handed out again round the player whenever they enter another small square; everything farther off stands in large squares
var plants := []


# what stands where comes from make/places.py; how far each level reaches from quality.gd
func bushes(what: String, sheet: String, levels: int, dark_to: float) -> void:
	var f := FileAccess.open("res://data/%s.bin" % what, FileAccess.READ)
	var meshes := []
	var looks := []
	var p: Dictionary = list[what]
	var kinds := int(p.kinds)
	for i in f.get_32():
		var n := f.get_32()
		var m := f.get_32()
		var s := []
		s.resize(Mesh.ARRAY_MAX)
		s[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		s[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		s[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		s[Mesh.ARRAY_COLOR] = f.get_buffer(n * 16).to_color_array()
		s[Mesh.ARRAY_INDEX] = f.get_buffer(m * 4).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
		meshes.append(mesh)
	for l in levels:
		var m := mat("%s_%d" % [what, l], "heather", {}, {"last": l == levels - 1})
		looks.append(m)
		m.set_shader_parameter("sprigs", main.picture("res://" + sheet) if l == 0 else looks[0].get_shader_parameter("sprigs"))
	# only for the shadow
	var core := SphereMesh.new()
	core.radial_segments = 8
	core.rings = 4
	core.radius = 0.62
	core.height = 1.24
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	var raw := FileAccess.get_file_as_bytes(main.LAND + what + "_places.bin")
	var plant := {
		"looks": looks,
		"raw": raw,
		"small": {},
		"cell": float(p.sizes[1]),
		"near": [],
		"far": [],
		"dark": [],
		"dark_to": dark_to,
		"at": Vector2i(1 << 30, 0)
	}
	plants.append(plant)
	for q: Array in p.small:
		plant.small[Vector2i(int(q[0]), int(q[1]))] = q
	for k in kinds:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[k * levels]
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		put(n, looks[0], Transform3D(), 0)
		outer.remove_child(n)  # these follow the player into both spaces
		add_child(n)
		plant.near.append(n)
	for q: Array in p.large:
		var side: float = p.sizes[0]
		var o := Vector3((q[0] + 0.5) * side, 0, (q[1] + 0.5) * side)
		var box := AABB(
			Vector3(q[0] * side - q[5], q[3] - 0.3, q[1] * side - q[5]), Vector3(side + 2 * q[5], q[4] - q[3] + 0.6, side + 2 * q[5])
		)
		var r: float = side * 0.72 + q[5]
		var from := int(q[2])
		var all := 0
		for k in kinds:
			var c := int(q[6 + k])
			if c == 0:
				continue
			var b := raw.slice((from + all) * 48, (from + all + c) * 48).to_float32_array()
			all += c
			for l in range(1, levels):
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = meshes[k * levels + l]
				mm.instance_count = c
				mm.buffer = b
				var n := MultiMeshInstance3D.new()
				n.multimesh = mm
				n.custom_aabb = box
				put(n, looks[l], Transform3D(), 0)
				plant.far.append([n, l, r])
		var ms := MultiMesh.new()
		ms.transform_format = MultiMesh.TRANSFORM_3D
		ms.mesh = core
		ms.instance_count = all
		ms.buffer = raw.slice(from * 48, (from + all) * 48).to_float32_array()
		var e := MultiMeshInstance3D.new()
		e.multimesh = ms
		e.custom_aabb = box
		put(e, dark, Transform3D(), 3)
		plant.dark.append([e, r])


# to: metres at which one level hands over to the next, the last one where the bushes end. Two equal numbers: that level is left out
func reach(plant: Dictionary, to: Array) -> void:
	var n := to.size()
	for l in n:
		var a: float = to[l - 1] if l else 0.0
		var none: bool = a <= 0.0
		plant.looks[l].set_shader_parameter(
			"fade", Vector4(-2.0 if none else a, -1.0 if none else a * 1.25, to[l], maxf(to[l] * 1.25, 0.01))
		)
	for q: Array in plant.far:
		var l: int = q[1]
		q[0].visible = to[l] > to[l - 1]
		q[0].visibility_range_begin = maxf(to[l - 1] - q[2], 0.0)
		q[0].visibility_range_end = to[l] * 1.25 + q[2]
	for q: Array in plant.dark:
		q[0].visibility_range_end = minf(plant.dark_to, to[-1]) + q[1]
	plant.to = to[0] * 1.25
	plant.at = Vector2i(1 << 30, 0)
	if to[0] <= 0.0:
		for e: Node3D in plant.near:
			e.visible = false


var leaves := []  # of the lone tree: node, level, radius
var crowns := []  # its far crown: large leaves, or three small ones for each (make/crown.py) where the fine sprays end close by


func small_leaves() -> ArrayMesh:
	var f := FileAccess.open("res://data/crown.bin", FileAccess.READ)
	var n := f.get_32()
	var m := f.get_32()
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
	s[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
	s[Mesh.ARRAY_TANGENT] = f.get_buffer(n * 16).to_float32_array()
	s[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
	s[Mesh.ARRAY_COLOR] = f.get_buffer(n * 16).to_color_array()
	s[Mesh.ARRAY_CUSTOM1] = f.get_buffer(n * 16).to_float32_array()
	s[Mesh.ARRAY_INDEX] = f.get_buffer(m * 4).to_int32_array()
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s, [], {}, FLOATS1)
	return out


# to: metres at which the finest sprays hand over to the plain ones, and those to the far crown. 0: no finest ones
func tree_reach(to: Array, small: bool) -> void:
	var a := Vector2(to[0], to[0] * 1.35)
	var b := Vector2(to[1], to[1] * 1.18)
	var none: bool = to[0] <= 0.0
	main.mats.leaves_near.set_shader_parameter("fade", Vector4(-2, -1, a.x, a.y))
	main.mats.leaves_mid.set_shader_parameter("fade", Vector4(-2, -1, b.x, b.y) if none else Vector4(a.x, a.y, b.x, b.y))
	main.mats.leaves_far.set_shader_parameter("fade", Vector4(b.x, b.y, 9000, 9001))
	for q: Array in leaves:
		var r: float = q[2]
		q[0].visible = not (none and q[1] == 0)
		q[0].visibility_range_end = [a.y + r, b.y + r, 0.0][q[1]]
		q[0].visibility_range_begin = [0.0, maxf(a.x - r, 0.0), maxf(b.x - r, 0.0)][q[1]]
	crowns[0].visible = not small
	crowns[1].visible = small


func near_plants(p: Vector2) -> void:  # the bushes one stands beside
	for plant: Dictionary in plants:
		if plant.to <= 0.0:
			continue
		var cell: float = plant.cell
		var at := Vector2i((p / cell).floor())
		if at == plant.at:
			continue
		plant.at = at
		var middle := (Vector2(at) + Vector2.ONE * 0.5) * cell
		var far: float = plant.to + cell * 1.42 + 1.0
		var n := ceili(far / cell)
		var got := []
		for e in plant.near:
			got.append(PackedByteArray())
		for j in range(-n, n + 1):
			for i in range(-n, n + 1):
				var q: Variant = plant.small.get(at + Vector2i(i, j))
				if q == null or Vector2(i, j).length() * cell > far + cell * 0.71:
					continue
				var from := int(q[2])
				for k in got.size():
					var c := int(q[6 + k])
					if c:
						got[k].append_array(plant.raw.slice(from * 48, (from + c) * 48))
						from += c
		for k in got.size():
			var e: MultiMeshInstance3D = plant.near[k]
			var mm := e.multimesh
			var c: int = got[k].size() / 48
			e.visible = c > 0
			if c == 0:
				continue
			if mm.instance_count < c:
				mm.instance_count = c + 64
			got[k].resize(mm.instance_count * 48)
			mm.buffer = got[k].to_float32_array()
			mm.visible_instance_count = c
			e.custom_aabb = AABB(Vector3(middle.x - far - 3, -20, middle.y - far - 3), Vector3(2 * far + 6, 240, 2 * far + 6))


func flowers() -> void:  # a stem and eight petals round a yellow middle
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var one := func(p: Vector3, m: Vector3, q: Color) -> void:
		v.append(p)
		n.append(m)
		c.append(q)
	for a in 2:
		var s := Vector3(0.0022, 0, 0) if a else Vector3(0, 0, 0.0022)
		for t: Array in [[-1, 0], [1, 0], [1, 1], [-1, 0], [1, 1], [-1, 1]]:
			one.call(s * t[0] + Vector3(0, t[1], 0), Vector3.UP, Color(0.16, 0.18, 0.07, t[1]))
	for i in 8:
		var d := Vector3(cos(i * TAU / 8), 0, sin(i * TAU / 8))
		var s := Vector3(-d.z, 0, d.x)
		var white := Color(0.86, 0.85, 0.80, 2) * (0.92 + 0.08 * (i % 3))
		white.a = 2
		var a := d * 0.007 + Vector3(0, 0.001, 0)
		var m := (Vector3.UP + d * 0.25).normalized()
		var tip := d * 0.024 + Vector3(0, 0.0035, 0)
		for p: Vector3 in [a - s * 0.0025, tip - s * 0.0062, tip + s * 0.0062, a - s * 0.0025, tip + s * 0.0062, a + s * 0.0025]:
			one.call(p, m, white)
	for i in 6:
		for p: Vector3 in [
			Vector3(0, 0.0062, 0),
			Vector3(cos(i * TAU / 6), 0.18, sin(i * TAU / 6)) * 0.0078,
			Vector3(cos((i + 1) * TAU / 6), 0.18, sin((i + 1) * TAU / 6)) * 0.0078
		]:
			one.call(p, (Vector3.UP + p * 60).normalized(), Color(0.62, 0.40, 0.06, 2))
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	s[Mesh.ARRAY_NORMAL] = n
	var f := PackedFloat32Array()
	for q in c:
		f.append_array([q.r, q.g, q.b, q.a])
	s[Mesh.ARRAY_CUSTOM0] = f
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var look := mat("flower", "flower", {})
	var d := FileAccess.get_file_as_bytes(main.LAND + "flower_places.bin").to_float32_array()
	for q: Array in list.flower:
		var o := Vector3((q[0] + 0.5) * 32, d[int(q[2]) * 7 + 1], (q[1] + 0.5) * 32)
		var b := PackedFloat32Array()
		for i in range(q[2], q[2] + q[3]):
			var e := i * 7
			b.append_array(
				[cos(d[e + 3]), d[e + 4], d[e + 5], d[e] - o.x, 0, 1, d[e + 6], d[e + 1] - o.y, sin(d[e + 3]), 0, 1, d[e + 2] - o.z]
			)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = int(q[3])
		mm.buffer = b
		var i := MultiMeshInstance3D.new()
		i.multimesh = mm
		i.custom_aabb = AABB(Vector3(-17, -20, -17), Vector3(34, 40, 34))
		put(i, look, Transform3D(Basis(), o), 0, 70.0)


func water() -> void:
	var n := MeshInstance3D.new()
	var q := PlaneMesh.new()
	var p: Dictionary = main.place.pond
	q.size = Vector2(p.rx, p.rz) * 2.6
	n.mesh = q
	put(n, mat("water", "water", {}), Transform3D(Basis(), Vector3(p.x, p.level, p.z)), 0)


# the 32 stones nearest to the eye, where the meadow leaves room: middle, half width and length, turn, all where the stone meets the ground
func near_places(eye: Vector2) -> Array[Vector4]:
	var order := []
	for i in stones.size():
		var f: Array = stones[i].foot
		var d: float = spots[i].distance_to(eye) - f[2] - f[3]
		if d < 50.0 and f[2] > 0.0:
			order.append([d, i])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array[Vector4] = []
	var t: Dictionary = list.tree
	out.append(Vector4(t.x, t.z, floorf(1.2 * t.size * 100) + 1.2 * t.size / 10.0, 0))
	for o: Array in order.slice(0, 31):
		var f: Array = stones[o[1]].foot
		out.append(Vector4(f[0], f[1], maxf(floorf(f[3] * 100), 1.0) + minf(f[2], 9.9) / 10.0, f[4]))
	return out


static func read_solid(path: String, void_: bool) -> PackedFloat32Array:
	var high := FileAccess.get_file_as_bytes(path).to_float32_array()
	if void_:
		for i in high.size():  # nothing at all in the void: there one falls
			if high[i] < -300.0:
				high[i] = NAN
	return high


func solids() -> void:  # what one cannot walk through: land, cliffs, stones, the tree
	var body := StaticBody3D.new()
	add_child(body)
	var one := func(shape: Shape3D, at: Transform3D) -> void:  # into the newest body
		var c := CollisionShape3D.new()
		c.shape = shape
		c.transform = at
		get_child(-1).add_child(c)
	var lands := [main.LAND, main.ISLAND, main.SANDS]
	var highs: Array = await main.asides(
		lands.map(func(l: String) -> Callable: return read_solid.bind(l + "fine_solid.f32", l == main.ISLAND))
	)
	for from: String in lands:
		var f: Dictionary = main.place.fine if from == main.LAND else main.red.fine if from == main.ISLAND else main.sands.fine
		var high: PackedFloat32Array = highs[lands.find(from)]
		var n := int(f.nz)  # the engine wants squares: the land outside is two of them, with one column in common
		for part in roundi(f.nx / f.nz):
			var left: int = part * (n - 1)
			var land := HeightMapShape3D.new()
			land.map_width = n
			land.map_depth = n
			land.map_data = high if f.nx == f.nz else await main.aside(square.bind(high, int(f.nx), left, n))
			await main.breathe()
			one.call(land, Transform3D(Basis(), Vector3(f.x + left + (n - 1) * 0.5, 0, f.z + (n - 1) * 0.5)))
			await main.breathe()
	# each rock wall is a body of its own: the engine has room for only so many parts in one body, and beyond that it drops all of them, the land too
	for e: MeshInstance3D in main.find_children("cliff_*", "MeshInstance3D", true, false):
		body = StaticBody3D.new()
		body.collision_layer = main.ROCK
		add_child(body)
		one.call(e.mesh.create_trimesh_shape(), Transform3D())
		await main.breathe()
	for e: MeshInstance3D in main.find_children("crag_*", "MeshInstance3D", true, false):
		if not e.has_meta("solid") or e.get_meta("solid").is_empty():
			continue
		body = StaticBody3D.new()
		body.collision_layer = main.ROCK
		body.position = e.get_parent().position  # where the island or the range lies
		add_child(body)
		var c := ConcavePolygonShape3D.new()
		c.set_faces(e.get_meta("solid"))
		one.call(c, Transform3D())
		await main.breathe()
	for b: StaticBody3D in main.village.solids() + [main.flora.solids()]:
		b.collision_layer = main.ROCK
		b.position = main.IN
		add_child(b)
		await main.breathe()
	for b: StaticBody3D in main.dune.solids():
		b.collision_layer = main.ROCK
		add_child(b)
		await main.breathe()
	add_child(main.dragon.solid())
	body = StaticBody3D.new()
	add_child(body)
	var skins := {}
	for k: String in rocks:
		skins[k] = (rocks[k][0] as ArrayMesh).create_convex_shape(true, true).points
		await main.breathe()
	for i in stones.size():
		var s: Dictionary = stones[i]
		if s.size < 0.45:
			continue
		var b := Basis(Vector3(1, 0, 0), s.lean[0]) * Basis(Vector3(0, 0, 1), s.lean[1]) * Basis(Vector3.UP, s.turn)
		var p := PackedVector3Array()
		for v: Vector3 in skins[s.kind]:
			p.append(b * v * s.size)
		var c := ConvexPolygonShape3D.new()
		c.points = p
		one.call(c, Transform3D(Basis(), Vector3(s.x, s.y - s.sink, s.z)))
	var faces := (points("bg1.bin", 21, list.tree.get("tall", 1.0)) as ArrayMesh).get_faces()
	for i in faces.size():
		faces[i] = tree.transform * faces[i]
	var hard := ConcavePolygonShape3D.new()
	hard.set_faces(faces)
	one.call(hard, Transform3D())
	trunk = get_child(-1).get_child(-1)
	trunk.set_meta("of", "wood")  # what an axe finds there (craft/held.gd)


func square(from: PackedFloat32Array, wide: int, left: int, n: int) -> PackedFloat32Array:  # n x n numbers out of a wider map
	var out := PackedFloat32Array()
	for z in n:
		out.append_array(from.slice(z * wide + left, z * wide + left + n))
	return out
