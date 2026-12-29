extends "res://remembrance/quest.gd".Part
# What Remembrance has in the desert, in the order one meets it:
#   Azhara: the survey stone, the archivist's door, map, letter and tablet.
#   Veyrath: the broken arch, two children (people.gd), three pieces of a tablet in three houses, the table where they become whole.
#   The dunes: six markers. Whoever calls the wind there is led to the next one (guide.gd).
#   The oasis: what the water shows (vision.gd).
#   The canyon and the court: a carved stone at the split rock, and behind the crests in the west three mirrors that need the real sun (court.gd).
#   The door: a gatehouse with two leaves of stone (door.gd) over the head of a stair, one crest further.
# How everything stands follows from snapshot() in state.gd: follow() builds it, also after loading. Scenes and sounds only come from event().
# Only here, for each player alone: whether the door and the chest are open, which piece one has in the hand.
# THE STAIR. The land is one for everybody and has no hole. While the door is open for the own run, and only then,
#   - the sand leaves out one small rectangle (PIT; dune.gd, pit()),
#   - inside the walled box the walker does not feel the land (below(), asked by walker.gd), only what stands on the layer ROCK: walls, steps, floor,
#   - at the foot of the stair a dark door leads on: through() moves whoever walks there into the sanctuary, and back.
# It goes down less than 2.3 m, so that the safety net of walker.gd stays quiet. Everything counts from the middle of the desert.
static var at_ := seat()  # the middle of the stair. The box, its hole in the sand, the scene and the way back are all measured from here and from nowhere else
static var X := at_.x  # the middle of the box
const HALF := 1.0
static var FLOOR := at_.y - 2.17
static var TOP := at_.y + 0.11  # the uppermost step: a little over the sand
const STEPS := 18
const TREAD := 0.2
static var FOOT := at_.z - 0.35  # z where the stair begins to rise
static var MOUTH := at_.z - 0.6  # south of it the box is open to the sky, north of it lies the tunnel
static var PIT := Rect2(X - 1.12, MOUTH, 2.24, 3.9)  # x, z: no sand here
static var DOOR := at_.z - 0.95  # z of the dark door; the step into the other space happens STEP behind it
const STEP := 0.3
const INNER := 4.9  # and the same door in the sanctuary, from its middle (sanctuary.gd)
const TABLET := 0.83  # the height of the desk
const LECTERN := 1.04  # and of the pedestal the Ancient Book lies on
const LIT := 2.2  # so much more light the two paintings get than what hangs beside them
const MURAL := 2.4  # how much larger the two paintings hang in the church than in the kit
const PIECE := 0.7  # how large the broken tablet and its pedestal are: a piece fits the hands
const NEAR := 30.0  # so near one sees the scenes
const HOME := {"left": "house_b", "center": "house_c", "right": "house_d"}  # who had which piece
const DOORS := {"house_b": Vector3(-1.2, 0, 3.2), "house_c": Vector3(-2.6, 0, 4.6), "house_d": Vector3(-0.5, 0, 2.4)}  # in the frame of the house (land/dune/dune_village.py)
const SHELF := [0.56, 1.0, 1.44]  # the boards of Archive_Shelves
const SWING := 1.45  # radians, an open door
const SCENE := 7.0  # seconds
static var FILM := Transform3D(Basis(), at_ + main_desert() + Vector3(0.35, 1.72, 7.3)).looking_at(
	at_ + main_desert() + Vector3(0.0, 1.32, 3.9)
)  # from there one sees both leaves, and between them the stair
const DEEP := """shader_type spatial;  // the way on at the foot of the stair: one sees some metres of a passage, before it is dark. It is drawn on a flat piece, by asking where the eye would meet its walls
render_mode unshaded, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/place.gdshaderinc"
varying vec3 at;
varying vec3 way;
void vertex() {
	at = VERTEX;
	way = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
void fragment() {
	vec3 v = normalize(way), half_ = vec3(1.0, 1.0, 0.0), s = (sign(v) * half_ - at) / (v + vec3(1e-5));
	float t = min(s.x, s.y);
	vec3 p = at + v * t, n = s.x < s.y ? vec3(-sign(v.x), 0.0, 0.0) : vec3(0.0, -sign(v.y), 0.0);
	vec2 u = s.x < s.y ? vec2(p.z, p.y) : vec2(p.z, p.x), cell = vec2(u.x / 0.9 + 0.5 * floor(u.y / 0.5), u.y / 0.5);
	vec2 edge = abs(fract(cell) - 0.5);
	float joint = max(smoothstep(0.475, 0.495, edge.x), smoothstep(0.46, 0.485, edge.y)), own = texture(noise, floor(cell) * 0.137).r;
	vec3 c = vec3(0.40, 0.23, 0.12) * (0.75 + 0.5 * own) * (0.8 + 0.4 * texture(noise, u / 1.7).g) * (1.0 - 0.6 * joint);
	float beat = 0.92 + 0.05 * sin(wind.w * 5.3) + 0.03 * sin(wind.w * 12.1), light_ = 0.0;
	for (int i = 0; i < 2; i++) {  // the two lanterns before it, and far in the glow of the first room
		vec3 q = vec3(i == 0 ? -0.78 : 0.78, -0.63, 0.75) - p;
		light_ += (0.25 + 0.75 * max(dot(n, normalize(q)), 0.0)) / (dot(q, q) + 0.8);
	}
	float far = exp(-abs(p.z + 7.5) * 0.45) * 0.10;
	ALBEDO = c * vec3(1.0, 0.55, 0.24) * (light_ * 0.55 * exp(p.z * 0.22) + far) * beat;
}
"""
var open := false
var stair := Node3D.new()
var snap := {}
var back := {}  # the stone at the oasis: node, shapes
var run := ""  # its number
var kit: Node
var door: Node3D  # the gatehouse over the stair, with its two puzzles
var court: Node3D  # mirrors, cups and dial, and the stones of the canyon
var parts := {}  # name -> what moves: door, leaf, chest, pieces
var unlocked := false  # the archivist's door
var lid := false  # of the chest
var piece := ""  # the one in the hand, at the table
var rests := {}  # piece -> where it lies: hidden, found, placed; from the middle of the desert
var gusts := {}  # marker -> seconds since it began
var cloths := []  # what the wind moves: node, marker
var soon := -1.0  # seconds since the door may open: first one sees the picture become whole
var scene := -1.0  # seconds of the opening of the door; under 0: none
var rest := 0.0  # until children may come again
var rang := false
var candles: Array[Vector3] = []
var settled := false
const OLD := [Vector3(117.4, 147.0, 20.0), Vector3(-30.0, 186.0, 34.0)]  # x, z, how wide: where court and stair and where the oasis lay before 2026-12-28
var ways := {}  # piece -> where the children run


