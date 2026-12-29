extends Node3D
# The court of mirrors, and the two stones in the canyon that lead to it.
# Three mirrors on their mounts, three cups that each bear the sign of one of them, a dial whose own shadow runs over two cuts, worn paving that sinks into the sand,
# and a line in the ground that wakes piece by piece and points to the door.
# desert.gd has one and hands it on what it hears: jobs()   offers()   follow(snap)   answer(action, code)   tick(dt)   warm(on)
# ONE RAY. Nothing here decides anything. The light one sees goes the way state.gd reckons (thrown(), meets(), light()), with the sun of the host's desert (net_bridge.gd, sun()): at night there is none.
# Where that finds no cup and no stone, the beam goes on until it meets something one could bump into, or the sand.
# A mirror is aimed in the hand; the wish goes to the host when one lets go, or when the light has just come to rest in its cup.
# This node stands in the middle of the desert, like desert.gd.
const State := preload("res://remembrance/state.gd")
const Threads := preload("res://remembrance/threads.gd")
const Vision := preload("res://remembrance/vision.gd")
const NEAR := 80.0  # so near its mirrors move
const GLIDES := 5.0  # how fast a mirror follows that somebody else has turned
const SLOW := Vector2(3.0, 2.0)  # degrees a second at first, so that one can aim
const FAST := Vector2(46.0, 26.0)  # and after a second or two
const RESTS := 0.3  # seconds a hand must be still before the host hears of a light that lies in its cup
const PLINTH := 0.08
const DIAL := 1.6  # how large the dial is, and how deep it stands
const SUNK := 0.75
const LONG := 30.0  # metres a beam reaches
const STEP := 0.25  # so far at least from one look at the sand to the next: its heights lie a metre apart
const GOLD := Color(1.0, 0.80, 0.46)
const REACH := Vector2(7.4, 7.0)  # half the paving, east and south
const GLASS := """shader_type spatial;  // the polished face of a mirror: what stands before it, along the ray it really throws back
render_mode unshaded;
#define MIRRORS
#include "res://shaders/dune.gdshaderinc"
instance uniform vec4 woken = vec4(0.0);  // these three in this order, as in kit.gdshader: the parts of one thing share them
instance uniform float open = 1.0;
instance uniform float blown = 0.0;
uniform float back = 0.0;  // 1: the gilded back, on a disc of its own: rings and rays beaten into it from behind
varying vec3 world;
varying vec3 side;
varying vec2 at;
varying vec3 right;
varying vec3 up;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	right = normalize(MODEL_MATRIX[0].xyz);
	up = normalize(MODEL_MATRIX[1].xyz);
	at = VERTEX.xy;
}
float raised(vec2 p) {  // metres
	float r = length(p), a = atan(p.y, p.x) / TAU * 16.0, ray = abs(fract(a) - 0.5) * r * TAU / 16.0;
	float h = 0.007 * (1.0 - smoothstep(0.004, 0.016, abs(r - 0.415))) + 0.005 * (1.0 - smoothstep(0.003, 0.012, abs(r - 0.165)));
	h += 0.006 * (1.0 - smoothstep(0.004, 0.018, ray + max(r - 0.30, 0.0) * 0.22)) * smoothstep(0.180, 0.200, r) * (1.0 - smoothstep(0.350, 0.375, r));
	h += 0.012 * (1.0 - smoothstep(0.02, 0.115, r));
	return h + 0.0007 * texture(noise, p * 1.4).r;
}
void fragment() {
	vec3 v = normalize(world - CAMERA_POSITION_WORLD), n = normalize(side);
	if (back > 0.5) {
		float far = length(at), e = 0.003;
		if (far > 0.478)
			discard;
		vec2 leans = vec2(raised(at + vec2(e, 0.0)) - raised(at - vec2(e, 0.0)), raised(at + vec2(0.0, e)) - raised(at - vec2(0.0, e))) / (2.0 * e);
		vec3 o = normalize(n - (right * leans.x + up * leans.y) * 0.9), r = reflect(v, o);
		float dust = texture(noise, at * 0.45 + 0.2).g, sun = max(dot(r, sky_sun.xyz), 0.0);
		vec3 low = lies(world.xz, sand_color(world.xz)), high = sky_color(vec3(r.x, max(r.y, 0.12), r.z));
		vec3 c = mix(low, high, smoothstep(-0.25, 0.45, r.y)) * 0.85 + beam() * (max(dot(o, sun_dir.xyz), 0.0) * 0.30 + pow(sun, 24.0) * 0.9 * step(0.0, sky_sun.y));
		c *= vec3(1.0, 0.70, 0.34) * (0.74 + 0.42 * smoothstep(0.001, 0.008, raised(at)));
		ALBEDO = mix(c, low * 0.8, 0.06 + 0.20 * smoothstep(0.35, 0.80, dust));
		FOG = air(world, CAMERA_POSITION_WORLD);
	} else {
	vec4 worn = texture(noise, at * 1.3), fine = texture(noise, at * vec2(9.0, 0.7) + 0.3);
	vec3 r = reflect(v, normalize(n + vec3(worn.r - 0.5, worn.g - 0.5, worn.b - 0.5) * 0.012));  // hammered by hand: not quite even
	vec3 c = sky_color(vec3(r.x, max(r.y, 0.0), r.z)) + glow(r);
	float sun = max(dot(r, sky_sun.xyz), 0.0);
	c += beam() * (smoothstep(0.9993, 0.9998, sun) * 6.0 + pow(sun, 60.0) * 0.35) * step(0.0, sky_sun.y);
	if (r.y < 0.45) {  // the sand and the crests
		float q = 1.0, was = 0.0, low = 0.0;
		for (int i = 0; i < 14; i++) {
			vec3 h = world + r * q;
			float under = textureLod(fine_height, on(fine_map, h.xz), 0.0).r - h.y;
			if (under > 0.0) {
				vec3 p = world + r * mix(was, q, low / max(low + under, 0.001));
				vec4 f = air(p, world);
				c = mix(lies(p.xz, sand_color(p.xz)), f.rgb, f.a);
				break;
			}
			low = -under;
			was = q;
			q *= 1.45;
		}
	}
	float bare = 0.86 + 0.10 * fine.g - 0.12 * smoothstep(0.50, 0.80, worn.g) - 0.35 * smoothstep(0.375, 0.415, length(at));  // clouded in patches, dull at the rim
	ALBEDO = c * vec3(0.96, 0.90, 0.78) * bare + SAND * day_tint.rgb * 0.05 + woken.rgb * woken.w * 0.12;
	FOG = air(world, CAMERA_POSITION_WORLD);
	}
}
"""
var glass: ShaderMaterial
var gilt: ShaderMaterial
var part: Node3D  # desert.gd
var quest: Node3D
var main: Node3D
var snap := {}
var mirrors := {}  # which -> {of, collar, face, yaw, pitch, beam, spot, held, still, sent, way, end, cup, was}
var cups := {}  # which -> its node
var woken := {}  # which -> how much of its glow is there
var lines := {}  # which -> its piece of the line in the ground
var plaques := {}  # which -> its two signs
var cut := {}
var laid_cuts: MeshInstance3D
var task := -1
var begun := ""  # the mirror whose light is on its way
var middle := Vector3.INF  # of the court
var ask := PhysicsRayQueryParameters3D.new()
var waited := false  # it has been said once how time runs faster


