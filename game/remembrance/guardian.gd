extends Node3D
# The guardian of the sanctuary, only what one sees: a robed giant of sandstone, about five metres, with sun armor of bronze and a warm light in the chest.
# STAND-IN, made here by script until there is a sculpted model. What a real one would take stands in quest.json, script_made. Whoever replaces it keeps what is listed below.
#     begin()              the shape is worked out on threads, then "done"
#     dress(kit, look)     small jobs, one after the other: its surfaces, in the light of that room; the suns on chest and shoulders are things of the kit
#     be("offer")          stands so at once
#     go("kneel", 3.0)     goes over into it, in so many seconds
#     fade(1.0, 1.5)       comes or goes without a movement
#     tick(dt, calm, eye)  each frame while it can be seen. eye: whom it looks at, or Vector3.INF
# Poses: sleep (under the floor), wake (stands), kneel, offer (open hands before it), rest (kneels, the hands lowered).
# It looks to +z. How it is made: every part is a rule that says how far a point is from its surface; from that comes a net of triangles (net()), and each point hangs on the bones nearest to it.
const Threads := preload("threads.gd")
const SHADER := preload("res://shaders/remembrance_guardian.gdshader")  # never loaded on a thread, see SHADERS in kit.gd
# name of a bone: [parent, where it turns], in the pose the shape is made in: the knees half bent, so that neither standing nor kneeling pulls much at the cloth. R is L mirrored
const HIP := Vector3(0.36, 2.10, 0.0)
const KNEE := Vector3(0.42, 1.02, 0.19)
const ANKLE := Vector3(0.42, 0.31, -0.52)
const SHOULDER := Vector3(0.80, 3.50, 0.0)
const ELBOW := Vector3(1.03, 2.48, 0.0)
const WRIST := Vector3(1.03, 1.81, 0.67)
const JOINTS := {
	"Hips": ["", Vector3(0, 2.10, 0)],
	"Chest": ["Hips", Vector3(0, 2.45, 0)],
	"Head": ["Chest", Vector3(0, 3.86, 0.06)],
	"PadL": ["Chest", SHOULDER],
	"ArmL": ["Chest", SHOULDER],
	"ForeL": ["ArmL", ELBOW],
	"HandL": ["ForeL", WRIST],
	"ThighL": ["Hips", HIP],
	"ShinL": ["ThighL", KNEE],
	"PadR": ["Chest", SHOULDER],
	"ArmR": ["Chest", SHOULDER],
	"ForeR": ["ArmR", ELBOW],
	"HandR": ["ForeR", WRIST],
	"ThighR": ["Hips", HIP],
	"ShinR": ["ThighR", KNEE],
}
# how far it is raised out of the floor; how far the chest and the face lean forward; thigh forward and shin back from hanging down; the left wrist, from the middle between the knees; how far the fingers point down; how much light. Metres and degrees
const POSES := {
	"sleep": [-5.4, 4.0, 42.0, 0.0, 4.0, 1.10, 1.80, 0.22, 78.0, 0.0],
	"wake": [0.0, 3.0, 16.0, 6.0, 22.0, 1.12, 1.82, 0.30, 74.0, 1.0],
	"kneel": [0.0, 9.0, 24.0, 24.0, 88.0, 0.86, 1.02, 0.80, 34.0, 1.0],
	"offer": [0.0, 24.0, 34.0, 24.0, 88.0, 0.25, 1.08, 1.24, -4.0, 1.0],
	"rest": [0.0, 13.0, 30.0, 24.0, 88.0, 0.36, 0.98, 0.98, 4.0, 0.7],
}
const STONE := 0.0  # what a point is made of
const BRONZE := 1.0
const GOLD := 2.0
const GLOW := 3.0
const CORE := Vector3(0, 3.12, 0.60)  # the light in the chest
static var _shape: ArrayMesh  # made once in a game: whoever goes into another world finds it ready
static var _shaders: Array[Shader] = []
signal made
var done := false
var pose := ""
var seen := 1.0  # 0: gone
var skeleton := Skeleton3D.new()
var body: MeshInstance3D
var suns: Array[Node3D] = []
var skins: Array[ShaderMaterial] = []
var clear: Array[ShaderMaterial] = []  # the same while it fades
var held := 0.0  # how strongly the shard in its hands shines on it
var held_at := Vector3.ZERO  # in the world
var _values: Array = POSES.sleep
var _from: Array = POSES.sleep
var _k := 1.0
var _long := 1.0
var _fade_to := 1.0
var _fade_by := 1.0
var _look := 0.0
var _time := 0.0
var _group := -1
var _task := -1
var _parts := {}
var _mesh: ArrayMesh  # on the way from the thread
var _lock := Mutex.new()
var _grain := FastNoiseLite.new()


func _init() -> void:
	_grain.seed = 7
	_grain.frequency = 2.6
	visible = false
	add_child(skeleton)
	for n: String in JOINTS:
		var i := skeleton.add_bone(n)
		var up: String = JOINTS[n][0]
		if up != "":
			skeleton.set_bone_parent(i, skeleton.find_bone(up))
		skeleton.set_bone_rest(i, Transform3D(Basis(), at(n) - (at(up) if up != "" else Vector3.ZERO)))
	skeleton.reset_bone_poses()


