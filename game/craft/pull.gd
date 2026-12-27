extends Node3D
# A branch of a tree, broken off with bare hands (materials/CRAFTING.md): look at it, hold the left button. One steps up to it, both hands reach for it and pull it down, it bends, creaks and snaps; its leafy end drops, and the branch lies before the feet.
# Only some trees have such a branch (director, 2026-12-27), and it is one of their own. Let go before it snaps, and the hands let go too. After some days another one has grown.
# The movement is worked out beforehand (tools/craft/pull.py), the branches as well (tools/craft/shoot.py): stump, the thing `branch`, twigs, leaves.
const Goods := preload("../hom/goods.gd")
const REACH := 2.7  # metres from the eyes to the middle of the branch
const STEPS := 0.55  # seconds until one stands before it
const DAYS := 2.0  # until a new one has grown
const FAR := 70.0  # metres: nobody sees it come back
const MIDDLE := 0.30  # along the branch
var main: Node3D
var craft: Node3D
var limbs: Array[Limb] = []
var book := {}
var moments := PackedFloat32Array()
var wide := 0
var now: Limb  # that one is in the hands
var s := 0.0  # seconds of the movement
var near := 0.0  # 0 one stands where one stood, 1 before the branch
var held := false
var leaving := false
var put := false  # the branch has left the hands
var looks := []  # the skins of a branch that is being bent; all others share the still ones
var lies: Goods.Good  # what one has just broken off
var kick := 0.0  # the jerk goes through the whole body


class Limb:
	var foot: Transform3D  # where it grows
	var eyes: Transform3D  # where the eyes are while it is broken off
	var stump: MeshInstance3D
	var bough: MeshInstance3D
	var twigs: MeshInstance3D
	var leaves: Node3D
	var gone := -1.0  # the day it was taken; below 0: it is there
	var fallen: RigidBody3D  # its twigs on the ground

	func there() -> bool:
		return gone < 0.0


func _init(m: Node3D, c: Node3D) -> void:
	main = m
	craft = c
	name = "Pull"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	book = JSON.parse_string(FileAccess.get_file_as_string("res://craft/pull.json"))
	wide = int(book.columns)
	var all := FileAccess.get_file_as_bytes("res://craft/pull.bin").to_float32_array()
	main.me.hands.gestures.works["pull"] = all.slice(0, int(book.moments) * 62)
	moments = all.slice(int(book.moments) * 62)
	for i in 2:
		looks.append([_look("young-bark"), _look("ash-planed")])  # still, bent
	var p: Dictionary = main.things.list.tree
	var tree := Transform3D(Basis(Vector3.UP, p.turn), Vector3(p.x, p.y, p.z))
	var f := FileAccess.open("res://assets/tree/shoot.bin", FileAccess.READ)
	for q: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://assets/tree/shoot.json")):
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


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _lies(m: PackedFloat32Array) -> Transform3D:
	return Transform3D(Basis(Quaternion(m[3], m[4], m[5], m[6]).normalized()), Vector3(m[0], m[1], m[2]))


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


func on() -> bool:
	return now != null


func clear() -> void:  # a new beginning: they are all there again
	if on():
		_end()
	for l in limbs:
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
	var cam: Camera3D = main.walker.cam
	var best: Limb
	var most := 0.30  # radians
	for l in limbs:
		if not l.there():
			continue
		var from := cam.global_position
		var c := l.foot * Vector3(0, MIDDLE, 0)
		if from.distance_to(c) > REACH:
			continue
		var ahead := from - cam.global_basis.z * 4.0
		var both := Geometry3D.get_closest_points_between_segments(from, ahead, l.foot * Vector3(0, -0.10, 0), l.foot * Vector3(0, 0.75, 0))
		var off := (both[0] - from).angle_to(both[1] - from)
		if off < most and _free(from, c):
			most = off
			best = l
	return best


