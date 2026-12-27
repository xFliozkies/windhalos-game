extends "work.gd"
# Long grass becomes cord between the fingers (../tools/craft/twist.py): two strands come from the handfuls on the ground, the right hand rolls and lays them round each other, the left one draws the cord on, and it falls into a coil.
# The same movement is for whatever is twisted; another thing of this kind needs only its own strands and its own coil.
enum { LEFT = 21, RIGHT = 24, MUCH = 27, INHAND, TURNED, LEAN, COIL }  # columns of a moment, after the three handfuls
const TURNS := 5.0  # so often the strands lie round each other between the hands
var skins: Array[ShaderMaterial] = []
var line := PackedVector4Array()  # the middle of the coil
var strands := MeshInstance3D.new()  # what is still grass
var loose := ImmediateMesh.new()


func _starts() -> void:
	lean = LEAN
	rope.material_override = Goods._skin("cord")
	strands.mesh = loose
	strands.material_override = Goods._skin("long-grass")
	strands.top_level = true
	strands.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	add_child(strands)
	for i in 3:
		var skin := ShaderMaterial.new()
		skin.shader = load("res://craft/thin.gdshader")
		for k: StringName in [&"base", &"relief", &"grass"]:
			skin.set_shader_parameter(k, Goods._skin("long-grass").get_shader_parameter(k))
		skins.append(skin)
		_part(Goods.meshes["long_grass"][0], skin)
	var axe: Node3D = craft.works["stone_axe"]  # the coil is the same as the one the axe is bound with: there it grows less, here it grows
	line = axe.lines[1]
	skins.append(axe.skins[3].duplicate())
	_part(axe.parts[3].mesh, skins[3])


func wanted(m: PackedFloat32Array, eye: Transform3D) -> Array[Transform3D]:
	return [eye * _lies(m, 0), eye * _lies(m, 7), eye * _lies(m, 14)]


func show_(m: PackedFloat32Array, eye: Transform3D, done: bool) -> void:
	var all := wanted(m, eye)
	var there := smoothstep(0.0, 1.0, craft.flow)
	var seen: bool = not done and craft.begun.has(what)
	var up: Vector3 = craft.foot.basis.y
	for i in 3:
		all[i] = craft.from[i].interpolate_with(all[i], there)
		if not craft.leaving:
			all[i].origin += up * 0.05 * sin(PI * there)
		var left := clampf(1.0 - (m[MUCH] * 3.0 - i), 0.0, 1.0)
		parts[i].global_transform = all[i]
		parts[i].visible = seen and left > 0.0
		skins[i].set_shader_parameter(&"whole", left)
	var coil := eye * _coil(m)
	parts[3].global_transform = coil
	parts[3].visible = seen and m[MUCH] > 0.004
	skins[3].set_shader_parameter(&"cord", 1.0 if m[MUCH] >= 1.0 else m[MUCH] * 0.998)
	strand.clear_surfaces()
	loose.clear_surfaces()
	if not seen or m[MUCH] <= 0.0 and m[INHAND] < 0.5:
		return
	var rest := coil * Vector3(0.05, 0.03, 0.0)
	var left_ := rest.lerp(eye * Vector3(m[LEFT], m[LEFT + 1], m[LEFT + 2]), there)
	var right_ := (all[mini(int(m[MUCH] * 3.0), 2)] * Vector3(0, -0.1, 0)).lerp(eye * Vector3(m[RIGHT], m[RIGHT + 1], m[RIGHT + 2]), there)
	if m[MUCH] > 0.0:  # what is done hangs from the left hand down to the coil
		var end := coil * _along(line, m[MUCH] * 0.998)
		end = left_.lerp(end, smoothstep(0.0, 0.10, m[MUCH]))
		var low := (left_ + end) * 0.5 - up * 0.05 * there + (end - left_).slide(up) * 0.18
		var way := PackedVector3Array()
		for i in 15:
			var u := i / 14.0
			way.append(left_.lerp(low, u).lerp(low.lerp(end, u), u))
		_draw_rope(way, eye.origin)
	if m[INHAND] < 0.5:
		return
	var from: Transform3D = all[mini(int(m[MUCH] * 3.0), 2)]  # the handful that is being used up
	var along := (right_ - left_).normalized()
	var a := along.cross(eye.origin - left_).normalized()
	var b := along.cross(a)
	loose.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		var way := PackedVector3Array()
		for i in 13:  # round each other, close at the left hand and open at the right one
			var u := i / 12.0
			var turn: float = (k * 0.5 + u * TURNS * (1.0 - 0.45 * u) - m[TURNED]) * TAU
			way.append(left_.lerp(right_, u) + (a * cos(turn) + b * sin(turn)) * lerpf(0.0022, 0.0052, u))
		var foot := from * Vector3(0.006 - 0.012 * k, -0.17 + 0.05 * k, 0.0)
		var low := (right_ + foot) * 0.5 - up * 0.03 + along * (0.03 + 0.03 * k)
		for i in range(1, 11):
			var u := i / 10.0
			way.append(right_.lerp(low, u).lerp(low.lerp(foot, u), u))
		_tube(loose, way, eye.origin, 0.0027, Vector2(0.02 + 0.375 * k, 0.09), 0.9, 0.42)  # the dry part of the stalks
	loose.surface_end()


func _coil(m: PackedFloat32Array) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(book.tilt)), Vector3(m[COIL], m[COIL + 1], m[COIL + 2]))


func finish(m: PackedFloat32Array, eye: Transform3D) -> void:
	craft.main.hom.goods.put(what, eye * _coil(m)).sleeping = true


func hide_() -> void:
	super()
	loose.clear_surfaces()
