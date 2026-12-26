extends SceneTree
# The ritual as a friend sees it, near and in plain light, without the land:
#   GODOT --path game --script res://figure/test/friend_view.gd -- DIR     pictures from the front, the side and over the shoulder
const Figure := preload("res://figure/figure.gd")
const Gestures := preload("res://figure/gestures.gd")
const TIMES := [0.6, 1.2, 1.8, 2.4, 2.9, 3.5, 4.4, 4.6, 6.0, 9.0, 14.0, 17.0]
const CAST := [1.05, 1.9, 2.5, 3.9, 4.05, 4.15, 4.4]
const FROM := {"front": Vector3(0.45, 1.45, 1.75), "side": Vector3(-1.75, 1.45, 0.35), "over": Vector3(0.9, 1.9, -0.9)}


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(900, 900)
	var b := Figure.new()
	b.read("res://assets/figure/character.glb", load("res://shaders/figure.gdshader"))
	root.add_child(b)
	for m in b.parts():
		var s := StandardMaterial3D.new()
		var kind: String = m.get_meta("kind")
		s.albedo_color = (
			{
				"hands": Color(0.75, 0.55, 0.42),
				"coat": Color(0.30, 0.33, 0.42),
				"cuffs": Color(0.55, 0.60, 0.35),
				"stole": Color(0.5, 0.5, 0.5)
			}
			. get(kind, Color(0.42, 0.40, 0.38))
		)
		s.roughness = 0.7
		m.material_override = s
	var w := WorldEnvironment.new()
	w.environment = Environment.new()
	w.environment.background_mode = Environment.BG_COLOR
	w.environment.background_color = Color(0.75, 0.78, 0.82)
	w.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	w.environment.ambient_light_color = Color.WHITE
	w.environment.ambient_light_energy = 0.45
	root.add_child(w)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 38
	root.add_child(cam)
	b.move(Vector3.ZERO, false, 0.1)
	b.arms.much = 1.0
	var x := 0.0
	for t: float in TIMES:
		while x < t:
			x += 0.02
			b.arms.gestures.follow("seals" if x < Gestures.LIGHT else "draw", x)
			b.gesture(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.46, 0.07)), true, 0.02)
			if t - x < 0.1:
				await process_frame
		for n: String in FROM:
			cam.look_at_from_position(FROM[n], Vector3(0, 1.38, 0.3))
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s-%04.1f.png" % [a[0], n, t])
	# a word that is thrown (words/words.gd): its seal, the hands wait, it is charged, the palm throws
	x = 0.0
	var marks := CAST.duplicate()
	while marks:
		x += 0.02
		b.arms.gestures.follow("cast" if x > 0.6 else "away", thrown(x - 0.6))
		b.gesture(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.46, 0.07)), true, 0.02)
		if x < marks[0]:
			continue
		for n: String in FROM:
			cam.look_at_from_position(FROM[n], Vector3(0, 1.38, 0.3))
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s-cast-%04.2f.png" % [a[0], n, marks[0]])
		marks.pop_front()
	quit()


static func thrown(y: float) -> float:  # one whole throw as the number of Gestures._cast(), y seconds since the seal began
	if y < Gestures.SEALED:
		return Gestures.GATHERS + maxf(y, 0.0)
	if y < 1.5:
		return Gestures.READY
	if y < 3.4:
		return minf((y - 1.5) / 1.8, 1.0)
	return 1.0 + y - 3.4 if y < 3.86 else Gestures.READY