static func main_desert() -> Vector3:
	var o: Array = preload("state.gd").quest.spaces.desert
	return Vector3(o[0], o[1], o[2])


static func seat() -> Vector3:
	var p: Array = preload("state.gd").quest.places.solar_seal.at
	return Vector3(p[0], p[1], p[2])


func _init() -> void:
	space = 2


func _ready() -> void:
	position = main.DESERT
	door = preload("res://remembrance/door.gd").new(self)
	court = preload("res://remembrance/court.gd").new(self)
	stair.visible = false
	add_child(stair)
	add_child(door)
	add_child(court)


func plan() -> void:
	kit = quest.kit
	jobs.append(survey)
	azhara()
	veyrath()
	dunes()
	for s: float in [-1.0, 1.0]:  # light for the way down
		jobs.append(func() -> void: of_stair("Pierced_Lantern", at_ + Vector3(s * 0.78, -2.17, -0.49), 40.0 * s))
	for k in STEPS - 1:  # the last one is the threshold of the door, and always there
		jobs.append(func() -> void: of_stair("Flagstone_2m", Vector3(X, FLOOR + rise() * (k + 1), FOOT + TREAD * k + 1.0)))
	for s: float in [-1.0, 1.0]:  # the walls: pieces of a house, let into the ground
		for q: Array in [[-1.6, -0.15], [0.4, 0.17], [2.4, 0.17]]:
			jobs.append(func() -> void: of_stair("Plaster_Wall_2m", at_ + Vector3(s * (HALF + 0.12), q[1] - 3.0, q[0]), -90.0 * s, true))
	jobs.append(func() -> void: of_stair("Plaster_Wall_2m", at_ + Vector3(0, -3.15, -2.13), 0.0, true))
	jobs.append(func() -> void: of_stair("Flagstone_2m", at_ + Vector3(0, -2.17, -1.15), 0.0, true))
	for y: float in [-0.10, 0.02]:  # the roof of the tunnel, and over it the edge that holds the sand
		jobs.append(func() -> void: of_stair("Flagstone_2m", at_ + Vector3(0, y, -1.55 if y < 0.0 else -1.49), 0.0, true))
	jobs.append(
		func() -> void:
			var m := ShaderMaterial.new()
			m.shader = Shader.new()
			m.shader.code = DEEP
			var into := night(Vector3(X, FLOOR, DOOR - STEP - 0.15), Vector2(2.2, 2.0))
			into.material_override = m
			into.reparent(stair, false)
	)
	jobs.append(slope)
	jobs.append_array(door.jobs())
	offers.append_array(door.offers())
	jobs.append_array(court.jobs())
	offers.append_array(court.offers())
	jobs.append(water_shows)
	jobs.append_array(quest.people.jobs())
	jobs.append_array(quest.guide.jobs())
	jobs.append(way_back)
	jobs.append(quest.book.build)
	jobs.append(func() -> void: follow(quest.snap))


# ---- small helpers
func spot(n: String) -> Vector3:  # a place of quest.json, from the middle of the desert
	return quest.place(n) - main.DESERT


func turned(n: String) -> float:  # radians
	return deg_to_rad(quest.State.quest.places[n].get("turn", 0.0))


func sand(x: float, z: float) -> float:
	return main.ground_at(x + main.DESERT.x, z + main.DESERT.z)


func house(kind: String, near: Vector3) -> Transform3D:  # the frame of the house that stands there
	var best := Transform3D(Basis(), near)
	var least := 12.0
	for q: Dictionary in main.dune.village.pieces:
		var at := Vector3(q.at[0], q.at[1], q.at[2])
		if q.piece == kind and at.distance_to(near) < least:
			least = at.distance_to(near)
			best = Transform3D(Basis(Vector3.UP, q.turn), at)
	return best


# a thing in the frame of a house, a desk or a marker. more: a turn before it is set there
func set_(
	thing: String,
	frame: Transform3D,
	at: Vector3,
	turn := 0.0,
	solid := true,
	open_ := 0.45,
	far := 60.0,
	lean := Vector3.ZERO,
	size := 1.0
) -> Node3D:
	var m := put(thing, Vector3.ZERO, 0.0, solid, open_, far)
	if m:
		m.transform = frame * Transform3D(Basis.from_euler(Vector3(lean.x, deg_to_rad(turn), lean.z)).scaled(Vector3.ONE * size), at)
	return m


func later(
	thing: String,
	frame: Transform3D,
	at: Vector3,
	turn := 0.0,
	solid := true,
	open_ := 0.45,
	far := 60.0,
	lean := Vector3.ZERO,
	size := 1.0
) -> void:
	jobs.append(func() -> void: set_(thing, frame, at, turn, solid, open_, far, lean, size))


func offer(at: Vector3, text: String, reach: float, use: Callable, when := Callable(), more := {}) -> void:
	var o := {"at": at + main.DESERT, "text": text, "reach": reach, "use": use}
	if when.is_valid():
		o.when = when
	offers.append(o.merged(more))


func stage_in(names: Array) -> bool:
	return snap.get("stage", "idle") in names


func is_near(p: Vector3, far: float) -> bool:  # from the middle of the desert
	return (main.walker.position - main.DESERT).distance_to(p) < far


func solids_of(m: Node, on: bool) -> void:
	for c: CollisionShape3D in m.find_children("*", "CollisionShape3D", true, false):
		c.set_deferred("disabled", not on)


static func rise() -> float:
	return (TOP - FLOOR) / STEPS


func water_shows() -> void:  # its picture is read on a thread: if that is not done yet, look again
	if quest.vision.read():
		quest.vision.build()
	else:
		jobs.push_front(water_shows)
		OS.delay_usec(50)


func survey() -> void:
	var at: Vector3 = quest.place("survey_stone") - main.DESERT
	at.y = main.ground_at(at.x + main.DESERT.x, at.z + main.DESERT.z) - 0.06
	put("Wind_Marker", at)
	var read := func() -> void: quest.read("SURVEY_TITLE", "SURVEY_INSCRIPTION", "MAP_NOTE", at + main.DESERT)
	offers.append({"at": at + main.DESERT + Vector3.UP * 0.8, "text": "DO_READ", "reach": 2.6, "use": read})


# ---- Azhara
var volumes := {}

const Church := preload("res://remembrance/church.gd")
var church_task := -1
var church_parts := []


func cut_church() -> void:
	church_parts = Church.new().build()


func _exit_tree() -> void:
	if church_task >= 0:
		preload("threads.gd").finish(church_task)
		church_task = -1


func finish_church() -> void:
	if not WorkerThreadPool.is_task_completed(church_task):
		jobs.append(finish_church)
		return
	WorkerThreadPool.wait_for_task_completion(church_task)
	church_task = -1
	for part: Dictionary in church_parts:
		jobs.append(hang_church.bind(part))
	church_parts.clear()


