extends "res://main.gd"
# The test place of the town kit: the highland as it is, but instead of its town (town/towns.json) one house of each plan near the start.
# uv run play.py town: walk round and through them, begins in front of the cottage. E opens the door one looks at.
# uv run play.py town --pics DIR --views cottage,two@176    pictures; views: SPOTS, or those of main.gd, or HOUSE:x:y:z:from:far:eye
# ... --open 1   all doors, cupboards and chests open. --shutters 0   all of them shut. --curtains 0   all drawn, 0.5: half. --hill 140,-250,90   the second house at another place (x, z, turn), to see it on a slope
# uv run play.py town --measure 1 --views many,over,lane,room --many 40   as many houses as that, for timings
const HOMES := [
	["cottage", 2.0, 60.0, 248.0, ""],
	["two_floors", 31.0, 40.0, 285.0, ""],
	["cutter", 24.0, 74.0, 200.0, ""],
	["smithy", -24.0, 70.0, 235.0, ""]
]  # what, x, z, turn in degrees, color of the plaster
const SPOTS := {  # house, the point one looks at (in the house: x along the ridge, y over the floor, z to the front), from which side (degrees, 0: the front, + right), how far, eye over the ground
	"cottage": [0, 0, 3.0, 0, 32, 17, 1.7],
	"cottage_left": [0, 0, 3.0, 0, -35, 17, 1.7],
	"cottage_side": [0, 0, 3.0, 0, 90, 17, 1.7],
	"cottage_back": [0, 0, 3.0, 0, 212, 17, 1.7],
	"cottage_5": [0, -1, 2.2, 3.6, 15, 5, 1.7],
	"cottage_far": [0, 0, 2.5, 0, 20, 48, 1.7],
	"cottage_roof": [0, 1.0, 5.4, 2.4, 25, 5, 6.0],
	"cottage_gable": [0, 6.2, 4.4, 0, 80, 6.0, 1.7],
	"wall": [0, 0.0, 1.5, 3.85, 10, 2, 1.5],
	"door": [0, -2.4, 1.5, 3.8, 12, 3.4, 1.7],
	"window": [0, 2.4, 1.8, 3.8, 15, 2.4, 1.6],
	"foot": [0, 6.0, 0.1, 3.6, 50, 3.5, 1.3],
	"pile": [0, -4.8, 0.5, 4.1, 20, 2.6, 1.5],
	"two": [1, 0, 5.2, 0, 32, 21, 1.7],
	"two_left": [1, 0, 5.2, 0, -38, 21, 1.7],
	"two_side": [1, 0, 5.2, 0, 90, 21, 1.7],
	"two_back": [1, 0, 5.2, 0, 215, 21, 1.7],
	"two_5": [1, -1, 3.0, 4.8, 12, 7, 1.7],
	"two_far": [1, 0, 4, 0, 25, 64, 1.7],
	"two_roof": [1, -2.4, 9.2, 3.4, 20, 5, 9.6],
	"two_door": [1, -2.4, 1.5, 5.0, 8, 3.2, 1.7],
	"two_upper": [1, 0.0, 5.2, 5.0, 10, 3.6, 5.0],
	"two_window": [1, 4.8, 1.8, 5.0, 12, 2.4, 1.6],
	"two_foot": [1, 6.0, -0.2, 4.8, 45, 4, 1.5],
	"lantern": [1, -0.98, 2.1, 5.4, 30, 1.6, 1.9],
	"both": [0, 14, 3, 4, 5, 38, 1.7],
	"cutter": [2, 0, 4.2, 3, -38, 23, 1.7],
	"cutter_right": [2, 0, 4.2, 3, 28, 19, 1.7],
	"cutter_back": [2, 0, 4.2, 0, 200, 20, 1.7],
	# the rooms: eye below zero is over the floor of the house
	"hearth": [0, -4.8, 1.1, 0.0, 78, 3.9, -1.7],
	"room": [0, -4.2, 1.0, -1.4, 58, 4.4, -1.7],
	"room_2": [0, -1.6, 1.0, 0.4, -62, 3.4, -1.7],
	"room_3": [0, -2.2, 0.9, -2.6, 8, 5.6, -1.7],
	"chamber": [0, 3.6, 0.8, 0.8, -50, 3.6, -1.7],
	"stairs": [0, 1.6, 1.5, -1.2, 62, 4.0, -1.7],
	"loft": [0, -3.4, 4.3, 0.0, 76, 5.2, -5.3],
	"loft_2": [0, 3.4, 4.3, 0.4, -84, 5.2, -5.3],
	"kitchen": [1, -3.6, 1.0, -0.8, 40, 5.4, -1.7],
	"kitchen_2": [1, -0.3, 1.1, 1.6, -132, 5.6, -1.7],
	"kitchen_3": [1, -1.0, 1.1, -3.4, -22, 6.6, -1.7],
	"pot": [1, -4.7, 0.75, 0.0, 66, 2.2, -1.5],
	"table": [1, -0.4, 0.75, 3.0, 205, 2.6, -1.7],
	"dye": [1, 4.2, 0.9, -2.6, -62, 3.0, -1.7],
	"shop": [1, 3.6, 0.9, 1.6, -40, 3.2, -1.7],
	"bedroom": [1, -4.2, 4.3, 2.0, 160, 4.0, -5.3],
	"nursery": [1, -3.2, 4.3, -1.6, -20, 3.4, -5.3],
	"loom": [1, 1.6, 4.5, 2.4, 118, 4.0, -5.3],
	"loom_2": [1, 3.6, 4.5, 1.4, -152, 3.6, -5.3],
	"landing": [1, 0.6, 5.2, -1.6, 68, 5.0, -5.3],
	"slates_loft": [1, -2.6, 8.2, 1.4, 78, 5.6, -8.9],
	"slates_loft_2": [1, 3.0, 8.2, 1.0, -98, 5.8, -8.9],
	"cutters_room": [2, -3.4, 1.0, 1.2, 128, 5.2, -1.7],
	"cutters_room_2": [2, -0.6, 1.0, 0.8, -96, 4.8, -1.7],
	"herbs": [2, 4.2, 1.0, -0.6, -40, 3.6, -1.7],
	"soup": [2, 1.2, 1.1, 9.0, 186, 4.9, -1.7],
	"soup_2": [2, 1.3, 1.0, 5.2, -14, 3.6, -1.7],
	"shed": [2, -7.2, 0.9, -1.4, 2, 3.6, -1.7],
	"upper": [2, -3.2, 4.3, 2.4, 205, 2.3, -5.3],
	"passage": [2, -1.5, 4.8, -1.6, 82, 6.6, -5.3],
	"child": [2, 4.4, 4.2, 2.2, 215, 2.2, -5.3],
	"smithy": [3, 0.6, 2.6, 0, 18, 17, 1.7],
	"smithy_left": [3, -2, 1.6, 2, -32, 15, 1.7],
	"forge": [3, -1.4, 1.1, 0.2, 62, 3.6, -1.7],
	"kiln": [3, 6.5, 0.8, 3.2, 14, 5.0, 1.7],
	"bloomery": [3, -6.0, 0.8, 3.2, 18, 4.2, 1.7],
	"through": [0, -2.4, 1.1, 0.0, 8, 7.5, 1.7],
	"look_in": [0, -4.8, 1.6, 2.4, 12, 3.0, 1.7],
	"look_out": [1, 0.0, 1.7, 5.0, 196, 5.2, -1.7]
}
const TOWN := {"many": [0, 178, 1.7, 0, 2], "over": [-105, 160, 14, -38, -8], "lane": [-90, 59, 1.7, -90, 3]}  # with --many 40: x, z, eye, turn, tilt as in main.gd