static func at(bone: String) -> Vector3:
	var p: Vector3 = JOINTS[bone][1]
	return Vector3(-p.x, p.y, p.z) if bone.ends_with("R") else p


# ---- made beside the game
func begin() -> void:
	if _group >= 0 or done or _shape:
		return
	var jobs: Array[Callable] = [
		_shade,
		_part.bind("body", _robe, AABB(Vector3(-1.15, -0.1, -1.05), Vector3(2.3, 4.2, 1.9)), 0.056, STONE, false),
		_part.bind("arm", _sleeve, AABB(Vector3(0.40, 1.50, -0.45), Vector3(1.05, 2.4, 1.45)), 0.046, STONE, true),
		_part.bind("hand", _hand, AABB(Vector3(-0.35, -0.25, -0.25), Vector3(0.80, 0.65, 1.20)), 0.0225, STONE, true),
		_part.bind("head", _head, AABB(Vector3(-0.50, 3.55, -0.60), Vector3(1.0, 1.3, 1.15)), 0.0245, STONE, false),
		_part.bind("pad", _pad, AABB(Vector3(0.20, 2.85, -0.65), Vector3(1.25, 1.35, 1.30)), 0.024, BRONZE, true),
		_part.bind("cuff", _cuff, AABB(Vector3(0.62, 1.60, -0.10), Vector3(0.82, 1.0, 1.0)), 0.027, BRONZE, true),
		_part.bind("plate", _plate, AABB(Vector3(-0.75, 2.60, 0.0), Vector3(1.5, 1.15, 0.75)), 0.036, BRONZE, false),
		_part.bind("belt", _belt, AABB(Vector3(-0.85, 2.05, -0.70), Vector3(1.7, 0.55, 1.35)), 0.036, BRONZE, false),
		_part.bind("collar", _collar, AABB(Vector3(-0.65, 3.40, -0.60), Vector3(1.3, 0.65, 1.2)), 0.029, BRONZE, false),
		_part.bind("band", _band, AABB(Vector3(-0.55, 3.85, -0.05), Vector3(1.1, 1.0, 0.35)), 0.0185, BRONZE, false),
		_rays,
		_lights
	]
	_group = Threads.begin(jobs)


func _process(_dt: float) -> void:
	if _shape and _task < 0:
		_dressed()
	elif _group >= 0 and WorkerThreadPool.is_group_task_completed(_group):
		WorkerThreadPool.wait_for_group_task_completion(_group)
		_group = -1
		_task = WorkerThreadPool.add_task(_join, true)  # before all that still waits: the quest is not whole without it
	elif _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_shape = _mesh


func _dressed() -> void:
	body = MeshInstance3D.new()
	body.mesh = _shape
	body.skin = skeleton.create_skin_from_rest_transforms()
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.custom_aabb = AABB(Vector3(-2.2, -5.5, -2.0), Vector3(4.4, 11.5, 4.6))
	skeleton.add_child(body)
	body.skeleton = NodePath("..")
	done = true
	set_process(false)
	made.emit()


func _exit_tree() -> void:
	Threads.over = true
	if _group >= 0:
		Threads.finish_group(_group)
		_group = -1
	if _task >= 0:
		Threads.finish(_task)
		_task = -1


func _shade() -> void:  # one file, two shaders: solid, and for the fade
	var solid: Shader = SHADER
	var thin := Shader.new()
	thin.code = solid.code.replace("//FADES", "#define FADES")
	for s: Shader in [solid, thin]:
		s.get_shader_uniform_list()
		_shaders.append(s)


# ---- the rules of the shape
static func soft(a: float, b: float, k: float) -> float:  # both together, without an edge between them
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25


static func rod(p: Vector3, a: Vector3, b: Vector3, ra: float, rb: float) -> float:
	var on := b - a
	var h := clampf((p - a).dot(on) / on.length_squared(), 0.0, 1.0)
	return p.distance_to(a + on * h) - lerpf(ra, rb, h)


static func egg(p: Vector3, c: Vector3, r: Vector3) -> float:
	var q := (p - c) / r
	var k := q.length()
	return k * (k - 1.0) / maxf((q / r).length(), 0.0001)