func hang_church(part: Dictionary) -> void:
	var instance := MeshInstance3D.new()
	instance.name = part.name
	instance.mesh = part.mesh
	instance.position = spot("church")
	for i in part.made.size():
		instance.set_surface_override_material(i, quest.kit.mats[look][part.made[i]])
	shell.add_child(instance)


func church() -> void:
	church_task = WorkerThreadPool.add_task(cut_church)
	jobs.append(finish_church)
	var h := Transform3D(Basis.IDENTITY, spot("church"))
	var body := StaticBody3D.new()
	body.collision_layer = main.ROCK
	body.transform = h
	shell.add_child(body)
	for side: float in [-1.0, 1.0]:
		var cheek := BoxShape3D.new()
		cheek.size = Vector3(0.24, 4.5, 3.2)
		shape(body, cheek, Transform3D(Basis.IDENTITY, Vector3(side * 3.2, 2.25, 11.8)))
		var post := BoxShape3D.new()
		post.size = Vector3(1.2, 4.5, 0.35)
		shape(body, post, Transform3D(Basis.IDENTITY, Vector3(side * 2.7, 2.25, 13.3)))
		var roof := BoxShape3D.new()
		roof.size = Vector3(11.75, 0.25, 22)
		shape(body, roof, Transform3D(Basis(Vector3.BACK, -side * atan(0.85)), Vector3(side * 4.475, 9.65, 0)))
	for sign_ in [-1, 1]:
		for z in range(-8, 10, 4):
			jobs.append(put.bind("Plaster_Wall_2m", h * Vector3(8 * sign_, 0, z), -90 * sign_, true, 1.0, 0.0, 2.0))
		for x in [2, 6]:
			jobs.append(put.bind("Plaster_Wall_2m", h * Vector3(x * sign_, 0, -10), 0.0, true, 1.0, 0.0, 2.0))
		for x in [4, 6]:
			jobs.append(put.bind("Plaster_Wall_2m", h * Vector3(x * sign_, 0, 10), 180.0, true, 1.0, 0.0, 2.0))
		for z in [-6, 0, 6]:
			jobs.append(put.bind("Sanctuary_Column", h * Vector3(4 * sign_, 0, z), 0.0, true, 1.0, 0.0, 1.5))
		for z in [-8, -4, 0, 4, 8]:
			for x in [2, 6]:
				jobs.append(put.bind("Flagstone_2m", h * Vector3(x * sign_, 0.018, z), 0.0, false, 0.65, 80.0, 2.0))
		for z in [-6, -2, 2, 6]:
			later("Pierced_Lantern", h, Vector3(6.9 * sign_, 0, z), 0, false)
		later("Pierced_Lantern", h, Vector3(2.7 * sign_, 0, 10.8))
		var n := 3 if sign_ < 0 else 4
		var key := "PICTURE_NAME" if n == 3 else "COUNT_NAME"
		var anchor := Vector3(5 * sign_, 1.5, -9.50)
		var painting := "Church_Mural_Village" if n == 3 else "Church_Mural_Shard"
		jobs.append(
			func() -> void:
				var hung := put(painting, h * (anchor + Vector3(0, 1, -0.12)), 0.0, false, 1.0, 65.0, MURAL)
				kit.tell(hung, &"open", LIT)  # one has to study them, and the nave is dim
		)
		offer(h * (anchor + Vector3.UP), key, 3.0, inspect_wall.bind(n, key))
	for z in [-5, -2, 1, 4, 7]:
		later("Indigo_Carpet", h, Vector3(0, 0.055, z), 0, false)
	for x in [-2.7, 2.7]:
		for z in [-3.8, -2.25, -0.7, 0.85, 2.4, 3.95, 5.5, 7.05]:
			later("Village_Bench", h, Vector3(x, 0, z), 180)
		later("Beeswax_Candles", h, Vector3(x * 0.45, 0, -7.2), 0, false)
	for i in 3:
		var pos := Vector3(-7.58, 0, 1.4 + i * 1.6)
		later("Archive_Shelves", h, pos, 90)
		books(h, pos, 90, 1)
		var book := pos + Vector3(0.15, SHELF[1], 0)
		jobs.append(place_volume.bind(str(i + 1), h, book))
		later("Sealed_Scroll", h, pos + Vector3(0, SHELF[2], -0.24), 26, false, 0.7)
		later("Ink_Vase", h, pos + Vector3(0, SHELF[2], 0.28), 0, false, 0.7)
		offer(h * book, "VOLUME_" + str(i + 1), 2.3, open_volume.bind(str(i + 1), false))
	jobs.append(
		func() -> void:
			var keeper: Node3D = main.pattern.copy() if main.pattern else Node3D.new()
			shell.add_child(keeper)
			keeper.position = h * Vector3(7, 0, -1.6)
			keeper.rotation.y = -PI / 2
			for mesh in keeper.find_children("*", "MeshInstance3D", true, false):
				mesh.material_override = kit.mats[look].Limestone
			put("Archivist_Desk", spot("tablet"))
			parts.stone = put("Coordinate_Tablet", spot("tablet") + Vector3.UP * TABLET, 0, false)
			lectern()
	)
	offer(spot("tablet") + Vector3.UP * (TABLET + 0.26), "DO_READ", 2.4, examine)
	var take := func() -> void: quest.do("take_book")
	offer(
		spot("lectern") + Vector3.UP * LECTERN, "DO_TAKE_BOOK", 2.4, take, func() -> bool: return not snap.get("mine", {}).get("book", true)
	)


func lectern() -> void:  # the Ancient Book, for each reader until it is one's own
	put(quest.book.MODELS.stand, spot("lectern"), rad_to_deg(turned("lectern")), true, 0.65)
	parts.book = put(quest.book.MODELS.shut, spot("lectern") + Vector3.UP * LECTERN, rad_to_deg(turned("lectern")), false, 0.9)
	show_church({})


func show_church(before: Dictionary) -> void:  # what one has taken here is gone, for this player alone. before: how it stood; {}: just loaded, nothing moves
	if not parts.get("stone") or not parts.get("book"):
		return
	var there := {"book": not snap.get("mine", {}).get("book", false), "stone": snap.get("id", "") == ""}
	var was := {"book": not before.get("mine", {}).get("book", true), "stone": before.get("id", "-") == ""}
	for n: String in there:
		if there[n] or not was[n]:
			parts[n].visible = there[n]
		else:
			collect_lift(parts[n], Vector3(0, 0.36, 0.25))


