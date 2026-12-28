extends SceneTree
# Pictures of the things of Remembrance on a plain ground, without the land, in the light the game has (day.gd). Look at them after every change of a surface.
#     GODOT --path game --script res://remembrance/kit_view.gd -- --out DIR [--only sun,shade,hall,close,looks,pack]
# sun, shade, hall: all things on one sheet each. close: single things from 1 to 5 m. looks: memory, glow, night. pack: what tools/expedition.py has made, each on a sheet of its own from 1, 2 and 5 m, in sun and shade, front and back. It also says how long reading holds up the game.
const Kit := preload("kit.gd")
const Day := preload("../day.gd")
const CELL := Vector2i(300, 260)
const WIDE := 8
# name of the picture: thing, from which side (degrees), how high, metres away, height one looks at, light; the look, if it is another
const CLOSE := {
	"tablet_1m": ["Coordinate_Tablet", 12, 14, 1.0, 0.26, "sun"],
	"tablet_shade": ["Coordinate_Tablet", 12, 14, 1.0, 0.26, "shade"],
	"tablet_hall": ["Coordinate_Tablet", 12, 14, 1.0, 0.26, "hall"],
	"time_1m": ["Time_Tablet", 0, 12, 1.0, 0.22, "sun"],
	"door_5m": ["Sun_Door", 20, 6, 5.0, 1.4, "sun"],
	"door_hall": ["Sun_Door", 20, 6, 5.0, 1.4, "hall"],
	"door_back": ["Sun_Door", 200, 6, 5.0, 1.4, "sun"],
	"obelisk_5m": ["Obelisk_Moon", 25, 6, 5.0, 1.6, "sun"],
	"obelisk_back": ["Obelisk_Moon", 205, 6, 5.0, 1.6, "sun"],
	"dial_2m": ["Sun_Dial", 20, 40, 2.0, 0.8, "sun"],
	"dial_hall": ["Sun_Dial", 20, 40, 2.0, 0.8, "hall"],
	"bell_1m": ["Hanging_Bell", 20, 8, 1.0, 0.16, "sun"],
	"bell_hall": ["Hanging_Bell", 20, 8, 1.0, 0.16, "hall"],
	"wall_2m": ["Plaster_Wall_2m", 15, 0, 2.0, 0.8, "sun"],
	"floor_1m": ["Flagstone_2m", 20, 40, 1.3, 0.0, "sun"],
	"map_1m": ["Village_Map", 0, 55, 0.8, 0.0, "sun"],
	"mural_2m": ["Mural_Kingdom", 10, 4, 2.4, 0.95, "sun"],
	"mural_hall": ["Mural_Kingdom", 10, 4, 2.4, 0.95, "hall"],
	"shard_1m": ["Remembrance_Shard", 25, 6, 1.1, 0.28, "hall"],
	"shard_day": ["Remembrance_Shard", 25, 6, 1.1, 0.28, "sun"],
	"rings_hall": ["Celestial_Rings", 15, 4, 8.0, 2.6, "hall"],
	"column_hall": ["Sanctuary_Column", 20, 6, 5.0, 2.0, "hall"],
	"candles_hall": ["Beeswax_Candles", 20, 14, 0.8, 0.13, "hall"],
	"carpet_2m": ["Indigo_Carpet", 20, 35, 2.0, 0.0, "sun"],
	"hoop_memory": ["Memory_Hoop", 20, 30, 1.2, 0.0, "sun", "memory"],
	"shard_memory": ["Remembrance_Shard", 25, 6, 1.1, 0.28, "hall", "memory"],
	"chair_memory": ["Spindle_Chair", 25, 10, 2.0, 0.5, "sun", "memory"],
}

const PACK := [
	"Ancient_Book_Open",
	"Ancient_Book_Closed",
	"Readers_Gloves",
	"Book_Pedestal",
	"Fragment_Left",
	"Fragment_Center",
	"Fragment_Right",
	"Assembly_Pedestal",
	"Shadow_Guide",
	"Solar_Mirror",
	"Solar_Receiver",
	"Pilgrim_Sundial",
	"Sanctuary_Door",
	"Door_Tiles_Village",
	"Door_Tiles_Shard",
	"Church_Mural_Village",
	"Church_Mural_Shard",
	"Cairn",
	"Ruined_Arch",
	"Trail_Banner",
	"Travellers_Compass",
	"Coordinate_Tablet"
]