func _init(p: Node3D) -> void:
	part = p
	quest = p.quest
	main = p.main
	name = "court"


func _exit_tree() -> void:
	if task >= 0:
		Threads.finish(task)
		task = -1


func jobs() -> Array[Callable]:
	var o: Vector3 = part.spot("court")
	middle = o
	ask.collision_mask = main.ROCK
	var ground := func(x: float, z: float) -> float: return part.sand(x, z)
	task = WorkerThreadPool.add_task(func() -> void: cut = Cutter.new().all(o, ground))
	var out: Array[Callable] = [stones]
	for w: String in State.quest.obelisks.order:
		out.append(mirror.bind(w))
		out.append(cup.bind(w))
	out.append(dial)
	for q: Dictionary in State.quest.court:
		out.append(thing.bind(q))
	return out


func offers() -> Array:
	var out := []
	for w: String in State.quest.obelisks.order:
		out.append(
			{
				"at": State.pivot(w) - Vector3.UP * 0.3,
				"text": "DO_TURN",
				"reach": 2.8,
				"thick": 1.0,
				"use": hold.bind(w),
				"when": func() -> bool: return not latched(w)
			}
		)
	out.append({"at": quest.place("reading_stone") + Vector3.UP * 1.1, "text": "DO_READ", "reach": 3.4, "thick": 0.8, "use": read_stone})
	out.append(
		{
			"at": quest.place("bare_stone") + Vector3.UP * 1.0,
			"text": "DO_LOOK",
			"reach": 3.2,
			"thick": 0.8,
			"use": func() -> void: quest.say("SAY_BARE_STONE")
		}
	)
	return out