func azhara() -> void:
	var h := house("house_a", spot("archivist_house"))
	var d := Transform3D(Basis(Vector3.UP, turned("desk")), spot("desk"))
	jobs.append(
		func() -> void:
			parts.door = set_("Sun_Door", h, Vector3(0.9, 0.0, 2.88), 0.0, true, 0.9, 0.0)
			parts.leaf = parts.door.get_node("Swing") if parts.door else null
	)
	church()
	later("Sun_Banner", h, Vector3(-1.15, 0.75, 2.94), 0.0, false, 1.0, 0.0)
	later("Pierced_Lantern", h, Vector3(2.2, 0.0, 3.25), 20.0, false, 1.0)
	jobs.append(func() -> void: put("Archivist_Desk", d.origin, rad_to_deg(turned("desk")), true, 0.6))
	later("Village_Map", d, Vector3(-0.52, TABLET, 0.18), 8.0, false, 0.7)
	later("Beeswax_Candles", d, Vector3(0.72, TABLET, -0.2), 0.0, false, 0.7)
	later("Reed_Inkwell", d, Vector3(0.44, TABLET, 0.12), 25.0, false, 0.7)
	later("Sealed_Scroll", d, Vector3(0.62, TABLET, 0.30), -18.0, false, 0.7)
	later("Bound_Folio", d, Vector3(-0.76, TABLET, -0.24), 12.0, false, 0.7)
	later("Spindle_Chair", h, Vector3(-0.3, 0.0, -0.75), 200.0)
	later("Archive_Shelves", h, Vector3(-1.6, 0.0, -2.25))
	later("Archive_Shelves", h, Vector3(-3.05, 0.0, -0.9), 90.0)
	later("Indigo_Carpet", h, Vector3(-0.9, 0.035, 0.9), 0.0, false)
	later("Floor_Cushion", h, Vector3(-2.3, 0.0, 1.5), 15.0)
	later("Teal_Amphora", h, Vector3(2.9, 0.0, -2.1), 40.0)
	main.dune.more([d * Vector3(0.72, TABLET + 0.42, -0.2), h * Vector3(-2.2, 1.3, 0.2)], h.origin)
	books(h, Vector3(-3.05, 0.0, -0.9), 90.0, 3)
	offer(h * Vector3(0.9, 1.15, 2.9), "DO_OPEN", 2.6, unlock, func() -> bool: return not unlocked)
	offer(
		d * Vector3(-0.52, TABLET + 0.05, 0.18),
		"DO_LOOK",
		2.2,
		func() -> void: quest.read("MAP_TITLE", "", "MAP_NOTE", quest.place("desk"), quest.vision.map())
	)
	offer(
		d * Vector3(0.62, TABLET + 0.05, 0.30),
		"DO_READ",
		2.0,
		func() -> void: quest.read("SCROLL_TITLE", "", "SCROLL_NOTE", quest.place("desk"))
	)


func books(h: Transform3D, at: Vector3, turn: float, many: int) -> void:  # on a shelf, a few that somebody has left behind
	var b := h * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	for i in many:
		var thing: String = ["Bound_Folio", "Sealed_Scroll", "Bound_Folio", "Ink_Vase"][i % 4]
		later(thing, b, Vector3(-0.38 + fposmod(i * 0.47, 0.8), SHELF[i % 3], 0.02), i * 37.0, false, 0.45, 30.0)


func candle(h: Transform3D, at: Vector3) -> void:
	later("Beeswax_Candles", h, at, 0.0, false, 0.7)
	candles.append(h * (at + Vector3.UP * 0.42))


func by_candle(p: Vector3) -> void:  # the village has as many small fires as the shaders know. Inside a house its candle takes the place of the one furthest away
	var now := Vector3.INF
	for c: Vector3 in candles:
		if absf(c.y - 1.0 - p.y) < 2.5 and Vector2(c.x - p.x, c.z - p.z).length() < 4.6:
			now = c
	if now != main.dune.guest:
		main.dune.guest = now
		main.dune.near_ = -1
		quest.lamps_of = -2


func unlock() -> void:
	unlocked = true
	quest.play("door", quest.place("archivist_door"))


func examine() -> void:
	if not snap.get("mine", {}).get("book", false):
		quest.say("NEED_BOOK")
		return
	quest.read("TABLET_TITLE", "TABLET_INSCRIPTION", "TABLET_NOTE", quest.place("tablet"))
	quest.do("examine_tablet")


# ---- Veyrath
func veyrath() -> void:
	# the way in: a broken arch on two sunken columns, with a bell
	var gate := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-816.0, sand(-816.0, 236.2), 236.2))
	later("Sanctuary_Column", gate, Vector3(-1.72, -2.25, 0.0), 0.0, true, 1.0, 0.0, Vector3(0, 0, 0.035))
	later("Sanctuary_Column", gate, Vector3(1.72, -2.45, 0.0), 40.0, true, 1.0, 0.0, Vector3(0.03, 0, -0.03))
	later("Vaulted_Arch", gate, Vector3(0.0, 1.62, 0.0), 0.0, true, 1.0, 0.0, Vector3(0, 0, -0.045))
	jobs.append(func() -> void: parts.bell = set_("Hanging_Bell", gate, Vector3(0.0, 2.72, 0.0), 0.0, false, 1.0, 0.0))
	later("Sun_Banner", gate, Vector3(1.75, -0.35, 0.72), 6.0, false, 1.0, 0.0, Vector3(-0.05, 0, 0.10))
	for f: String in HOME:
		var h := house(HOME[f], spot("fragment_" + f))
		var door: Vector3 = DOORS[HOME[f]]
		later("Pierced_Lantern", h, door + Vector3(1.05, 0, 0.35), 30.0, false, 1.0)
		var a: Vector3 = h * (door + Vector3(-3.5, 0, 11.0))
		var b: Vector3 = h * (door + Vector3(1.6, 0, 6.0))
		ways[f] = [a, b, h * (door + Vector3(0.1, 0, 2.6)), h * (door + Vector3(0.0, 0, 0.6))]
		jobs.append(func() -> void: parts[f] = fragment(f))
	var l := house("house_b", spot("fragment_left"))  # where children slept
	later("Daybed", l, Vector3(2.5, 0, -2.33))
	later("Indigo_Carpet", l, Vector3(1.6, 0.035, -0.6), 90.0, false)
	later("Woven_Basket", l, Vector3(3.9, 0, -1.2))
	later("Memory_Hoop", l, Vector3(1.0, 0.24, -2.7), 0.0, false, 0.45, 60.0, Vector3(1.35, 0, 0))
	later("Floor_Cushion", l, Vector3(0.6, 0, -0.9), 30.0)
	later("Floor_Cushion", l, Vector3(2.7, 0, 0.3), -20.0)
	stow("left", l, Transform3D(Basis.from_euler(Vector3(-1.25, 0.35, 0)), Vector3(2.65, 0.66, -2.16)))
	var c := house("house_c", spot("fragment_center"))  # a merchant's
	jobs.append(
		func() -> void:
			var chest := set_("Caravan_Chest", c, Vector3(3.2, 0, -3.45))
			parts.lid = chest.get_node("Lid") if chest else null
	)
	later("Merchant_Counter", c, Vector3(1.2, 0, -0.2), 90.0)
	later("Supply_Crate", c, Vector3(4.0, 0, -2.2), 8.0)
	later("Supply_Crate", c, Vector3(1.6, 0, -3.6), -12.0)
	later("Clay_Cistern", c, Vector3(0.85, 0, -2.7))
	later("Teal_Amphora", c, Vector3(4.1, 0, 1.6))
	later("Indigo_Carpet", c, Vector3(2.8, 0.035, 0.6), 90.0, false)
	stow("center", c, Transform3D(Basis.from_euler(Vector3(-1.35, 0.1, 0)), Vector3(3.2, 0.51, -3.42)))
	offer(c * Vector3(3.2, 0.5, -3.3), "DO_OPEN", 2.2, lift, func() -> bool: return not lid)
	var r := house("house_d", spot("fragment_right"))  # one who read
	later("Archive_Shelves", r, Vector3(1.4, 0, -1.78))
	later("Archive_Shelves", r, Vector3(-0.1, 0, -1.78))
	later("Round_Stool", r, Vector3(0.7, 0, -0.5))
	later("Bound_Folio", r, Vector3(0.7, 0.48, -0.5), 35.0, false)
	later("Indigo_Carpet", r, Vector3(0.6, 0.035, 0.5), 0.0, false)
	stow("right", r, Transform3D(Basis.from_euler(Vector3(-0.12, 0.2, 0)), Vector3(1.62, 1.20, -1.72)))
	books(r, Vector3(1.4, 0, -1.78), 0.0, 5)
	books(r, Vector3(-0.1, 0, -1.78), 0.0, 6)
	# somebody has just lit a candle, wherever something is to be found
	later("Round_Stool", l, Vector3(1.05, 0, -2.0))
	candle(l, Vector3(1.05, 0.48, -2.0))
	candle(c, Vector3(1.2, 0.92, -0.75))
	candle(r, Vector3(-0.1, 1.98, -1.75))
	table()