func _robe(p: Vector3) -> float:
	var q := Vector3(absf(p.x), p.y, p.z)
	var d := 9.0
	if p.y > 1.7:
		d = egg(p, Vector3(0, 3.16, 0.02), Vector3(0.74, 0.62, 0.47))
		d = soft(d, egg(p, Vector3(0, 2.58, 0.03), Vector3(0.56, 0.62, 0.42)), 0.25)
		d = soft(d, rod(q, Vector3(0, 3.60, -0.08), Vector3(0.74, 3.48, -0.03), 0.30, 0.29), 0.22)
		d = soft(d, rod(p, Vector3(0, 3.6, 0), Vector3(0, 4.0, 0.08), 0.25, 0.20), 0.15)
		d = soft(d, egg(p, Vector3(0, 2.12, 0.0), Vector3(0.70, 0.48, 0.52)), 0.25)
	if p.y < 3.0:
		var legs := rod(q, HIP, KNEE, 0.40, 0.35)
		legs = soft(legs, rod(q, KNEE, ANKLE, 0.34, 0.33), 0.15)
		legs = soft(legs, rod(p, Vector3(0, 2.0, 0.08), Vector3(0, 1.05, 0.22), 0.42, 0.33), 0.28)
		legs = soft(legs, rod(p, Vector3(0, 1.02, 0.14), Vector3(0, 0.34, -0.50), 0.31, 0.32), 0.28)
		d = soft(d, legs, 0.24)
	if d > 0.25:
		return d
	# cloth: long folds that hang from the belt, slanting ones over the breast
	var low := 1.0 - smoothstep(1.5, 2.35, p.y)
	if low > 0.0:
		var turn := sqrt(p.x * p.x + 0.004) * 17.0 + p.z * 7.0  # not an angle: that would run together in one point under the hem
		var hang := sin(turn + sin(p.y * 1.7) * 0.9) + 0.5 * sin(turn * 2.3 - p.y * 1.3)
		d -= 0.034 * low * hang
	if p.y > 2.2:
		var over := sin((p.x * 0.8 + p.y * 1.25) * 12.0 + p.z * 4.0 + sin(p.x * 5.0) * 0.6)
		d -= 0.017 * over * smoothstep(2.2, 2.5, p.y) * (1.0 - smoothstep(3.5, 3.8, p.y))
	return d - 0.016 * _grain.get_noise_3dv(p)


func _sleeve(p: Vector3) -> float:
	var d := rod(p, SHOULDER, ELBOW, 0.33, 0.27)
	d = soft(d, rod(p, ELBOW, WRIST, 0.27, 0.19), 0.12)
	if d > 0.2:
		return d
	var near := exp(-p.distance_squared_to(ELBOW) * 5.0)  # it wrinkles where the arm bends
	d -= 0.022 * sin((p.y - p.z) * 24.0 + p.x * 7.0) * (0.35 + near)
	return d - 0.012 * _grain.get_noise_3dv(p + Vector3(5, 0, 0))


func _hand(p: Vector3) -> float:  # by itself, from the wrist: the fingers to +z, the palm up, the thumb to +x. Open, a little hollow
	var b := (p - Vector3(0, 0.0, 0.24)).abs() - Vector3(0.165, 0.035, 0.18)
	var d := Vector3(maxf(b.x, 0), maxf(b.y, 0), maxf(b.z, 0)).length() + minf(maxf(b.x, maxf(b.y, b.z)), 0.0) - 0.055
	d = soft(d, rod(p, Vector3(0, -0.01, -0.22), Vector3(0, -0.01, 0.12), 0.150, 0.135), 0.10)
	var fingers := 9.0
	for i in 4:
		var x := -0.168 + 0.112 * i
		var long: float = [0.26, 0.33, 0.36, 0.32][i]
		var a := Vector3(x, 0.005, 0.42)
		var m := Vector3(x * 1.08, 0.035, 0.42 + long * 0.52)
		var e := Vector3(x * 1.06, 0.125, 0.42 + long * 0.92)
		fingers = minf(fingers, soft(rod(p, a, m, 0.060, 0.053), rod(p, m, e, 0.054, 0.040), 0.02))
	d = soft(d, fingers, 0.035)
	var thumb := soft(
		rod(p, Vector3(0.15, 0.0, 0.10), Vector3(0.285, 0.05, 0.27), 0.082, 0.062),
		rod(p, Vector3(0.285, 0.05, 0.27), Vector3(0.315, 0.125, 0.40), 0.062, 0.045),
		0.02
	)
	d = soft(d, thumb, 0.05)
	d = -soft(-d, egg(p, Vector3(0.0, 0.155, 0.24), Vector3(0.17, 0.115, 0.20)), 0.05)
	return d - 0.005 * _grain.get_noise_3dv(p * 2.5)


func _hood(p: Vector3) -> float:
	return egg(p, Vector3(0, 4.13, -0.06), Vector3(0.40, 0.60, 0.40))


func _head(p: Vector3) -> float:  # a quiet face without a mouth: brow, nose, a long pointed beard; a hood round it
	var q := Vector3(absf(p.x), p.y, p.z)
	var d := egg(p, Vector3(0, 4.20, 0.07), Vector3(0.255, 0.36, 0.285))
	d = soft(d, rod(p, Vector3(0, 4.00, 0.20), Vector3(0, 3.68, 0.36), 0.165, 0.035), 0.10)
	d = soft(d, rod(q, Vector3(0.0, 4.300, 0.335), Vector3(0.18, 4.285, 0.245), 0.042, 0.032), 0.05)
	d = soft(d, rod(p, Vector3(0, 4.28, 0.350), Vector3(0, 4.07, 0.395), 0.030, 0.046), 0.05)
	d = soft(d, rod(q, Vector3(0.11, 4.08, 0.27), Vector3(0.19, 4.14, 0.20), 0.05, 0.05), 0.08)
	d = -soft(-d, egg(q, Vector3(0.108, 4.215, 0.350), Vector3(0.082, 0.040, 0.075)), 0.03)
	if p.y < 4.02 and p.z > 0.1:  # the beard, in strands
		d -= 0.010 * sin(p.x * 62.0) * smoothstep(4.02, 3.92, p.y)
	var hood := _hood(p)
	hood -= 0.012 * sin(atan2(p.x, p.y - 3.9) * 17.0) * smoothstep(0.15, -0.05, p.z)
	var shell := maxf(maxf(hood, -(hood + 0.055)), p.z - 0.14 - 0.05 * sin(p.y * 3.0))
	return soft(d, shell, 0.03) - 0.006 * _grain.get_noise_3dv(p * 1.7)


