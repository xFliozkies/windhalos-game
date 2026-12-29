extends Node
# The things of Remembrance: 76 models with their moving parts (21 of them made by tools/expedition.py), and the surfaces they share. Everything is read beside the game.
#     var kit := Kit.new()    # once; add it to the scene
#     kit.begin()    # then wait for "loaded"
#     add_child(kit.make("Sun_Door"))    # its parts are its children: get_node("Swing").rotation.y = ...
#     kit.make("Mural_Spring", "hall")    # in the light of a room below (hall, vestibule, echo, trial): kit.light("hall", {"lamps": ..., "shafts": ...})
#     kit.make("Memory_Hoop", "memory")    # pale and translucent
# The files hold only shape and color of a material by its name; the pictures stand here once. Nothing of this comes through the import of the editor.
signal loaded
const Threads := preload("threads.gd")
# Loaded with this script and never on a thread: there the engine goes on only with the next picture, and that does not come while the game closes
const SHADERS := [preload("res://shaders/kit.gdshader"), preload("res://shaders/kit_glass.gdshader")]
const MORE := [  # of the rest of the quest: only kept, so that nobody has to wait when they are first asked for
	preload("res://shaders/remembrance_vision.gdshader"),
	preload("res://shaders/remembrance_beam.gdshader"),
	preload("res://shaders/remembrance_gust.gdshader"),
	preload("res://shaders/remembrance_guide.gdshader"),
	preload("res://shaders/remembrance_water.gdshader"),
	preload("res://shaders/remembrance_sand.gdshader"),
	preload("res://shaders/remembrance_mirage.gdshader"),
	preload("res://shaders/remembrance_kingdom.gdshader"),
	preload("res://shaders/remembrance_door.gdshader")
]
const ON_CARD := "rendering/textures/vram_compression/compress_with_gpu"
const DIR := "res://assets/remembrance/"
const LOOKS := ["desert", "hall", "vestibule", "echo", "trial", "memory"]  # each room below has its own lamps, so that no light ever jumps when one goes on
const SURFACES := [
	"Bronze", "Cedar", "Flagstone", "Indigo", "Lapis", "Leather", "Limestone", "Linen", "Papyrus", "Plaster", "Terracotta", "Turquoise"
]
const SAME := {  # another tint of that surface
	"Blue": "Turquoise",
	"Crimson": "Linen",
	"Ink": "Leather",
	"Night": "Linen",
	"Oiled": "Cedar",
	"Oxide": "Bronze",
	"Sandstone": "Limestone",
	"Walnut": "Cedar"
}
const PAINTED := {
	"Fresco": "Fresco_Source.webp", "Village": "Expedition_Village_BaseColor.webp", "Shard": "Expedition_Shard_BaseColor.webp"  # surface -> its picture alone, without relief: paintings
}
const PICTURES := {"base": "BaseColor", "relief": "NormalGL", "orm": "ORM"}
const GLOWS := {"Gold": 1.0, "Light": 1.0, "Quartz": 1.0, "Mirror": 1.0, "Blue": 0.35}  # who takes the light of "woken"; the rest a little
const CUPS := {"Blue": 0.0, "Turquoise": 0.9, "Limestone": 0.0, "Sandstone": 0.0}  # in the desert only signs, rims and the middle of a cup wake; glaze and stone keep their color
# What one bumps into. A part that is not named has nothing: small things, cloth, what the player turns
const ROUND := [
	"Sanctuary_Column",
	"Clay_Cistern",
	"Teal_Amphora",
	"Woven_Basket",
	"Round_Stool",
	"Courtyard_Table",
	"Sun_Dial",
	"Shard_Platform",
	"Solar_Seal",
	"Plate_Moon",
	"Plate_Star",
	"Plate_Sun",
	"Plate_Water",
	"Solar_Receiver",
	"Pilgrim_Sundial"
]
const WHOLE := [
	"Archivist_Desk",
	"Spindle_Chair",
	"Village_Bench",
	"Archive_Shelves",
	"Caravan_Chest",
	"Daybed",
	"Merchant_Counter",
	"Floor_Cushion",
	"Supply_Crate",
	"Plaster_Wall_2m",
	"Flagstone_2m",
	"Mosaic_2m",
	"Lattice_Window",
	"Wind_Marker",
	"Celestial_Rings",
	"Obelisk_Moon",
	"Obelisk_Star",
	"Obelisk_Sun",
	"Mural_Spring",
	"Mural_Kingdom",
	"Mural_Fracture",
	"Mural_Burial",
	"Book_Pedestal",
	"Assembly_Pedestal",
	"Solar_Mirror",
	"Sanctuary_Door",
	"Door_Tiles_Village",
	"Door_Tiles_Shard",
	"Church_Mural_Village",
	"Church_Mural_Shard"
]
const BOXES := {  # corner and size, metres
	"Sun_Door":
	[
		AABB(Vector3(-1.0, 0, -0.12), Vector3(0.38, 3, 0.3)),
		AABB(Vector3(0.62, 0, -0.12), Vector3(0.38, 3, 0.3)),
		AABB(Vector3(-0.62, 2.25, -0.12), Vector3(1.24, 0.75, 0.3))
	],
	"Vaulted_Arch":
	[
		AABB(Vector3(-2.0, 0, -0.4), Vector3(0.55, 0.66, 0.8)),
		AABB(Vector3(1.45, 0, -0.4), Vector3(0.55, 0.66, 0.8)),
		AABB(Vector3(-1.8, 0.66, -0.4), Vector3(0.6, 0.44, 0.8)),
		AABB(Vector3(1.2, 0.66, -0.4), Vector3(0.6, 0.44, 0.8)),
		AABB(Vector3(-1.55, 1.1, -0.4), Vector3(0.7, 0.4, 0.8)),
		AABB(Vector3(0.85, 1.1, -0.4), Vector3(0.7, 0.4, 0.8)),
		AABB(Vector3(-1.1, 1.5, -0.4), Vector3(2.2, 0.48, 0.8))
	],
	"Ruined_Arch":
	[
		AABB(Vector3(-1.9, 0, -0.44), Vector3(0.76, 2.9, 0.88)),
		AABB(Vector3(1.14, 0, -0.44), Vector3(0.76, 2.9, 0.88)),
		AABB(Vector3(-1.5, 2.9, -0.44), Vector3(0.7, 0.7, 0.88)),
		AABB(Vector3(0.8, 2.9, -0.44), Vector3(0.7, 0.7, 0.88)),
		AABB(Vector3(-1.0, 3.5, -0.44), Vector3(2.0, 0.6, 0.88))
	],
	"Cairn": [AABB(Vector3(-0.5, 0, -0.45), Vector3(1.0, 1.35, 0.9))],
	"Trail_Banner": [AABB(Vector3(-0.08, 0, -0.08), Vector3(0.16, 3.2, 0.16))],
	"Shade_Canopy": [AABB(Vector3(-1.1, 0, 0.55), Vector3(0.12, 1.8, 0.12)), AABB(Vector3(0.98, 0, 0.55), Vector3(0.12, 1.8, 0.12))],
	"Chimes": [AABB(Vector3(-1.1, 0, -0.06), Vector3(0.12, 1.68, 0.12)), AABB(Vector3(0.98, 0, -0.06), Vector3(0.12, 1.68, 0.12))]
}
var done := false
var held := 0  # the longest time the main thread was needed at once, microseconds
var things := {}  # name -> list of parts: name, place, mesh. The mesh knows what its surfaces are made of
var mats := {}  # look -> name of the surface -> ShaderMaterial
var _pictures := {}
var _nothing: ShaderMaterial  # no point of it can be seen, see without()
var _plain := {}  # name of a surface -> tint, rough, metal, own light, as the kit has them
var _jobs: Array[Callable] = []
var _left := []  # surfaces still to be made: [look, name]
var _group := -1
var _on_card := true  # the setting as we found it
var _lock := Mutex.new()