func _free(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, from.lerp(to, 0.93), 1 | main.ROCK, [main.walker.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty()


func begin(l: Limb) -> void:
	now = l
	s = 0.0
	near = 0.0
	put = false
	leaving = false
	held = true
	craft.offer = {}
	_skin(l, 1)


func _input(e: InputEvent) -> void:
	if main.walker == null or main.menu.open or main.menu.typing or main.hom.open > 0.0:
		return
	var mine: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or main.menu.testing
	if not mine:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if on():
			held = e.pressed
		elif e.pressed and craft.offer.has("limb") and main.hom.may() and main.words.charge == 0.0 and main.walker.is_on_floor():
			begin(craft.offer.limb)
		else:
			return
		get_viewport().set_input_as_handled()
	elif on() and (e is InputEventMouseMotion or e is InputEventMouseButton):
		get_viewport().set_input_as_handled()
	elif on() and e is InputEventKey and e.pressed and e.physical_keycode in craft.LEAVES:
		held = false
		get_viewport().set_input_as_handled()


func _physics_process(dt: float) -> void:  # the feet go to where one breaks it
	if now == null or near == 1.0 or leaving:
		return
	var w: CharacterBody3D = main.walker
	var step := ((now.eyes.origin - w.position) * Vector3(1, 0, 1)).limit_length(3.2 * dt)
	var up := Vector3.UP * 0.25
	if step.length() > 0.001 and not w.test_move(w.global_transform.translated(up), step):
		w.position += step
		w.position.y = maxf(w.position.y, craft._floor(w.position.x, w.position.z))


func watch() -> void:  # several times a second: is one due to come back?
	for l in limbs:
		if l.there() or l == now:
			continue
		if main.day.days(main.time) - l.gone > DAYS and main.walker.position.distance_to(l.foot.origin) > FAR:
			_grows(l)


# ---- every picture, after the walker has moved its eyes and before the body follows them
func tick(dt: float) -> void:
	dt = minf(dt, 0.05)
	var w: CharacterBody3D = main.walker
	var snap: float = book.snap
	var ends: float = (book.moments - 1) / float(book.rate)
	if main.menu.open or main.menu.typing:
		held = false
	if main.life and main.life.dead() or main.net.state != "alone":
		held = false
	var broken := s >= snap
	if near == 1.0 or broken:
		var was := s
		s = minf(s + dt, ends) if held or broken else maxf(s - dt * 1.5, 0.0)
		_hear(was)
		if s >= snap and was < snap:
			_breaks()
	leaving = not broken and not held and s == 0.0 or s >= ends
	near = move_toward(near, 0.0 if leaving else 1.0, dt / STEPS)
	kick = move_toward(kick, 0.0, dt * 4.0)
	var gaze := now.eyes.basis * Basis(Vector3.RIGHT, _now(8))
	var u := smoothstep(0.0, 1.0, near)
	var cam: Camera3D = w.cam
	if not leaving or is_instance_valid(lies):  # whoever lets go still looks at it, and whoever has broken it off looks where it falls
		var ahead := -gaze.z
		if leaving and is_instance_valid(lies):
			ahead = (lies.center() - now.eyes.origin).normalized()
		w.turn = lerp_angle(w.turn, atan2(-ahead.x, -ahead.z), 1.0 - exp(-dt * 8.0))
		w.tilt = lerpf(w.tilt, asin(ahead.y), 1.0 - exp(-dt * 8.0))
	var stood := cam.position.y
	var shaken := Basis(Vector3.RIGHT, -0.035 * kick * kick) * Basis(Vector3.BACK, 0.02 * kick * kick)
	cam.global_transform = Transform3D(
		Basis(cam.global_basis.get_rotation_quaternion().slerp((gaze * shaken).get_rotation_quaternion(), u)),
		cam.global_position.lerp(now.eyes.origin, u)
	)
	main.me.sunk = maxf(stood - cam.position.y, 0.0)
	main.me.hands.transform = cam.global_transform.affine_inverse() * now.eyes if near > 0.7 else Transform3D.IDENTITY
	main.me.hands.whole(near > 0.5)
	main.me.pose = "pull" if near > 0.7 and s < ends else "away"
	main.me.seals = s
	for t: Label in [craft.says, craft.small]:
		t.modulate.a = move_toward(t.modulate.a, 0.0, dt * 6.0)
	craft.told = craft.says.modulate.a
	craft._light(u)
	_show()
	if near == 0.0:
		_end()


func _now(column: int) -> float:
	var at := clampf(s * float(book.rate), 0.0, book.moments - 1.001)
	return lerpf(moments[int(at) * wide + column], moments[(int(at) + 1) * wide + column], at - int(at))


func _show() -> void:
	var at := clampf(s * float(book.rate), 0.0, book.moments - 1.001)
	var k := int(at)
	var a := moments.slice(k * wide, (k + 1) * wide)
	var b := moments.slice((k + 1) * wide, (k + 2) * wide)
	for m: ShaderMaterial in looks[1]:
		m.set_shader_parameter(&"much", lerpf(a[7], b[7], at - k))
	if s < book.snap:
		now.leaves.transform = now.foot * _off(0.80)
	if s < book.snap or put:
		return
	var at_ := now.eyes * _lies(a).interpolate_with(_lies(b), at - k)
	now.bough.transform = at_
	if s >= book.lets:  # from now on it is a thing of the world
		put = true
		now.bough.visible = false
		lies = main.hom.goods.put("branch", at_)
		lies.linear_velocity = _ahead() * 1.1


func _off(y: float) -> Transform3D:  # how the branch has moved there because it is bent: section() in tools/craft/pull.py
	var much: float = looks[1][0].get_shader_parameter(&"much") if looks[1][0].get_shader_parameter(&"much") else 0.0
	var way := _v(book.down)
	var long: float = book.bends[1]
	var up: float = y - book.bends[0]
	var u := clampf(up / long, 0.0, 1.0)
	var off := much * (long * (u * u - u * u * u / 3.0) + maxf(up - long, 0.0))
	var b := Basis(Vector3.UP.cross(way), much * (2.0 * u - u * u))
	return Transform3D(b, Vector3(0, y, 0) + way * off - b * Vector3(0, y, 0))


func _ahead() -> Vector3:
	return (-now.eyes.basis.z * Vector3(1, 0, 1)).normalized()


func _breaks() -> void:
	craft.press(now.eyes.origin + _ahead() * 1.05)  # the grass lies down where it will fall
	now.gone = main.day.days(main.time)
	kick = 1.0
	now.twigs.visible = false
	now.leaves.visible = false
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
	m.mesh = now.twigs.mesh
	m.visibility_range_end = 60.0
	for i in m.mesh.get_surface_count():
		m.set_surface_override_material(i, looks[0][i])
	t.add_child(m)
	var leaves := now.leaves.duplicate() as Node3D
	leaves.top_level = false
	leaves.transform = Transform3D.IDENTITY
	leaves.visible = true
	t.add_child(leaves)
	t.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	add_child(t)
	t.global_transform = now.foot * _off(0.66)
	t.reset_physics_interpolation()
	t.linear_velocity = now.foot.basis * Vector3(0, 0.9, 0) + Vector3.UP * 0.4
	t.angular_velocity = now.foot.basis * (_v(book.down).cross(Vector3.UP)) * -2.6
	now.fallen = t


func _end() -> void:
	if now.there():
		_skin(now, 0)
	now = null
	held = false
	leaving = false
	near = 0.0
	s = 0.0
	lies = null
	craft._light(0.0)
	main.me.sunk = 0.0
	main.me.hands.transform = Transform3D.IDENTITY
	main.me.hands.whole(false)
	main.me.pose = "away"
	main.me.seals = 0.0
	craft.since = 0.0


func _hear(was: float) -> void:
	for q: Array in book.sounds:
		if was < q[1] and s >= q[1]:
			craft.say(q[0], now.foot * Vector3(0, -0.1, 0))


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