const PAD := Vector3(0.88, 3.52, 0.0)
const PAD_UP := Vector3(0.62, 0.78, 0.0)


func _pad(p: Vector3) -> float:  # four plates, each ends in a thick round rim
	var way := (p - PAD) / Vector3(0.47, 0.43, 0.50)
	var a := acos(clampf(way.normalized().dot(PAD_UP.normalized()), -1.0, 1.0)) / 0.46
	var rim := (a - floorf(a) - 0.84) / 0.13
	var d := absf(egg(p, PAD, Vector3(0.47, 0.43, 0.50)) - 0.036 * exp(-rim * rim) + 0.008 * a) - 0.028
	return maxf(d, (a - 3.75) * 0.20)


func _along(p: Vector3) -> Vector2:  # on the forearm: how far along, metres; how far from its middle line
	var on := (WRIST - ELBOW).normalized()
	var t := (p - ELBOW).dot(on)
	return Vector2(t, p.distance_to(ELBOW + on * t))


func _cuff(p: Vector3) -> float:
	var q := _along(p)
	var r := lerpf(0.300, 0.222, q.x / 0.95)
	var edge := maxf(smoothstep(0.07, 0.03, absf(q.x - 0.34)), smoothstep(0.07, 0.03, absf(q.x - 0.88)))
	return maxf(absf(q.y - r - 0.012 * edge) - 0.026 - 0.012 * edge, absf(q.x - 0.61) - 0.30)


func _plate(p: Vector3) -> float:  # over the breast, as if the robe had grown it
	var region := egg(p, Vector3(0, 3.17, 0.42), Vector3(0.63, 0.45, 0.55))
	if region > 0.2:
		return region
	var edge := smoothstep(-0.075, -0.045, region)
	return maxf(absf(_robe(p) - 0.045) - 0.026 - 0.014 * edge, region)


func _belt(p: Vector3) -> float:
	var region := absf(p.y - 2.32 + 0.10 * p.z) - 0.115
	if region > 0.2:
		return region
	var edge := smoothstep(-0.045, -0.025, region)
	return maxf(absf(_robe(p) - 0.040) - 0.034 - 0.014 * edge, region)


func _collar(p: Vector3) -> float:  # a broad ring round the neck, lower before the breast
	var r := Vector2(p.x, (p.z - 0.01) * 1.10).length()
	var y := p.y - 3.80 + 0.20 * p.z + (r - 0.33) * 0.62
	var edge := maxf(smoothstep(0.045, 0.02, absf(r - 0.52)), smoothstep(0.045, 0.02, absf(r - 0.25)))
	return maxf(absf(y) * 0.85 - 0.030 - 0.014 * edge, absf(r - 0.385) - 0.150)


func _band(p: Vector3) -> float:  # round the opening of the hood; the rays stand on it
	return maxf(maxf(absf(_hood(p) - 0.012) - 0.030, absf(p.z - 0.115) - 0.050), 4.02 - p.y)


func _kind(n: String, p: Vector3) -> float:  # gold at the edges. The number runs evenly over the border, so that the line stays smooth between the points
	var inside := 0.0  # metres inside the gold
	match n:
		"pad":
			var way := (p - PAD) / Vector3(0.47, 0.43, 0.50)
			var a := acos(clampf(way.normalized().dot(PAD_UP.normalized()), -1.0, 1.0)) / 0.46
			inside = 0.21 * maxf(0.14 - absf(a - floorf(a) - 0.84), a - 3.70)
		"cuff":
			var q := _along(p)
			inside = 0.05 - minf(absf(q.x - 0.34), absf(q.x - 0.88))
		"plate":
			inside = egg(p, Vector3(0, 3.17, 0.42), Vector3(0.63, 0.45, 0.55)) + 0.055
		"belt":
			inside = absf(p.y - 2.32 + 0.10 * p.z) - 0.080
		"collar":
			var r := Vector2(p.x, (p.z - 0.01) * 1.10).length()
			inside = 0.038 - minf(absf(r - 0.52), absf(r - 0.25))
		"band":
			return GOLD
	return clampf(1.5 + inside * 12.0, BRONZE, GOLD)


# ---- which bones a point hangs on
static func off(p: Vector3, a: Vector3, b: Vector3) -> float:
	return rod(p, a, b, 0.0, 0.0)


func _hangs(n: String, p: Vector3) -> Dictionary:  # bone -> how much
	match n:
		"body", "plate", "belt":
			var out := {}
			var m := Vector3(-p.x, p.y, p.z)
			var from := {
				"Chest": off(p, Vector3(0, 2.75, 0), Vector3(0, 3.7, 0)),
				"Hips": off(p, Vector3(-0.3, 2.22, 0), Vector3(0.3, 2.22, 0)),
				"ThighL": off(p, HIP.lerp(KNEE, 0.25), KNEE),
				"ThighR": off(m, HIP.lerp(KNEE, 0.25), KNEE),
				"ShinL": off(p, KNEE, ANKLE),
				"ShinR": off(m, KNEE, ANKLE)
			}
			for b: String in from:
				out[b] = 1.0 / pow(from[b] * from[b] + 0.012, 2.2)
			return out
		"arm":
			var u := off(p, SHOULDER, ELBOW)
			var f := off(p, ELBOW, WRIST)
			return {"ArmL": 1.0 / pow(u * u + 0.004, 2.5), "ForeL": 1.0 / pow(f * f + 0.004, 2.5)}
		"collar":
			return {"Chest": 1.0}
		"band", "head", "rays", "eyes":
			return {"Head": 1.0}
		"core":
			return {"Chest": 1.0}
	return {{"hand": "HandL", "pad": "PadL", "cuff": "ForeL"}[n]: 1.0}


