extends Node3D
# The player's hands before their own eyes: a pair of its own, only for this view: the bare hand of the figure on a skeleton made out of it, and the end of its sleeve with the cuff (tools/hands).
# They have their own field of view and never cut into walls. Friends see the arms of the figure instead (arms.gd).
const Gestures := preload("gestures.gd")
const Figure := preload("figure.gd")
const FOV := 50.0  # as in the workshop, where the gestures were approved
var gestures: Gestures
var bones := Skeleton3D.new()
# So near the eyes black cloth needs a little light in it, otherwise it is a hole without folds
const NEAR := {
	"hands": {"shine": 0.7, "bright": 1.3},
	"coat": {"bright": 1.7, "fluff": 0.45, "shine": 0.6},
	"cuffs": {"bright": 1.4, "fluff": 0.25, "shine": 0.7}
}
const KINDS := ["hands", "coat", "cuffs"]  # in this order in the file
static var _made: Array[ArrayMesh] = []  # hand right, left, sleeve right, left, cuff right, left

var pieces: Array[MeshInstance3D] = []


func _init(pattern: Figure, g: Gestures) -> void:
	gestures = g
	add_child(bones)
	var skins := hang(bones)
	var shader: Shader = load("res://shaders/figure_hands.gdshader")
	for kind: String in KINDS:
		var material: ShaderMaterial
		for i in pattern.parts():
			if i.get_meta("kind") == kind:
				material = i.material_override.duplicate()
		material.shader = shader
		material.set_shader_parameter("fov", FOV)
		if kind == "hands":
			inked(material)
		for k: String in NEAR[kind]:
			material.set_shader_parameter(k, NEAR[kind][k])
		for s in 2:
			var m := MeshInstance3D.new()
			m.skin = skins[s]
			m.mesh = made()[KINDS.find(kind) * 2 + 1 - s]
			m.material_override = material
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # the shadow is that of the figure
			m.custom_aabb = AABB(Vector3(-1, -1, -1.2), Vector3(2, 2, 1.6))
			bones.add_child(m)
			m.skeleton = NodePath("..")
			pieces.append(m)
	visible = false


# Gives a skeleton the bones of both hands. -> the skins for left and right. The figure that others see wears the same hands (figure.gd)
static func hang(to: Skeleton3D) -> Array[Skin]:
	var skins: Array[Skin] = []
	for s in 2:
		var skin := Skin.new()
		for k in Gestures.COUNT:
			var n := "%s%d" % ["lr"[s], k]
			to.add_bone(n)
			var at: Vector3 = Gestures.heads[k if k < 19 else Gestures.half[k - 19]]
			skin.add_named_bind(n, Transform3D(Basis.IDENTITY, -at * Vector3(-1.0 if s == 0 else 1.0, 1, 1)))
		skins.append(skin)
	return skins


# The word on the back of the right hand (hom/): for each point its place in the picture of the word, and whether it lies on the back. The top of the word points to the fingers
const INK := Vector3(0.0, 0.56, 0.058)  # metres sideways from the line wrist to middle finger; how far along it; metres the word is long
static var ink: ImageTexture


static func inked(m: ShaderMaterial) -> void:
	if ink == null:
		var i := Image.load_from_file(ProjectSettings.globalize_path("res://assets/kirren/hom.png"))
		i.generate_mipmaps()
		ink = ImageTexture.create_from_image(i)
	m.set_shader_parameter(&"ink_map", ink)
	m.set_shader_parameter(&"inked", 1.0)


static func made() -> Array[ArrayMesh]:
	if _made.is_empty():
		Gestures._load()
		_read()
	return _made


