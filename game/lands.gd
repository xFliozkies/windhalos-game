extends RefCounted
# The lands of this world. One of them is loaded at a time; the player chooses it in the main menu, and a guest comes to the land of the host by itself.
# What belongs to one land lies in data/NAME/ (play.py builds it from land/ and land/red/), what all share in data/.
# A new land: its scripts and its name in play.py (LANDS), and a line here.
const ALL := {
	"highland": {"title": "Highland", "look": "res://look.json", "day": "res://day.json", "ground": "ground"},
	"red": {"title": "Red land", "look": "res://look_red.json", "day": "res://day_red.json", "ground": "ground_red"},
}
const KEEP := "user://settings.json"
static var now := ""
static var then := {}  # what to do as soon as the next land stands: {to, port, name}: join this host


static func begin(args: Dictionary, testing: bool) -> void:  # only once, when the program starts
	if now != "":
		return
	now = "red" if args.has("rite") or args.get("at", "") == "shard" else "highland"
	if args.has("land"):
		now = args.land
	elif not testing and now == "highland" and FileAccess.file_exists(KEEP):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(KEEP))
		if d is Dictionary:
			now = str(d.get("land", now))
	if not ALL.has(now):
		now = "highland"


static func file(name: String) -> String:
	return "res://data/%s/%s" % [now, name]


static func about(what: String) -> String:
	return ALL[now][what]


# Two lands at once would not fit into the memory of a small graphics card: the old one goes first, then the new one is read.
static func go(tree: SceneTree, name: String, next := {}) -> void:
	now = name
	then = next
	var old := tree.current_scene
	var between := CanvasLayer.new()  # so that no picture without anything is seen
	between.layer = 100
	var sheet := ColorRect.new()
	sheet.color = Color("#91b7da")
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	between.add_child(sheet)
	tree.root.add_child(between)
	tree.current_scene = null
	old.queue_free()
	for i in 3:
		await tree.process_frame
	tree.change_scene_to_file("res://main.tscn")
	for i in 3:
		await tree.process_frame
	between.queue_free()