# ---- from the rule to a net of triangles: one point in each small cube the surface goes through, joined across every edge it cuts
static func net(f: Callable, box: AABB, cell: float) -> Array:
	const B := 4  # cubes in a block: far from the surface a whole block is asked only once
	var blocks := Vector3i((box.size / (cell * B)).ceil())
	var n := blocks * B + Vector3i.ONE
	var many := n.x * n.y * n.z
	var sx := 1
	var sy := n.x
	var sz := n.x * n.y
	var v := PackedFloat32Array()
	v.resize(many)
	v.fill(1.0)
	var got := PackedByteArray()
	got.resize(many)
	var live: Array[Vector3i] = []
	for bz in blocks.z:
		for by in blocks.y:
			for bx in blocks.x:
				var o := Vector3i(bx, by, bz) * B
				var d: float = f.call(box.position + (Vector3(o) + Vector3.ONE * B * 0.5) * cell)
				if absf(d) < cell * B * 1.25:
					live.append(o)
				elif d < 0.0:
					for z in range(o.z, o.z + B + 1):
						for y in range(o.y, o.y + B + 1):
							for x in range(o.x, o.x + B + 1):
								v[x + y * sy + z * sz] = -1.0
	for o in live:
		for z in range(o.z, o.z + B + 1):
			for y in range(o.y, o.y + B + 1):
				for x in range(o.x, o.x + B + 1):
					var i := x + y * sy + z * sz
					if got[i] == 0:
						got[i] = 1
						v[i] = f.call(box.position + Vector3(x, y, z) * cell)
	var points := PackedVector3Array()
	var number := PackedInt32Array()
	number.resize(many)
	number.fill(-1)
	var cells: Array[Vector3i] = []
	var corner: Array[Vector3] = []
	var step := PackedInt32Array()
	for k in 8:
		corner.append(Vector3(k & 1, k >> 1 & 1, k >> 2 & 1))
		step.append((k & 1) * sx + (k >> 1 & 1) * sy + (k >> 2 & 1) * sz)
	var edges := []
	for a in 8:
		for axis: int in [1, 2, 4]:
			if not a & axis:
				edges.append([a, a | axis])
	for o in live:
		for z in range(o.z, o.z + B):
			for y in range(o.y, o.y + B):
				for x in range(o.x, o.x + B):
					var i := x + y * sy + z * sz
					var inside := 0
					for k in 8:
						if v[i + step[k]] < 0.0:
							inside += 1
					if inside == 0 or inside == 8:
						continue
					var sum := Vector3.ZERO
					var cuts := 0
					for e: Array in edges:
						var a := v[i + step[e[0]]]
						var b := v[i + step[e[1]]]
						if (a < 0.0) != (b < 0.0):
							sum += corner[e[0]].lerp(corner[e[1]], a / (a - b))
							cuts += 1
					number[i] = points.size()
					points.append(box.position + (Vector3(x, y, z) + sum / cuts) * cell)
					cells.append(Vector3i(x, y, z))
	var faces := PackedInt32Array()
	for c in cells:
		var i := c.x + c.y * sy + c.z * sz
		var in_ := v[i] < 0.0
		for axis: Array in [[sx, sy, sz, c.y, c.z], [sy, sz, sx, c.z, c.x], [sz, sx, sy, c.x, c.y]]:
			if axis[3] == 0 or axis[4] == 0 or in_ == (v[i + axis[0]] < 0.0):
				continue
			var p := number[i]
			var q := number[i - axis[1]]
			var r := number[i - axis[1] - axis[2]]
			var s := number[i - axis[2]]
			if p < 0 or q < 0 or r < 0 or s < 0:
				continue
			faces.append_array([p, r, q, p, s, r] if in_ else [p, q, r, p, r, s])
	return [points, faces]


func _part(n: String, f: Callable, box: AABB, cell: float, kind: float, both: bool) -> void:
	if DisplayServer.get_name() == "headless":  # nobody sees it: the same figure, only rough
		cell *= 2.5
	var made_ := net(f, box, cell)
	var points: PackedVector3Array = made_[0]
	var faces: PackedInt32Array = made_[1]
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in range(0, faces.size(), 3):  # each triangle by its size. Asking the rule once more for every point would take three times as long as all the rest
		var a := points[faces[i]]
		var k := (points[faces[i + 2]] - a).cross(points[faces[i + 1]] - a)
		for j in 3:
			normals[faces[i + j]] += k
	var dark := PackedFloat32Array()
	var kinds := PackedFloat32Array()
	for i in points.size():
		var p := points[i]
		var k := normals[i].normalized() if normals[i].length_squared() > 1e-14 else Vector3.UP
		normals[i] = k
		dark.append(0.25 + 0.75 * clampf(f.call(p + k * 0.11) / 0.11, 0.0, 1.0))  # less light comes into a hollow
		kinds.append(_kind(n, p) if kind == BRONZE else kind)
	if n == "hand":
		for i in points.size():
			points[i] += WRIST
	_keep(n, points, normals, faces, dark, kinds, both)