func begin() -> void:
	if _group >= 0 or done:
		return
	var t := Time.get_ticks_usec()
	# the engine would pack pictures on the graphics card, and hold up one frame for 80 ms to get ready. The processor needs 15 ms for each, on a thread
	_on_card = ProjectSettings.get_setting(ON_CARD, true)
	ProjectSettings.set_setting(ON_CARD, false)
	_jobs.append(_shade)
	for s: String in SURFACES:
		for k: String in PICTURES:
			_jobs.append(_picture.bind(s + k, "%s_%s.webp" % [s, PICTURES[k]], k == "relief"))
	for s: String in PAINTED:
		_jobs.append(_picture.bind(s + "base", PAINTED[s], false))
	for f: String in DirAccess.get_files_at(DIR):
		if f.ends_with(".gltf"):
			_jobs.append(_model.bind(f.get_basename()))
	_group = Threads.begin(_jobs)
	held = Time.get_ticks_usec() - t


func _process(_dt: float) -> void:
	if _group >= 0 and not WorkerThreadPool.is_group_task_completed(_group) or _group < 0 and _jobs.is_empty():
		return
	var t := Time.get_ticks_usec()
	if _group >= 0:
		_finish()
		for look: String in LOOKS:
			mats[look] = {}
			for n: String in _plain:
				_left.append([look, n])
	else:  # for about a millisecond in each frame
		while not _left.is_empty() and Time.get_ticks_usec() - t < 1000:
			var one: Array = _left.pop_back()
			mats[one[0]][one[1]] = _surface(one[1], one[0])
		if _left.is_empty():
			_jobs.clear()
			set_process(false)
			done = true
			loaded.emit()
	held = maxi(held, Time.get_ticks_usec() - t)


