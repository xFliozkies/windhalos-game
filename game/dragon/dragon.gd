extends Node3D
# The dragon, 17 m long, 8 m high. Sculpted in the workshop (creature-dragon), its skeleton made there too (src/rig.py). How it moves: walk.gd. When it is there at all: visits.gd.
# prepare() reads the model beside everything else, setup() puts it on the ground. Its three pictures of 4096 are packed for the card there: 0.13 GB instead of 0.8.
const Walk := preload("walk.gd")
const Fly := preload("fly.gd")
const Ride := preload("ride.gd")
const Visits := preload("visits.gd")
const Scent := preload("scent.gd")
const Sound := preload("sound.gd")
const FILE := "res://assets/dragon/dragon.glb"
# The round it walks through the valley between the start and the pond: no stone, no steep ground
const ROUND: Array[Vector2] = [
	Vector2(19, -55),
	Vector2(-5, -47),
	Vector2(-35, -47),
	Vector2(-52, -56),
	Vector2(-52, -78),
	Vector2(-35, -95),
	Vector2(-4, -93),
	Vector2(19, -87),
	Vector2(31, -64)
]
const AT := Vector2(9.0, -51.5)
const HEEDS := 45.0  # metres: from here on it looks at whoever comes
const WAITS := 15.0  # and here it stops
const FLIES := 14.0  # metres a second in the air
const QUICK := 25.0  # with Shift
const CEILING := 160.0  # metres over the land
const EDGE := 130.0  # metres before the end of the map it turns back
const RANGE := Rect2(1010, -700, 2600, 460)  # the red range: its rock is a shell without a back, and the crack in it leads to another space. Nobody flies there
const SKIN := {"Dragon_body_pbr": {"shine": 0.55}, "Dragon_head_pbr": {"shine": 0.7}, "Dragon_wings_pbr": {"shine": 0.35, "thin": 0.35}}
var main: Node3D
var shapes := []  # name, mesh, name of its material
var skins := {}
var bones := []  # name, parent, place from the parent
var sound: Node3D
var walk: Fly  # walks and flies
var ride: Ride
var visits: Visits
var scent: Scent
var lost := false  # somebody has ridden it far from its round: it stays where they left it
var body: AnimatableBody3D  # what one bumps into
var parts := []  # its shapes: from this bone to that one
var next := 1  # point of the round
var rests := 9.0  # seconds it still stands
var fancy := 0.0
var turns := 0.0  # seconds somebody has been behind it


func _init(m: Node3D) -> void:
	main = m
	name = "dragon"


func prepare() -> void:
	var state := GLTFState.new()
	state.handle_binary_image_mode = GLTFState.HANDLE_BINARY_IMAGE_MODE_DISCARD_TEXTURES  # it would bring every picture unpacked to the card
	if GLTFDocument.new().append_from_file(ProjectSettings.globalize_path(FILE), state) != OK:
		push_error("The dragon cannot be read: " + FILE)
		return
	var json: Dictionary = state.json
	var data := state.glb_data
	var jobs := []  # material, name in the shader, which picture, what it holds
	for m: Dictionary in json.materials:
		var p: Dictionary = m.pbrMetallicRoughness
		skins[m.name] = {}
		if not p.has("baseColorTexture"):
			skins[m.name] = _mouth()
			continue
		jobs.append([m.name, "base", p.baseColorTexture.index, Image.COMPRESS_SOURCE_SRGB])
		jobs.append([m.name, "orm", p.metallicRoughnessTexture.index, Image.COMPRESS_SOURCE_GENERIC])
		jobs.append([m.name, "bumps", m.normalTexture.index, Image.COMPRESS_SOURCE_NORMAL])
	var number := {}
	for b: int in json.skins[0].joints:
		number[b] = bones.size()
		var t: Array = json.nodes[b].translation
		bones.append([json.nodes[b].name, -1, Vector3(t[0], t[1], t[2])])
	for b: int in number:
		for c: int in json.nodes[b].get("children", []):
			bones[number[c]][1] = number[b]
	var made := []
	made.resize(jobs.size())
	var pack := func(i: int) -> void:
		var v: Dictionary = json.bufferViews[json.images[json.textures[jobs[i][2]].source].bufferView]
		var from := int(v.get("byteOffset", 0))
		var picture := Image.new()
		picture.load_jpg_from_buffer(data.slice(from, from + int(v.byteLength)))
		picture.generate_mipmaps(jobs[i][3] == Image.COMPRESS_SOURCE_NORMAL)
		picture.compress(Image.COMPRESS_S3TC, jobs[i][3])
		made[i] = picture
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(pack, jobs.size()))
	for i in jobs.size():
		skins[jobs[i][0]][jobs[i][1]] = ImageTexture.create_from_image(made[i])
	for i in state.meshes.size():
		var raw: ImporterMesh = state.meshes[i].mesh
		var whole := ImporterMesh.new()
		for s in raw.get_surface_count():
			var t := SurfaceTool.new()
			t.create_from_arrays(raw.get_surface_arrays(s))
			t.generate_tangents()
			whole.add_surface(Mesh.PRIMITIVE_TRIANGLES, t.commit_to_arrays())
		whole.generate_lods(25, 60, [])
		var use: int = json.meshes[i].primitives[0].material
		shapes.append([json.meshes[i].name, whole.get_mesh(), json.materials[use].name])