func _keep(
	n: String,
	points: PackedVector3Array,
	normals: PackedVector3Array,
	faces: PackedInt32Array,
	dark: PackedFloat32Array,
	kinds: PackedFloat32Array,
	both: bool
) -> void:
	var number := {}
	for b: String in JOINTS:
		number[b] = number.size()
	for side: String in ["L", "R"] if both else ["L"]:
		var turn := side == "R"
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var v := PackedVector3Array()
		var nr := PackedVector3Array()
		var tangents := PackedFloat32Array()
		var c := PackedColorArray()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var bones := PackedInt32Array()
		var shares := PackedFloat32Array()
		for i in points.size():
			var p := points[i]
			var k := normals[i]
			var on := _hangs(n, p)
			if turn:
				p.x = -p.x
				k.x = -k.x
			v.append(p)
			nr.append(k)
			var t := along(k)
			tangents.append_array([t.x, t.y, t.z, 1.0])
			c.append(Color(k.x * 0.5 + 0.5, k.y * 0.5 + 0.5, k.z * 0.5 + 0.5, dark[i]))
			uv.append(Vector2(p.x + (4.3 if turn else 0.0), p.y))  # where it was before any bone moved: from there comes the picture on it
			uv2.append(Vector2(p.z, kinds[i]))
			var names := on.keys()
			names.sort_custom(func(x: String, y: String) -> bool: return on[x] > on[y])
			names.resize(mini(names.size(), 4))
			var sum := 0.0
			for b: String in names:
				sum += on[b]
			for j in 4:
				var b: String = names[j] if j < names.size() else ""
				if turn and b.ends_with("L"):
					b = b.trim_suffix("L") + "R"
				bones.append(number[b] if b != "" else 0)
				shares.append(on[names[j]] / sum if b != "" else 0.0)
		var f := faces.duplicate()
		if turn:
			for i in range(0, f.size(), 3):
				var x := f[i]
				f[i] = f[i + 1]
				f[i + 1] = x
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = nr
		a[Mesh.ARRAY_TANGENT] = tangents
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_BONES] = bones
		a[Mesh.ARRAY_WEIGHTS] = shares
		a[Mesh.ARRAY_INDEX] = f
		_lock.lock()
		_parts[n + side] = a
		_lock.unlock()


static func along(n: Vector3) -> Vector3:  # the same as in the shader
	return (Vector3.UP.cross(n) if absf(n.y) < 0.95 else n.cross(Vector3.BACK)).normalized()


func _rays() -> void:  # nine rays on the hood: edges as sharp as cut stone, so not from a rule
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var faces := PackedInt32Array()
	for i in 9:
		var a := deg_to_rad(-76.0 + 19.0 * i)
		var up := Vector3(sin(a), cos(a), 0)
		var side := Vector3(cos(a), -sin(a), 0)
		var from := Vector3(0, 4.13, 0.115) + up * Vector2(0.40 * sin(a), 0.60 * cos(a)).length() * (0.86 if absf(a) > 0.5 else 0.95)
		var long: float = 0.50 - 0.05 * absf(i - 4.0)
		var ends := [from, from + up * long]
		var ring: Array[Vector3] = []
		var m := from + up * long * 0.62
		for k in 4:
			ring.append(m + side * [0.062, 0.0, -0.062, 0.0][k] + Vector3(0, 0, [0.0, 0.045, 0.0, -0.045][k]))
		var low: Array[Vector3] = []
		for k in 4:
			low.append(from + side * [0.034, 0.0, -0.034, 0.0][k] + Vector3(0, 0, [0.0, 0.030, 0.0, -0.030][k]))
		for k in 4:
			var r := (k + 1) % 4
			for t: Array in [[low[k], ring[r], ring[k]], [low[k], low[r], ring[r]], [ring[k], ring[r], ends[1]]]:
				var flat: Vector3 = (t[2] - t[0]).cross(t[1] - t[0]).normalized()
				if flat.dot((t[0] + t[1] + t[2]) / 3.0 - m) < 0.0:
					flat = -flat
					t = [t[0], t[2], t[1]]
				for p: Vector3 in t:
					faces.append(points.size())
					points.append(p)
					normals.append(flat)
	var dark := PackedFloat32Array()
	dark.resize(points.size())
	dark.fill(1.0)
	var kinds := dark.duplicate()
	kinds.fill(GOLD)
	_keep("rays", points, normals, faces, dark, kinds, false)


func _lights() -> void:  # the eyes and the light in the chest
	for q: Array in [
		["eyes", Vector3(0.106, 4.212, 0.288), Vector3(0.060, 0.024, 0.030), true], ["core", CORE, Vector3(0.105, 0.105, 0.075), false]
	]:
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 20
		ball.rings = 10
		var a := ball.get_mesh_arrays()
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var dark := PackedFloat32Array()
		var kinds := PackedFloat32Array()
		for i in a[Mesh.ARRAY_VERTEX].size():
			points.append(q[1] + a[Mesh.ARRAY_VERTEX][i] * q[2])
			normals.append((a[Mesh.ARRAY_NORMAL][i] / q[2]).normalized())
			dark.append(1.0)
			kinds.append(GLOW)
		_keep(q[0], points, normals, a[Mesh.ARRAY_INDEX], dark, kinds, q[3])


