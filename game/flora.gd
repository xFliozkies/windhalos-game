extends Node3D
# What grows on the red island (land/flora.py says where). Trees stand each for itself; the small plants are handed out again round the player
# whenever they enter another square, one list for each kind and level. The shaders melt one level into the next, dot by dot.
const TREES := [[-2.0, -1.0, 26.0, 34.0], [26.0, 34.0, 82.0, 98.0], [82.0, 98.0, 270.0, 310.0], [270.0, 310.0, 1e6, 2e6]]
const PLANTS := [[-2.0, -1.0, 12.0, 17.0], [12.0, 17.0, 34.0, 44.0], [34.0, 44.0, 120.0, 150.0]]
const CELL := 16.0
const SHADE := 45.0  # metres to which small plants throw a shadow
const MAGIC := ["stonebearer", "heartcup"]  # they carry light, and it falls on the ground round them
const POOL := 40.0
const LIES := ["cushion"]  # they lie on the land like a cloth
const HANGS := ["creeper"]  # they hang before a wall: the wind hardly moves them
const DEAD := {"bark": Color("#8d7a70"), "crack": Color("#43302c"), "lay": Vector2(1.0, 0.42), "relief": 0.8}
var main: Node3D
var pieces := {}
var trees := []
var looks := {}
var kinds := []  # of the small plants: where they stand, square by square, and what draws them
var at := Vector2i(1 << 30, 0)
var how := 1.0


func _init(m: Node3D) -> void:
	main = m
	pieces = load(main.Lands.file("flora.res")).get_meta("pieces")
	trees = main.read(main.Lands.file("flora.json")).trees


func look(what: String, fade: Array, own := "") -> ShaderMaterial:  # what: leaf, magic, bark or dead
	var n := "wrath_%s_%s%s" % [what, fade, own]
	if looks.has(n):
		return looks[n]
	var wood := what in ["bark", "dead"]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wrath_%s.gdshader" % ("bark" if wood else what))
	for k: String in ["base", "nah"] if wood else ["base", "nal"]:
		var file := "res://assets/flora/wrath_%s_%s.png" % ["bark" if wood else what, k]
		if not looks.has(file):
			looks[file] = main.picture(file)
		m.set_shader_parameter(k, looks[file])
	if what == "dead":
		for k: String in DEAD:
			m.set_shader_parameter(k, DEAD[k])
	if own in LIES:
		m.set_shader_parameter("drape", 1.0)
	if own in HANGS:
		m.set_shader_parameter("sway", 0.12)
	m.set_shader_parameter("fade", Vector4(fade[0], fade[1], fade[2], fade[3]))
	m.set_meta("fade", fade)
	looks[n] = m
	return m


const ALWAYS := [-2.0, -1.0, 1e6, 2e6]  # for the shadow: there the shader does not know where the eye is


func setup() -> void:
	for t: Dictionary in trees:
		var levels: Dictionary = pieces[t.piece].levels
		var here := where(t)
		for l: int in levels:
			var e := tree(levels[l], here, TREES[l])
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			e.visibility_range_begin = maxf(TREES[l][0] * 0.7 * t.size - 1.0, 0.0)  # reach() may bring it nearer
			e.visibility_range_end = TREES[l][3] * 1.1 * t.size + 1.0 if l < 3 else 0.0
			e.custom_aabb = AABB(Vector3(-12, -2, -12), Vector3(24, 17, 24))  # the same middle for all levels, and room for the wind
		var s := tree(levels[1], here, ALWAYS)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		s.visibility_range_end = 190.0
	var f := FileAccess.open(main.Lands.file("flora.bin"), FileAccess.READ)
	for i in f.get_32():
		var piece := f.get_buffer(16).get_string_from_ascii()
		var n := f.get_32()
		var raw := f.get_buffer(n * 48)
		var v := raw.to_float32_array()
		var kind := {"cells": {}, "draw": []}
		for k in n:
			var c := Vector2i(floori(v[k * 12 + 3] / CELL), floori(v[k * 12 + 11] / CELL))
			if not kind.cells.has(c):
				kind.cells[c] = PackedByteArray()
			kind.cells[c].append_array(raw.slice(k * 48, k * 48 + 48))
		var levels: Dictionary = pieces[piece].levels
		var sort := piece.get_slice("_", 0)
		var magic := sort in MAGIC
		for l in 4:
			var shade := l == 3
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = levels[1 if shade else l].mesh
			var e := MultiMeshInstance3D.new()
			e.multimesh = mm
			e.material_override = look("magic" if magic else "leaf", ALWAYS if shade else PLANTS[l], sort if sort in LIES + HANGS else "")
			e.cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			)
			add_child(e)
			kind.draw.append([e, SHADE if shade else PLANTS[l][3] * 1.4])
		if magic:
			kind.draw.append([pool(), POOL])
		kinds.append(kind)


