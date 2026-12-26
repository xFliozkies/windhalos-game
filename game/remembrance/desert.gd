extends "res://remembrance/quest.gd".Part
# What Remembrance has in the desert. So far: the survey stone, the tablet on the archivist's desk, and the stair under the solar seal.
# THE STAIR. The land is one for everybody and has no hole. While the seal is open for the own run, and only then,
#   - the sand leaves out one small rectangle (PIT; dune.gd, pit()),
#   - inside the walled box the walker does not feel the land (below(), asked by walker.gd), only what stands on the layer ROCK: walls, steps, floor,
#   - at the foot of the stair a dark door leads on: through() moves whoever walks there into the sanctuary, and back.
# It goes down less than 2.3 m, so that the safety net of walker.gd stays quiet. Everything counts from the middle of the desert.
const X := 117.38  # the middle of the box
const HALF := 1.0
const FLOOR := 6.0
const TOP := 8.28  # the uppermost step: a little over the sand
const STEPS := 18
const TREAD := 0.2
const FOOT := 145.0  # z where the stair begins to rise
const MOUTH := 144.75  # south of it the box is open to the sky, north of it lies the tunnel
const PIT := Rect2(X - 1.12, MOUTH, 2.24, 3.9)  # x, z: no sand here
const DOOR := 144.4  # z of the dark door; the step into the other space happens STEP behind it
const STEP := 0.3
const INNER := 4.9  # and the same door in the sanctuary, from its middle (sanctuary.gd)
const TABLET := 0.83  # the height of the desk
var open := false
var stair := Node3D.new()


func _init() -> void:
	space = 2


func _ready() -> void:
	position = main.DESERT
	stair.visible = false
	add_child(stair)


func plan() -> void:
	jobs.append(survey)
	jobs.append(desk)
	for k in STEPS:
		jobs.append(func() -> void: of_stair("Flagstone_2m", Vector3(X, FLOOR + rise() * (k + 1), FOOT + TREAD * k + 1.0)))
	for s: float in [-1.0, 1.0]:  # the walls: pieces of a house, let into the ground
		for q: Array in [[143.75, 8.02], [145.75, 8.34], [147.75, 8.34]]:
			jobs.append(func() -> void: of_stair("Plaster_Wall_2m", Vector3(X + s * (HALF + 0.12), q[1] - 3.0, q[0]), -90.0 * s, true))
	jobs.append(func() -> void: of_stair("Plaster_Wall_2m", Vector3(X, 5.02, 143.22), 0.0, true))
	jobs.append(func() -> void: of_stair("Flagstone_2m", Vector3(X, FLOOR, 144.2), 0.0, true))
	for y: float in [8.07, 8.19]:  # the roof of the tunnel, and over it the edge that holds the sand
		jobs.append(func() -> void: of_stair("Flagstone_2m", Vector3(X, y, 143.8 if y < 8.1 else 143.86), 0.0, true))
	jobs.append(func() -> void: night(Vector3(X, FLOOR, DOOR - STEP - 0.15), Vector2(2.2, 2.0)).reparent(stair, false))
	jobs.append(slope)
	jobs.append(func() -> void: follow(quest.snap))


static func rise() -> float:
	return (TOP - FLOOR) / STEPS


func survey() -> void:
	var at: Vector3 = quest.place("survey_stone") - main.DESERT
	at.y = main.ground_at(at.x + main.DESERT.x, at.z + main.DESERT.z) - 0.06
	put("Wind_Marker", at)
	var read := func() -> void: quest.read("SURVEY_TITLE", "SURVEY_INSCRIPTION", "MAP_NOTE", at + main.DESERT)
	offers.append({"at": at + main.DESERT + Vector3.UP * 0.8, "text": "DO_READ", "reach": 2.6, "use": read})


func desk() -> void:
	var at: Vector3 = quest.place("tablet") - main.DESERT
	var turn: float = quest.State.quest.places.tablet.turn
	put("Archivist_Desk", at, turn, true, 0.6)
	put("Coordinate_Tablet", at + Vector3.UP * TABLET, turn, false, 0.7)
	offers.append({"at": at + main.DESERT + Vector3.UP * (TABLET + 0.26), "text": "DO_READ", "reach": 2.4, "use": examine})


func examine() -> void:
	quest.read("TABLET_TITLE", "TABLET_INSCRIPTION", "TABLET_NOTE", quest.place("tablet"))
	quest.do("examine_tablet")


func event(e: Dictionary) -> void:
	if e.what == "joined" and e.who == main.net.me:
		quest.play("right", null, false)
	elif e.what == "seal_opened":
		quest.play("seal", quest.place("solar_seal"))


# ---- the stair
func of_stair(thing: String, at: Vector3, turn := 0.0, solid := false) -> void:
	# deep down only little sky comes in
	var m := put(thing, at, turn, solid, 0.08 if at.z < MOUTH and at.y < TOP - 0.1 else 0.7)
	if m:
		m.reparent(stair, false)


func slope() -> void:  # a foot that comes down on an edge would catch: what one walks on is a slope that lies on the edges of the steps
	var lower := Vector3(X, FLOOR, FOOT - TREAD)
	var upper := Vector3(X, TOP, FOOT + TREAD * (STEPS - 1))
	var lies := Basis.looking_at(upper - lower)
	var ramp := BoxShape3D.new()
	ramp.size = Vector3(HALF * 2.0 + 0.3, 0.3, lower.distance_to(upper))
	var flat := BoxShape3D.new()
	flat.size = Vector3(HALF * 2.0, 0.3, 2.0)
	var body := StaticBody3D.new()
	body.collision_layer = main.ROCK
	shape(body, ramp, Transform3D(lies, (lower + upper) * 0.5 - lies.y * 0.15))
	shape(body, flat, Transform3D(Basis(), upper + Vector3(0, -0.15, 1.0)))
	stair.add_child(body)


func follow(snap: Dictionary) -> void:
	var now: bool = snap.get("seal_open", false)
	if open and not now and not quest.warming and below(main.walker.position):
		open = false
		quest.outside()
	open = now
	stair.visible = open
	for c: CollisionShape3D in stair.find_children("*", "CollisionShape3D", true, false):
		c.set_deferred("disabled", not open)
	main.dune.pit(Rect2(PIT.position + Vector2(main.DESERT.x, main.DESERT.z), PIT.size), open)


func below(p: Vector3) -> bool:
	var q: Vector3 = p - main.DESERT
	if not open or absf(q.x - X) > HALF or q.z < 143.2 or q.z > PIT.end.y + 0.2:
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


func tick(_dt: float) -> void:
	var p: Vector3 = main.walker.position
	dark = 1.0 - smoothstep(0.08, 1.2, p.z - main.DESERT.z - DOOR + STEP) if below(p) else 0.0
