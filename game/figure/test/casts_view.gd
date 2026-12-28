extends SceneTree
# The whole body of a friend who throws a word, in plain light, without the land:
#   GODOT --path game --script res://figure/test/casts_view.gd -- DIR [tak|ren] [walks]     with --headless only the numbers. DIR/WORD-front.png, -side, -back: one row of moments each; and in numbers: do standing feet slide, does cloth jump
const Figure := preload("res://figure/figure.gd")
const Gestures := preload("res://figure/gestures.gd")
const SIZE := Vector2i(330, 520)
const FROM := {"front": Vector3(1.0, 1.35, 3.0), "side": Vector3(-3.1, 1.3, 0.5), "back": Vector3(1.6, 1.7, -2.6)}
const OVER := """shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/nearer.gdshaderinc"
uniform vec4 color : source_color;
void vertex() {
	POSITION = nearer_by(0.04, MODELVIEW_MATRIX, PROJECTION_MATRIX, VERTEX);
}
void fragment() {
	ALBEDO = color.rgb;
	ROUGHNESS = 0.7;
}
"""
const TIMES := {
	"tak": [0.0, 0.35, 0.7, 1.4, 2.3, 2.44, 2.5, 2.56, 2.66, 2.8, 3.0, 3.3, 4.2, 4.9],
	"ren": [0.0, 0.35, 0.7, 1.4, 2.7, 2.88, 2.93, 2.97, 3.03, 3.15, 3.4, 3.65, 3.95, 5.6],
	"rin_rag": [0.5, 1.2, 1.98, 2.06, 2.12, 2.3, 3.0, 3.8, 4.3, 4.8, 5.3, 5.52, 5.62, 5.8, 6.3],
	"tak_mor": [0.5, 1.2, 1.98, 2.06, 2.12, 2.4, 2.9, 3.2, 3.6, 3.9, 4.03, 4.1, 4.4, 4.8, 5.3],
	"rag_mulu": [0.5, 1.2, 1.98, 2.06, 2.12, 2.4, 2.9, 3.4, 3.7, 3.95, 4.05, 4.5, 4.7, 5.0, 5.5],
	"mul": [0.0, 0.5, 1.8, 3.6, 4.75, 5.2, 7.1, 9.4, 10.2, 11.5, 13.5, 16.9, 17.65, 20.0],
	"take": [0.0, 0.35, 0.7, 1.4, 2.7, 2.86, 2.92, 3.0, 3.12, 3.3, 3.6, 4.0, 4.4, 5.6],
	"taki": [0.0, 0.35, 0.7, 1.4, 2.0, 2.7, 2.88, 2.98, 3.15, 3.4, 3.7, 4.0, 4.4, 5.6],
	"taku": [0.0, 0.35, 0.7, 1.4, 2.0, 2.7, 2.86, 2.92, 3.0, 3.15, 3.35, 3.7, 4.2, 5.6],
	"gar": [0.0, 0.35, 0.7, 1.4, 2.7, 2.86, 2.93, 3.02, 3.15, 3.35, 3.55, 3.8, 4.2, 5.6]
}
const GRAVE := {"rin_rag": [Gestures.CALLS, Gestures.DONE], "tak_mor": [Gestures.RIFTS, 3.5], "rag_mulu": [Gestures.WARDS, 3.7]}
const LIGHT := {"take": Gestures.MANY, "taki": Gestures.LATER, "taku": Gestures.KEEPS, "gar": Gestures.FIRES, "ren": Gestures.VOICES}


func _initialize() -> void:
	run.call_deferred()


