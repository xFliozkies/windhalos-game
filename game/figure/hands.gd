extends Node3D
# The player's hands before their own eyes: a pair of its own, only for this view. The gloves of the figure and the lower part of its sleeves, laid on the hands of gestures.gd.
# They have their own field of view and never cut into walls. Friends see the arms of the figure instead (arms.gd).
const Gestures := preload("gestures.gd")
const Figure := preload("figure.gd")
const FOV := 50.0  # as in the workshop, where the gestures were approved
var gestures: Gestures
var bones := Skeleton3D.new()
# So near the eyes black cloth needs a little light in it, otherwise it is a hole without folds
const NEAR := {"gloves": {"shine": 0.7, "bright": 1.3}, "coat": {"bright": 1.7, "fluff": 0.45, "shine": 0.6}}

var pieces: Array[MeshInstance3D] = []


func _init(pattern: Figure, g: Gestures) -> void:
	gestures = g
	add_child(bones)
	for s in 2:
		for k in Gestures.COUNT:
			bones.add_bone("%s%d" % ["lr"[s], k])
	var s: Skeleton3D = pattern.find_children("*", "Skeleton3D", true, false)[0]
	var shader: Shader = load("res://shaders/figure_hands.gdshader")
	var made := {}
	for i in pattern.parts():
		var kind: String = i.get_meta("kind")
		if not kind in ["gloves", "coat"]:
			continue
		if not made.has(kind):
			made[kind] = i.material_override.duplicate()
			made[kind].shader = shader
			made[kind].set_shader_parameter("fov", FOV)
			for k: String in NEAR[kind]:
				made[kind].set_shader_parameter(k, NEAR[kind][k])
		var m := MeshInstance3D.new()
		m.skin = _laid(i.skin, s)
		m.mesh = _opened(i.mesh, m.skin) if kind == "gloves" else _sleeves(i.mesh)
		m.material_override = made[kind]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # the shadow is that of the figure
		m.custom_aabb = AABB(Vector3(-1, -1, -1.2), Vector3(2, 2, 1.6))
		bones.add_child(m)
		m.skeleton = NodePath("..")
		pieces.append(m)
	visible = false


static func _laid(from: Skin, s: Skeleton3D) -> Skin:  # each bone of the figure -> the bone of the hands that carries its points
	var to := Skin.new()
	var binds := Figure.Arms.binds()
	var laid := Figure.Arms.laid()
	for i in from.get_bind_count():
		var n := Figure.bone_of(from, s, i)
		var side := "Right" if n.begins_with("Right") else "Left"
		var first := Gestures.COUNT if side == "Right" else 0
		var part := n.trim_prefix(side)
		var fore := Gestures.heads[1] - Gestures.heads[0]
		fore.x *= 1.0 if side == "Right" else -1.0
		if Gestures.NAMES.has(part):
			var a: Basis = laid[n]
			to.add_bind(first + Gestures.NAMES[part], Transform3D(a, -(a * binds[n].origin)))
		else:  # the sleeve hangs on the forearm; it is held at the wrist, where one sees it
			var a: Basis = laid[side + "LowerArm"]
			to.add_bind(first, Transform3D(a, fore - a * binds[side + "Hand"].origin))
	return to