func homes() -> Dictionary:
	var all := HOMES.duplicate(true)
	if args.has("hill"):  # x,z,turn: the second house somewhere else, on a slope for example
		var q: PackedStringArray = args.hill.split(",")
		for i in 3:
			all[1][i + 1] = float(q[i])
	return {"houses": rows(int(args.many)) if args.has("many") else all, "paths": []}


static func rows(many: int) -> Array:  # a town only for timings
	var all := []
	for i in many:
		var row := i / 8
		all.append(
			[
				["cottage", "two_floors", "cutter"][(i * 5 + row) % 3],
				-86.0 + 24.0 * (i % 8) + 1.5 * sin(i * 2.3),
				45.0 + 27.0 * row,
				180.0 * (row % 2) + 8.0 * sin(i * 1.7),
				["", "#d2c4a6", "#b59372", "#c6b8a2"][i % 4]
			]
		)
	return all


func has_view(n: String) -> bool:  # seven numbers: the house, then as in SPOTS
	if TOWN.has(n):
		return args.has("many")
	var house := int(SPOTS[n][0]) if SPOTS.has(n) else int(n.get_slice(":", 0)) if numbers(n, 7) else -1
	return house >= 0 and house < (int(args.many) if args.has("many") else HOMES.size()) or house < 0 and super(n)


