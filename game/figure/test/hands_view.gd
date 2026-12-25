extends SceneTree
# Only the hands before the eyes, without the land: every pose in seconds, through the eyes of the player and from the side, and how deep fingers stand in each other.
#   GODOT --path game --script res://figure/test/hands_view.gd -- DIR [pose,pose]     pictures of poses at rest
#   GODOT --path game --script res://figure/test/hands_view.gd -- DIR seals [step]     the whole series, a picture every step seconds
const Figure := preload("res://figure/figure.gd")
const Hands := preload("res://figure/hands.gd")
const Gestures := preload("res://figure/gestures.gd")
const THICK := [0.0100, 0.0088, 0.0092, 0.0086, 0.0076]  # half the thickness of a gloved finger in the middle, metres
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
	for m in hands.pieces:
		var s := StandardMaterial3D.new()
		var glove: bool = m.material_override == hands.pieces[0].material_override
		s.albedo_color = Color(0.62, 0.50, 0.44) if glove else Color(0.25, 0.27, 0.34)
		s.roughness = 0.6
		s.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.material_override = s
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if a.size() > 1 and a[1] == "seals":
		await series(a[0], float(a[2]) if a.size() > 2 else 0.1)
	else:
		for p: String in a[1].split(",") if a.size() > 1 else Gestures.poses.keys():
			hands.gestures.pose(p)
			for i in 100:
				hands.gestures.step(0.05)
			tell(p)
			print("HOLLOW ", hands.gestures.hollow(1), "  bend ", bends())
			await shots("%s/%s" % [a[0], p])
	quit()


func series(dir: String, step: float) -> void:
	var x := 0.0
	var n := 0
	while x < Gestures.SEALS + 0.4:
		hands.gestures.seal(x)
		if hands.gestures.now == "draw" and x > 3.4 and n % 6 == 0:
			print("HOLLOW ", hands.gestures.hollow(1))
		if n % roundi(step * 60.0) == 0:
			tell("%.2f %s" % [x, hands.gestures.now])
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


# Every finger is three rods. Millimetres by which rods of two fingers overlap: the worst five
func tell(n: String) -> void:
	var rods := []
	for h: Gestures.Hand in hands.gestures.both:
		for k in 5:
			var o: int = Gestures.FIRST[k]
			for j in 3:
				var from := h.bones[o + j].origin
				var tip: Vector3 = (Gestures.tips[Gestures.DIG[k]] - Gestures.heads[o + 2]) * Vector3(h.s, 1, 1)
				var to := h.bones[o + j + 1].origin if j < 2 else h.bones[o + 2] * (tip * 0.88)
				rods.append(
					["%s-%s%d" % ["R" if h.s > 0.0 else "L", Gestures.DIG[k], j], from, to, THICK[k], k * 10 + (100 if h.s > 0.0 else 0), j]
				)
	var bad := []
	for i in rods.size():
		for j in range(i + 1, rods.size()):
			if rods[i][4] == rods[j][4]:
				continue
			if rods[i][4] / 100 == rods[j][4] / 100 and (rods[i][5] == 0 and rods[j][5] == 0):
				continue  # roots of one hand lie side by side
			var p := Geometry3D.get_closest_points_between_segments(rods[i][1], rods[i][2], rods[j][1], rods[j][2])
			var deep: float = rods[i][3] + rods[j][3] - p[0].distance_to(p[1])
			if deep > 0.002:
				bad.append([deep * 1000.0, rods[i][0], rods[j][0]])
	bad.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
	var out := ""
	for b: Array in bad.slice(0, 6):
		out += "  %s/%s %.0f" % [b[1], b[2], b[0]]
	print("HANDS %-14s%s" % [n, out if out else "  free"])


func bends() -> String:  # degrees by which the wrist is bent: up to 66 back, 55 in
	var out := ""
	for h: Gestures.Hand in hands.gestures.both:
		out += "%.0f " % rad_to_deg(h.bones[0].basis.z.angle_to(h.bones[1].basis.z))
	return out
