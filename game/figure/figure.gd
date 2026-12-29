extends Node3D
# The figure in the black coat: the body of every player. The swing of coat and stole is part of the movements (real cloth, worked out beforehand), so nothing is simulated here.
#     var pattern := Figure.new()    # once
#     pattern.read(...)    # 1.5 s, may run beside the game
#     var f := pattern.copy()    # one for each player; add it to the scene
#     f.move(way, air, dt)    # every frame
# The workshop: character-body (before it: character-black-coat). A new movement comes from there.
const Pictures := preload("res://pictures.gd")
const Arms := preload("arms.gd")
const Gestures := preload("gestures.gd")
const Hands := preload("hands.gd")
# name -> speed over the ground in m/s, rounds of steps in the file. Written by the workshop
const MOVES := {"Idle": [0.00, 1], "Walk": [1.17, 1], "Jog": [4.20, 1], "Run": [7.60, 1], "Air": [0.00, 1]}
# Share of the usual reflection for each material: cloth throws back far less of the sky than leather
const DULL := {"coat": 0.30, "cuffs": 0.50, "wrap": 0.25, "trousers": 0.30, "stole": 0.45, "hat": 0.60, "hands": 0.9, "boots": 0.85}
# Values for the shader that are not the same for all
const MORE := {
	"stole": {"crisp": 0.7, "nearer": 0.04},
	"hat": {"bright": 1.4},
	"coat": {"fluff": 0.05},
	"wrap": {"fluff": 0.05},
	"trousers": {"fluff": 0.05}
}
const SOFT := 0.3  # seconds from one movement to the next
const FOREARM := ["LowerArm", "LowerArmTwist", "Hand"]
var pictures := []  # material, name in the shader, picture: what dress() still has to send
var skeleton: Skeleton3D
var player: AnimationPlayer
var arms: Arms
var tool: MeshInstance3D  # what the right hand holds (craft/held.gd)
var now := ""
var skins: Array[ShaderMaterial] = []
var _air := 0.0


func _ready() -> void:
	skeleton = find_children("*", "Skeleton3D", true, false)[0]
	player = find_children("*", "AnimationPlayer", true, false)[0]
	arms = Arms.new()
	arms.gestures = Gestures.new()
	for i in parts():
		if i.get_meta("kind") == "stole":
			arms.stole = i
	skeleton.add_child(arms)
	if now == "":
		move(Vector3.ZERO, false, 0.0)


# Reads the file without Godot's import and does by itself what that would do: smaller versions of the pictures for the distance, movements that go round
func read(path: String, shader: Shader) -> bool:
	Arms.Casts.learn()  # here, beside the loading, or the first word of a friend would hold up a picture
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	state.handle_binary_image_mode = GLTFState.HANDLE_BINARY_IMAGE_MODE_DISCARD_TEXTURES  # or every picture goes to the card once, unpacked, for nothing
	if doc.append_from_file(path, state) != OK:
		push_error("The figure cannot be read: " + path)
		return false
	var n := doc.generate_scene(state)
	var p: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	var l := p.get_animation_library("")
	for a in l.get_animation_list():
		if a.ends_with("-loop"):
			l.get_animation(a).loop_mode = Animation.LOOP_LINEAR
			l.rename_animation(a, a.trim_suffix("-loop"))
	var s: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	var done := {}
	var wear := Hands.made()  # the same tested hands as before the eyes, instead of those of the file
	var skins_ := Hands.hang(s)
	for i: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var o: StandardMaterial3D = i.mesh.surface_get_material(0)
		if i.name == "coat":
			Arms.learn(i.skin, s)
			i.mesh = _marked(i, s)
		elif i.name == "wrap":
			i.mesh = _marked(i, s, 1.63)
		elif i.name.begins_with("hand-"):
			var right := String(i.name).ends_with("right")
			i.mesh = wear[0 if right else 1].duplicate()
			i.skin = skins_[1 if right else 0]
		i.set_meta("kind", o.resource_name)
		if not done.has(o.resource_name):
			var m := ShaderMaterial.new()
			m.shader = shader
			if o.resource_name == "hands":
				Hands.inked(m)
			m.set_shader_parameter("shine", DULL.get(o.resource_name, 1.0))
			for k: String in MORE.get(o.resource_name, {}):
				m.set_shader_parameter(k, MORE[o.resource_name][k])
			done[o.resource_name] = m
		i.material_override = done[o.resource_name]
		i.mesh.surface_set_material(0, null)
	for q: Array in Pictures.inside(state):
		if not done.has(q[0]):
			continue
		var i := Pictures.image("%s~%s~%s" % [path, q[0], q[1]])
		if i == null:  # the build has not packed it
			i = Pictures.out_of(state, q[2])
			i.generate_mipmaps(q[1] == "bumps")
			i.convert(Image.FORMAT_RGB8 if q[1] == "base" else Image.FORMAT_RG8)  # the shader reads only two of the colors of these: half the memory
		pictures.append([done[q[0]], q[1], i])
	add_child(n)
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		dress()
	return true