func fragment(f: String) -> Node3D:  # one part of the tablet by itself; it turns round its own middle
	var whole := put("Fragment_" + f.capitalize(), Vector3.ZERO, 0.0, false, 0.5, 60.0)
	if whole == null:
		return null
	var m: Node3D = whole.get_node("Body")
	m.reparent(self, false)
	whole.free()
	return m


func stow(f: String, h: Transform3D, at: Transform3D) -> void:
	rests[f] = {"hidden": h * at.scaled_local(Vector3.ONE * PIECE)}
	var take := func() -> void: quest.do("take_fragment", {"fragment": f})
	offer(h * at.origin, "DO_TAKE", 2.4, take, func() -> bool: return lies(f) == "hidden" and (f != "center" or lid))


func lies(f: String) -> String:
	return snap.get("fragments", {}).get(f, "hidden")


func lift() -> void:
	lid = true
	quest.play("door", quest.place("fragment_center"))


func table() -> void:  # three pieces lie loose beside the empty frame of a tablet
	var t := Transform3D(Basis(Vector3.UP, turned("elder_table")), spot("elder_table"))
	var h := house("house_a", spot("elder_table"))
	jobs.append(func() -> void: put("Archivist_Desk", t.origin, rad_to_deg(turned("elder_table")), true, 0.5))
	later("Sealed_Scroll", t, Vector3(-0.74, TABLET, -0.18), 24.0, false, 0.55)
	candle(t, Vector3(0.76, TABLET, -0.24))
	later("Indigo_Carpet", h, Vector3(0.0, 0.035, 0.7), 0.0, false)
	later("Spindle_Chair", h, Vector3(-2.2, 0, -1.0), 70.0)
	later("Round_Stool", h, Vector3(2.4, 0, -0.6))
	later("Clay_Cistern", h, Vector3(-3.0, 0, -2.1))
	later("Dates_Tray", h, Vector3(2.4, 0.48, -0.6), 0.0, false)
	var stand := t * Transform3D(Basis(Vector3.UP, deg_to_rad(-40.0)), Vector3(1.62, 0, -0.05))
	jobs.append(func() -> void: put("Assembly_Pedestal", stand.origin, rad_to_deg(stand.basis.get_euler().y), true, 0.5, 0.0, PIECE))
	var loose := {"left": [0.47, 0.16], "center": [-0.38, -0.12], "right": [0.04, 0.08]}  # not in their order
	var slot := {"left": Vector3(0, 1.66, 0.105), "center": Vector3(0, 1.46, 0.105), "right": Vector3(0, 1.26, 0.105)}  # one over the other, in the frame of the pedestal
	for f: String in HOME:
		rests[f].found = (
			t
			* Transform3D(
				Basis.from_euler(Vector3(-PI / 2.0, 0, 0)).rotated(Vector3.UP, loose[f][1]), Vector3(loose[f][0], TABLET + 0.02, 0.20)
			)
		)
		rests[f].found = rests[f].found.scaled_local(Vector3.ONE * PIECE)
		rests[f].placed = (stand * Transform3D(Basis(), slot[f] * PIECE)).scaled_local(Vector3.ONE * PIECE)
		offer(rests[f].found.origin, "DO_TAKE", 2.4, func() -> void: piece = f, func() -> bool: return piece == "" and lies(f) == "found")
		var use := func() -> void: quest.do("place_fragment", {"fragment": piece, "slot": f})
		offer(
			rests[f].placed.origin,
			"DO_PLACE",
			2.4,
			use,
			func() -> bool: return piece != "" and lies(f) != "placed",
			{"slot": f, "aimed": true}
		)
	offer(
		t * Vector3(-0.74, TABLET + 0.05, -0.18),
		"DO_READ",
		2.0,
		func() -> void: quest.read("TABLE_TITLE", "", "TABLE_NOTE", quest.place("elder_table")),
		func() -> bool: return piece == ""
	)
	offer(rests.center.placed.origin, "DO_READ", 2.4, whole_page, func() -> bool: return is_whole())


func is_whole() -> bool:
	return HOME.keys().all(func(f: String) -> bool: return lies(f) == "placed")


func whole_page() -> void:
	quest.read("TIME_TITLE", "TIME_INSCRIPTION", "TIME_NOTE", quest.place("elder_table"), quest.vision.sketch())


func pieces(dt: float) -> void:  # each glides to where it belongs
	if piece != "" and (lies(piece) != "found" or not is_near(spot("elder_table"), 5.0)):
		piece = ""
	for f: String in HOME:
		var m: Node3D = parts.get(f)
		if m == null:
			continue
		var to: Transform3D = rests[f][lies(f)]
		if piece == f:
			var over: String = quest.offered.get("slot", "")
			to = rests[over].placed if over != "" else to
			to.origin += (to.basis.z.normalized() * 0.16) if over != "" else Vector3.UP * 0.16
		if quest.calm() or m.position.distance_to(to.origin) > 3.0:
			m.transform = to
		else:
			m.transform = m.transform.interpolate_with(to, 1.0 - exp(-dt * 9.0))


