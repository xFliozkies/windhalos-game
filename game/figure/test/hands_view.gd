extends SceneTree
# Only the hands before the eyes, without the land: every pose in seconds, through the eyes of the player and from the side. Whether anything goes through anything is asked by tools/hands/motion.py.
#   GODOT --path game --script res://figure/test/hands_view.gd -- DIR [pose,pose]     pictures of poses at rest
#   GODOT --path game --script res://figure/test/hands_view.gd -- DIR seals [step]     the whole series, a picture every step seconds
const Figure := preload("res://figure/figure.gd")
const Hands := preload("res://figure/hands.gd")
const Gestures := preload("res://figure/gestures.gd")
var cam := Camera3D.new()
var hands: Hands


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(960, 540)
	var pattern := Figure.new()
	pattern.read("res://assets/figure/character.glb", load("res://shaders/figure.gdshader"))
	var w := WorldEnvironment.new()
	w.environment = Environment.new()
	w.environment.background_mode = Environment.BG_COLOR
	w.environment.background_color = Color(0.42, 0.36, 0.40)
	w.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	w.environment.ambient_light_color = Color(0.75, 0.75, 0.85)
	w.environment.ambient_light_energy = 0.5
	root.add_child(w)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	root.add_child(cam)
	cam.near = 0.01
	hands = Hands.new(pattern, Gestures.new())
	root.add_child(hands)
	var own_skin := hands.pieces[0].material_override
	for m in hands.pieces:
		var s := StandardMaterial3D.new()
		var skin: bool = m.material_override == own_skin
		s.albedo_color = Color(0.62, 0.50, 0.44) if skin else Color(0.25, 0.27, 0.34)
		if skin:
			s.albedo_color = Color.WHITE
			s.albedo_texture = own_skin.get_shader_parameter("base")
			s.normal_enabled = true
			s.normal_texture = own_skin.get_shader_parameter("bumps")
		s.roughness = 0.6
		s.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.material_override = s
	if a.size() > 1 and a[1] == "seals":
		await series(a[0], float(a[2]) if a.size() > 2 else 0.1)
	else:
		for p: String in a[1].split(",") if a.size() > 1 else Gestures.poses.keys():
			hands.gestures.pose(p)
			for i in 100:
				hands.gestures.step(0.05)
			await shots("%s/%s" % [a[0], p])
	quit()


func series(dir: String, step: float) -> void:
	var x := 0.0
	var n := 0
	while x < Gestures.SEALS + 0.4:
		hands.gestures.seal(x)
		if n % roundi(step * 60.0) == 0:
			await shots("%s/x%04.2f" % [dir, x], false)
		hands.gestures.step(1.0 / 60.0)
		x += 1.0 / 60.0
		n += 1


func shots(path: String, side := true) -> void:
	hands.show_now()
	hands.visible = true
	for v: Array in [["eye", Vector3.ZERO, Vector3(0, 0, -1), 50.0], ["side", Vector3(0.45, 0.25, -0.75), Vector3(0, -0.12, -0.38), 40.0]]:
		if v[0] == "side" and not side:
			continue
		cam.fov = v[3]
		cam.look_at_from_position(v[1], v[2])
		for i in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s-%s.jpg" % [path, v[0]], 0.92)
