extends "reach.gd"
# A branch of a tree, broken off with bare hands (materials/CRAFTING.md): look at it, hold the left button. One steps up to it, both hands reach for it and pull it down, it bends, creaks and snaps; its leafy end drops, and the branch lies before the feet.
# Only some trees have such a branch (director, 2026-12-27), and it is one of their own. Let go before it snaps, and the hands let go too. After some days another one has grown.
# The movement is worked out beforehand (tools/craft/pull.py), the branches as well (tools/craft/shoot.py): stump, the thing `branch`, twigs, leaves.
const REACH := 2.7  # metres from the eyes to the middle of the branch
const DAYS := 2.0  # until a new one has grown
const FAR := 70.0  # metres: nobody sees it come back
const SAYS := "Branch"
const MIDDLE := Vector3(0, 0.30, 0)  # the words stand there
var limbs: Array[Limb] = []
var instead := []  # what gave way to them: cell, number in there
var looks := []  # the skins of a branch that is being bent; all others share the still ones


class Limb:
	extends Spot
	var stump: MeshInstance3D
	var bough: MeshInstance3D
	var twigs: MeshInstance3D
	var leaves: Node3D
	var fallen: RigidBody3D  # its twigs on the ground
	var cut := false  # the limb it grew on has fallen (cut.gd)

	func there() -> bool:
		return gone < 0.0 and not cut


func _ready() -> void:
	_read()
	for i in 3:
		looks.append([_look("young-bark"), _look("ash-planed")])  # still, bent, bent by a friend
	var p: Dictionary = main.things.list.tree
	var tree := Transform3D(Basis(Vector3.UP, p.turn), Vector3(p.x, p.y, p.z))
	var f := FileAccess.open("res://assets/tree/shoot.bin", FileAccess.READ)
	for q: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://assets/tree/shoot.json")):
		instead.append(q.instead)
		for mm: MultiMesh in main.things.pieces[int(q.instead[0])]:  # the one that was there before
			mm.set_instance_transform(int(q.instead[1]), Transform3D(Basis.from_scale(Vector3.ONE * 1e-4), Vector3.ZERO))
		var l := Limb.new()
		l.foot = tree * Transform3D(Basis(_v(q.turn[0]), _v(q.turn[1]), _v(q.turn[2])), _v(q.at))
		l.eyes = l.foot * _lies(PackedFloat32Array(book.rest)).affine_inverse()
		l.stump = _seen(Goods.net(f, q.stump), l.foot)
		l.bough = _seen(Goods.meshes["branch"][0], l.foot)
		l.twigs = _seen(Goods.net(f, q.twigs), l.foot)
		l.leaves = _leaves(q.leaves)
		l.leaves.transform = l.foot
		add_child(l.leaves)
		limbs.append(l)
	for l in limbs:
		_skin(l, 0)


func _leaves(rows: Array) -> Node3D:  # sprays of the tree, near and farther off as everywhere in its crown
	var out := Node3D.new()
	out.top_level = true
	for kind in 2:
		var mine := rows.filter(func(q: Array) -> bool: return int(q[0]) == kind)
		var b := PackedFloat32Array()
		for q: Array in mine:
			b.append_array(PackedFloat32Array(q.slice(1)))
		for level in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = main.things.points(["spray%d.bin", "spray_low%d.bin"][level] % kind, 19)
			mm.instance_count = mine.size()
			mm.buffer = b
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.material_override = main.mats[["leaves_near", "leaves_mid"][level]]
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # as all leaves of the crown: their shadow is a picture of its own
			n.extra_cull_margin = 0.5
			n.visibility_range_end = 60.0
			out.add_child(n)
	return out


