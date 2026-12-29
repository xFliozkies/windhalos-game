extends Node3D
# Taking something out of the land with bare hands (materials/CRAFTING.md): look at it, hold the left button. One steps up to it, the hands do their work, and what they won lies before the feet. Let go too early, and nothing has happened.
# What all of it has in common. What is taken, and how it looks: pull.gd (a branch), pick.gd (long grass). The movements are worked out beforehand in ../tools/craft/.
const Goods := preload("../hom/goods.gd")
const STEPS := 0.55  # seconds until one stands before it
var main: Node3D
var craft: Node3D
var what := ""  # name of the movement: NAME.json, NAME.bin
var book := {}
var moments := PackedFloat32Array()
var wide := 0
var now: Spot  # that one is in the hands
var s := 0.0  # seconds of the movement
var near := 0.0  # 0 one stands where one stood, 1 before it
var held := false
var leaving := false
var put := false  # it has left the hands
var lies: Goods.Good  # what one has just won
var kick := 0.0  # the jerk goes through the whole body


class Spot:
	var foot: Transform3D  # where it grows
	var eyes: Transform3D  # where the eyes are while the hands are at it
	var gone := -1.0  # the day it was taken; below 0: it is there

	func there() -> bool:
		return gone < 0.0


func _init(m: Node3D, c: Node3D, n: String) -> void:
	main = m
	craft = c
	what = n
	name = n.capitalize()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _read() -> void:
	book = JSON.parse_string(FileAccess.get_file_as_string("res://craft/%s.json" % what))
	wide = int(book.columns)
	var all := FileAccess.get_file_as_bytes("res://craft/%s.bin" % what).to_float32_array()
	main.me.hands.gestures.works[what] = all.slice(0, int(book.moments) * 62)
	moments = all.slice(int(book.moments) * 62, int(book.moments) * (62 + wide))
	main.me.hands.gestures.chests[what] = all.slice(int(book.moments) * (62 + wide))


# ---- what each of them does in its own way
func _starts() -> void:
	pass


func _show() -> void:
	pass


func _breaks() -> void:  # at the moment book.snap
	pass


func _ends() -> void:
	pass


# ---- the same for all
static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _lies(m: PackedFloat32Array) -> Transform3D:
	return Transform3D(Basis(Quaternion(m[3], m[4], m[5], m[6]).normalized()), Vector3(m[0], m[1], m[2]))


func on() -> bool:
	return now != null


func _free(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, from.lerp(to, 0.93), 1 | main.ROCK, [main.walker.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty()


func begin(l: Spot) -> void:
	now = l
	s = 0.0
	near = 0.0
	put = false
	leaving = false
	held = true
	craft.offer = {}
	_starts()


func _input(e: InputEvent) -> void:
	if main.walker == null or main.hom == null or main.menu.open or main.menu.typing or main.hom.open > 0.0:
		return
	var mine: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or main.menu.testing
	if not mine:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if on():
			held = e.pressed
		elif e.pressed and craft.offer.get("by") == self and main.hom.may() and main.words.charge == 0.0 and main.walker.is_on_floor():
			begin(craft.offer.spot)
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


# ---- every picture, after the walker has moved its eyes and before the body follows them
func tick(dt: float) -> void:
	dt = minf(dt, 0.05)
	var w: CharacterBody3D = main.walker
	var snap: float = book.snap
	var ends: float = (book.moments - 1) / float(book.rate)
	if main.menu.open or main.menu.typing:
		held = false
	if main.life and main.life.dead():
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
	var gaze := now.eyes.basis * Basis(Vector3.RIGHT, _now(wide - 1))  # the last number of a moment says how far one looks up or down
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
	var works: bool = near > 0.7 and s < ends
	main.me.pose = what if works else craft.held.pose()
	main.me.seals = s if works else craft.held.s
	for t: Label in [craft.says, craft.small]:
		t.modulate.a = move_toward(t.modulate.a, 0.0, dt * 6.0)
	craft.told = craft.says.modulate.a
	craft._light(u)
	_show()
	if near == 0.0:
		_end()


func lies_at(at: float) -> Transform3D:  # what the hands hold, in the space of the eyes
	var x := clampf(at * float(book.rate), 0.0, book.moments - 1.001)
	var k := int(x)
	return _lies(moments.slice(k * wide, (k + 1) * wide)).interpolate_with(_lies(moments.slice((k + 1) * wide, (k + 2) * wide)), x - k)


func _now(column: int) -> float:
	var at := clampf(s * float(book.rate), 0.0, book.moments - 1.001)
	return lerpf(moments[int(at) * wide + column], moments[(int(at) + 1) * wide + column], at - int(at))


func _ahead() -> Vector3:
	return (-now.eyes.basis.z * Vector3(1, 0, 1)).normalized()


func _end() -> void:
	_ends()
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