class Place:  # what day.gd asks of main.gd
	extends Node3D
	var args := {}
	var place := {"sun": [0.0, 0.5, 0.8660254]}
	var look: Dictionary
	var look_red: Dictionary
	var look_dune: Dictionary
	var share := 0.0
	var sand := 1.0
	var mats := {"sky": ShaderMaterial.new()}
	var sun := DirectionalLight3D.new()
	var meadow: Node

	func read(path: String) -> Dictionary:
		return JSON.parse_string(FileAccess.get_file_as_string(path))


var main := Place.new()
var day: Day
var kit := Kit.new()
var view := SubViewport.new()
var cam := Camera3D.new()
var ground := MeshInstance3D.new()
var roof := MeshInstance3D.new()  # throws the shade
var out := "."


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var only := "sun,shade,hall,close,looks"
	for i in a.size() - 1:
		if a[i] == "--out":
			out = a[i + 1]
		elif a[i] == "--only":
			only = a[i + 1]
	DirAccess.make_dir_recursive_absolute(out)
	root.unfocusable = true
	root.mouse_passthrough = true
	root.disable_3d = true
	physics_interpolation = false  # or the camera is still on its way in the picture
	shared()
	stage()
	await reading()
	ground.material_override = plain(Color(0.76, 0.62, 0.47))
	for n: String in ["sun", "shade", "hall"]:
		if n in only.split(","):
			await sheet(n)
	if "close" in only.split(","):
		await close()
	if "looks" in only.split(","):
		await looks()
	if "pack" in only.split(","):
		await pack()
	kit.queue_free()
	await process_frame
	quit()


func shared() -> void:  # what main.gd gives to all shaders. The maps of a land without hills: the sun reaches everything
	var add := RenderingServer.global_shader_parameter_add
	var flat := func(c: Color) -> ImageTexture:
		var i := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
		i.fill(c)
		return ImageTexture.create_from_image(i)
	for n: String in [
		"fine_grows",
		"far_grows",
		"fine_light",
		"far_light",
		"fine_more",
		"realm",
		"fine_height",
		"plant_glow",
		"fine_sun",
		"far_sun",
		"isle_grows",
		"isle_light",
		"isle_more",
		"isle_height",
		"isle_sun"
	]:
		add.call(n, RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, flat.call(Color(0, 0, 0, 0)))
	var rng := FastNoiseLite.new()
	rng.frequency = 0.02
	var clouds := rng.get_seamless_image(256, 256)
	clouds.convert(Image.FORMAT_RGBA8)
	clouds.generate_mipmaps()
	add.call("noise", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, ImageTexture.create_from_image(clouds))
	for n: String in (
		(
			"air_near air_far sky_low sky_10 sky_25 sky_45 sky_top shade_color bounce_color air_set sun_dir wind sun_arc sky_glow sky_sun sky_halo sky_stars "
			+ "day_tint storm dust_set dust_color shard_light flash_at flash_color flash_dir charge_at sheet_at lost_at isle_set lamps_mid dune_gate fine_map far_map"
		)
		. split(" ")
	):
		add.call(n, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	add.call("struck_at", RenderingServer.GLOBAL_VAR_TYPE_MAT4, Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO))