func pool() -> MultiMeshInstance3D:  # a disc of rings; the shader lays it on the land
	var v := PackedVector3Array([Vector3.ZERO])
	var ix := PackedInt32Array()
	for ring in 4:
		for i in 14:
			var a := i * TAU / 14.0
			v.append(Vector3(cos(a), 0, sin(a)) * [0.22, 0.45, 0.7, 1.0][ring])
			var o := 1 + ring * 14
			var j := (i + 1) % 14
			if ring == 0:
				ix.append_array([0, o + i, o + j])
			else:
				ix.append_array([o + i - 14, o + i, o + j, o + i - 14, o + j, o + j - 14])
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	s[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
	if not looks.has("pool"):
		looks.pool = ShaderMaterial.new()
		looks.pool.shader = load("res://shaders/magic_pool.gdshader")
		looks.pool.set_meta("fade", ALWAYS)
	var e := MultiMeshInstance3D.new()
	e.multimesh = MultiMesh.new()
	e.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	e.multimesh.mesh = m
	e.material_override = looks.pool
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(e)
	return e


func where(t: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, t.turn).scaled(Vector3.ONE * t.size), Vector3(t.at[0], t.at[1], t.at[2]))


func tree(level: Dictionary, here: Transform3D, fade: Array) -> MeshInstance3D:
	var e := MeshInstance3D.new()
	e.mesh = level.mesh
	e.transform = here
	for i in level.looks.size():
		e.set_surface_override_material(i, look(level.looks[i], fade))
	add_child(e)
	return e


func lamps(all: PackedVector4Array) -> void:  # the small fires of a village light its creepers as well
	for m: Variant in looks.values():
		if m is ShaderMaterial:
			m.set_shader_parameter("lamps", all)


func apply(l: Dictionary) -> void:  # the red earth that lies on roots and boughs is the earth of the ground
	for m: Variant in looks.values():
		if m is ShaderMaterial:
			m.set_shader_parameter("earth", Color(l.ground.dirt))
			m.set_shader_parameter("dirt", Color(l.ground.dirt))


func reach(share: float) -> void:  # on the lower settings each level hands over earlier; nothing ends earlier
	how = share
	for m: Variant in looks.values():
		if m is ShaderMaterial and m.get_meta("fade") != ALWAYS:
			var f: Array = m.get_meta("fade")
			var end: float = 1.0 if f[3] in [150.0, 2e6] else share
			m.set_shader_parameter("fade", Vector4(f[0] * share, f[1] * share, f[2] * end, f[3] * end))
	at = Vector2i(1 << 30, 0)


func near(p: Vector2) -> void:  # the small plants round the player
	var c := Vector2i((p / CELL).floor())
	if c == at:
		return
	at = c
	var middle := (Vector2(c) + Vector2.ONE * 0.5) * CELL
	for kind: Dictionary in kinds:
		for q: Array in kind.draw:
			var far: float = q[1] + CELL * 0.71
			var n := ceili(far / CELL)
			var got := PackedByteArray()
			for j in range(-n, n + 1):
				for i in range(-n, n + 1):
					var here: Variant = kind.cells.get(c + Vector2i(i, j))
					if here != null and Vector2(i, j).length() * CELL < far + CELL * 0.71:
						got.append_array(here)
			var e: MultiMeshInstance3D = q[0]
			var many := got.size() / 48
			e.visible = many > 0
			if many == 0:
				continue
			var mm := e.multimesh
			if mm.instance_count < many:
				mm.instance_count = many + 32
			got.resize(mm.instance_count * 48)
			mm.buffer = got.to_float32_array()
			mm.visible_instance_count = many
			e.custom_aabb = AABB(Vector3(middle.x - far - 12, -20, middle.y - far - 12), Vector3(2 * far + 24, 380, 2 * far + 24))


func solids() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = main.INSIDE
	var shapes := {}
	for t: Dictionary in trees:
		if not shapes.has(t.piece):
			shapes[t.piece] = ConcavePolygonShape3D.new()
			shapes[t.piece].set_faces(pieces[t.piece].solid)
		var s: ConcavePolygonShape3D = shapes[t.piece]
		if not is_equal_approx(t.size, 1.0):  # the engine wants bodies that are not scaled
			s = ConcavePolygonShape3D.new()
			var v: PackedVector3Array = pieces[t.piece].solid.duplicate()
			for i in v.size():
				v[i] *= t.size
			s.set_faces(v)
		var c := CollisionShape3D.new()
		c.shape = s
		c.transform = where(t).orthonormalized()
		body.add_child(c)
	return body