# The gloves were made on curled fingers, with a sharp fold in every joint. Stretched out, the light still shows these folds as bands across the fingers.
# So the normals come from the opened hand: laid out there, evened, and turned back.
static func _opened(from: Mesh, skin: Skin) -> ArrayMesh:
	var g := Gestures.new()
	g.pose("draw")
	for i in 90:
		g.step(0.05)
	var turns: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var b := skin.get_bind_bone(i)
		@warning_ignore("integer_division")
		turns.append(g.both[b / Gestures.COUNT].bones[b % Gestures.COUNT] * skin.get_bind_pose(i))
	var a := from.surface_get_arrays(0)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var old: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var many := at.size()
	@warning_ignore("integer_division")
	var each: int = a[Mesh.ARRAY_BONES].size() / many
	var lies: Array[Basis] = []
	var place := PackedVector3Array()
	var one := PackedInt32Array()  # points that share a place share a normal, also over the seams of the picture
	var known := {}
	for v in many:
		var b := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
		var o := Vector3.ZERO
		for k in each:
			var w: float = a[Mesh.ARRAY_WEIGHTS][v * each + k]
			if w > 0.0:
				var t := turns[a[Mesh.ARRAY_BONES][v * each + k]]
				b = Basis(b.x + t.basis.x * w, b.y + t.basis.y * w, b.z + t.basis.z * w)
				o += t.origin * w
		lies.append(b)
		place.append(b * at[v] + o)
		var key := Vector3i((at[v] * 20000.0).round())
		if not known.has(key):
			known[key] = v
		one.append(known[key])
	var n := PackedVector3Array()
	n.resize(many)
	for t in range(0, ix.size(), 3):
		var p := [one[ix[t]], one[ix[t + 1]], one[ix[t + 2]]]
		var c := (place[p[2]] - place[p[0]]).cross(place[p[1]] - place[p[0]])  # as long as the triangle is large
		for v: int in p:
			n[v] += c
	for v in many:
		n[v] = n[v].normalized()
	for round_ in 5:
		var next := n.duplicate()
		for t in range(0, ix.size(), 3):
			for k in 3:
				var u := one[ix[t + k]]
				var w := one[ix[t + (k + 1) % 3]]
				next[u] += n[w] * 0.5
				next[w] += n[u] * 0.5
		for v in many:
			n[v] = next[v].normalized()
	var tangents: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	for v in many:
		var m := (lies[v].inverse() * n[one[v]]).normalized()
		if m.dot(old[v]) < 0.2:  # the hem, where inside and outside meet
			continue
		old[v] = m
		var t := Vector3(tangents[v * 4], tangents[v * 4 + 1], tangents[v * 4 + 2])
		t = (t - m * t.dot(m)).normalized()
		tangents[v * 4] = t.x
		tangents[v * 4 + 1] = t.y
		tangents[v * 4 + 2] = t.z
	a[Mesh.ARRAY_NORMAL] = old
	a[Mesh.ARRAY_TANGENT] = tangents
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if each == 8 else 0)
	return made


static func _sleeves(from: Mesh) -> ArrayMesh:
	var a := from.surface_get_arrays(0)
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var many := c.size()
	var fresh := PackedInt32Array()
	fresh.resize(many)
	fresh.fill(-1)
	var keep := PackedInt32Array()
	var out := PackedInt32Array()
	for t in range(0, ix.size(), 3):
		if minf(c[ix[t]].r, minf(c[ix[t + 1]].r, c[ix[t + 2]].r)) < 0.35:
			continue
		for k in 3:
			var v := ix[t + k]
			if fresh[v] < 0:
				fresh[v] = keep.size()
				keep.append(v)
			out.append(fresh[v])
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_INDEX] = out
	for what: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		var each: int = a[what].size() / many
		var q: Variant = a[what].duplicate()
		q.resize(keep.size() * each)
		for i in keep.size():
			for k in each:
				q[i * each + k] = a[what][keep[i] * each + k]
		b[what] = q
	var m := ArrayMesh.new()
	var eight: bool = b[Mesh.ARRAY_BONES].size() == keep.size() * 8
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if eight else 0)
	return m


func show_now() -> void:
	visible = gestures.now != "away" or gestures.both[0].place.y > -0.42
	if not visible:
		return
	for s in 2:
		for k in Gestures.COUNT:
			bones.set_bone_pose(s * Gestures.COUNT + k, gestures.both[s].bones[k])


func hollow(side: int, cam: Camera3D) -> Vector3:  # the place in the world where the player SEES the hollow of the hand: the hands have their own field of view
	var p := gestures.hollow(side)
	var k := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(FOV) * 0.5)
	return cam.global_transform * Vector3(p.x * k, p.y * k, p.z)


func shine(at: Vector3, power: float, color: Color) -> void:
	for m in pieces:
		m.set_instance_shader_parameter("held_at", Vector4(at.x, at.y, at.z, power))
		m.set_instance_shader_parameter("held_color", color)