func _join() -> void:  # all of stone is one surface, all of metal the other
	var out := ImporterMesh.new()
	for names: Array in [["body", "arm", "hand", "head"], ["pad", "cuff", "plate", "belt", "collar", "band", "rays", "eyes", "core"]]:
		var all := []
		for n: String in names:
			for side: String in ["L", "R"]:
				if not _parts.has(n + side):
					continue
				var a: Array = _parts[n + side]
				if all.is_empty():
					all = a.duplicate(true)
					continue
				var from: int = all[Mesh.ARRAY_VERTEX].size()
				for k: int in [
					Mesh.ARRAY_VERTEX,
					Mesh.ARRAY_NORMAL,
					Mesh.ARRAY_TANGENT,
					Mesh.ARRAY_COLOR,
					Mesh.ARRAY_TEX_UV,
					Mesh.ARRAY_TEX_UV2,
					Mesh.ARRAY_BONES,
					Mesh.ARRAY_WEIGHTS
				]:
					all[k].append_array(a[k])
				var more := PackedInt32Array()
				for i: int in a[Mesh.ARRAY_INDEX]:
					more.append(i + from)
				all[Mesh.ARRAY_INDEX].append_array(more)
		out.add_surface(Mesh.PRIMITIVE_TRIANGLES, all)
	out.generate_lods(40, 60, [])
	_mesh = out.get_mesh()
	_parts.clear()


# ---- its surfaces
func dress(kit: Node, look: String) -> Array[Callable]:
	var out: Array[Callable] = []
	for surface: String in ["Limestone", "Bronze"]:
		for thin in 2:
			out.append(_surface.bind(kit, look, surface, thin))
	for q: Array in [
		["Solar_Seal", "Compass", "Chest", CORE - Vector3(0, 0, 0.035), Vector3(0, 0.05, 1), 0.27],
		["Plate_Sun", "Trigger", "PadL", PAD + Vector3(0.335, 0.345, 0.0), Vector3(0.66, 0.75, 0), 0.25],
		["Plate_Sun", "Trigger", "PadR", Vector3(-PAD.x - 0.335, PAD.y + 0.345, 0.0), Vector3(-0.66, 0.75, 0), 0.25],
		["Solar_Seal", "Compass", "Hips", Vector3(0, 2.27, 0.595), Vector3(0, 0.05, 1), 0.115]
	]:
		out.append(_sun.bind(kit, look, q))
	out.append(_wear)
	return out


func _surface(kit: Node, look: String, surface: String, thin: int) -> void:
	var from: ShaderMaterial = kit.mats[look][surface]
	var m := _paint(from, surface, thin)
	(clear if thin else skins).append(m)
	kit.mats[look]["Guardian_%s%d" % [surface, thin]] = m  # from now on kit.light() reaches it like everything of that room
	if thin:  # after the water first the depth alone, so that nothing of the inside shows, then the body, then the suns on it
		m.next_pass = _paint(from, surface, thin)
		m.next_pass.set_shader_parameter("only_depth", 1.0)
		m.next_pass.render_priority = 1
		m.render_priority = 2


func _paint(from: ShaderMaterial, surface: String, thin: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shaders[thin]
	for k: String in ["base", "relief", "orm"]:
		m.set_shader_parameter(k, from.get_shader_parameter(k))
	m.set_shader_parameter("metal", 1.0 if surface == "Bronze" else 0.0)
	return m


func _sun(kit: Node, look: String, q: Array) -> void:
	var of: Array = kit.things.get(q[0], []).filter(func(part: Dictionary) -> bool: return part.name == q[1])
	if of.is_empty():
		return
	var m := Node3D.new()  # only this one piece. Whoever frees the rest of a thing here makes the engine catch up on all that is new, at once
	var e := MeshInstance3D.new()
	e.mesh = of[0].mesh
	m.add_child(e)
	kit.wear(m, look)
	for i in e.mesh.get_surface_count():
		var worn: ShaderMaterial = e.get_surface_override_material(i)
		var key := "Guardian_%s" % worn.resource_name
		if not kit.mats[look].has(key):
			kit.mats[look][key] = worn.duplicate()
			kit.mats[look][key].render_priority = 3
		e.set_surface_override_material(i, kit.mats[look][key])
	add_child(m)
	var up: Vector3 = q[4].normalized()
	var side := up.cross(Vector3.BACK if absf(up.z) < 0.7 else Vector3.UP).normalized()
	m.set_meta("on", skeleton.find_bone(q[2]))
	m.set_meta("sits", Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3.ONE * q[5]), q[3] - at(q[2])))
	suns.append(m)


func _wear() -> void:
	if skins.is_empty() or body == null:
		return
	for i in 2:
		body.set_surface_override_material(i, clear[i] if seen < 1.0 else skins[i])
	for m in suns:
		(m.get_child(0) as GeometryInstance3D).transparency = 1.0 - smoothstep(0.0, 1.0, seen)