func _mouth() -> Dictionary:  # flesh, tongue and teeth: beside each other what it is, downwards how deep it lies in the mouth
	var base := Image.create(64, 32, false, Image.FORMAT_RGB8)
	var orm := Image.create(64, 32, false, Image.FORMAT_RGB8)
	var kinds := [
		[Color(0.50, 0.17, 0.16), Color(0.10, 0.025, 0.03)],
		[Color(0.62, 0.25, 0.25), Color(0.30, 0.08, 0.09)],
		[Color(0.86, 0.80, 0.66), Color(0.55, 0.42, 0.28)],
		[Color.BLACK, Color.BLACK]
	]
	for x in 64:
		for y in 32:
			var k: Array = kinds[x >> 4]
			base.set_pixel(x, y, (k[0] as Color).lerp(k[1], y / 31.0))
			orm.set_pixel(x, y, Color(lerpf(0.95, 0.35, y / 31.0), 0.32, 0.0))
	var flat_ := Image.create(4, 4, false, Image.FORMAT_RGB8)
	flat_.fill(Color(0.5, 0.5, 1.0))
	return {
		"base": ImageTexture.create_from_image(base),
		"orm": ImageTexture.create_from_image(orm),
		"bumps": ImageTexture.create_from_image(flat_)
	}


func setup() -> void:
	var frame := Skeleton3D.new()
	add_child(frame)
	for i in bones.size():
		frame.add_bone(bones[i][0])
		frame.set_bone_parent(i, bones[i][1])
		frame.set_bone_rest(i, Transform3D(Basis(), bones[i][2]))
	frame.reset_bone_poses()
	var skin := frame.create_skin_from_rest_transforms()
	walk = Fly.new(frame, main.ground_at)
	walk.put(Vector3(AT.x, 0.0, AT.y), 0.3)
	walk.step(0.001)
	var looks := {}
	for n: String in skins:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/dragon.gdshader")
		for k: String in skins[n]:
			m.set_shader_parameter(k, skins[n][k])
		for k: String in SKIN.get(n, {}):
			m.set_shader_parameter(k, SKIN[n][k])
		looks[n] = m
	visits = Visits.new(main, self)
	scent = Scent.new(main)
	scent.friend = main.args.has("ride") and main.args.ride not in ["visits", "scent"]
	var stands: bool = main.args.has("dragon") or main.args.has("ride") or "dragon" in (main.args.get("views", "") as String)
	visits.becomes(visits.HERE if stands else visits.AWAY)  # the tests of its walk want it on the ground at once
	for s: Array in shapes:
		var e := MeshInstance3D.new()
		e.name = String(s[0]).validate_node_name()
		e.mesh = s[1]
		e.material_override = looks[s[2]]
		frame.add_child(e)
		e.skin = skin
		e.skeleton = NodePath("..")