func _exit_tree() -> void:
	Threads.over = true
	if _group >= 0:
		_finish()


func _finish() -> void:
	Threads.finish_group(_group)
	_group = -1
	ProjectSettings.set_setting(ON_CARD, _on_card)


func _shade() -> void:  # on a thread. The engine reads a shader only when somebody asks it something
	for s: Shader in SHADERS + MORE:
		s.get_shader_uniform_list()
	_nothing = ShaderMaterial.new()
	_nothing.shader = Shader.new()
	_nothing.shader.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled;\nvoid vertex() {\n\tVERTEX = vec3(0.0);\n}\n"
	_nothing.shader.get_shader_uniform_list()


# On a thread: packed for the graphics card, a quarter or less of the memory. Color and the three numbers 0.7 MB, relief 1.4 MB
func _picture(key: String, file: String, is_relief: bool) -> void:
	var i := Image.load_from_file(ProjectSettings.globalize_path(DIR + "textures/" + file))
	if i == null:
		push_error("picture missing: " + file)
		return
	i.generate_mipmaps()
	i.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_NORMAL if is_relief else Image.COMPRESS_SOURCE_GENERIC)
	var t := ImageTexture.create_from_image(i)
	_lock.lock()
	_pictures[key] = t
	_lock.unlock()


func _model(n: String) -> void:  # on a thread
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(DIR + n + ".gltf", state) != OK:
		push_error("model cannot be read: " + n)
		return
	var parts := []
	var plain := {}
	for part: GLTFNode in state.get_nodes():
		if part.mesh < 0:
			continue
		var from: ImporterMesh = state.get_meshes()[part.mesh].mesh
		var made := PackedStringArray()
		for s in from.get_surface_count():
			var o: StandardMaterial3D = from.get_surface_material(s)
			made.append(o.resource_name)
			plain[o.resource_name] = {
				"tint": o.albedo_color,
				"rough": o.roughness,
				"metal": o.metallic,
				"shines": o.emission.srgb_to_linear() if o.emission_enabled else Color.BLACK
			}
			from.set_surface_material(s, null)
		from.generate_lods(40, 60, [])
		var mesh := from.get_mesh()
		mesh.set_meta("made", made)
		parts.append({"name": part.original_name, "at": part.xform, "mesh": mesh})
	_lock.lock()
	things[n] = parts
	_plain.merge(plain)
	_lock.unlock()


