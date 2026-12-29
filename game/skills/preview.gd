extends SceneTree
# GODOT --path game --script res://skills/preview.gd -- DIR
# Without DIR the same resource and lifetime checks also run headless.
const Effects := preload("effects.gd")
const Assets := preload("assets.gd")
const Solids := preload("solids.gd")
const Quality := preload("../quality.gd")
var fx := Effects.new()
var failures := 0
var checks := 0
var slope := 0.24


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAILED ", message)


func _initialize() -> void:
	start.call_deferred()


func start() -> void:
	# A two-sample analytic slope with texel centers at x = -10 and +10.
	var data := PackedFloat32Array([-10 * slope, 10 * slope])
	var map := ImageTexture.create_from_image(Image.create_from_data(2, 1, false, Image.FORMAT_RF, data.to_byte_array()))
	fx.terrain = func(_point: Vector3) -> Dictionary: return {"texture": map, "bounds": Vector4(-20, -10, 0.025, 0.05)}
	root.add_child(fx)
	var center := Vector3.ZERO
	check(fx.project(1, "warning", center, 3, 2) != null, "unloaded warning")
	check(fx.solid(1, "dust", center, Vector3.ONE, 1) == null, "unloaded dust")
	fx.cancel(1)
	await fx.loaded
	var cache := fx.cache
	check(cache.missing.is_empty(), str(cache.missing))
	check(cache.models.size() == 8 and cache.surfaces.size() == Assets.LANDS.size(), "manifest counts")
	check(cache.make("missing") == null, "missing model")
	for key: String in cache.models:
		var a := cache.make(key)
		var b := cache.make(key)
		var meshes := a.find_children("*", "MeshInstance3D", true, false)
		var others := b.find_children("*", "MeshInstance3D", true, false)
		check(not meshes.is_empty() and meshes[0].mesh == others[0].mesh, "shared mesh " + key)
		if key == "leviathan-breach":
			var players := a.find_children("*", "AnimationPlayer", true, false)
			check(not players.is_empty() and players[0].get_animation_list().size() > 0, "embedded breach clip")
		a.free()
		b.free()
	for key: String in cache.surfaces:
		check(cache.surfaces[key][0] is Mesh and cache.surfaces[key][1] is ShaderMaterial, "made " + key)
	for key: String in Assets.DECALS:
		check(cache.surfaces[key][1].get_shader_parameter("picture") != null, "loaded " + key)
	for key: String in Solids.THINGS.keys() + ["rim", "mound", "serpent"]:
		var box: AABB = cache.things[key][0].get_aabb() if cache.things.has(key) else AABB()
		check(minf(box.size.x, box.size.z) > 0.0, "a body and no picture: " + key)
	var ring := fx.project(2, "warning", center, 6.5, 2)
	check(ring.material_override.get_shader_parameter("heights") == map, "height texture")
	check(is_equal_approx(ring.mesh.get_aabb().size.x * ring.scale.x, 13.0), "disk diameter")
	for i in 2:
		fx.solid(3, "beam-%d" % (i + 1), center, Vector3(1, 4, 1), 1)
	check(fx.active.size() == 3 and fx.active[1].node.mesh == fx.active[2].node.mesh, "tubes of the beam share a mesh")
	fx.cancel(3)
	check(fx.active.size() == 1 and fx.idle.size() == 2, "independent cancellation")
	var last: MeshInstance3D = fx.idle.back()
	var reused := fx.solid(4, "dust", center, Vector3.ONE, 0.5)
	check(reused == last and reused.get_instance_shader_parameter("opacity") == 1.0, "used again, and young again")
	fx._process(0.25)
	check(is_equal_approx(reused.get_instance_shader_parameter("opacity"), 0.5), "it grows old")
	fx._process(3)
	check(fx.active.is_empty(), "expiry")
	for i in 20:
		for j in 32:
			fx.solid(i, "grains", center, Vector3.ONE, 1)
		fx.cancel(i)
	check(fx.idle.size() == 32, "bounded reuse")
	for i in Effects.LIMIT + 4:
		fx.solid(21, "dust", center, Vector3.ONE, 1)
	fx.cancel(21)
	check(fx.idle.size() == Effects.LIMIT, "limit idle particles after burst")
	for key: String in cache.things:
		var one := fx.solid(22, key, center, Vector3.ONE, 1)
		check(one != null and one.mesh == cache.things[key][0], "shared body " + key)
	for key: String in Assets.LANDS:
		var first := fx.project(22, key, center, 2, 1)
		var second := fx.project(22, key, center, 3, 1)
		check(
			first != null and first.material_override == second.material_override and first.mesh == second.mesh, "cached projection " + key
		)
	fx.clear()
	await process_frame
	check(fx.get_child_count() == 0, "cleanup")
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and failures == 0:
		await pictures(args[0])
	var reference: WeakRef = weakref(cache)
	cache = null
	fx.queue_free()
	await process_frame
	check(reference.get_ref() == null, "world cache released")
	print("Skill effects: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func pictures(dir: String) -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0, 8, 13)
	camera.look_at(Vector3(0, 1, 0))
	camera.fov = 42
	var sky := Environment.new()
	camera.environment = sky
	sky.background_mode = Environment.BG_COLOR
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var floor_node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(100, 100)
	floor_node.mesh = plane
	floor_node.rotation.z = atan(slope)
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color("c89258")
	floor_node.material_override = sand
	root.add_child(floor_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	fx.project(1, "warning", Vector3.ZERO, 2.4, 120)
	fx.project(1, "target", Vector3(5, 0, 0), 1.7, 120)
	fx.project(1, "quicksand", Vector3(-5, 0, 0), 2, 120)
	fx.project(1, "cracks", Vector3(0, 0, 3.8), 1.6, 120)
	fx.model(1, "boulder", Vector3(0, 1.8, 0), 120)
	fx.model(1, "sand-spikes", Vector3(-3.4, -0.8, -3), 120)
	for i in 3:
		fx.solid(1, "funnel-%d" % (i + 1), Vector3(-5, -1.2, 0), Vector3(1.6, 5, 1.6), 120, Vector3.ZERO, false)
		fx.solid(1, "beam-%d" % (i + 1), Vector3(5, 1.2, 0), Vector3(0.4 + 0.4 * i, 7, 0.4 + 0.4 * i), 120, Vector3.ZERO, false)
	fx.solid(1, "dust", Vector3(-5, -0.7, 0), Vector3(4, 2, 4), 120)
	fx.solid(1, "sun", Vector3(5, 7, 0), Vector3.ONE * 2.0, 120)
	fx.solid(1, "crystal", Vector3(0, 0.8, 3.0), Vector3.ONE, 120)
	for level: String in Quality.LEVELS:
		var q: Dictionary = Quality.LEVELS[level]
		root.msaa_3d = Viewport.MSAA_4X if q.smooth == 4 else Viewport.MSAA_2X
		root.mesh_lod_threshold = q.lod
		root.anisotropic_filtering_level = int(q.sharp) as Viewport.AnisotropicFiltering
		for mode in ["day", "night", "fog"]:
			sky.background_color = Color("192342") if mode == "night" else Color("bddcea")
			sky.ambient_light_color = sky.background_color
			sky.ambient_light_energy = 0.5
			sky.fog_enabled = mode == "fog"
			sky.fog_density = 0.075
			sun.light_energy = 0.08 if mode == "night" else 1.0
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var name: String = level + "-" + mode
			check(image.save_png(dir.path_join(name + ".png")) == OK, name)
			for x in [-2.34, 2.34]:
				var pixel := Vector2i(camera.unproject_position(Vector3(x, slope * x + 0.045, 0)))
				var color := image.get_pixelv(pixel)
				check(color.r > 0.6 and color.r > color.g * 1.6, name + " projected rim " + str(x))