func _process(dt: float) -> void:
	if main.picturing:
		return
	scent.tick(dt, walk.life, walk.place, walk.flies() or not visible)
	if main.inside:
		return
	dt = minf(dt, 0.05)
	if main.me and ride == null:
		ride = Ride.new(main, self)
		add_child(ride)
		main.words.struck.connect(_struck)
		sound = Sound.new(main, self)
		add_child(sound)
	var led: bool = visits.tick(dt)
	if not visible:
		return
	if led:
		pass
	elif ride and ride.rides():
		_obey(dt)
	elif visits.role == visits.COMES:
		pass
	elif walk.flies():  # nobody steers it any more: it comes down
		walk.wants = 0.0
		walk.wants_turn = 0.0
		walk.wants_climb = -6.0
	else:
		_mind(dt)
	_feels(dt)
	if walk.flies():
		if visits.role != visits.OVER:  # there it is higher than everything
			_airy(dt)
	elif walk.speed != 0.0 and not _free(signf(walk.speed) * (0.7 + absf(walk.speed) * 0.35), 0.0):
		walk.wants = 0.0
		walk.speed = move_toward(walk.speed, 0.0, dt * 9.0)
	if not walk.flies() and absf(walk.turning) > 0.02 and not _free(0.0, signf(walk.turning) * 0.12):
		walk.wants_turn = 0.0
		walk.turning = 0.0
	walk.step(dt)
	if ride:
		ride.tick(dt)


func _obey(_dt: float) -> void:  # its rider steers
	var w: CharacterBody3D = main.walker
	walk.eager = 1.7
	var sits: bool = ride.way == 0 and not ride.leaves
	# it looks where its rider looks; while they climb up or down, at them
	walk.looks_at = ride.seat.origin - w.cam.basis.z * 60.0 + Vector3.UP * 14.0 if ride.way == 0 else w.position + Vector3.UP
	var ahead: float = w.raw(KEY_W) - w.raw(KEY_S) if sits else 0.0
	if walk.flies():
		walk.wants = (QUICK if w.raw(KEY_SHIFT) > 0.0 else FLIES) if ahead > 0.0 else -3.0 if ahead < 0.0 else 0.0
		walk.wants_turn = (w.raw(KEY_A) - w.raw(KEY_D)) * 0.75 if sits else 0.0
		walk.wants_climb = (w.raw(KEY_SPACE) - w.raw(KEY_C)) * 7.0 if sits else -7.0 if ride.leaves else 0.0
		return
	if ahead != 0.0 or sits and w.raw(KEY_SPACE) > 0.0:
		walk.life.stop()
	if not walk.life.ready():  # it still gets up
		walk.wants = 0.0
		walk.wants_turn = 0.0
		return
	if sits and w.raw(KEY_SPACE) > 0.0 and not RANGE.has_point(Vector2(walk.place.x, walk.place.z)) and _open(Vector3(0, 9.0, 0), 4.0):
		walk.leap()
		return
	walk.wants = (Ride.HURRY if w.raw(KEY_SHIFT) > 0.0 else Walk.WALK) if ahead > 0.0 else -1.3 if ahead < 0.0 else 0.0
	walk.wants_turn = (w.raw(KEY_A) - w.raw(KEY_D)) * (0.55 if walk.wants >= 0.0 else -0.35) if sits else 0.0
	if walk.wants != 0.0 and not _free(signf(walk.wants) * 1.0, 0.0):
		walk.wants = 0.0