# ---- it is built
func stones() -> void:  # what a thread has hewn meanwhile
	if not WorkerThreadPool.is_task_completed(task):
		part.jobs.push_front(stones)
		OS.delay_usec(50)
		return
	WorkerThreadPool.wait_for_task_completion(task)
	task = -1
	var hewn: ShaderMaterial = part.door.painted(null, 3.0)
	var laid: MeshInstance3D = part.door.shown(cut.paving, hewn, self)
	laid.position = part.spot("court")
	var steps := StaticBody3D.new()  # one stands on the plinths, not in them
	steps.collision_layer = main.ROCK
	for on: Transform3D in cut.steps:
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.shape.size = Vector3(1.56, 0.4, 1.56)
		c.transform = on * Transform3D(Basis(), Vector3(0, PLINTH - 0.2, 0))
		steps.add_child(c)
	laid.add_child(steps)
	for n: String in ["reading_stone", "bare_stone"]:
		var stone: MeshInstance3D = part.door.shown(cut[n], hewn, self)
		stone.position = part.spot(n)
		stone.rotation = Vector3(-0.07, part.turned(n), 0.0)
		var body := StaticBody3D.new()
		body.collision_layer = main.ROCK
		part.door.box(body, Vector3(-0.60, -0.3, -0.16), Vector3(0.60, 1.72, 0.14))
		stone.add_child(body)
	for w: String in State.quest.obelisks.order:
		lines[w] = part.door.shown(cut["line_" + w], quest.kit.mats.desert.Oxide, self)
		lines[w].position = part.spot("court")
		lines[w].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for q: Array in [["plate", "Limestone"], ["marks", "Blue"]]:  # pale stone let into the dial, so that its shadow can be seen, and in it two cuts filled with glaze
		var laid_in: MeshInstance3D = part.door.shown(cut[q[0]], quest.kit.mats.desert[q[1]], self)
		laid_in.position = dial_at()
		laid_in.rotation.x = -PI / 2.0
		laid_cuts = laid_in  # the last of the two
		laid_in.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func plaque(w: String, on: Node3D, at: Vector3, turns: Vector3) -> void:
	var m: MeshInstance3D = part.door.shown(cut["sign_" + w], quest.kit.mats.desert.Gold, on)
	m.position = at
	m.rotation = turns
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plaques.get_or_add(w, []).append(m)


func mirror(w: String) -> void:
	var at: Vector3 = part.spot("obelisk_" + w) + Vector3.UP * PLINTH
	var to: Vector3 = State.cup(w) - State.pivot(w)
	var m: Node3D = part.put("Solar_Mirror", at, rad_to_deg(atan2(to.x, to.z)))
	var o: Array = State.quest.obelisks[w].start
	mirrors[w] = {
		"of": m,
		"collar": m.get_node("Collar"),
		"face": m.get_node("Reflector"),
		"foot": m.rotation.y,
		"pivot": State.pivot(w),
		"yaw": float(o[0]),
		"pitch": float(o[1]),
		"cup": "",
		"way": Vector3.ZERO,
		"end": Vector3.ZERO,
		"was": [],
		"waits": 0,
		"turned": true,
		"seen": Vector2.INF,
		"asked": Vector3.INF,
		"free": false
	}
	mirrors[w].merge(beam())
	if glass == null:
		glass = ShaderMaterial.new()
		glass.shader = Shader.new()
		glass.shader.code = GLASS
		if main.dune.mats.has("water"):  # not without a picture
			for n: String in ["plain", "sand_warm", "sand_pale"]:
				glass.set_shader_parameter(n, main.dune.mats.water.get_shader_parameter(n))
		gilt = glass.duplicate()
		gilt.set_shader_parameter("back", 1.0)
	var face: MeshInstance3D = mirrors[w].face
	face.set_surface_override_material((face.mesh.get_meta("made") as PackedStringArray).find("Mirror"), glass)
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE * 0.96
	var behind := MeshInstance3D.new()
	behind.mesh = disc
	behind.material_override = gilt
	behind.position.z = -0.0585
	behind.rotation.y = PI
	behind.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.add_child(behind)
	for side: float in [0.5, 1.0, 1.5]:  # on its front it has an eye
		plaque(w, m, Vector3(0, 0.56, 0.225).rotated(Vector3.UP, side * PI), Vector3(0, side * PI, 0))


func cup(w: String) -> void:
	var m: Node3D = part.put("Solar_Receiver", part.spot("cup_" + w) + Vector3.UP * PLINTH, rad_to_deg(part.turned("cup_" + w)))
	cups[w] = m
	plaque(w, m, Vector3(0, 0.62, 0.272), Vector3(-0.136, 0, 0))  # its foot is round and grows narrower


func dial_at() -> Vector3:
	return part.spot("sun_dial") + Vector3.DOWN * SUNK


func dial() -> void:
	part.put("Pilgrim_Sundial", dial_at(), rad_to_deg(part.turned("sun_dial")), true, 1.0, 0.0, DIAL)


func thing(q: Dictionary) -> void:  # of State.quest.court: how deep it is sunk, and how it leans, degrees
	var o: Vector3 = part.spot("court")
	var at := Vector3(o.x + q.at[0], 0, o.z + q.at[1])
	at.y = part.sand(at.x, at.z) - q.sink
	var lean: Array = q.get("lean", [0, 0])
	var turns := Basis(Vector3.UP, deg_to_rad(q.turn)) * Basis.from_euler(Vector3(deg_to_rad(lean[0]), 0, deg_to_rad(lean[1])))
	part.set_(q.thing, Transform3D(turns, at), Vector3.ZERO, 0.0, true, 1.0, 0.0)


func beam() -> Dictionary:
	var out := {}
	for n: String in ["beam", "spot"]:
		var q := PlaneMesh.new()
		q.orientation = PlaneMesh.FACE_Z
		q.size = Vector2(2, 1) if n == "beam" else Vector2(2, 2)
		q.center_offset = Vector3(0, 0.5, 0) if n == "beam" else Vector3.ZERO
		q.subdivide_depth = 11
		q.subdivide_width = 0 if n == "beam" else 5
		var m := MeshInstance3D.new()
		m.mesh = q
		m.material_override = ShaderMaterial.new()
		m.material_override.shader = load("res://shaders/remembrance_beam.gdshader")
		m.material_override.set_shader_parameter("mode", 0.0 if n == "beam" else 1.0)
		m.material_override.set_shader_parameter("color", GOLD)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(part.spot("court") + Vector3(-65, -15, -65), Vector3(130, 60, 130))
		m.visible = false
		add_child(m)
		out[n] = m
	return out


