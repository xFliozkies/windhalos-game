extends Node3D
# What a body wears for a while: the plates of Sandstone Armor, and under Dominion of the Sands the whole sand form.
# A STAND-IN, not the final figure: the pack has only a picture of the hooded form (references/Dominion-Transformation.png), no fitted skin. So the black cloth is turned to sand by its shader
# (`sand` in shaders/figure.gdshaderinc), the hat is hidden, and hood, eyes, cape and plates are simple shapes that follow the bones. The body itself, its bones, its movements and its size stay as they are.
const TAN := Color(0.50, 0.36, 0.21)
var skeleton: Skeleton3D
var figure: Node3D
var hands: Node3D  # those before the own eyes, or null
var plates: Node3D
var cracks := StandardMaterial3D.new()
var hood := MeshInstance3D.new()
var cape := MeshInstance3D.new()
var eyes: Array[MeshInstance3D] = []
var sand := 0.0  # how far the cloth has turned
var goal := 0.0
var armor := 0.0
var armor_goal := 0.0
var share := 1.0  # of the armor that is left
var dressed := false


func _init(body: Node3D, own_hands: Node3D, armor_: Node3D, crack: Texture2D, grain: Texture2D) -> void:
	figure = body
	hands = own_hands
	skeleton = body.skeleton
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	plates = armor_
	if plates:
		add_child(plates)
		cracks.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cracks.albedo_texture = crack
		cracks.albedo_color = Color(0.05, 0.02, 0.0, 0.0)
		cracks.uv1_triplanar = true
		cracks.uv1_scale = Vector3.ONE * 1.6
		for m: MeshInstance3D in plates.find_children("*", "MeshInstance3D", true, false):
			m.material_overlay = cracks
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("cape.gdshader")
	cloth.set_shader_parameter("grain", grain)
	var still: ShaderMaterial = cloth.duplicate()
	still.set_shader_parameter("waves", 0.0)
	hood.mesh = _cowl()
	hood.material_override = still
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(0.62, 1.15)
	sheet.orientation = PlaneMesh.FACE_Z
	sheet.center_offset = Vector3(0, -0.575, 0)
	sheet.subdivide_depth = 10
	sheet.subdivide_width = 6
	cape.mesh = sheet
	cape.material_override = cloth
	add_child(hood)
	add_child(cape)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.35, 0.72, 1.0) * 2.2
	var ball := SphereMesh.new()
	ball.radius = 0.013
	ball.height = 0.016
	for i in 2:
		var e := MeshInstance3D.new()
		e.mesh = ball
		e.material_override = glow
		add_child(e)
		eyes.append(e)
	visible = false


static func _cowl() -> ArrayMesh:  # rings from the crown to the shoulders, open before the face, with a small point behind
	var rings := [
		[0.225, 0.02, -0.06],
		[0.215, 0.07, -0.045],
		[0.17, 0.125, -0.02],
		[0.09, 0.152, 0.0],
		[0.0, 0.15, 0.0],
		[-0.09, 0.15, 0.0],
		[-0.17, 0.20, 0.0]
	]
	var many := 20
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings.size():
		var opens := smoothstep(0.17, 0.05, rings[r][0]) * (1.0 - 0.85 * smoothstep(-0.06, -0.15, rings[r][0])) * 0.95
		for i in many + 1:
			var a := lerpf(opens, TAU - opens, float(i) / many)
			tool.set_uv(Vector2(float(i) / many, float(r) / rings.size()))
			tool.add_vertex(Vector3(sin(a) * rings[r][1], rings[r][0], cos(a) * rings[r][1] * 1.08 + rings[r][2] * 0.5))
	for r in rings.size() - 1:
		for i in many:
			var q := r * (many + 1) + i
			for k: int in [q, q + 1, q + many + 1, q + 1, q + many + 2, q + many + 1]:
				tool.add_index(k)
	tool.generate_normals()
	return tool.commit()


func _bone(n: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(n)).origin


func over() -> bool:  # nothing is left of it
	return goal == 0.0 and sand == 0.0 and armor_goal == 0.0 and armor == 0.0


func tick(dt: float, out: bool) -> void:  # out: one sees this body from outside
	sand = move_toward(sand, goal, dt * 1.6)
	armor = move_toward(armor, maxf(armor_goal, goal), dt * 2.5)
	visible = figure.is_visible_in_tree() and (sand > 0.0 or armor > 0.0)
	_dress(sand)
	if not visible:
		return
	var size: float = figure.global_basis.get_scale().y
	var turned := figure.global_basis.orthonormalized()
	var up := (_bone("Neck") - _bone("Hips")).normalized()
	var right := turned.x
	var stands := Basis(right, up, right.cross(up)).orthonormalized()
	var chest := _bone("UpperChest")
	if plates:
		plates.visible = armor > 0.0
		var k := size * lerpf(1.5, 1.0, smoothstep(0.0, 1.0, armor))  # the plates come together from outside
		plates.global_transform = Transform3D(stands.scaled_local(Vector3(0.44, 0.60, 0.80) * k), chest - up * 0.16 * size)
		cracks.albedo_color.a = 1.0 - share
	var hides := sand > 0.5
	hood.visible = hides and out
	cape.visible = hides
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
	var look := head.basis.orthonormalized()
	if look.y.dot(Vector3.UP) < 0.3:  # the bones of the head lie another way than the body
		look = stands
	hood.global_transform = Transform3D(
		look.scaled_local(Vector3(1.0, 1.0, 1.12) * size), head.origin + (look.y * 0.085 - look.z * 0.045) * size
	)
	cape.global_transform = Transform3D(stands.scaled_local(Vector3.ONE * size), chest + (up * 0.13 - stands.z * 0.13) * size)
	for i in 2:
		eyes[i].visible = hides and out
		eyes[i].global_position = head.origin + (look.y * 0.075 + look.z * 0.125 + look.x * (i - 0.5) * 0.066) * size


func _dress(much: float) -> void:
	if much == 0.0 and not dressed:
		return
	dressed = much > 0.0
	for i: MeshInstance3D in figure.parts():
		if not i.has_meta("kind"):
			continue
		var kind: String = i.get_meta("kind")
		if kind == "hat":
			i.visible = much < 0.5
		elif kind != "hands" and kind != "tool":
			i.set_instance_shader_parameter("sanded", much)
	if hands:
		for i: MeshInstance3D in hands.pieces:
			if i.material_override.get_shader_parameter("inked") != 1.0:
				i.set_instance_shader_parameter("sanded", much)


func ends() -> void:  # at once back to what they were
	goal = 0.0
	sand = 0.0
	armor = 0.0
	armor_goal = 0.0
	if is_instance_valid(figure):
		_dress(0.0)
	queue_free()