func view(n: String) -> Array:
	if TOWN.has(n):
		return TOWN[n]
	var s: Array
	if SPOTS.has(n):
		s = SPOTS[n]
	elif n.count(":") == 6:
		s = Array(n.split(":")).map(func(k: String) -> float: return float(k))
	else:
		return super(n)
	var at: Transform3D = town.standing[int(s[0])].at
	var to := at * Vector3(s[1], s[2], s[3])
	var a := deg_to_rad(s[4])
	var eye := to + at.basis * Vector3(sin(a), 0, cos(a)) * float(s[5])
	var high := ground_at(eye.x, eye.z)
	eye.y = high + float(s[6]) if s[6] > 0.0 else at.origin.y - float(s[6])  # below zero: over the floor of the house
	var look_ := to - eye
	return [
		eye.x, eye.z, eye.y - high, rad_to_deg(atan2(-look_.x, -look_.z)), rad_to_deg(atan2(look_.y, Vector2(look_.x, look_.z).length()))
	]


func moved(eye: Vector3) -> void:
	super(eye)
	if args.has("count") and town:
		count.call_deferred(eye)


func count(eye: Vector3) -> void:  # --measure 1 --count 1: which part of the town brings how many triangles into the picture, and how many single shapes
	var cam: Camera3D = (get_children().filter(func(n: Node) -> bool: return n is SubViewport)[-1] as SubViewport).get_camera_3d()
	var walls := cam.get_frustum()
	var sum := {}
	for e: GeometryInstance3D in town.find_children("*", "GeometryInstance3D", true, false):
		if e.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or not e.is_visible_in_tree():
			continue
		var box := e.global_transform * e.get_aabb()
		var d := eye.distance_to(box.get_center())
		if e.visibility_range_end > 0.0 and d > e.visibility_range_end or d < e.visibility_range_begin:
			continue
		if walls.any(func(p: Plane) -> bool: return range(8).all(func(i: int) -> bool: return p.is_point_over(box.get_endpoint(i)))):
			continue
		var m: Mesh = e.multimesh.mesh if e is MultiMeshInstance3D else (e as MeshInstance3D).mesh
		var many: int = e.multimesh.instance_count if e is MultiMeshInstance3D else 1
		var part: String = e.get_meta("part", "?")
		var was: Array = sum.get(part, [0, 0.0])
		sum[part] = [was[0] + 1, was[1] + many * m.surface_get_array_index_len(0) / 3e6 if m is ArrayMesh else was[1]]
	var names := sum.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return sum[a][1] > sum[b][1])
	print(
		"count at %.0f %.0f: " % [eye.x, eye.z],
		", ".join(names.map(func(n: String) -> String: return "%s %.2f (%d)" % [n, sum[n][1], sum[n][0]]))
	)


func play(id := 1) -> void:
	super(id)
	if id != 1 or args.has("at"):
		return
	var at: Transform3D = town.standing[0].at
	var p := at * Vector3(-1.0, 0, 17)
	walker.position = Vector3(p.x, ground_at(p.x, p.z) + 0.05, p.z)
	walker.step_y = walker.position.y
	walker.turn = at.basis.get_euler().y
	walker.reset_physics_interpolation()
