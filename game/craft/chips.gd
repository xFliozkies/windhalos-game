extends MultiMeshInstance3D
# A handful of splinters that fly from a blow, tumble, and lie still for a moment where they fall. One for each stuff.
const Goods := preload("../hom/goods.gd")
var lives := 1.6  # seconds
var drag := 0.8  # how much the air holds it: leaves sail
var at: Array[Vector3] = []
var speed: Array[Vector3] = []
var turn: Array[Basis] = []
var spin: Array[Vector3] = []
var wide: Array[Vector3] = []
var age := 99.0
var dice := RandomNumberGenerator.new()
var main: Node3D


func _init(m: Node3D, skin: String, half: Vector3, many: int, leaf := false) -> void:  # half: of the largest, along, thick, across. leaf: pointed at both ends
	main = m
	var b := SurfaceTool.new()
	b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := [
		Vector3(-1.0, 0.1, -0.5),
		Vector3(0.9, 0.0, -0.8),
		Vector3(1.0, 0.1, 0.5),
		Vector3(-0.6, 0.0, 0.9),
		Vector3(0.1, 1.0, 0.0),
		Vector3(0.0, -0.8, 0.1)
	]
	if leaf:
		c = [
			Vector3(-1, 0.6, 0),
			Vector3(-0.25, 0, -0.95),
			Vector3(1, 0.8, 0),
			Vector3(-0.25, 0, 0.95),
			Vector3(0.0, -0.9, 0),
			Vector3(0, -1, 0)
		]
	for t: Array in [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4], [1, 0, 5], [2, 1, 5], [3, 2, 5], [0, 3, 5]]:
		var p: Array = t.map(func(i: int) -> Vector3: return c[i] * half)
		b.set_normal((p[2] - p[0]).cross(p[1] - p[0]).normalized())
		for i in 3:
			b.set_color(Color.WHITE)
			b.set_tangent(Plane(1, 0, 0, 1))
			b.set_uv(Vector2(p[i].x, p[i].z) * 2.0 + Vector2(0.3, 0.3))
			b.add_vertex(p[i])
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = b.commit()
	multimesh.instance_count = many
	material_override = Goods._skin(skin)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
	top_level = true
	visible = false
	for a: Array in [at, speed, turn, spin, wide]:
		a.resize(many)


func fly(from: Vector3, to: Vector3, fast: float) -> void:  # to: where most of them go
	global_position = from
	for i in at.size():
		var any := Vector3(dice.randfn(), dice.randfn(), dice.randfn())
		at[i] = any * 0.012
		speed[i] = (to + any * 0.55) * fast * dice.randf_range(0.45, 1.25)
		turn[i] = Basis.from_euler(any * 3.0)
		spin[i] = Vector3(dice.randfn(), dice.randfn(), dice.randfn()) * 11.0
		wide[i] = Vector3(dice.randf_range(0.3, 1.0), dice.randf_range(0.5, 1.0), dice.randf_range(0.4, 1.0))
	age = 0.0
	visible = true
	_lay()


func scatter(from: PackedVector3Array, fast: float) -> void:  # from many places at once
	fly(from[0], Vector3.UP, fast)
	for i in at.size():
		var p := from[dice.randi() % from.size()]
		at[i] = p - from[0] + Vector3(dice.randfn(), dice.randfn(), dice.randfn()) * 0.10


func _process(dt: float) -> void:
	if not visible:
		return
	dt = minf(dt, 0.05)
	age += dt
	if age >= lives:
		visible = false
		return
	for i in at.size():
		if speed[i] == Vector3.ZERO:
			continue
		speed[i] += (Vector3.DOWN * 9.8 - speed[i] * drag) * dt
		at[i] += speed[i] * dt
		var by := spin[i] * dt
		if by.length() > 0.0001:
			turn[i] = (Basis(by.normalized(), by.length()) * turn[i]).orthonormalized()
		var p := global_position + at[i]
		var land: float = main.ground_at(p.x, p.z) + 0.006
		if p.y < land and speed[i].y < 0.0:
			at[i].y = land - global_position.y
			speed[i] = Vector3.ZERO
	_lay()


func _lay() -> void:
	var ends := 1.0 - smoothstep(lives - 0.3, lives, age)
	for i in at.size():
		multimesh.set_instance_transform(i, Transform3D(turn[i] * Basis.from_scale(wide[i] * maxf(ends, 0.001)), at[i]))