func dress() -> void:  # gives the shaders their pictures. On the main thread, after read(): see send() in pictures.gd
	for q: Array in pictures:
		q[0].set_shader_parameter(q[1], Pictures.send(q[2]))
	pictures.clear()


static func bone_of(skin: Skin, s: Skeleton3D, i: int) -> String:
	var n := String(skin.get_bind_name(i))
	return n if n != "" else String(s.get_bone_name(skin.get_bind_bone(i)))


# The color says what the player does not see of their own body: how much of a point hangs on the forearm, or for the cloth round the head what lies over the neck
static func _marked(i: MeshInstance3D, s: Skeleton3D, neck := 0.0) -> ArrayMesh:
	var a := i.mesh.surface_get_arrays(0)
	var many: int = a[Mesh.ARRAY_VERTEX].size()
	var on := PackedFloat32Array()
	for k in i.skin.get_bind_count():
		var b := bone_of(i.skin, s, k)
		on.append(1.0 if b.trim_prefix("Left").trim_prefix("Right") in FOREARM else 0.0)
	var c := PackedColorArray()
	c.resize(many)
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var shares: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var each := bones.size() / many
	for v in many:
		var w := 0.0
		for k in each:
			w += on[bones[v * each + k]] * shares[v * each + k]
		c[v] = Color(w if neck == 0.0 else float(a[Mesh.ARRAY_VERTEX][v].y > neck), 0, 0)
	a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if each == 8 else 0)
	return m


func parts() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	out.assign(find_children("*", "MeshInstance3D", true, false))
	return out


func copy() -> Node3D:
	return duplicate()


func own(shader: Shader) -> void:  # this one is the player's own body: hat and head throw a shadow, but do not stand before the eyes. The cloth at the neck stays, or one would look into the empty collar
	var made := {}
	for i in parts():
		var kind: String = i.get_meta("kind")
		if kind == "hat":
			i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			continue
		if not kind in ["coat", "hands", "cuffs", "wrap"]:
			continue
		if kind == "wrap":
			i.set_instance_shader_parameter("bare", 1.0)
		if not made.has(kind):
			made[kind] = i.material_override.duplicate()
			made[kind].shader = shader
			made[kind].set_shader_parameter("forearm", 1.0 if kind in ["hands", "cuffs"] else 0.0)
		i.material_override = made[kind]
	# looking straight down one would still see into the neck: a dome of the same dark cloth closes it
	var cloth := ShaderMaterial.new()
	cloth.shader = shader
	cloth.set_shader_parameter("bright", 0.018)
	cloth.set_shader_parameter("shine", 0.2)
	cloth.set_shader_parameter("fluff", 0.1)
	var ball := SphereMesh.new()
	ball.radius = 0.062
	ball.height = 0.03
	ball.radial_segments = 24
	ball.rings = 8
	var lid := MeshInstance3D.new()
	lid.set_meta("kind", "lid")
	lid.mesh = ball
	lid.material_override = cloth
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hold := BoneAttachment3D.new()
	hold.bone_name = "Neck"
	var bones: Skeleton3D = find_children("*", "Skeleton3D", true, false)[0]
	bones.add_child(hold)
	lid.transform = (
		bones.get_bone_global_rest(bones.find_bone("Neck")).affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(0, 1.600, 0.012))
	)
	hold.add_child(lid)


func turn_to_stone(much: float) -> void:  # the hands, after the gravest words (words/wake.gd)
	for i in parts():
		if i.get_meta("kind") == "hands":
			i.set_instance_shader_parameter("stony", much)


func burn(much: float) -> void:  # red light in the cracks of the hands (words/ward.gd)
	for i in parts():
		if i.get_meta("kind") == "hands":
			i.set_instance_shader_parameter("burning", much)


func shine(at: Vector3, power: float, color: Color) -> void:  # the light between the hands falls on the clothes
	for i in parts():
		i.set_instance_shader_parameter("held_at", Vector4(at.x, at.y, at.z, power))
		i.set_instance_shader_parameter("held_color", color)


