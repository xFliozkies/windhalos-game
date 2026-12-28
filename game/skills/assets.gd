extends RefCounted
# Read on one worker. Only publish the cache after joining the task.
const DIR := "res://assets/skills/desert-sorcerer/"
const Solids := preload("solids.gd")
const RING := preload("ring.gdshader")
const STONE := preload("sandstone.gdshader")
const RINGS := ["warning", "target"]
const DECALS := ["cracks", "warning", "target"]  # the only pictures of the pack that still lie somewhere: on the land. Everything else has a body now (solids.gd)
const LANDS := ["warning", "target", "cracks", "crater", "quicksand", "hot", "steps", "desert", "wave", "wall0", "wall1"]
# The pack has no sounds. These are of the game itself and stand in for them, until the desert has its own
const SOUNDS := {
	"wind": "words/rag_gust_2",
	"rush": "words/rag_gust_4",
	"lifts": "words/rift_slab_1",
	"cracks": "words/rift_slab_3",
	"runs": "words/rift_runs",
	"sinks": "words/rift_sinks_1",
	"strikes": "words/taki_breaks_2",
	"stone": "words/ward_strikes_1",
	"breaks": "words/ward_crushed",
	"flies": "craft/swish_2",
	"burns": "words/gar_lashed",
	"rumbles": "words/rag_growl_2",
	"roars": "words/rag_growl_4",
	"sun": "ritual/rise",
	"hums": "ritual/surge_2",
	"changes": "words/ward_opens",
	"ready": "ritual/answer_3"
}
var entries := {}
var models := {}
var things := {}  # name: [mesh, material], what flies or stands
var surfaces := {}  # the same for what follows the land
var icons := {}  # number of the skill: its picture
var stones := {}
var sounds := {}
var missing: Array[String] = []
var task := -1
var loaded := false


func begin() -> void:
	if task == -1 and not loaded:
		task = WorkerThreadPool.add_task(_read)


func poll() -> bool:
	if task != -1 and WorkerThreadPool.is_task_completed(task):
		finish()
	return loaded


func finish() -> void:
	if task != -1:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
		loaded = true


func _read() -> void:
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "manifest.json"))
	if manifest is Dictionary:
		entries = manifest
	else:
		missing.append("manifest.json")
	for key: String in entries:
		var path: String = entries[key]
		if path.begins_with("references/") or key == "Active-Atlas":
			continue
		if not FileAccess.file_exists(DIR + path):
			missing.append(key)
			continue
		if not (path.ends_with(".glb") or path.begins_with("icons/") or key in DECALS):  # a picture nothing shows any more: not read, it would only cost time and memory
			continue
		if path.ends_with(".glb"):
			_model(key, DIR + path)
		else:
			var image := Image.load_from_file(ProjectSettings.globalize_path(DIR + path))
			if image == null or image.is_empty():
				missing.append(key)
				continue
			if path.begins_with("icons/"):
				image.generate_mipmaps()
				icons[int(key)] = ImageTexture.create_from_image(image)
			elif key in DECALS:
				image.generate_mipmaps()
				surfaces[key] = _lies(key, ImageTexture.create_from_image(image))
	for key: String in SOUNDS:
		var path: String = "res://sound/%s.wav" % SOUNDS[key]
		if FileAccess.file_exists(path):
			sounds[key] = AudioStreamWAV.load_from_file(path)
	for key: String in LANDS:
		if not surfaces.has(key):
			surfaces[key] = _lies(key, null)
	things = Solids.make()
	if models.has("leviathan-breach"):
		_serpent()
	var rim := ShaderMaterial.new()
	rim.shader = STONE
	rim.set_shader_parameter("tint", Color(0.46, 0.27, 0.12))
	things.rim = [Solids.rim(), rim]
	things.mound = [things.dust[0], rim]  # sand that something below pushes up


func _serpent() -> void:  # its stiff model, laid along the way of its leap by a shader of its own
	var node: Node = models["leviathan-breach"].instantiate()
	var from: MeshInstance3D = node.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: ArrayMesh = from.mesh  # the same one: nothing else shows this model
	for i in mesh.get_surface_count():
		var m: ShaderMaterial = mesh.surface_get_material(i).duplicate()
		m.shader = Solids.Look.serpent
		mesh.surface_set_material(i, m)
	things.serpent = [mesh, null]
	node.free()


func _lies(key: String, picture: Texture2D) -> Array:
	var out := Solids.on_land(key, RING if key in RINGS else null)
	if picture:
		out[1].set_shader_parameter("picture", picture)
	elif key in RINGS:
		out[1].set_shader_parameter("decorated", false)
	return out


func _stone(node: Node) -> void:  # the flat colors of the pack become stone
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var old := m.mesh.surface_get_material(i) as BaseMaterial3D
			if old == null:
				continue
			var name := old.albedo_color.to_html() + str(old.emission_enabled)
			if not stones.has(name):
				var s := ShaderMaterial.new()
				s.shader = STONE
				s.set_shader_parameter("tint", old.albedo_color)
				if old.emission_enabled:
					var e := old.emission.srgb_to_linear()
					s.set_shader_parameter("glows", Vector3(e.r, e.g, e.b) * 1.2)
				stones[name] = s
			m.mesh.surface_set_material(i, stones[name])


func _model(key: String, path: String) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		missing.append(key)
		return
	var node := document.generate_scene(state)
	if not node:
		missing.append(key)
		return
	_stone(node)
	var scene := PackedScene.new()
	if scene.pack(node) == OK:
		models[key] = scene
	else:
		missing.append(key)
	node.free()


func make(key: String) -> Node3D:
	if not loaded or not models.has(key):
		return null
	return models[key].instantiate()