# ---- the hand
func latched(w: String) -> bool:
	return snap.get("obelisks", {}).get(w, {}).get("latched", false)


func turn_to(w: String) -> String:  # the light of a mirror as it stands before one now
	return State.light(w, mirrors[w].yaw, mirrors[w].pitch, quest.bridge.sun())


func hold(w: String) -> void:
	if not part.stage_in(["court", "seal"]):
		quest.say("SAY_TOO_EARLY" if snap.get("id", "") != "" else "SAY_NO_RUN")
		return
	var o: Dictionary = mirrors[w]
	o.held = 0.0  # seconds a key is down
	o.still = 0.0
	o.sent = [o.yaw, o.pitch]
	quest.play("mirror", quest.place("obelisk_" + w))
	var hint: bool = not waited and quest.bridge.net.state != "visiting"  # a guest cannot hurry the sun of the host
	var words := func() -> String:
		var out := "%s        %s" % [tr("DO_LET_GO"), tr("KEYS_MIRROR")]
		if hint and not State.in_window(quest.bridge.sun()):
			waited = true
			out += "        " + tr("KEYS_WAIT")
		return out
	quest.hold(main.walker.position, 2.0, words, turning.bind(w), let_go.bind(w))


func turning(way: Vector2, dt: float, w: String) -> void:
	var o: Dictionary = mirrors[w]
	if way == Vector2.ZERO:
		o.held = 0.0
		o.still += dt
		if o.still > RESTS and o.sent != [o.yaw, o.pitch] and turn_to(w) == "ok":
			send(w)
		return
	o.still = 0.0
	o.held += dt
	var fast := SLOW.lerp(FAST, smoothstep(0.35, 2.2, o.held))
	o.yaw = fposmod(o.yaw + way.x * dt * fast.x, 360.0)
	o.pitch = clampf(o.pitch + way.y * dt * fast.y, -State.quest.obelisks.pitch_most, State.quest.obelisks.pitch_most)


func send(w: String) -> void:
	mirrors[w].sent = [mirrors[w].yaw, mirrors[w].pitch]
	quest.do("adjust_obelisk", {"which": w, "yaw": snappedf(mirrors[w].yaw, 0.01), "pitch": snappedf(mirrors[w].pitch, 0.01)})


func let_go(w: String) -> void:
	mirrors[w].erase("held")
	if not latched(w):
		send(w)


# ---- the stones in the canyon
func read_stone() -> void:
	if snap.get("canyon_seen", false) or part.stage_in(["court", "seal", "hall", "echo", "trial", "guardian", "kingdom"]):
		page()
	elif part.stage_in(["oasis"]):
		quest.do("inspect_canyon")
	else:
		quest.say("SAY_TOO_EARLY" if snap.get("id", "") != "" else "SAY_NO_RUN")


func page() -> void:
	quest.read("CANYON_TITLE", "", "CANYON_NOTE", quest.place("reading_stone"), quest.vision.carving())


func keeps() -> void:
	if snap.get("canyon_seen", false) or part.stage_in(["seal", "hall", "echo", "trial", "guardian", "kingdom"]):
		quest.keep("KEPT_CANYON", func() -> void: quest.recall("CANYON_TITLE", "", "CANYON_NOTE", quest.vision.carving))


# ---- how it stands
func follow(s: Dictionary) -> void:
	snap = s
	for w: String in mirrors:
		mirrors[w].was = []
		if latched(w) and mirrors[w].has("held"):
			quest.let_go()
		if quest.warming:
			woken[w] = 1.0 if latched(w) else 0.0


func event(e: Dictionary) -> void:
	if e.what == "obelisk" and mirrors.has(e.get("which")):
		quest.play("right", quest.place("cup_" + e.which), false)
	elif e.what == "canyon_seen" and part.is_near(part.spot("reading_stone"), 9.0):
		page()


func answer(action: String, code: String) -> void:
	if action == "adjust_obelisk" and code == "wrong_order":
		quest.play("wrong", null, false)


func glow(w: String, dt: float, warm_: bool) -> void:  # cup, signs and line wake together, and faintly already while the light comes to rest
	var to := 1.0 if latched(w) else 0.35 if warm_ and mirrors[w].cup == w else 0.0
	var was: float = woken.get(w, -1.0)
	if was == to:
		return
	var now := to if was < 0.0 or quest.calm() else move_toward(was, to, dt * 0.9)
	woken[w] = now
	var shine := Color(1.0, 0.78, 0.40, now)
	quest.kit.tell(cups[w], &"woken", Color(shine, now * 0.42))
	quest.kit.tell(mirrors[w].of, &"woken", Color(shine, maxf(now - 0.35, 0.0) * 0.3))
	for m: MeshInstance3D in plaques[w]:
		m.set_instance_shader_parameter(&"woken", shine)
	var runs := latched(w)
	lines[w].material_override = quest.kit.mats.desert.Gold if runs else quest.kit.mats.desert.Oxide
	lines[w].set_instance_shader_parameter(&"woken", Color(shine, now * 0.8 if runs else 0.0))