static func number(what: String, x: float) -> float:  # as the partner of the developer tool does it (dev/parts.gd), but ready again after it
	if x <= 0.0:
		return 0.0
	if what in GRAVE:  # one second of the seals, one of the word, and thrown
		var g: Array = GRAVE[what]
		if x < 1.0:
			return g[0] + x
		if x < 2.0:
			return g[0] + Gestures.SPEAKS + x - 1.0
		return g[0] + Gestures.RISES + x - 2.0 if x - 2.0 < g[1] else 0.0
	if what == "mul":
		return Gestures.SLEEPS + x if x < 19.0 else 0.0
	if what == "tak":
		if x < Gestures.SEALED:
			return Gestures.GATHERS + x
		if x < 1.0:
			return Gestures.READY
		if x < 2.4:
			return clampf((x - 1.0) / 1.5, 0.02, 1.0)
		return 1.0 + x - 2.4 if x < 2.86 else (Gestures.READY if x < 4.3 else 0.0)
	if x < Gestures.SEALED:
		return LIGHT[what] + x
	if x < 1.0:
		return Gestures.READY
	if x < 2.8:
		return LIGHT[what] + 1.0 + clampf((x - 1.0) / 1.8, 0.02, 0.99)
	return LIGHT[what] + 2.5 + x - 2.8 if x < 2.8 + (Gestures.SPOKEN if what == "ren" else 0.62) else (Gestures.READY if x < 5.0 else 0.0)


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var what := a[1] if a.size() > 1 else "tak"
	root.size = SIZE
	var b := Figure.new()
	b.read("res://assets/figure/character.glb", load("res://shaders/figure.gdshader"))
	root.add_child(b)
	for m in b.parts():
		var s := StandardMaterial3D.new()
		var kind: String = m.get_meta("kind")
		var colors := {
			"hands": Color(0.75, 0.55, 0.42),
			"coat": Color(0.30, 0.36, 0.5),
			"stole": Color(0.62, 0.45, 0.42),
			"trousers": Color(0.3, 0.55, 0.3)
		}
		s.albedo_color = colors.get(kind, Color(0.42, 0.40, 0.38))
		s.roughness = 0.7
		m.material_override = s
		if kind == "stole":  # with its trick, as in the game
			var over := ShaderMaterial.new()
			over.shader = Shader.new()
			over.shader.code = OVER
			over.set_shader_parameter("color", s.albedo_color)
			m.material_override = over
	var w := WorldEnvironment.new()
	w.environment = Environment.new()
	w.environment.background_mode = Environment.BG_COLOR
	w.environment.background_color = Color(0.75, 0.78, 0.82)
	w.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	w.environment.ambient_light_color = Color.WHITE
	w.environment.ambient_light_energy = 0.5
	root.add_child(w)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	floor_.mesh.size = Vector2(8, 8)
	floor_.material_override = StandardMaterial3D.new()
	floor_.material_override.albedo_color = Color(0.6, 0.62, 0.6)
	root.add_child(floor_)
	var cam := Camera3D.new()
	cam.fov = 36
	root.add_child(cam)
	var way := Vector3(0, 0, 1.6) if "walks" in a else Vector3.ZERO
	var times: Array = TIMES[what]
	var sheets := {}
	for n: String in FROM:
		sheets[n] = Image.create(SIZE.x * times.size(), SIZE.y, false, Image.FORMAT_RGB8)
	var x := -0.5
	var i := 0
	var last := {}
	var slides := [0.0, 0.0]
	var jumps := 0.0
	var where := 0.0
	var seen := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var palms := [0.0, 0.0, 0.0]
	var touches := [9.0, -9.0, 9.0]
	b.arms.modification_processed.connect(
		func() -> void:
			palms[0] = b.joint("LeftHand").y
			palms[1] = b.joint("RightHand").y
			palms[2] = minf(b.joint("LeftLowerLeg").y, b.joint("RightLowerLeg").y)
			for k in 3:
				seen[k] = b.joint(["LeftFoot", "RightFoot", "RightHand"][k])
	)
	while i < times.size():
		x += 1.0 / 60.0
		b.player.playback_process_mode = 2  # by hand
		b.move(way, false, 1.0 / 60.0)
		b.player.advance(1.0 / 60.0)
		var now := number(what, x)
		b.throws(now, 1.0 / 60.0)
		var hands := "cast" if now > 0.0 else "away"
		if what == "mul" and now > 0.0:
			now -= Gestures.SLEEPS
			hands = "seals" if now < Gestures.LIGHT else "draw"
		b.arms.gestures.follow(hands, now, 1)
		b.gesture(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.46, 0.07)), now > 0.0, 1.0 / 60.0)
		await b.arms.modification_processed
		for k in 2:
			var p: Vector3 = seen[k]
			if last.has(k) and maxf(p.y, last[k].y) < 0.106:
				slides[k] = maxf(slides[k], Vector2(p.x - last[k].x, p.z - last[k].z).length() * 60.0)
			last[k] = p
		if last.has(2) and seen[2].distance_to(last[2]) > jumps:
			jumps = seen[2].distance_to(last[2])
			where = x
		last[2] = seen[2]
		if b.arms.casts and b.arms.casts.grounds(1.0) > 0.99:  # palms on the ground: does the skin meet it, and is a knee under it?
			touches[0] = minf(touches[0], minf(palms[0], palms[1]))
			touches[1] = maxf(touches[1], maxf(palms[0], palms[1]))
			touches[2] = minf(touches[2], palms[2])
		if x < times[i]:
			continue
		if DisplayServer.get_name() == "headless":  # only the numbers
			i += 1
			continue
		for n: String in FROM:
			cam.look_at_from_position(FROM[n], Vector3(0, 0.95, 0.1))
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var pic := root.get_texture().get_image()
			pic.convert(Image.FORMAT_RGB8)
			sheets[n].blit_rect(pic, Rect2i(Vector2i.ZERO, SIZE), Vector2i(SIZE.x * i, 0))
		i += 1
	for n: String in FROM:
		sheets[n].save_png("%s/%s-%s.png" % [a[0], what, n])
	print(
		(
			"CASTS %s: standing feet slide %.2f and %.2f m/s at most, right hand goes %.1f m/s at most, at %.2f s"
			% [what, slides[0], slides[1], jumps * 60.0, where]
		)
	)
	if touches[0] < 9.0:
		print(
			(
				"CASTS %s: on the ground the wrists are %.3f to %.3f m high (0.05), the lower knee %.3f (at least 0.06)"
				% [what, touches[0], touches[1], touches[2]]
			)
		)
	quit()
