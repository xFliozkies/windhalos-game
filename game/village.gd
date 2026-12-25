extends Node3D
# The villages and ruins on the island. What stands where: data/buildings.json (land/village.py); the pieces: data/buildings.res (build.gd).
# Every piece has four levels; one melts into the next, dot by dot. The terraces have floors of their own, in the material of the ground.
const REACH := [14.0, 42.0, 150.0]  # metres at which a level hands over to the next, on the highest setting
const LATER := 70.0  # ruins keep their second level longer: their third has no picture of its own
const ENDS := 900.0
# Words cut into the stone, see kirren/README.md: place and piece, then the part of its front that the picture covers, in metres from its own middle:
# x from, height from, x to, height to (GATE in kirren/build.py)
const CARVED := {"ruin-1 ruin_gate": Vector4(-3.3, 1.5, 3.3, 5.1)}
var main: Node3D
var list := {}
var pieces := {}
var parts := []  # node, level, is it a ruin, radius
var shades := []


func _init(m: Node3D) -> void:
	main = m
	list = main.read(main.ISLAND + "buildings.json")
	pieces = load(main.ISLAND + "buildings.res").get_meta("pieces")


func setup() -> void:
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/building.gdshader")
	look.set_shader_parameter("base", main.picture("res://assets/wrath/wrath_base.png"))
	look.set_shader_parameter("relief", main.picture("res://assets/wrath/wrath_normal.png"))
	look.set_shader_parameter("words", main.picture("res://assets/kirren/gate.png"))
	main.mats.building = look
	var plain := StandardMaterial3D.new()  # for the shadow only
	for p: Dictionary in list.pieces:
		var levels: Dictionary = pieces[p.piece].levels
		var at := Transform3D(Basis(Vector3.UP, p.turn), Vector3(p.at[0], p.at[1], p.at[2]))
		var box: AABB = levels[0].get_aabb()
		var r := box.get_center().length() + box.size.length() * 0.5
		var small := box.size.length() < 3.2
		for l: int in levels:
			var e := node(levels[l], at)
			e.material_override = look
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			e.set_instance_shader_parameter("foot", p.foot)
			e.set_instance_shader_parameter("carving", CARVED.get(p.site + " " + p.piece, Vector4()))
			parts.append([e, l, p.piece.begins_with("ruin"), r, levels.size() - 1, small])
		for l in [1, 2]:
			var e := node(levels[l], at)
			e.material_override = plain
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			shades.append([e, l, r])
	for f: Dictionary in list.floors:
		add_child(terrace(f))
	fires()
	reach(1.0)


func node(m: Mesh, at: Transform3D) -> MeshInstance3D:
	var e := MeshInstance3D.new()
	e.mesh = m
	e.transform = at
	add_child(e)
	return e


# how: 1 on the highest setting, less on the others
func reach(how: float) -> void:
	for q: Array in parts:
		var e: MeshInstance3D = q[0]
		var to: Array = REACH.map(func(d: float) -> float: return d * how)
		if q[2]:
			to[1] = LATER * how
		var l: int = q[1]
		var end: float = ENDS if not q[5] else 260.0
		var a: float = to[l - 1] if l else -2.0
		var b: float = to[l] if l < q[4] else end
		e.set_instance_shader_parameter("fade", Vector4(a * 0.88, a * 1.14 if l else -1.0, b * 0.88, b * 1.14))
		e.visibility_range_begin = maxf(a * 0.88 - q[3], 0.0)
		e.visibility_range_end = b * 1.14 + q[3]
	for q: Array in shades:
		var e: MeshInstance3D = q[0]
		e.visibility_range_begin = 0.0 if q[1] == 1 else 34.0 * how
		e.visibility_range_end = 34.0 * how if q[1] == 1 else 210.0