func shade(from: Vector3, to_sun: Vector3) -> bool:  # does a dune stand before the sun? The crests round the court are at most half as high as they are far
	if to_sun.y > 0.6:
		return false
	var t := 8.0
	while t < 110.0:
		var p := from + to_sun * t
		if p.y < part.sand(p.x, p.z):
			return true
		t += 4.0
	return false


func meets(from: Vector3, way: Vector3, w: String) -> Array:  # where a beam ends: place, what: the name of a cup, "sand", "sky" where it met nothing, or "". From the middle of the desert
	var hit := State.meets(from + main.DESERT, way, "obelisk_" + w)
	if hit.cup != "":
		return [from + way * hit.far, hit.cup]
	var far := minf(hit.far, LONG)
	ask.from = from + main.DESERT + way * 0.75
	ask.to = from + main.DESERT + way * far
	var stone := get_world_3d().direct_space_state.intersect_ray(ask)
	if not stone.is_empty():
		far = minf(far, stone.position.distance_to(from + main.DESERT))
	var falls := 0.65 - way.y  # no dune is steeper: so fast at most the sand comes nearer
	var t := 0.8
	var was := t
	while t <= far and falls > 0.0:
		var p := from + way * t
		var over: float = p.y - part.sand(p.x, p.z)
		if over < 0.02:
			for i in 5 if t > was else 0:  # it went in between the last look and this one: halved until it is a centimetre
				var middle_ := (was + t) * 0.5
				p = from + way * middle_
				if p.y - part.sand(p.x, p.z) < 0.02:
					t = middle_
				else:
					was = middle_
			return [from + way * t, "sand"]
		if t == far:
			break
		was = t
		t = minf(t + maxf(over / falls, STEP), far)
	return [from + way * far, "sky" if far >= LONG else ""]


func shine(w: String, sun: Dictionary) -> bool:  # the light of a mirror as it stands: does it throw any, and where to? lands() goes on in the next picture
	var o: Dictionary = mirrors[w]
	var from: Vector3 = o.pivot - main.DESERT
	var n := State.normal(o.yaw, o.pitch)
	var strong := 0.0
	if State.is_sun(sun) and n.dot(sun.to) > 0.0:
		if sun.to.distance_squared_to(o.asked) > 0.00001:  # as long as the sun has not gone on a fifth of a degree, what stands before it is the same
			o.asked = sun.to
			o.free = State.meets(o.pivot, sun.to, "obelisk_" + w).far == INF and not shade(from, sun.to)
		if o.free:
			strong = smoothstep(0.0, 0.25, sun.to.y) * smoothstep(0.02, 0.35, n.dot(sun.to))
	if strong <= 0.004:
		o.cup = ""
		o.beam.visible = false
		o.spot.visible = false
		return false
	o.way = State.thrown(n, sun.to)
	o.strong = strong
	return true


func lands(w: String, warm_: bool) -> void:
	var o: Dictionary = mirrors[w]
	var from: Vector3 = o.pivot - main.DESERT
	var hit := meets(from, o.way, w)
	o.end = hit[0]
	o.cup = hit[1] if hit[1] in State.quest.obelisks.order else ""
	var faces: Vector3 = State.faces(o.cup) if o.cup != "" else Vector3.UP
	draw(
		o,
		from + o.way * 0.16,
		o.end,
		o.strong * (0.46 if warm_ and o.cup == w else 0.36),
		2.0 if o.cup != "" else 1.0 if hit[1] == "sand" else -1.0,
		faces,
		1.0 if hit[1] == "sky" else 0.0
	)


func draw(o: Dictionary, a: Vector3, z: Vector3, strong: float, spot: float, faces: Vector3, ends := 0.0) -> void:  # from the middle of the desert
	o.beam.visible = true
	o.spot.visible = spot > 0.0
	var from := Vector4(a.x + main.DESERT.x, a.y, a.z + main.DESERT.z, 0.30)
	var to := Vector4(z.x + main.DESERT.x, z.y, z.z + main.DESERT.z, 0.30)
	tell(o.beam, {&"begin": from, &"end": to, &"strong": snappedf(strong, 0.002), &"ends": ends})
	if spot > 0.0:
		tell(o.spot, {&"begin": from, &"end": to, &"strong": snappedf(strong * 1.4, 0.002), &"mode": spot, &"faces": faces})


func tell(m: MeshInstance3D, now: Dictionary) -> void:  # only what is new: each word to a shader costs some microseconds
	var was: Dictionary = m.get_meta(&"told", {})
	for k: StringName in now:
		if was.get(k) != now[k]:
			m.material_override.set_shader_parameter(k, now[k])
	m.set_meta(&"told", now)