func children(dt: float) -> void:
	rest -= dt
	if rest > 0.0 or quest.people.playing() or not stage_in(["tablet", "veyrath"]):
		return
	var best := ""
	var least := 24.0
	for f: String in ways:
		var d: float = (main.walker.position - main.DESERT).distance_to(ways[f][1])
		if lies(f) == "hidden" and d < least and d > 7.0:
			least = d
			best = f
	if best != "":
		quest.people.play(ways[best])
		rest = 22.0


# ---- the dunes
func dunes() -> void:
	var many := int(quest.State.quest.markers)
	for i in many:
		var at := spot("marker_%d" % i)
		var to := goal(i)
		# one looks at them coming from the one before, and none stands straight any more
		var frame := Transform3D(
			Basis(Vector3.UP, atan2(at.x - to.x, at.z - to.z)) * Basis.from_euler(Vector3(0.10 * sin(i * 2.1), 0, 0.13 * cos(i * 1.7))),
			at + Vector3(0, -0.12, 0)
		)
		jobs.append(func() -> void: set_("Wind_Marker", frame, Vector3.ZERO, 0.0, true, 1.0, 0.0))
		jobs.append(
			func() -> void:
				cloths.append([set_("Sun_Banner", frame, Vector3(0.0, 0.36, 0.17), 0.0, false, 1.0, 0.0, Vector3.ZERO, 0.52), i])
		)
		if i % 2 == 0:
			var side := frame * Vector3(-2.0, 0, -0.3)  # not on the side where the trail goes on
			var stands := Transform3D(
				Basis(Vector3.UP, atan2(at.x - to.x, at.z - to.z) + 0.4), Vector3(side.x, sand(side.x, side.z) - 0.1, side.z)
			)
			jobs.append(func() -> void: cloths.append([set_("Chimes", stands, Vector3.ZERO, 0.0, true, 1.0, 140.0), i]))
		offer(at + Vector3.UP * 0.95, "DO_GUST", 3.2, func() -> void: quest.do("request_gust", {"marker": i}))
		offers[-1].thick = 0.8  # seen from its narrow side it is deeper than most things


func goal(i: int) -> Vector3:  # where the trail goes from a marker: to the next one, from the last to the bank
	if i + 1 < int(quest.State.quest.markers):
		return spot("marker_%d" % (i + 1))
	return spot("bank")


func gust(marker: int) -> void:
	gusts[marker] = 0.0
	if is_near(spot("marker_%d" % marker), 70.0):
		quest.play("gust", quest.place("marker_%d" % marker))
	quest.guide.call_(marker)


func blow(dt: float) -> void:  # what hangs at the markers
	for i: int in gusts.keys():
		gusts[i] += dt
		if gusts[i] > quest.State.quest.seconds.gust + 2.0:
			gusts.erase(i)
	for q: Array in cloths:
		if q[0] == null:
			continue
		var t: float = gusts.get(q[1], 99.0)
		var much := smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(3.0, 6.0, t))
		if quest.calm():
			much *= 0.25
		if much > 0.0 or q.size() > 2:
			sway(q[0], much, t)
			q.resize(3 if much > 0.0 else 2)


func sway(m: Node3D, much: float, t: float) -> void:
	kit.tell(m, &"blown", much)
	for b: Node3D in m.find_children("Bell_*", "Node3D", false, false):
		b.rotation.x = much * 0.30 * sin(t * 5.3 + b.position.x * 2.4)


# ---- the oasis
func stone_at() -> Vector3:  # on the bank, for whoever carries the shard: from here the kingdom is one step away. Beside it, two metres to the west, one comes back
	var p := quest.place("oasis") as Vector3 + Vector3(-17.5, 0, -4.0)
	return Vector3(p.x, main.ground_at(p.x, p.z) - 0.05, p.z)


func stone_shown() -> bool:
	return snap.get("mine", {}).get("rewarded", false)


func way_back() -> void:
	back.node = put("Shard_Platform", stone_at() - main.DESERT, 24.0)
	back.shapes = back.node.find_children("*", "CollisionShape3D", true, false) if back.node else []
	quest.kit.tell(back.node, &"woken", Color(1.0, 0.72, 0.34, 0.9))
	offers.append(
		{
			"at": stone_at() + Vector3.UP * 0.4,
			"text": "DO_VISIT",
			"reach": 3.2,
			"thick": 0.9,
			"use": func() -> void: quest.do("visit_kingdom"),
			"when": stone_shown
		}
	)
	show_back()


func show_back() -> void:  # nobody else sees it or bumps into it
	if back.get("node") == null:
		return
	back.node.visible = stone_shown() or quest.warming and not snap.has("mine")  # once behind the loading picture
	for c: CollisionShape3D in back.shapes:
		c.set_deferred("disabled", not stone_shown())


func near(eye: Vector3, way: Vector3) -> Dictionary:
	var o := super(eye, way)
	if not o.is_empty() or way.y > -0.03 or quest.State.to_shore(main.walker.position) > quest.State.quest.reach.inspect_oasis - 0.2:
		return o
	var pond := quest.place("oasis") as Vector3
	var hit := eye + way * ((pond.y - eye.y) / way.y)
	if hit.distance_to(eye) > 26.0 or main.depth_at(hit.x, hit.z) <= 0.02 or quest.vision.t >= 0.0:
		return o
	return {"at": hit, "text": "DO_LOOK" if not snap.get("oasis_seen", false) else "DO_SHOW_AGAIN", "use": look_in, "reach": 26.0}


func look_in() -> void:
	if stage_in(["dunes"]) and snap.get("cairn", 0) < int(quest.State.quest.markers):
		quest.say("SAY_WATER_ALONE")
		return
	if snap.get("oasis_seen", false):
		quest.vision.begin()
	else:
		quest.do("inspect_oasis")


# ---- the door over the stair
func way_in(now: bool) -> void:  # the stair, and the sand over it. The gatehouse hides both until its leaves move
	stair.visible = now
	solids_of(stair, now)
	main.dune.pit(Rect2(PIT.position + Vector2(main.DESERT.x, main.DESERT.z), PIT.size), now)


func begin_scene() -> void:
	open = false
	way_in(false)
	door.swing(0.0)
	scene = 0.0
	quest.hold(main.walker.position, 1e3, func() -> String: return tr("DO_SKIP"), play_scene, end_scene, true)


