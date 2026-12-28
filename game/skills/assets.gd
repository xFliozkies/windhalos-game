extends RefCounted
# Read on one worker. Only publish the cache after joining the task.
const DIR := "res://assets/skills/desert-sorcerer/"
const EARTH := preload("earth.gdshader")
const LIGHT := preload("light.gdshader")
const RING := preload("ring.gdshader")
const STONE := preload("sandstone.gdshader")
const GLOW := ["flare", "embers", "beam", "rune", "solar-circle", "shockwave"]
const RINGS := ["warning", "target"]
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
var surfaces := {}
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
		if path.ends_with(".glb"):
			_model(key, DIR + path)
		else:
			var image := Image.load_from_file(ProjectSettings.globalize_path(DIR + path))
			if image == null or image.is_empty():
				missing.append(key)
				continue
			image.generate_mipmaps()
			if path.begins_with("icons/"):
				icons[int(key)] = ImageTexture.create_from_image(image)
				continue
			surfaces[key] = _material(key, ImageTexture.create_from_image(image))
	for key: String in SOUNDS:
		var path: String = "res://sound/%s.wav" % SOUNDS[key]
		if FileAccess.file_exists(path):
			sounds[key] = AudioStreamWAV.load_from_file(path)
	for key: String in RINGS:
		if not surfaces.has(key):
			surfaces[key] = _material(key, null)


func _material(key: String, picture: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LIGHT if key in GLOW else EARTH
	if key in RINGS:
		m.shader = RING
		m.render_priority = 120
		m.set_shader_parameter("hostile", key == "warning")
		m.set_shader_parameter("decorated", picture != null)
	if picture:
		m.set_shader_parameter("picture", picture)
	return m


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