func glide(o: Dictionary, is_: Dictionary, dt: float) -> void:  # to where the rules have it
	var off := wrapf(is_.yaw - o.yaw, -180.0, 180.0)
	var up: float = is_.pitch - o.pitch
	if off == 0.0 and up == 0.0:
		return
	if quest.calm() or absf(off) + absf(up) < 0.02:
		o.yaw = is_.yaw
		o.pitch = is_.pitch
		return
	var k := 1.0 - exp(-dt * GLIDES)
	o.yaw = fposmod(o.yaw + off * k, 360.0)
	o.pitch += up * k


func tick(dt: float) -> void:
	if lines.is_empty() or cups.size() < 3 or not part.is_near(middle, NEAR):
		return
	var sun: Dictionary = quest.bridge.sun()
	var stands := Vector2.INF  # the sun goes a tenth of a degree a second: a finger at the far end of a beam
	if State.is_sun(sun):
		stands = Vector2(snappedf(sun.hour, 0.004), 1.0 if State.in_window(sun) else 0.0)
	var warm_ := stands.y == 1.0
	var all: Dictionary = snap.get("obelisks", {})
	var due := ""
	for w: String in mirrors:
		var o: Dictionary = mirrors[w]
		if not o.has("held") and all.has(w):
			glide(o, all[w], dt)
		var yaw: float = o.yaw
		var pitch: float = o.pitch
		var seen: Vector2 = o.seen
		if yaw != seen.x or pitch != seen.y or o.was.is_empty():
			o.seen = Vector2(yaw, pitch)
			o.turned = true
			o.collar.rotation.y = deg_to_rad(yaw) - o.foot
			o.face.rotation = Vector3(-deg_to_rad(pitch), deg_to_rad(yaw) - o.foot, 0.0)
		if o.turned or o.was[0] != stands:
			o.waits += 1
			if due == "" or o.waits > mirrors[due].waits:
				due = w
		glow(w, dt, warm_)
	if begun != "":
		lands(begun, warm_)
		begun = ""
	elif due != "":  # half a light in a picture is enough: all three at once would take too long. Who has waited longest comes first
		mirrors[due].was = [stands]
		mirrors[due].turned = false
		mirrors[due].waits = 0
		if shine(due, sun):
			begun = due


func warm(on: bool) -> void:
	for w: String in mirrors:
		mirrors[w].was = []
		if on:
			var from: Vector3 = State.pivot(w) - main.DESERT
			draw(mirrors[w], from, State.cup(w) - main.DESERT, 0.3, 2.0, State.faces(w))
			quest.kit.tell(cups[w], &"woken", Color(GOLD, 0.7))
			woken.erase(w)
		else:
			mirrors[w].beam.visible = false
			mirrors[w].spot.visible = false


