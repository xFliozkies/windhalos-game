extends "res://remembrance/quest.gd".Part
# What lies beneath the sand, a space of its own (SANCTUARY in main.gd). So far: the vestibule, x -4 to 4, z -4 to 4, and the way out at its south side.
# Everything wears the "hall" look of the kit: no sky, no sun, only candles. Everything counts from the middle of the space.
const Desert := preload("desert.gd")
const HIGH := 3.0
const FLAMES := [
	Vector3(-3.3, 0, -3.2),
	Vector3(3.3, 0, -3.2),
	Vector3(-3.3, 0, 0.6),
	Vector3(3.3, 0, 0.6),
	Vector3(-1.75, 0, 3.4),
	Vector3(1.75, 0, 3.4)
]


func _init() -> void:
	space = 3


func _ready() -> void:
	position = main.SANCTUARY
	# the floor of all rooms, there before anything can be seen: nobody ever falls
	var body := StaticBody3D.new()
	var floor_ := BoxShape3D.new()
	floor_.size = Vector3(400, 2, 260)
	shape(body, floor_, Transform3D(Basis(), Vector3(90, -1, -30)))
	add_child(body)


func plan() -> void:
	for x: float in [-3.0, -1.0, 1.0, 3.0]:
		for z: float in [-3.0, -1.0, 1.0, 3.0]:
			var tiles := "Mosaic_2m" if absf(x) < 2.0 and absf(z) < 2.0 else "Flagstone_2m"
			jobs.append(put.bind(tiles, Vector3(x, 0, z), 0.0, false))
			jobs.append(put.bind("Flagstone_2m", Vector3(x, HIGH + 0.12, z)))
		jobs.append(put.bind("Plaster_Wall_2m", Vector3(x, 0, -4.06)))
		for s: float in [-1.0, 1.0]:
			jobs.append(put.bind("Plaster_Wall_2m", Vector3(s * 4.06, 0, x), -90.0 * s))
	# the way out: a low dark door, as wide and as high as the one at the foot of the stair
	for s: float in [-1.0, 1.0]:
		jobs.append(put.bind("Plaster_Wall_2m", Vector3(s * 2.0, 0, 4.06), 180.0))
		jobs.append(put.bind("Plaster_Wall_2m", Vector3(s * 3.2, 0, 4.07), 180.0))
		jobs.append(put.bind("Plaster_Wall_2m", Vector3(s * (Desert.HALF + 0.12), 0, 5.06), -90.0 * s))
	jobs.append(put.bind("Plaster_Wall_2m", Vector3(0, 1.98, 4.06), 180.0))
	jobs.append(put.bind("Plaster_Wall_2m", Vector3(0, 0, 6.2), 180.0))
	jobs.append(night.bind(Vector3(0, 0, Desert.INNER + Desert.STEP + 0.15), Vector2(2.2, 2.1)))
	jobs.append(put.bind("Flagstone_2m", Vector3(0, 0, 5.0), 0.0, false))
	jobs.append(put.bind("Flagstone_2m", Vector3(0, 2.1, 5.2)))
	for i in FLAMES.size():
		jobs.append(put.bind("Beeswax_Candles" if i < 2 else "Pierced_Lantern", FLAMES[i], i * 50.0, false))
	jobs.append(light)


func light() -> void:
	var lamps := PackedVector4Array()
	lamps.resize(12)
	for i in FLAMES.size():
		var p: Vector3 = FLAMES[i] + main.SANCTUARY + Vector3.UP * 0.36
		lamps[i] = Vector4(p.x, p.y, p.z, fposmod(i * 0.381 + 0.13, 1.0))
	quest.kit.light("hall", {"lamps": lamps})


func tick(_dt: float) -> void:
	var p: Vector3 = main.walker.position - main.SANCTUARY
	dark = 1.0 - smoothstep(0.08, 1.2, Desert.INNER + Desert.STEP - p.z) if absf(p.x) < Desert.HALF else 0.0