func stage() -> void:
	main.look = main.read("res://look.json")
	main.look_red = main.read("res://look_red.json")
	main.look_dune = main.read("res://look_dune.json")
	main.args.sun = "50"
	day = Day.new(main)
	view.size = Vector2i(1280, 800)
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(main)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_energy = 0.0
	env.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	main.add_child(env)
	main.set_meta("env", env.environment)
	main.sun.shadow_enabled = true
	main.sun.directional_shadow_max_distance = 40.0
	main.sun.shadow_blur = 1.4
	main.sun.shadow_normal_bias = 1.2
	main.add_child(main.sun)
	cam.fov = 40
	cam.near = 0.05
	main.add_child(cam)
	cam.current = true
	var p := PlaneMesh.new()
	p.size = Vector2(400, 400)
	ground.mesh = p
	ground.position.y = -0.002
	main.add_child(ground)
	var b := BoxMesh.new()
	b.size = Vector3(60, 0.2, 60)
	roof.mesh = b
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	main.add_child(roof)
	main.add_child(kit)
	day.tell(0.0)


func reading() -> void:  # how long are the frames while the kit is read?
	Engine.max_fps = 144
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 60:
		await process_frame
	var before := await frames(func(i: int) -> bool: return i < 120)
	var began := Time.get_ticks_msec()
	kit.begin()
	var during := await frames(func(_i: int) -> bool: return not kit.done)
	print("read in %d ms, own work on the main thread at most %.1f ms at once" % [Time.get_ticks_msec() - began, kit.held / 1000.0])
	print("frames before: %s; while reading: %s" % [before, during])
	print(
		(
			"%.0f MB on the graphics card in pictures and shapes"
			% (RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1e6)
		)
	)
	Engine.max_fps = 0


func frames(go_on: Callable) -> String:
	var all: Array[float] = []
	var last := Time.get_ticks_usec()
	while go_on.call(all.size()):
		await process_frame
		var now := Time.get_ticks_usec()
		all.append((now - last) / 1000.0)
		last = now
	all.sort()
	return "%d, middle %.1f ms, longest %.1f %.1f %.1f ms" % [all.size(), all[all.size() / 2], all[-1], all[-2], all[-3]]


func plain(c: Color) -> ShaderMaterial:
	var m: ShaderMaterial = kit.mats.desert.Wax.duplicate()
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("rough", 1.0)
	return m


func lit(how: String) -> String:  # sets the light and says which look belongs to it
	var hall := how == "hall"
	roof.visible = how == "shade"
	day.fixed = 215.0 if how == "night" else 50.0
	day.tell(0.0)
	main.sun.visible = not hall
	roof.position = day.way(50.0) * 14.0
	var stone := ground.material_override as ShaderMaterial
	stone.set_shader_parameter("hall", 1.0 if hall else 0.0)
	main.get_meta("env").background_color = Color(0.09, 0.075, 0.06) if hall else Color(0.16, 0.2, 0.25)
	return "hall" if hall else "desert"


func fires(at: Vector3, size: float) -> void:  # two candles and one shaft of light round a place
	var all := PackedVector4Array()
	all.resize(12)
	all[0] = Vector4(at.x - size * 0.9 - 0.3, at.y + size * 0.5 + 0.3, at.z + size * 0.8 + 0.5, 0.3)
	all[1] = Vector4(at.x + size * 1.1 + 0.3, at.y + size * 0.2 + 0.2, at.z + size * 0.5 + 0.5, 0.7)
	var beams := PackedVector4Array()
	beams.resize(4)
	beams[0] = Vector4(at.x + size * 0.35, at.y, at.z, 0.15 + size * 0.45)
	kit.light("hall", {"lamps": all, "shafts": beams})
	for m: ShaderMaterial in [ground.material_override]:
		m.set_shader_parameter("lamps", all)
		m.set_shader_parameter("shafts", beams)


func shoot(side: float, high: float, far: float, at: Vector3) -> Image:
	var b := Basis(Vector3.UP, deg_to_rad(side)) * Basis(Vector3.RIGHT, deg_to_rad(-high))
	cam.transform = Transform3D(b, at + b.z * far)
	for i in 3:
		await RenderingServer.frame_post_draw
	return view.get_texture().get_image()