func _surface(n: String, look: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.resource_name = n
	m.shader = SHADERS[1 if look == "memory" else 0]
	for k: String in PICTURES:
		var t: Texture2D = _pictures.get(SAME.get(n, n) + k)
		if t:
			m.set_shader_parameter(k, t)
	var p: Dictionary = _plain[n]
	m.set_shader_parameter("tint", p.tint.darkened(0.6) if n == "Light" else p.tint)  # it shines by itself; lit as well it would turn white
	m.set_shader_parameter("rough", p.rough)
	m.set_shader_parameter("metal", p.metal)
	m.set_shader_parameter("shines", Vector3.ZERO if n == "Quartz" else Vector3(p.shines.r, p.shines.g, p.shines.b))
	m.set_shader_parameter("takes", CUPS[n] if look == "desert" and n in CUPS else GLOWS.get(n, 0.05))
	m.set_shader_parameter("crystal", 1.0 if n == "Quartz" else 0.0)
	m.set_shader_parameter("hall", 0.0 if look in ["desert", "memory"] else 1.0)
	if look == "memory":  # first the depth alone, then the picture: so only its nearest surface shows, not the inside
		m.next_pass = m.duplicate()
		m.next_pass.set_shader_parameter("only_depth", 1.0)
		m.render_priority = 1
	return m


func painting(n: String) -> Texture2D:  # "Village" or "Shard", for whoever draws it flat: the board, the journal
	return _pictures.get(n + "base")


func make(n: String, look := "desert") -> Node3D:  # null: there is no such thing
	if not things.has(n):
		return null
	var out := Node3D.new()
	out.name = n
	for part: Dictionary in things[n]:
		var e := MeshInstance3D.new()
		e.name = part.name
		e.transform = part.at
		e.mesh = part.mesh
		out.add_child(e)
	wear(out, look)
	return out


func wear(model: Node3D, look: String) -> void:  # changes the look of something that stands there already
	for e: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not e.mesh.has_meta("made"):
			continue
		var made: PackedStringArray = e.mesh.get_meta("made")
		for s in made.size():
			e.set_surface_override_material(s, mats[look][made[s]])
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if look == "desert" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func meshes(model: Node3D) -> Array:  # of a thing, or of one part by itself
	var all: Array = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		all.append(model)
	return all


func without(model: Node3D, surface: String, gone: bool, look := "desert") -> void:  # takes one surface away, like the ink of a writing that is not yet to be read
	for e: MeshInstance3D in meshes(model):
		var at: int = e.mesh.get_meta("made", PackedStringArray()).find(surface)
		if at >= 0:
			e.set_surface_override_material(at, _nothing if gone else mats[look][surface])


# One thing alone. "woken": Color, its alpha is how strong; gold takes most of it. "open": how much sky reaches it, about 0.3 in a house. "seen": a memory, 0 is gone
func tell(model: Node3D, what: StringName, value: Variant) -> void:
	for e: MeshInstance3D in meshes(model):
		e.set_instance_shader_parameter(what, value)


# Everything of one look: "lamps" (12 Vector4: place, w a number of its own above 0; the desert has those of its villages, dune.gd),
# and for the rooms below "shafts" (4: a point on the middle line, radius), "shaft_from", "shaft_color", "shaft_strong", "hall_up", "hall_down", "hall_air", "candle",
# "hall_box" (its walls: x, z to x, z) and "hall_high": where walls, floor and roof meet it is darker
func light(look: String, values: Dictionary) -> void:
	for m: ShaderMaterial in mats[look].values():
		for k: String in values:
			m.set_shader_parameter(k, values[k])


# part -> list of [Shape3D, Transform3D], from the middle of that part. Hang them on the part that moves
func solid(n: String) -> Dictionary:
	var out := {}
	for part: Dictionary in things.get(n, []):
		var around: AABB = part.mesh.get_aabb()
		if part.name == "Body" and n in BOXES:
			out.Body = BOXES[n].map(_box)
		elif part.name == "Body" and n in ROUND:
			var c := CylinderShape3D.new()
			c.radius = maxf(around.size.x, around.size.z) / 2.0
			c.height = around.size.y
			out.Body = [[c, Transform3D(Basis(), around.get_center())]]
		elif part.name in ["Swing", "Lid", "LeafL", "LeafR"] or part.name == "Body" and n in WHOLE:
			out[part.name] = [_box(around)]
	return out


func _box(a: AABB) -> Array:
	var b := BoxShape3D.new()
	b.size = a.size
	return [b, Transform3D(Basis(), a.get_center())]