# ---- what it does
func be(n: String) -> void:
	pose = n
	_values = POSES[n]
	_k = 1.0
	_stand()


func go(n: String, seconds: float) -> void:
	pose = n
	_from = _values.duplicate()
	_k = 0.0
	_long = seconds


func fade(to: float, seconds: float) -> void:
	_fade_to = to
	_fade_by = 1.0 / seconds


func show_(much: float) -> void:  # at once
	seen = much
	_fade_to = much
	visible = much > 0.0
	_wear()


func moving() -> bool:
	return _k < 1.0 or seen != _fade_to


func joint(n: String) -> Vector3:  # in the world
	return global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(n)).origin


func core() -> Vector3:
	return global_transform * (skeleton.get_bone_global_pose(skeleton.find_bone("Chest")) * (CORE - at("Chest")))


func light() -> float:  # how bright the light in its chest is
	return _values[9] * seen


func tick(dt: float, calm: bool, eye := Vector3.INF) -> void:
	if seen != _fade_to:
		seen = move_toward(seen, _fade_to, dt * _fade_by)
		visible = seen > 0.0
		_wear()
	if not visible:
		return
	if _k < 1.0:
		_k = minf(_k + dt / _long, 1.0)
		var s := smoothstep(0.0, 1.0, _k)
		var to: Array = POSES[pose]
		_values = range(to.size()).map(func(i: int) -> float: return lerpf(_from[i], to[i], s))
	if not calm:
		_time += dt
		var want := 0.0
		if eye.is_finite() and pose != "sleep":  # it turns its face to whoever stands there, slowly and not far
			var q := global_transform.affine_inverse() * eye
			want = clampf(atan2(q.x, maxf(q.z, 0.3)), -0.5, 0.5) if q.z > 0.0 else 0.0
		_look = lerpf(_look, want, 1.0 - exp(-dt * 0.9))
	_stand()
	var c := core()
	var pulse := 1.0 if calm else 1.0 + 0.10 * sin(_time * 1.1)
	for m: ShaderMaterial in skins + clear + clear.map(func(x: ShaderMaterial) -> Material: return x.next_pass):
		m.set_shader_parameter("core_at", Vector4(c.x, c.y, c.z, light() * pulse))
		m.set_shader_parameter("held_at", Vector4(held_at.x, held_at.y, held_at.z, held))
		m.set_shader_parameter("seen", seen)


static func tilt(degrees: float) -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(degrees))


func _stand() -> void:  # from the ten numbers to the bones. Whatever they say, its knees or its hem touch the floor
	var v := _values
	var breath := sin(_time * 1.1) * float(v[9])
	var thigh := tilt(10.0 - v[3])
	var shin := tilt(v[4] - 45.0)
	var knee := thigh * (KNEE - HIP)
	var foot := knee + shin * (ANKLE - KNEE)
	var turns := {"Hips": Basis(), "Chest": tilt(v[1] + breath * 0.7)}
	var hips := Vector3(0, -minf(knee.y - 0.34, foot.y - 0.31) + v[0], 0)
	turns.Head = Basis(Vector3.UP, _look) * tilt(v[2] + breath * 0.5)
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		turns["Thigh" + side] = thigh
		turns["Shin" + side] = shin
		var a: Vector3 = hips + at("Chest") - at("Hips") + turns.Chest * (at("Arm" + side) - at("Chest"))
		var w := Vector3(s * v[5], v[6] + v[0] + breath * 0.012, v[7])
		var up := at("Fore" + side) - at("Arm" + side)
		var fore := at("Hand" + side) - at("Fore" + side)
		var far := clampf(a.distance_to(w), 0.4, (up.length() + fore.length()) * 0.985)
		var on := a.direction_to(w)
		var x := (up.length_squared() - fore.length_squared() + far * far) / (2.0 * far)
		var pole := Vector3(s, -0.15, -0.55)
		pole = (pole - on * pole.dot(on)).normalized()
		var elbow := on * x + pole * sqrt(maxf(up.length_squared() - x * x, 0.0))
		var hinge := elbow.cross(on * far - elbow).normalized()
		var was := up.cross(fore).normalized()
		turns["Arm" + side] = _frame(elbow.normalized(), hinge) * _frame(up.normalized(), was).transposed()
		turns["Fore" + side] = _frame((on * far - elbow).normalized(), hinge) * _frame(fore.normalized(), was).transposed()
		turns["Hand" + side] = Basis(Vector3.UP, -s * 0.06) * tilt(v[8])
		turns["Pad" + side] = Basis(Quaternion(turns.Chest).slerp(Quaternion(turns["Arm" + side].orthonormalized()), 0.30))
	for n: String in JOINTS:
		var up: String = JOINTS[n][0]
		var i := skeleton.find_bone(n)
		var b: Basis = turns[n] if up == "" else turns[up].transposed() * turns[n]
		skeleton.set_bone_pose_rotation(i, b.orthonormalized().get_rotation_quaternion())
	skeleton.set_bone_pose_position(0, hips)
	for m in suns:
		m.transform = skeleton.get_bone_global_pose(m.get_meta("on")) * m.get_meta("sits")


static func _frame(a: Vector3, b: Vector3) -> Basis:
	return Basis(a, b, a.cross(b))