func terrace(f: Dictionary, side := true) -> MeshInstance3D:
	var flat := PackedVector2Array()
	for q: Array in f.outline:
		flat.append(Vector2(q[0], q[1]))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in Geometry2D.triangulate_polygon(flat):
		v.append(Vector3(flat[i].x, f.y, flat[i].y))
		n.append(Vector3.UP)
	for i in range(0, v.size(), 3):  # clockwise seen from above
		if (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).y > 0.0:
			var a := v[i + 1]
			v[i + 1] = v[i + 2]
			v[i + 2] = a
	# the earth behind the wall: one sees it between the stones
	if side:
		var inner_ := Geometry2D.offset_polygon(flat, -0.22)[0]
		for i in inner_.size():
			var a := inner_[i]
			var b := inner_[(i + 1) % inner_.size()]
			var o := (b - a).orthogonal().normalized()
			var p := [Vector3(a.x, f.y, a.y), Vector3(b.x, f.y, b.y), Vector3(b.x, f.y - 2.9, b.y), Vector3(a.x, f.y - 2.9, a.y)]
			for k in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:  # both faces, so that nobody has to think about which way round the outline runs
				v.append(p[k])
				n.append(Vector3(o.x, 0, o.y))
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	s[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
	var e := MeshInstance3D.new()
	e.name = "floor"
	e.mesh = m
	e.material_override = main.mats.ground
	return e


func fires() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.30, 0.46)
	q.center_offset = Vector3(0, 0.15, 0)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/flame.gdshader")
	main.mats.flame = m
	for g: Dictionary in list.lamps:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = q
		mm.instance_count = g.at.size()
		for i in g.at.size():
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(g.at[i][0], g.at[i][1], g.at[i][2])))
			mm.set_instance_custom_data(i, Color(fposmod(i * 0.381 + 0.13, 1.0), 0, 0))
		var e := MultiMeshInstance3D.new()
		e.multimesh = mm
		e.material_override = m
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.visibility_range_end = 420.0
		add_child(e)


var near := -1


func look(eye: Vector3) -> void:  # eye: from the middle of the island. The lamps of the nearest village light its walls and its ground
	var best := -1
	for i in list.lamps.size():
		var g: Array = list.lamps[i].middle
		if Vector3(g[0], g[1], g[2]).distance_to(eye) < 260.0:
			best = i
	if best == near:
		return
	near = best
	if near < 0:
		RenderingServer.global_shader_parameter_set("lamps_mid", Vector4())
		return
	var c: Dictionary = list.lamps[near]
	var all := PackedVector4Array()
	all.resize(12)
	for i in c.at.size():
		all[i] = Vector4(c.at[i][0] + main.IN.x, c.at[i][1] + 0.12, c.at[i][2] + main.IN.z, fposmod(i * 0.381 + 0.13, 1.0))
	for m: String in ["building", "ground", "crag"]:
		main.mats[m].set_shader_parameter("lamps", all)
	if main.flora:
		main.flora.lamps(all)
	RenderingServer.global_shader_parameter_set("lamps_mid", Vector4(c.middle[0] + main.IN.x, c.middle[1], c.middle[2] + main.IN.z, 1.0))


# one body for each place, so that no body gets too many parts
func solids() -> Array[StaticBody3D]:
	var bodies := {}
	var shapes := {}
	for p: Dictionary in list.pieces:
		if not bodies.has(p.site):
			bodies[p.site] = StaticBody3D.new()
		if not shapes.has(p.piece):
			shapes[p.piece] = pieces[p.piece].solid.map(
				func(v: PackedVector3Array) -> ConvexPolygonShape3D:
					var c := ConvexPolygonShape3D.new()
					c.points = v
					return c
			)
		for s: Shape3D in shapes[p.piece]:
			var c := CollisionShape3D.new()
			c.shape = s
			c.transform = Transform3D(Basis(Vector3.UP, p.turn), Vector3(p.at[0], p.at[1], p.at[2]))
			bodies[p.site].add_child(c)
	var ground := StaticBody3D.new()
	for f: Dictionary in list.floors:
		var c := CollisionShape3D.new()
		var e := terrace(f, false)
		c.shape = e.mesh.create_trimesh_shape()
		e.free()
		ground.add_child(c)
	bodies.ground = ground
	var out: Array[StaticBody3D] = []
	out.assign(bodies.values())
	return out
