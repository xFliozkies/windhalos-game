extends MeshInstance3D
# One tear in space (tear.gdshader). at: its middle; half_: metres to each side and up; it looks at the eye
static var square := QuadMesh.new()
static var look: ShaderMaterial
static var sounds := {}
var gape := 0.0
var flash := 0.0
var age := 0.0
var voices := {}  # sound: its player


static func prepare(main: Node3D) -> void:
	look = ShaderMaterial.new()
	look.shader = load("res://hom/tear.gdshader")
	look.set_shader_parameter(&"veil_map", main.storm.shard_look.get_shader_parameter("veil_map"))
	look.render_priority = 1
	for n: String in ["opens", "swallows", "shuts", "hums", "refuses"]:
		var w := AudioStreamWAV.load_from_file("res://sound/hom/%s.wav" % n)
		if n == "hums":
			var raw := w.data
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			@warning_ignore("integer_division")
			w.loop_end = raw.size() / 2
			raw.append_array(raw.slice(0, 64))  # the engine reads a little past the end when a loop turns
			w.data = raw
		sounds[n] = w


func _init() -> void:
	mesh = square
	material_override = look
	top_level = true
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func put(at: Vector3, eye: Vector3, half_: Vector2, own: float, reach := 1.9) -> void:
	face(at, eye)
	set_instance_shader_parameter(&"form", Vector4(half_.x, half_.y, reach, own))


func face(at: Vector3, eye: Vector3) -> void:
	var z := (eye - at).normalized()
	var x := Vector3.UP.cross(z)
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	global_transform = Transform3D(Basis(x, z.cross(x), z), at)


func show_now(dt: float) -> void:
	age += dt
	visible = gape > 0.0
	set_instance_shader_parameter(&"gape", gape)
	set_instance_shader_parameter(&"flash", flash)
	set_instance_shader_parameter(&"moment", age)


func say(n: String, db := 0.0, pitch := 1.0) -> void:
	if not voices.has(n):
		var p := AudioStreamPlayer3D.new()
		p.stream = sounds[n]
		p.unit_size = 5.0
		p.max_distance = 90.0
		p.bus = &"Sounds" if AudioServer.get_bus_index(&"Sounds") >= 0 else &"Master"
		add_child(p)
		voices[n] = p
	voices[n].volume_db = db
	voices[n].pitch_scale = pitch
	voices[n].play()