func _look(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://craft/limb.gdshader")
	for k: StringName in [&"base", &"relief"]:
		m.set_shader_parameter(k, Goods._skin(n).get_shader_parameter(k))
	var way := _v(book.down)
	m.set_shader_parameter(&"bends", Vector4(way.x, way.y, way.z, book.bends[1]))
	m.set_shader_parameter(&"low", book.bends[0])
	m.set_shader_parameter(&"trunk", main.mats["bark"].get_shader_parameter(&"bark_ch"))
	m.set_shader_parameter(&"trunk_tint", Color(main.look.bark.bark as String))
	return m


func _seen(mesh: Mesh, at: Transform3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.top_level = true
	m.transform = at
	m.visibility_range_end = 70.0
	add_child(m)
	return m


func _skin(l: Limb, which: int) -> void:
	for m: MeshInstance3D in [l.stump, l.bough, l.twigs]:
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, looks[0 if m == l.stump else which][i])


func clear() -> void:  # a new beginning: they are all there again
	if on():
		_end()
	for l in limbs:
		_grows(l)


func with_limb(l: Limb) -> void:  # the axe has cut the limb it grew on
	for m: Node3D in [l.stump, l.bough, l.twigs, l.leaves]:
		m.visible = false
	l.cut = true


func grows_again(l: Limb) -> void:
	l.cut = false
	l.stump.visible = true
	_grows(l)


func _grows(l: Limb) -> void:
	l.gone = -1.0
	l.bough.transform = l.foot
	l.bough.visible = true
	l.twigs.visible = true
	l.leaves.transform = l.foot
	l.leaves.visible = true
	if is_instance_valid(l.fallen):
		l.fallen.queue_free()
	l.fallen = null


func find() -> Limb:  # the branch one looks at
	if craft.held.on():  # with an axe in the hand one strikes, and does not tear
		return null
	var cam: Camera3D = main.walker.cam
	var best: Limb
	var most := 0.30  # radians
	for l in limbs:
		if not l.there():
			continue
		var from := cam.global_position
		var c := l.foot * MIDDLE
		if from.distance_to(c) > REACH:
			continue
		var ahead := from - cam.global_basis.z * 4.0
		var both := Geometry3D.get_closest_points_between_segments(from, ahead, l.foot * Vector3(0, -0.10, 0), l.foot * Vector3(0, 0.75, 0))
		var off := (both[0] - from).angle_to(both[1] - from)
		if off < most and _free(from, c):
			most = off
			best = l
	return best


func watch() -> void:  # several times a second: is one due to come back?
	for l in limbs:
		if l.there() or l.cut or l == now:
			continue
		if main.day.days(main.time) - l.gone > DAYS and main.hom.share.may_grow(l.foot.origin, FAR):
			_grows(l)
			main.hom.share.grown("pull", limbs.find(l))


func _starts() -> void:
	_skin(now, 1)


func _ends() -> void:
	if now.there():
		_skin(now, 0)


func _show() -> void:
	var at := clampf(s * float(book.rate), 0.0, book.moments - 1.001)
	var k := int(at)
	var a := moments.slice(k * wide, (k + 1) * wide)
	var b := moments.slice((k + 1) * wide, (k + 2) * wide)
	for m: ShaderMaterial in looks[1]:
		m.set_shader_parameter(&"much", lerpf(a[7], b[7], at - k))
	if s < book.snap:
		(now as Limb).leaves.transform = now.foot * _off(0.80)
	if s < book.snap or put:
		return
	var at_ := now.eyes * _lies(a).interpolate_with(_lies(b), at - k)
	(now as Limb).bough.transform = at_
	if s >= book.lets:  # from now on it is a thing of the world
		put = true
		(now as Limb).bough.visible = false
		lies = main.hom.goods.put("branch", at_)
		lies.from = ["pull", limbs.find(now)]
		lies.linear_velocity = _ahead() * 1.1


func much(at: float) -> float:  # how far it is bent at this second
	var x := clampf(at * float(book.rate), 0.0, book.moments - 1.001)
	return lerpf(moments[int(x) * wide + 7], moments[(int(x) + 1) * wide + 7], x - int(x))


func bends(l: Limb, by: float) -> void:  # a friend pulls at it. below 0: no longer
	if by < 0.0 or l == now:
		if l != now:
			_skin(l, 0)
		if l.there():
			l.leaves.transform = l.foot
		return
	_skin(l, 2)
	for m: ShaderMaterial in looks[2]:
		m.set_shader_parameter(&"much", by)
	l.leaves.transform = l.foot * _off(0.80, looks[2][0])


func _off(y: float, look: ShaderMaterial = looks[1][0]) -> Transform3D:  # how the branch has moved there because it is bent: section() in tools/craft/pull.py
	var told: Variant = look.get_shader_parameter(&"much")
	var by: float = told if told else 0.0
	var way := _v(book.down)
	var long: float = book.bends[1]
	var up: float = y - book.bends[0]
	var u := clampf(up / long, 0.0, 1.0)
	var off := by * (long * (u * u - u * u * u / 3.0) + maxf(up - long, 0.0))
	var b := Basis(Vector3.UP.cross(way), by * (2.0 * u - u * u))
	return Transform3D(b, Vector3(0, y, 0) + way * off - b * Vector3(0, y, 0))


func _breaks() -> void:
	craft.press(now.eyes.origin + _ahead() * 1.05)  # the grass lies down where it will fall
	kick = 1.0
	main.hom.share.land("pull", limbs.find(now))
	_drops(now)


func taken(i: int, quiet := false) -> void:  # a friend has broken it off. quiet: long ago
	var l := limbs[i]
	l.bough.visible = false
	if quiet:
		l.gone = main.day.days(main.time)
		l.twigs.visible = false
		l.leaves.visible = false
		return
	if l == now:  # both had their hands on it
		held = false
		s = 0.0
	craft.say("snap", l.foot.origin)
	_drops(l)


func back(i: int) -> void:
	_grows(limbs[i])


func _drops(l: Limb) -> void:
	l.gone = main.day.days(main.time)
	l.twigs.visible = false
	l.leaves.visible = false
	var t := RigidBody3D.new()  # the leafy end jumps off and falls into the grass
	t.collision_layer = 0
	t.collision_mask = 1
	t.mass = 0.2
	t.angular_damp = 2.5
	t.linear_damp = 1.6  # leaves fall slowly
	t.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	t.center_of_mass = Vector3(0, 0.90, 0)
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.40, 0.50, 0.12)
	c.shape = box
	c.position = Vector3(0, 0.92, 0)
	t.add_child(c)
	var m := MeshInstance3D.new()
	m.mesh = l.twigs.mesh
	m.visibility_range_end = 60.0
	for i in m.mesh.get_surface_count():
		m.set_surface_override_material(i, looks[0][i])
	t.add_child(m)
	var leaves := l.leaves.duplicate() as Node3D
	leaves.top_level = false
	leaves.transform = Transform3D.IDENTITY
	leaves.visible = true
	t.add_child(leaves)
	t.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	add_child(t)
	t.global_transform = l.foot * _off(0.66)
	t.reset_physics_interpolation()
	t.linear_velocity = l.foot.basis * Vector3(0, 0.9, 0) + Vector3.UP * 0.4
	t.angular_velocity = l.foot.basis * (_v(book.down).cross(Vector3.UP)) * -2.6
	l.fallen = t


func warm() -> void:  # behind the loading picture: every part of it is drawn once
	var cam: Camera3D = main.walker.cam
	var l := limbs[0]
	_skin(l, 1)
	for m: MeshInstance3D in [l.stump, l.bough, l.twigs]:
		m.transform = Transform3D(Basis(), cam.global_position - cam.global_basis.z * 1.6)
	await RenderingServer.frame_post_draw
	for m: MeshInstance3D in [l.stump, l.bough, l.twigs]:
		m.transform = l.foot
	_skin(l, 0)