func sheet(how: String) -> void:
	var names := kit.things.keys()
	names.sort()
	view.size = CELL
	var all := Image.create_empty(CELL.x * WIDE, CELL.y * ceili(names.size() / float(WIDE)), false, Image.FORMAT_RGBA8)
	var look := lit(how)
	for i in names.size():
		var m := kit.make(names[i], look)
		main.add_child(m)
		var box := AABB(m.get_child(0).position, Vector3.ZERO)
		for e: MeshInstance3D in m.get_children():
			box = box.merge(e.transform * e.mesh.get_aabb())
		m.position.y = maxf(-box.position.y, 0.0)
		var flat := box.size.y < box.size.x * 0.3
		var size := box.size.length()
		fires(m.position + box.get_center(), size * 0.5)
		var p := await shoot(28, 50 if flat else 14, size * 1.75 + 0.1, m.position + box.get_center())
		p.convert(Image.FORMAT_RGBA8)
		all.blit_rect(p, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % WIDE, i / WIDE) * CELL)
		m.free()
	all.save_png(out + "/%s.png" % how)
	print("%s.png: %s" % [how, ", ".join(names)])


func close() -> void:
	view.size = Vector2i(1280, 800)
	for n: String in CLOSE:
		var q: Array = CLOSE[n]
		var look := lit(q[5])
		var m := kit.make(q[0], q[6] if q.size() > 6 else look)
		main.add_child(m)
		m.position.y = 0.1 if q[0] == "Hanging_Bell" else 0.0
		fires(Vector3(0, q[4], 0), q[3] * 0.4)
		(await shoot(q[1], q[2], q[3], Vector3(0, q[4], 0))).save_png("%s/close_%s.png" % [out, n])
		m.free()
	print("close: ", ", ".join(CLOSE.keys()))


func looks() -> void:  # the same row as a memory, awake, in a house, and at night
	view.size = Vector2i(1280, 500)
	for how: String in ["memory", "memory_hall", "glow", "house", "night"]:
		var look := lit("hall" if how in ["memory_hall", "glow"] else "night" if how == "night" else "shade" if how == "house" else "sun")
		var row: Array[Node3D] = []
		for n: String in ["Teal_Amphora", "Plate_Star", "Spindle_Chair", "Memory_Hoop", "Obelisk_Star", "Remembrance_Shard"]:
			var m := kit.make(n, "memory" if how.begins_with("memory") else look)
			main.add_child(m)
			m.position = Vector3(row.size() * 1.25 - 3.0, 0, -1.6 if n == "Obelisk_Star" else 0.0)
			if how == "glow":
				kit.tell(m, "woken", Color(1.0, 0.62, 0.22, 1.0))
			elif how == "house":
				kit.tell(m, "open", 0.3)
			row.append(m)
		fires(Vector3(0, 0.6, 0), 2.0)
		(await shoot(4, 14, 8.5, Vector3(0, 0.75, 0))).save_png("%s/look_%s.png" % [out, how])
		for m in row:
			m.free()
	print("looks: memory, memory_hall, glow, house, night")


func pack() -> void:
	var cell := Vector2i(400, 320)
	view.size = cell
	for n: String in PACK:
		var all := Image.create_empty(cell.x * 6, cell.y * 2, false, Image.FORMAT_RGBA8)
		var m := kit.make(n)
		main.add_child(m)
		var box := AABB(m.get_child(0).position, Vector3.ZERO)
		for e: MeshInstance3D in m.get_children():
			box = box.merge(e.transform * e.mesh.get_aabb())
		m.position.y = maxf(-box.position.y, 0.0)
		var middle := m.position + box.get_center()
		for i in 12:
			lit("sun" if i % 6 < 3 else "shade")
			var far: float = [1.0, 2.0, 5.0][i % 3]
			var high := 50.0 if box.size.y < box.size.x * 0.3 else 8.0
			var at := middle + Vector3(0, box.size.y * 0.2 if box.size.y > 1.2 and far < 3.0 else 0.0, 0)
			var p := await shoot(25 if i < 6 else 205, high, far + box.size.z * 0.5, at)
			p.convert(Image.FORMAT_RGBA8)
			all.blit_rect(p, Rect2i(Vector2i.ZERO, cell), Vector2i(i % 6, i / 6) * cell)
		m.free()
		all.save_png("%s/pack_%s.png" % [out, n])
	print("pack: ", ", ".join(PACK))