func play_scene(_way: Vector2, dt: float) -> void:
	var was := scene / SCENE
	scene += dt
	if quest.calm():  # no gliding view and no moving stone: it grows dark, and then the stair is there
		dark = smoothstep(0.0, 0.8, scene)
		if scene > 1.0:
			quest.let_go()
		return
	var s := scene / SCENE
	door.look_from(FILM, clampf(minf(s / 0.14, (1.0 - s) / 0.14), 0.0, 1.0))
	if was < 0.16 and s >= 0.16:  # first the dust, then the stone
		door.dust()
		quest.play("sand", quest.place("solar_seal"), false)
		way_in(true)
		solids_of(stair, false)
	if was < 0.24 and s >= 0.24:
		quest.play("door", quest.place("solar_seal"), false)
	door.swing(heavy(clampf((s - 0.24) / 0.58, 0.0, 1.0)))
	if s >= 1.0:
		quest.let_go()


static func heavy(k: float) -> float:  # so much stone comes loose with a jerk, stands once more, and then goes on slowly
	return 0.035 * smoothstep(0.0, 0.05, k) + 0.965 * smoothstep(0.0, 1.0, clampf((k - 0.14) / 0.86, 0.0, 1.0))


func end_scene() -> void:
	scene = -1.0
	follow(quest.snap)


# ---- the stair
func of_stair(thing: String, at: Vector3, turn := 0.0, solid := false) -> void:
	# deep down and under the roof of the door only little sky comes in
	var m := put(thing, at, turn, solid, 0.08 if at.z < MOUTH and at.y < TOP - 0.1 else 0.28)
	if m:
		m.reparent(stair, false)


func slope() -> void:  # a foot that comes down on an edge would catch: what one walks on is a slope that lies on the edges of the steps
	var lower := Vector3(X, FLOOR, FOOT - TREAD)
	var upper := Vector3(X, TOP, FOOT + TREAD * (STEPS - 1))
	var lies := Basis.looking_at(upper - lower)
	var ramp := BoxShape3D.new()
	ramp.size = Vector3(HALF * 2.0 + 0.3, 0.3, lower.distance_to(upper))
	var body := StaticBody3D.new()
	body.collision_layer = main.ROCK
	shape(body, ramp, Transform3D(lies, (lower + upper) * 0.5 - lies.y * 0.15))
	stair.add_child(body)


# A journey older than the new places of oasis, court and stair (state.gd, relocate): when one first stands in the desert, one is set where it is safe, once.
# Whoever stands on free dry sand elsewhere is left alone
func settle() -> void:
	if quest.warming or not quest.ready_() or not snap.get("mine", {}).get("relocate", false) or settled or main.walker.rooted:
		return
	settled = true
	var q: Vector3 = main.walker.position - main.DESERT
	if not stands_free(q) or OLD.any(func(o: Vector3) -> bool: return Vector2(q.x - o.x, q.z - o.y).length() < o.z):
		var to := anchor()
		for i in 200:  # outwards from there, in a spiral
			var p := to + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * 0.6 * sqrt(i)
			p.y = sand(p.x, p.z) + 0.05
			if stands_free(p):
				var w: CharacterBody3D = main.walker
				w.position = p + main.DESERT
				w.velocity = Vector3.ZERO
				w.step_y = w.position.y
				w.reset_physics_interpolation()
				break
	quest.do("settle")


func anchor() -> Vector3:  # the last place this journey has earned
	match snap.get("stage", "idle"):
		"idle", "tablet":
			return spot("survey_stone") + Vector3(0, 0, 3)
		"veyrath", "dunes":
			return spot("marker_0") + Vector3(2, 0, -3)
		"oasis", "court":
			return spot("bank")
		"seal":
			return spot("sun_dial") + Vector3(0, 0, -2.5)
	return spot("stair_top") + Vector3(0, 0, 2.3)


func stands_free(q: Vector3) -> bool:  # does a person stand there on dry sand, with nothing in the way? From the middle of the desert
	var p: Vector3 = q + main.DESERT
	if absf(p.y - main.ground_at(p.x, p.z)) > 0.6 or main.depth_at(p.x, p.z) > 0.02:
		return false
	var ask := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.34
	body.height = 1.5
	ask.shape = body
	ask.transform.origin = p + Vector3.UP * 1.1
	ask.collision_mask = main.ROCK
	return get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()


func follow(s: Dictionary) -> void:
	var before := snap
	snap = s
	show_church({} if quest.warming else before)
	show_back()
	if snap.get("id", "") != run:  # another journey: what only this player had done begins anew too
		run = snap.get("id", "")
		lid = false
		piece = ""
		quest.guide.away()
	unlocked = unlocked or snap.get("stage", "idle") != "idle"
	lid = lid or lies("center") != "hidden"
	door.follow(s)
	court.follow(s)
	if scene >= 0.0 and snap.get("seal_open", false) and not quest.warming:
		return  # the scene ends in this
	var now: bool = snap.get("seal_open", false)
	var fresh: bool = now and not open and before.get("id", "") == snap.get("id", "") and not before.get("seal_open", true)
	if fresh and not quest.warming and main.space_at(main.walker.position) == 2 and is_near(spot("solar_seal"), NEAR):
		soon = 0.0
	if soon >= 0.0 and now and not quest.warming:
		return  # tick() begins the scene
	soon = -1.0
	if not now and not quest.warming and door.inside(main.walker.position):
		open = false
		quest.outside()
	open = now
	way_in(open)
	door.swing(1.0 if open else 0.0)
	for f: String in HOME:
		if parts.get(f):
			kit.tell(parts[f], &"woken", Color(1.0, 0.75, 0.35, 0.5 if is_whole() else 0.0))
			kit.without(parts[f], "Ink", not is_whole())  # the drawing can be read when all three are together, not before
	keeps()


func inspect_wall(side: int, key: String) -> void:
	quest.do("sketch", {"side": side})
	quest.keep(key, quest.journal.puzzle.bind(side))
	quest.journal.puzzle(side)


func place_volume(id: String, h: Transform3D, at: Vector3) -> void:
	var book := set_("Bound_Folio", h, at, 90, false, 0.9)
	if book:
		volumes[id] = book
		book.visible = not id in snap.get("mine", {}).get("books", [])


func collect_lift(item: Node3D, offset: Vector3) -> void:
	if not item or not item.visible:
		return
	var start := item.position
	if quest.calm():
		item.hide()
		return
	var motion := item.create_tween()
	motion.tween_property(item, "position", start + offset, 0.42).set_trans(Tween.TRANS_SINE)
	motion.tween_callback(item.hide)
	motion.tween_property(item, "position", start, 0.0)


func open_volume(volume: String, recall: bool) -> void:
	if recall:
		quest.journal.close()
		quest.hud.card.visible = false
	else:
		if not quest.hud.card.visible and volume not in snap.get("mine", {}).get("books", []):
			collect_lift(volumes.get(volume), Vector3(0.46, 0.21, 0))
			quest.play("right", null, false)
		quest.do("read_volume", {"volume": volume})
	quest.hud.volume(volume)