# way: metres a second in the space of the figure, z ahead, x to its left. Chooses the movement for it and plays it just so fast that the feet do not slide
func move(way: Vector3, air: bool, dt: float) -> void:
	var speed := Vector2(way.x, way.z).length()
	_air = _air + dt if air else 0.0
	var n := now
	if _air > 0.09:  # a step down a stone is no jump
		n = "Air"
	elif speed < 0.25:
		n = "Idle"
	elif speed < (2.3 if now == "Walk" else 2.0):
		n = "Walk"
	elif speed < (6.2 if now == "Jog" else 5.8):
		n = "Jog"
	else:
		n = "Run"
	# whoever walks sideways turns the legs and keeps the chest; backwards the steps run back
	var a := atan2(way.x, way.z) if speed > 0.25 and n != "Air" else 0.0
	var back := absf(a) > 1.75
	if back:
		a = wrapf(a - PI, -PI, PI)
	arms.legs = lerpf(arms.legs, clampf(a, -0.95, 0.95), 1.0 - exp(-dt * 9.0))
	var rate := clampf(speed / MOVES[n][0], 0.5, 1.6) if MOVES[n][0] > 0.0 else (0.75 if n == "Idle" else 1.0)  # standing: a calm breath
	arms.stands = move_toward(arms.stands, 1.0 if n == "Idle" else 0.0, dt * 5.0)
	if n != now:
		# the new movement starts in the same step, so that the legs do not cross over
		var step := 0.0
		if MOVES.get(now, [0.0])[0] > 0.0:
			step = fposmod(player.current_animation_position / player.current_animation_length * MOVES[now][1], 1.0)
		player.play(n, 0.0 if now == "" else 0.14 if n == "Air" or now == "Air" else SOFT)
		if MOVES[n][0] > 0.0:
			player.seek(step / MOVES[n][1] * player.current_animation_length)
		now = n
	player.speed_scale = -rate if back else rate


func joint(n: String) -> Vector3:  # in the space of the figure
	return skeleton.transform * skeleton.get_bone_global_pose(skeleton.find_bone(n)).origin


# A tool in the right hand: s seconds of its movement, 0: it is away; high: radians the player looks up. Before gesture(). -> does the arm still belong to it?
func swings(s: float, high: float, book: Dictionary) -> bool:
	if s <= 0.0 and (not arms.whole or arms.much == 0.0):
		arms.swings(false)
		return false
	arms.gestures.follow("swing_body", maxf(s, 0.0))
	arms.joins = book.hangs[4 * clampi(roundi(s * book.rate), 0, int(book.moments) - 1) + 3]
	arms.swings(true)
	var goes := 0.0
	if s > book.rests:
		goes = (
			smoothstep(book.ready, book.back, s) * (1.0 - smoothstep(lerpf(book.hits, book.calm, 0.3), book.calm, s))
			if s < book.bites
			else 1.0 - smoothstep(book.free, book.ends, s)
		)
	arms.aims = clampf(high, -0.9, 0.7) * 0.75 * goes
	return true


func holds(mesh: Mesh, grip: Transform3D, skins: Array, shadow: GeometryInstance3D.ShadowCastingSetting) -> void:  # a tool hangs on the right hand. null: none
	if tool == null:
		if mesh == null:
			return
		var hangs := BoneAttachment3D.new()
		hangs.bone_name = "r1"
		skeleton.add_child(hangs)
		tool = MeshInstance3D.new()
		tool.set_meta("kind", "tool")
		hangs.add_child(tool)
	tool.visible = mesh != null
	if mesh == null:
		return
	tool.cast_shadow = shadow
	tool.transform = grip
	if tool.mesh != mesh:
		tool.mesh = mesh
		for i in skins.size():
			tool.set_surface_override_material(i, skins[i])


# Hands that work (craft/held.gd): deep: 0 one stands, 1 one kneels. works: the hands are at it. Every picture, also when it is over
func bows(deep: float, works: bool, dt: float) -> void:
	arms.kneel = lerpf(arms.kneel, deep, 1.0 - exp(-dt * 14.0))
	if arms.kneel < 0.002 and deep == 0.0:
		arms.kneel = 0.0
	if works or arms.much == 0.0:
		arms.real = 1.0 if works else 0.0
	arms.grown = 1.0 / skeleton.global_basis.get_scale().x


func throws(word: float, dt: float) -> void:  # a friend with a word in the hands: the whole body works. word: _cast() in gestures.gd, 0: none. Every picture
	if arms.casts == null:
		if word <= 0.0:
			return
		arms.casts = Arms.Casts.new()
		_stands_still(arms.casts)
	arms.casts.hears(word, dt)


func _stands_still(c: Arms.Casts) -> void:
	var a := player.get_animation("Idle")
	for t in a.get_track_count():
		var n := String(a.track_get_path(t).get_concatenated_subnames())
		if "Coat" in n or n.begins_with("Stole"):
			continue
		if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			c.still[n] = a.rotation_track_interpolate(t, 0.0)
		elif a.track_get_type(t) == Animation.TYPE_POSITION_3D and n == "Hips":
			c.still_hips = a.position_track_interpolate(t, 0.0)


# the arms take up a gesture, or let go of it. eyes: in the world
func gesture(eyes: Transform3D, on: bool, dt: float) -> void:
	arms.much = move_toward(arms.much, 1.0 if on else 0.0, dt * 2.6)
	arms.eyes = (skeleton.global_transform.affine_inverse() * eyes).orthonormalized()  # the figure is smaller than life, but its hands keep their own measure
	if arms.much > 0.0 or on:
		arms.gestures.step(dt)