# ---- the stones are cut on a thread, always with the same dice. y is up; what is carved is a dark face a hair before the stone
class Cutter:
	extends "res://remembrance/door.gd".Mason
	const DARK := Color(1.0, 0.0, 0.0, 1.0)  # see remembrance_door.gdshader, part 3
	const EDGE := Color(1.0, 1.0, 0.0, 1.0)
	var steps: Array[Transform3D] = []  # where the plinths lie
	var slabs := []  # [frame, half its size]: to find what lies on top somewhere
	var ground: Callable
	var o: Vector3

	func all(at: Vector3, sand: Callable) -> Dictionary:
		r.seed = 746
		leaning = false
		o = at
		ground = sand
		var out := {}
		paving()
		plinths()
		road()
		out.paving = done()
		out.steps = steps
		stele(true)
		out.reading_stone = done()
		stele(false)
		out.bare_stone = done()
		out.plate = plate()
		out.marks = cuts()
		for w: String in ["moon", "star", "sun"]:
			out["sign_" + w] = relief(shape(w, 0.105), 0.045)
			out["line_" + w] = line(w)
		return out

	static func shape(w: String, large: float) -> PackedVector2Array:  # the signs of the water, y up
		var p: PackedVector2Array = (
			Vision.moon(Vector2.ZERO, 0.92)
			if w == "moon"
			else Vision.star(Vector2.ZERO, 1.0, 5, 0.42) if w == "star" else Vision.star(Vector2.ZERO, 1.04, 8, 0.52)
		)
		for i in p.size():
			p[i] = Vector2(p[i].x, -p[i].y) * large
		return p

	func sand_at(x: float, z: float) -> float:  # from the middle of the court
		return ground.call(o.x + x, o.z + z) - o.y

	func paving() -> void:  # rows of slabs; towards the edge they sink, tilt and are missing
		var z := -REACH.y
		while z < REACH.y:
			var deep := r.randf_range(0.85, 1.15)
			var x := -REACH.x + r.randf_range(-0.5, 0.2)
			while x < REACH.x:
				var wide := r.randf_range(0.8, 1.55)
				var middle := Vector2(x + wide * 0.5, z + deep * 0.5)
				var out := Vector2(middle.x / REACH.x, middle.y / REACH.y).length() + r.randf_range(-0.10, 0.10)
				if out < 1.08 and r.randf() > smoothstep(0.62, 1.15, out) * 0.75:
					var sinks := smoothstep(0.45, 1.05, out) * 0.075 + r.randf_range(0.0, 0.012)
					var tilt := 0.004 + 0.05 * smoothstep(0.5, 1.0, out)
					var at := Vector3(middle.x, sand_at(middle.x, middle.y) + 0.035 - sinks, middle.y)
					var turns := Basis.from_euler(
						Vector3(r.randf_range(-tilt, tilt), r.randf_range(-0.02, 0.02), r.randf_range(-tilt, tilt))
					)
					slab_(Transform3D(turns, at), Vector2(wide - 0.025, deep - 0.025) * 0.5)
				x += wide
			z += deep

	func slab_(on: Transform3D, half: Vector2) -> void:  # its top is at y 0
		block(Vector3(-half.x, -0.16, -half.y), Vector3(half.x, 0.0, half.y), 0.03, 0.03, on)
		slabs.append([on.affine_inverse(), half])

	func plinths() -> void:
		for n: String in State.quest.places:
			var is_mirror := n.begins_with("obelisk_")
			if not is_mirror and not n.begins_with("cup_"):
				continue
			var q: Dictionary = State.quest.places[n]
			var to := deg_to_rad(q.get("turn", 0.0))
			if is_mirror:
				var way: Vector3 = State.cup(n.trim_prefix("obelisk_")) - State.pivot(n.trim_prefix("obelisk_"))
				to = atan2(way.x, way.z)
			var on := Transform3D(Basis(Vector3.UP, to), Vector3(q.at[0] - o.x, q.at[1] - o.y, q.at[2] - o.z))
			block(Vector3(-0.78, -0.35, -0.78), Vector3(0.78, PLINTH + 0.004, 0.78), 0.035, 0.02, on)
			steps.append(on)
			slabs.append([(on * Transform3D(Basis(), Vector3(0, PLINTH, 0))).affine_inverse(), Vector2(0.78, 0.78)])

	func hub() -> Vector2:  # behind the middle cup the three lines meet
		return Vector2(0, 7.35)

	func out_() -> Vector2:  # the way to the door
		var door: Vector3 = State.place("solar_seal") - State.place("court")
		return Vector2(door.x, door.z).normalized()

	func road() -> void:  # slabs under the line: what is engraved needs a stone
		for w: String in ["moon", "sun"]:
			var from: Array = State.quest.places["cup_" + w].at
			row(Vector2(from[0] - o.x, from[2] - o.z), hub(), 0.7, 0.75)
		row(hub() - Vector2(0, 0.7), hub() + out_() * 6.5, 0.0, 0.95)

	func row(a: Vector2, b: Vector2, begins: float, wide: float) -> void:
		var long_ := a.distance_to(b)
		var way := (b - a).normalized()
		var at := begins
		while at < long_ - 0.2:
			var deep := minf(r.randf_range(0.85, 1.25), long_ - at)
			var m := a + way * (at + deep * 0.5)
			var turns := Basis(Vector3.UP, atan2(way.x, way.y) + r.randf_range(-0.03, 0.03))
			turns = turns * Basis.from_euler(Vector3(r.randf_range(-0.012, 0.012), 0, r.randf_range(-0.02, 0.02)))
			slab_(
				Transform3D(turns, Vector3(m.x, sand_at(m.x, m.y) + 0.038, m.y)), Vector2(wide * r.randf_range(0.9, 1.1), deep - 0.02) * 0.5
			)
			at += deep

	func top(x: float, z: float) -> float:  # of whatever lies there
		var y := sand_at(x, z)
		for q: Array in slabs:
			var at: Vector3 = q[0] * Vector3(x, 0, z)
			if absf(at.x) < q[1].x and absf(at.z) < q[1].y:
				y = maxf(y, (q[0].affine_inverse() * Vector3(at.x, 0, at.z)).y)
		return y

	func stele(carved: bool) -> void:  # its front is at z 0.14
		tone = Color(0.5, 0.5, 0.0, 1.0)
		block(Vector3(-0.64, -0.5, -0.18), Vector3(0.64, 1.72, 0.14), 0.05, 0.0)
		if not carved:
			return
		var x := -0.36
		for w: String in ["moon", "star", "sun"]:
			carve(shape(w, 0.135), Vector2(x, 1.32))
			x += 0.36
		stroke(Vector2(-0.46, 0.46), Vector2(0.58, 0.46), 0.014)  # the ground, and on to the west: that is its right side
		stroke(Vector2(0.0, 0.46), Vector2(0.0, 0.98), 0.022)  # the staff
		stroke(Vector2(0.0, 0.46), Vector2(0.03, 0.34), 0.020)  # its shadow
		stroke(Vector2(-0.14, 0.46), Vector2(-0.26, 0.26), 0.016)  # a cut on either side
		stroke(Vector2(0.14, 0.46), Vector2(0.26, 0.26), 0.016)

	func stroke(a: Vector2, b: Vector2, wide: float) -> void:
		var side := (b - a).normalized().orthogonal() * wide
		carve(PackedVector2Array([a + side * 0.6, b + side, b - side, a - side * 0.6]), Vector2.ZERO)

	func carve(p: PackedVector2Array, at: Vector2) -> void:
		var i := Geometry2D.triangulate_polygon(p)
		for q: Array in [[EDGE, -0.006, 0.143], [DARK, 0.0, 0.146]]:  # the lower edge of the cut looks up to the sky
			tone = q[0]
			for k in range(0, i.size(), 3):
				face(
					range(3).map(func(j: int) -> Vector3: return Vector3(p[i[k + j]].x + at.x, p[i[k + j]].y + at.y + q[1], q[2])),
					Vector3.BACK
				)

	func plate() -> ArrayMesh:  # drawn lying: x to the east, y to the north
		var p := PackedVector2Array()
		for i in 48:
			p.append(Vector2.from_angle(i * TAU / 48.0) * 0.5 * DIAL)
		return raised(relief(p, 0.010), 1.1 * DIAL)

	func cuts() -> ArrayMesh:  # here the tip of the shadow stands when the window opens and when it closes
		var turn := deg_to_rad(State.quest.places.sun_dial.turn)
		var tip := Vector3(0, 1.45, -0.055).rotated(Vector3.UP, turn) * DIAL
		var flat := 1.1 * DIAL + 0.010
		var out: ArrayMesh
		for h: float in State.quest.light.window:
			var a := deg_to_rad((h - 6.0) * 15.0)
			var noon: Vector3 = State.noon().to
			var s := Vector3(cos(a), noon.y * sin(a), noon.z * sin(a))
			var end := tip - s * ((tip.y - flat) / s.y)
			var from := Vector2(end.x, -end.z)
			var way := (from - Vector2(tip.x, -tip.z * 2.0)).normalized()
			var side := way.orthogonal() * 0.010
			var p := PackedVector2Array([from - side, from + side, from + side * 1.7 + way * 0.36, from - side * 1.7 + way * 0.36])
			out = raised(relief(p, 0.004), flat, out)
		return out

	func raised(m: ArrayMesh, by: float, on: ArrayMesh = null) -> ArrayMesh:
		var s := SurfaceTool.new()
		if on:
			s.append_from(on, 0, Transform3D())
		s.append_from(m, 0, Transform3D(Basis(), Vector3(0, 0, by)))
		return s.commit()

	# a flat shape that stands out from what it is fixed to, for the metals of the kit: with places on their pictures
	func relief(p: PackedVector2Array, thick: float) -> ArrayMesh:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var put := func(q: Array, to: Vector3) -> void:
			if (q[1] - q[0]).cross(q[2] - q[0]).dot(to) > 0.0:
				q.reverse()
			for e: Vector3 in q:
				s.set_normal(to)
				s.set_uv(Vector2(e.x + e.z, -e.y))
				s.add_vertex(e)
		var i := Geometry2D.triangulate_polygon(p)
		for k in range(0, i.size(), 3):
			put.call(range(3).map(func(j: int) -> Vector3: return Vector3(p[i[k + j]].x, p[i[k + j]].y, thick)), Vector3.BACK)
		var round_ := -1.0 if Geometry2D.is_polygon_clockwise(p) else 1.0
		for k in p.size():
			var a := p[k]
			var b := p[(k + 1) % p.size()]
			var out := (b - a).orthogonal() * -round_
			var to := Vector3(out.x, out.y, 0).normalized()
			if to == Vector3.ZERO:
				continue
			var q := [Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0), Vector3(b.x, b.y, thick), Vector3(a.x, a.y, thick)]
			put.call([q[0], q[1], q[2]], to)
			put.call([q[0], q[2], q[3]], to)
		s.generate_tangents()
		return s.commit()

	func line(w: String) -> ArrayMesh:  # from a cup to the middle one, and then a third of the way out towards the door
		var way := out_()
		var i: int = State.quest.obelisks.order.find(w)
		var from: Array = State.quest.places["cup_" + w].at
		var a := Vector2(from[0] - o.x, from[2] - o.z)
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		ribbon(s, a + (hub() - a).normalized() * 0.62, hub())
		ribbon(s, hub() + way * (2.1 * i), hub() + way * (2.1 * (i + 1) - 0.12))
		s.generate_tangents()
		return s.commit()

	func ribbon(s: SurfaceTool, a: Vector2, b: Vector2) -> void:
		var many := ceili(a.distance_to(b) / 0.12)
		var side := (b - a).normalized().orthogonal() * 0.05
		var before := []
		for k in many + 1:
			var p := a.lerp(b, float(k) / many)
			var y := top(p.x, p.y) + 0.010
			var now := [Vector3(p.x + side.x, y, p.y + side.y), Vector3(p.x - side.x, y, p.y - side.y)]
			if k:
				var q := [before[0], before[1], now[1], now[0]]
				var turned: bool = (q[1] - q[0]).cross(q[2] - q[0]).y > 0.0
				for j: int in [0, 2, 1, 0, 3, 2] if turned else [0, 1, 2, 0, 2, 3]:
					s.set_normal(Vector3.UP)
					s.set_uv(Vector2(q[j].x, q[j].z))
					s.add_vertex(q[j])
			before = now
