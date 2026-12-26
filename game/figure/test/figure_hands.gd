extends SceneTree
# The hands of the figure that friends see, point by point through the series and the struggle with the light, for the test of the skin:
#   GODOT --headless --path game --script res://figure/test/figure_hands.gd -- FILE
#   uv run --with numpy,libigl,scipy python tools/hands/motion.py figure FILE
const Figure := preload("res://figure/figure.gd")
const Gestures := preload("res://figure/gestures.gd")
const View := preload("res://figure/test/friend_view.gd")
const EVERY := 0.05


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var b := Figure.new()
	b.read("res://assets/figure/character.glb", load("res://shaders/figure.gdshader"))
	root.add_child(b)
	b.move(Vector3.ZERO, false, 0.1)
	b.arms.much = 1.0
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	var skins: Array[MeshInstance3D] = []
	for i in b.parts():
		if i.get_meta("kind") == "hands":
			skins.append(i)
	f.store_32(skins.size())
	for i in skins:
		var a := i.mesh.surface_get_arrays(0)
		f.store_32(a[Mesh.ARRAY_VERTEX].size())
		f.store_32(a[Mesh.ARRAY_INDEX].size())
		f.store_buffer(a[Mesh.ARRAY_INDEX].to_byte_array())
	var far := 0.0
	var x := 0.4
	while x < 24.0:  # the last five seconds: a word that is thrown
		var word := View.thrown(x - 19.4)
		b.arms.gestures.follow(
			"seals" if x < Gestures.LIGHT else "draw" if x < 18.8 else "away" if x < 19.4 else "cast", x if x < 19.4 else word
		)
		b.gesture(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.46, 0.07)), true, 0.05)
		for i in 2:
			await process_frame
		await b.arms.modification_processed  # only now the bones hold the gesture: the engine takes it back after each picture
		var s: Skeleton3D = b.skeleton
		var one := far
		far = 0.0
		for h in b.arms.gestures.both:
			var hand := s.get_bone_global_pose(s.find_bone("RightHand" if h.s > 0.0 else "LeftHand")).origin
			far = maxf(far, hand.distance_to(b.arms._lie(h.bones[1].origin)))
		far = maxf(far, one)
		for i in skins:
			var a := i.mesh.surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var shares: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var each := bones.size() / v.size()
			var m: Array[Transform3D] = []
			for k in i.skin.get_bind_count():
				m.append(s.get_bone_global_pose(s.find_bone(Figure.bone_of(i.skin, s, k))) * i.skin.get_bind_pose(k))
			var out := PackedVector3Array()
			for k in v.size():
				var p := Vector3.ZERO
				for j in each:
					if shares[k * each + j] > 0.0:
						p += m[bones[k * each + j]] * v[k] * shares[k * each + j]
				out.append(p)
			f.store_buffer(out.to_byte_array())
		x += EVERY if x < Gestures.LIGHT or x > 18.8 else 4.0 * EVERY
	print("the hands of the figure are at most %.1f mm from where the series wants them" % (far * 1000.0))
	quit()