func _feels(dt: float) -> void:  # what it notices, for life.gd
	var who := Vector3.INF
	var runs := 0.0
	var rider := 1 if ride and ride.rides() else 0
	var mounts := 0
	if main.walker and not main.walker.held:
		who = main.walker.position + Vector3.UP * 1.7
		runs = Vector2(main.walker.velocity.x, main.walker.velocity.z).length()
	if rider != 0 and ride.way != 0:
		mounts = 1 if (walk.skeleton.transform.affine_inverse() * main.walker.position as Vector3).z > 0.0 else -1
	var night: bool = main.day != null and main.day.light < 0.32
	walk.life.tick(dt, walk, who, runs, night, rider, mounts)


func _struck(foot: Vector3, reaches: float, _least: float, _most: float, _up: float, _by: int, _only: int, _harm: float) -> void:
	walk.life.hears(foot, walk.place, reaches + 16.0)


func stays() -> void:  # it has landed, or its rider has got off
	ridden(false)


func fits(p: Vector3, yaw: float) -> bool:  # could it stand there?
	var was := [walk.place, walk.yaw]
	walk.place = p
	walk.yaw = yaw
	var good := _may_land() and _open(Vector3(0, 9.0, 0), 5.0)
	walk.place = was[0]
	walk.yaw = was[1]
	return good


func ridden(on: bool) -> void:
	if on:
		return
	walk.eager = 1.0
	rests = 12.0
	var here := Vector2(walk.place.x, walk.place.z)
	next = 0
	for i in ROUND.size():
		if here.distance_to(ROUND[i]) < here.distance_to(ROUND[next]):
			next = i
	lost = here.distance_to(ROUND[next]) > 30.0