func keeps() -> void:  # what one can call up again in the journal, also after loading
	var clues: Array = snap.get("mine", {}).get("clues", [])
	for n in [3, 4]:
		if int(snap.get("mine", {}).get("sketches", 0)) & (1 << (n - 3)):
			quest.keep("PICTURE_NAME" if n == 3 else "COUNT_NAME", quest.journal.puzzle.bind(n))
	for volume: String in snap.get("mine", {}).get("books", []):
		quest.keep("VOLUME_" + volume, open_volume.bind(volume, true))
	if "coord_147w_032n" in clues:
		quest.keep("KEPT_MAP", func() -> void: quest.recall("MAP_TITLE", "", "MAP_NOTE", quest.vision.map))
		quest.keep("VOICE_ARCHIVIST", quest.voice.bind("VOICE_ARCHIVIST", ["ARCHIVIST_1", "ARCHIVIST_2", "ARCHIVIST_3"]))
	if "noon_riddle" in clues or "time_1730" in clues:  # the second: from before the sun counted
		quest.keep("KEPT_SKETCH", func() -> void: quest.recall("TIME_TITLE", "TIME_INSCRIPTION", "TIME_NOTE", quest.vision.sketch))
	if "order_moon_star_sun" in clues:
		quest.keep("KEPT_VISION", func() -> void: quest.recall("VISION_TITLE", "", "VISION_NOTE", quest.vision.card))
	court.keeps()


func event(e: Dictionary) -> void:
	match e.what:
		"joined":
			if e.who == main.net.me:
				quest.play("right", null, false)
				quest.voice("VOICE_ARCHIVIST", ["ARCHIVIST_1", "ARCHIVIST_2", "ARCHIVIST_3"])
		"fragment_found":
			if e.who == main.net.me:
				quest.say("REMEMBER_" + str(e.fragment).to_upper())
		"fragment_placed":
			quest.play("sand", quest.place("elder_table"), false)
		"tablet_whole":
			quest.play("right", quest.place("elder_table"), false)
			if is_near(spot("elder_table"), 6.0):
				quest.hud.card.visible = false
				whole_page()
		"gust":
			var m: Variant = e.get("marker")
			if m is int and m >= 0 and m < int(quest.State.quest.markers):
				gust(m)
		"cairn":
			quest.play("right", null, false)
			quest.say("SAY_BANK" if e.get("cairn") == int(quest.State.quest.markers) else "SAY_STONE")
		"oasis_seen":
			if quest.State.to_shore(main.walker.position) < 20.0:
				quest.vision.begin()
		"obelisk", "canyon_seen":
			court.event(e)
		"seal_opened":
			quest.play("seal", quest.place("solar_seal"))


func answer(action: String, code: String) -> void:
	if action == "take_book" and code == "ok":
		quest.play("right", null, false)
		quest.book.take_up()
		quest.say("BOOK_KEYS")
	elif action == "place_fragment":
		piece = ""
		if code == "wrong_fragment":
			quest.play("wrong", quest.place("elder_table"), false)
	elif action == "slide":
		door.answer(action, code)
	elif action == "adjust_obelisk":
		court.answer(action, code)


func warm(on: bool) -> void:  # everything that is hidden most of the time
	if on:
		quest.vision.begin()
		quest.vision.t = 6.0
		quest.people.play(ways.left)
		quest.people.s = 6.0
		gust(0)
		quest.guide.warm(true)
		door.warm(true)
		court.warm(true)
	else:
		leave()
		quest.guide.warm(false)
		door.warm(false)
		court.warm(false)
		quest.kept.clear()


func leave() -> void:
	gusts.clear()
	blow(0.0)
	quest.people.away()
	quest.guide.away()
	quest.vision.end()
	rest = 0.0
	soon = -1.0
	if door.side:
		quest.let_go()
	if scene >= 0.0:
		quest.let_go()


func below(p: Vector3) -> bool:
	var q: Vector3 = p - main.DESERT
	if not open or absf(q.x - X) > HALF or q.z < at_.z - 2.15 or q.z > PIT.end.y + 0.2:
		return false
	return q.z > MOUTH or q.y < TOP - 1.0  # over the tunnel lies sand to walk on


func through(p: Vector3) -> Vector3:
	var q: Vector3 = p - main.DESERT
	var out: Vector3 = main.DESERT + Vector3(X, FLOOR, DOOR)
	var into: Vector3 = main.SANCTUARY + Vector3(0, 0, INNER)
	if below(p) and q.z < DOOR - STEP and q.y < TOP - 1.0:
		return p - out + into
	q = p - into
	if main.space_at(p) == 3 and absf(q.x) < HALF and q.z > STEP and q.z < 1.5 and q.y < 2.5:
		if open:
			return p - into + out
		var up: Vector3 = quest.place("stair_top") + Vector3(q.x, 0, 2.3)  # the way out is never closed
		return Vector3(up.x, main.ground_at(up.x, up.z) + 0.05, up.z)
	return p


func tick(dt: float) -> void:
	settle()
	var p: Vector3 = main.walker.position
	if scene < 0.0:
		dark = 1.0 - smoothstep(0.08, 1.2, p.z - main.DESERT.z - DOOR + STEP) if below(p) else 0.0
	quest.vision.tick(dt)
	quest.people.tick(dt)
	quest.guide.tick(dt)
	var k := 1.0 if quest.calm() else 1.0 - exp(-dt * 3.5)
	if parts.get("leaf"):
		swing(k)
	if parts.get("lid"):
		parts.lid.rotation.x = lerpf(parts.lid.rotation.x, -1.75 if lid else 0.0, k)
	if parts.get("bell") and not quest.calm():
		parts.bell.rotation.x = 0.10 * sin(main.time * 1.9) + 0.04 * sin(main.time * 3.1)
	var q: Vector3 = p - main.DESERT
	if q.x < -40.0:
		by_candle(q)
		pieces(dt)
		children(dt)
		if not rang and is_near(Vector3(-816.0, 7.5, 236.2), 16.0):
			rang = true
			quest.play("bell_wind", main.DESERT + Vector3(-816.0, 10.0, 236.2))
	blow(dt)
	court.tick(dt)
	door.tick(dt)
	if soon >= 0.0:
		soon += dt
		if door.done() and quest.may():
			soon = -1.0
			begin_scene()
		elif soon > 9.0 or main.space_at(main.walker.position) != 2:  # whoever reads something else meanwhile finds it open
			soon = -1.0
			follow(snap)


func swing(k: float) -> void:  # the leaf of the archivist's door. While it moves one walks through it, so that nobody is ever pushed or caught
	var leaf: Node3D = parts.leaf
	var to := SWING if unlocked else 0.0
	if absf(leaf.rotation.y - to) < 0.002:
		return
	leaf.rotation.y = lerpf(leaf.rotation.y, to, k)
	if absf(leaf.rotation.y - to) < 0.02:
		leaf.rotation.y = to
	solids_of(leaf, leaf.rotation.y == to)