# The skin of the right hand and its sleeve and cuff, straight, with eight bones for each point (tools/hands/export.py). The left one is the same in a mirror
static func _read() -> void:
	var f := FileAccess.open("res://figure/hands.bin", FileAccess.READ)
	for piece in KINDS.size():
		var many := f.get_32()
		var corners := f.get_32() * 3
		var floats := func(n: int) -> PackedFloat32Array: return f.get_buffer(many * n * 4).to_float32_array()
		var v: PackedFloat32Array = floats.call(3)
		var n: PackedFloat32Array = floats.call(3)
		var tangents: PackedFloat32Array = floats.call(4)
		var uv: PackedFloat32Array = floats.call(2)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_WEIGHTS] = floats.call(8)
		a[Mesh.ARRAY_BONES] = f.get_buffer(many * 32).to_int32_array()
		var ix := f.get_buffer(corners * 4).to_int32_array()
		for x: float in [1.0, -1.0]:
			var place := PackedVector3Array()
			var normal := PackedVector3Array()
			var picture := PackedVector2Array()
			var tan_ := tangents.duplicate()
			for i in many:
				place.append(Vector3(v[i * 3] * x, v[i * 3 + 1], v[i * 3 + 2]))
				normal.append(Vector3(n[i * 3] * x, n[i * 3 + 1], n[i * 3 + 2]))
				picture.append(Vector2(uv[i * 2], uv[i * 2 + 1]))
				tan_[i * 4] *= x
				tan_[i * 4 + 3] *= x
			var marks := PackedFloat32Array()
			var from: Vector3 = Gestures.heads[1]
			var to: Vector3 = Gestures.heads[8]
			for i in many:
				var on := place[i] - from.lerp(to, INK.y) - Vector3(INK.x, 0, 0)
				var back := normal[i].y if piece == 0 and x > 0.0 else -1.0
				marks.append_array([on.x / (INK.z * 140.0 / 240.0) + 0.5, on.z / INK.z + 0.5, back])
			a[Mesh.ARRAY_CUSTOM0] = marks
			var turned := ix.duplicate()
			if x < 0.0:
				for i in range(0, corners, 3):
					turned[i + 1] = ix[i + 2]
					turned[i + 2] = ix[i + 1]
			a[Mesh.ARRAY_VERTEX] = place
			a[Mesh.ARRAY_NORMAL] = normal
			a[Mesh.ARRAY_TANGENT] = tan_
			a[Mesh.ARRAY_TEX_UV] = picture
			a[Mesh.ARRAY_INDEX] = turned
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(
				Mesh.PRIMITIVE_TRIANGLES,
				a,
				[],
				{},
				Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			)
			_made.append(m)


func show_now() -> void:
	visible = gestures.now != "away" or gestures.both[0].place.y > -0.42
	if not visible:
		return
	for s in 2:
		for k in Gestures.COUNT:
			bones.set_bone_pose(s * Gestures.COUNT + k, gestures.both[s].bones[k])


func whole(on: bool) -> void:  # at work the hands stand as far off as they seem, so that a thing can lie between their fingers. Otherwise they never cut into walls
	for m in pieces:
		(m.material_override as ShaderMaterial).set_shader_parameter(&"near_part", 1.0 if on else 0.55)


func hollow(side: int, cam: Camera3D) -> Vector3:  # the place in the world where the player SEES the hollow of the hand: the hands have their own field of view
	return _seen(gestures.hollow(side), cam)


func tip(finger: int, cam: Camera3D) -> Vector3:
	return _seen(gestures.tip(finger), cam)


func _seen(p: Vector3, cam: Camera3D) -> Vector3:
	var k := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(FOV) * 0.5)
	return cam.global_transform * Vector3(p.x * k, p.y * k, p.z)


func turn_to_stone(much: float) -> void:
	for i in 2:  # hands come first, then sleeves and cuffs
		pieces[i].set_instance_shader_parameter("stony", much)


func burn(much: float) -> void:
	for i in 2:
		pieces[i].set_instance_shader_parameter("burning", much)


func shine(at: Vector3, power: float, color: Color) -> void:
	for m in pieces:
		m.set_instance_shader_parameter("held_at", Vector4(at.x, at.y, at.z, power))
		m.set_instance_shader_parameter("held_color", color)