func _open(from: Vector3, wide: float) -> bool:  # no rock, house or tree in this ball; the place is seen from the dragon, but level
	if body == null or not body.is_inside_tree():
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	var k := SphereShape3D.new()
	k.radius = wide
	q.shape = k
	q.transform.origin = walk.place + Basis(Vector3.UP, walk.yaw) * from
	q.collision_mask = 1 | main.ROCK
	q.exclude = [body.get_rid(), main.walker.get_rid()] if main.walker else [body.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _may_land() -> bool:  # level enough, dry, nothing in the way
	var b := Basis(Vector3.UP, walk.yaw)
	var low := INF
	var top := -INF
	for p: Vector3 in [Vector3(-2.2, 0, 0.7), Vector3(-2.2, 0, -0.7), Vector3(2.5, 0, 0.7), Vector3(2.5, 0, -0.7), Vector3.ZERO]:
		var at: Vector3 = walk.place + b * p
		var g: float = main.ground_at(at.x, at.z)
		low = minf(low, g)
		top = maxf(top, g)
		if main.depth_at(at.x, at.z) > 1.0:
			return false
	return top - low < 1.7 and _free(0.0, 0.001)


# In the air: over hills, trees and rocks, never out of the map and not into the red range; down only where it can stand
func _airy(dt: float) -> void:
	var b := Basis(Vector3.UP, walk.yaw)
	var here := Vector2(walk.place.x, walk.place.z)
	var way := Vector2(-b.x.x, -b.x.z)
	if walk.mode == walk.LEAPS:
		walk.wants = 0.0
		return
	# the edge of the map and the red range: it turns away by itself
	var f: Dictionary = main.place.fine
	var map := Rect2(f.x, f.z, f.s * f.nx, f.s * f.nz).grow(-EDGE)
	var soon := here + way * maxf(walk.speed, 0.0) * 2.5
	var to := Vector2.INF
	if not map.has_point(soon):
		to = map.get_center() - here
	elif RANGE.has_point(soon):
		to = Vector2(0.0, 1.0 if here.y > RANGE.get_center().y else -1.0)
	if to != Vector2.INF:
		var off := angle_difference(walk.yaw, atan2(to.y, -to.x))
		walk.wants_turn = clampf(off * 1.5, -0.9, 0.9)
		walk.wants = clampf(walk.wants, 0.0, FLIES)
		var next_ := here + way * maxf(walk.speed, 0.0) * 1.2
		if RANGE.has_point(next_) or not map.grow(60.0).has_point(next_):
			walk.wants = 3.0
			walk.speed = move_toward(walk.speed, 3.0, dt * 22.0)
	# hills
	var hill := -INF
	for t: float in [0.0, 0.7, 1.5, 2.4]:
		var p := here + way * maxf(walk.speed, 0.0) * t
		hill = maxf(hill, main.ground_at(p.x, p.y) + 5.0)
	var down: bool = walk.wants_climb < -0.1
	if walk.mode == walk.LANDS:
		if walk.wants_climb > 0.1 or walk.high() > 1.5 and not _may_land():
			walk.stays_up()
		else:
			walk.wants = 0.0
			walk.wants_climb = -3.0
			walk.wants_turn *= 0.3
			return
	elif down and walk.high() < 8.0 and walk.since > 1.5:
		walk.wants = minf(walk.wants, 5.0)
		if walk.speed < 6.0 and _may_land():
			walk.comes_down()
			return
	var lacks: float = hill - walk.place.y
	if lacks > 0.0:
		walk.wants_climb = maxf(walk.wants_climb, minf(lacks * 1.6, 9.0))
		if lacks > 8.0:
			walk.wants = minf(walk.wants, 5.0)
	elif down:
		walk.wants_climb = maxf(walk.wants_climb, lacks * 0.8)  # sinks softly to that height
	if walk.place.y > main.ground_at(here.x, here.y) + CEILING:
		walk.wants_climb = minf(walk.wants_climb, 0.0)
	# rocks and trees: slower, and over them
	var ahead := maxf(walk.speed, 0.0)
	if walk.speed > 0.5 and not (_open(Vector3(-5.0 - ahead * 0.5, 3.0, 0), 3.0) and _open(Vector3(-5.0 - ahead, 3.0, 0), 3.0)):
		walk.wants = minf(walk.wants, 2.0)
		walk.wants_climb = 8.0
		walk.speed = move_toward(walk.speed, 2.0, dt * 16.0)
		if not _open(Vector3(-4.5, 3.0, 0), 2.4):
			walk.speed = 0.0


# Is there room when it goes so far ahead (less than 0: back) and turns so far? Rocks, houses, trees, deep water, steep ground
func _free(ahead: float, turned: float) -> bool:
	if body == null or not body.is_inside_tree():
		return true
	var b := Basis(Vector3.UP, walk.yaw + turned)
	var at: Vector3 = walk.place + Basis(Vector3.UP, walk.yaw) * Vector3(-ahead, 0, 0)
	var looks: Array = [[Vector3(-2.2, 2.7, 0), 1.0], [Vector3(-3.6, 6.0, 0), 0.6]] if ahead >= 0.0 else [[Vector3(2.2, 2.7, 0), 1.0]]
	if turned != 0.0:
		looks.append([Vector3(2.2, 2.7, 0), 0.9])
	var space := get_world_3d().direct_space_state
	for l: Array in looks:
		var p: Vector3 = at + b * (l[0] as Vector3)
		var g: float = main.ground_at(p.x, p.z)
		p.y = g + l[0].y
		var q := PhysicsShapeQueryParameters3D.new()
		var k := SphereShape3D.new()
		k.radius = l[1]
		q.shape = k
		q.transform.origin = p
		q.collision_mask = 1 | main.ROCK
		q.exclude = [body.get_rid(), main.walker.get_rid()] if main.walker else [body.get_rid()]
		if not space.intersect_shape(q, 1).is_empty():
			return false
		if ahead != 0.0 and l[0].y < 4.0:
			var here: Vector3 = walk.place + b * Vector3(l[0].x, 0, 0)
			if absf(g - main.ground_at(here.x, here.z)) > absf(ahead) * 0.75 or main.depth_at(p.x, p.z) > 1.3:
				return false
			# the crack in the range is too narrow for it, and behind it lies another space
			if (
				Vector2(p.x, p.z).distance_to(
					Vector2(main.red.fog[0], main.red.fog[1]) + Vector2(main.OUT.x - main.IN.x, main.OUT.z - main.IN.z)
				)
				< 45.0
			):
				return false
			var f: Dictionary = main.place.fine
			if p.x < f.x + 60 or p.x > f.x + f.s * f.nx - 60 or p.z < f.z + 60 or p.z > f.z + f.s * f.nz - 60:
				return false
	return true


func _mind(dt: float) -> void:  # what it wants: walk its round, rest now and then, look at whoever comes near and let them come
	var who := Vector3.INF
	var near := INF
	if main.walker:
		who = main.walker.cam.position
		near = who.distance_to(walk.place + Vector3.UP * 3.0)
	walk.looks_at = who if near < HEEDS else Vector3.INF
	rests -= dt
	if not main.args.has("dragon") and (main.walker == null or main.walker.held and not main.menu.open):  # nobody has come into the world yet
		rests = maxf(rests, 7.0)
	if lost:
		rests = maxf(rests, 1.0)
	if near < WAITS:
		rests = maxf(rests, 4.0)
	if main.day and main.day.light < 0.32:  # it sleeps at night
		rests = maxf(rests, 2.0)
	rests = maxf(rests, walk.life.busy())
	if rests > 0.0:
		walk.wants = 0.0
		walk.wants_turn = 0.0
		# somebody stays behind it: it turns round to them, step by step
		var behind := 0.0
		if near < WAITS and near > 4.5 and walk.life.ready() and walk.life.act == "":
			var q: Vector3 = who - walk.place
			behind = angle_difference(walk.yaw, atan2(q.z, -q.x))
		turns = turns + dt if absf(behind) > (0.5 if turns > 2.0 else 1.5) else 0.0
		if turns > 2.0:
			walk.wants_turn = clampf(behind, -0.34, 0.34)
		return
	fancy -= dt
	if fancy < 0.0:
		fancy = randf_range(25.0, 50.0)
		if walk.going > 0.9:
			rests = randf_range(8.0, 18.0)
			return
	var to := ROUND[next] - Vector2(walk.place.x, walk.place.z)
	if to.length() < 9.0:
		next = (next + 1) % ROUND.size()
	var off := angle_difference(walk.yaw, atan2(to.y, -to.x))
	walk.wants_turn = clampf(off * 0.9, -0.36, 0.36)
	walk.wants = Walk.WALK * lerpf(1.0, 0.45, clampf(absf(off) - 0.4, 0.0, 1.0))


func solid() -> AnimatableBody3D:  # trunk, neck, head, legs and the thick part of the tail. Under the wings one can stand
	body = AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = main.ROCK
	var add := func(from: String, to: String, thick: float) -> void:
		var c := CollisionShape3D.new()
		var k := CapsuleShape3D.new()
		k.radius = thick
		k.height = walk.rest[walk.id[from]].distance_to(walk.rest[walk.id[to]]) + 2.0 * thick
		c.shape = k
		body.add_child(c)
		parts.append([walk.id[from], walk.id[to], c])
	add.call("pelvis", "chest", 0.56)
	add.call("chest", "neck1", 0.62)
	add.call("neck1", "neck3", 0.46)
	add.call("neck3", "head", 0.36)
	add.call("pelvis", "tail3", 0.45)
	add.call("tail3", "tail6", 0.27)
	for l: String in ["hind_l", "hind_r", "fore_l", "fore_r"]:
		add.call(l + "_upper", l + "_lower", 0.34)
		add.call(l + "_lower", l + "_hand", 0.22)
		add.call(l + "_hand", l + "_foot", 0.20)
		add.call(l + "_foot", l + "_toes", 0.24)
	_carry()
	visits.becomes(visits.role)  # nothing to bump into while it is away
	return body


func _physics_process(_dt: float) -> void:
	if body and main.walker and not main.inside and main.walker.position.distance_to(walk.place) < 40.0:
		_carry()


func _carry() -> void:  # the solid parts go where the bones are
	body.transform = walk.skeleton.transform
	for p: Array in parts:
		var a: Vector3 = walk.at[p[0]]
		var b: Vector3 = walk.at[p[1]]
		p[2].transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)
