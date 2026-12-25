extends Node3D
# The storm over the heart of the red land: hands dust, shard light and lightning to the shaders (shaders/storm.gdshaderinc), draws the bolt, plays the thunder.
# When and where it strikes follows from the time alone, and the host's time holds for everybody: all players see the same lightning.
# THE CRYSTAL IS A STAND-IN. The finished God Shard takes its place later.
const SLOT := 9.0  # seconds; in most of them it strikes once
const LONG := 0.55
# how bright, from moment to moment: a first stroke, two weaker ones, a slow end
const FLICKER := [[0.0, 0.0], [0.02, 1.0], [0.07, 0.25], [0.12, 0.8], [0.19, 0.12], [0.24, 0.55], [0.55, 0.0]]
const TAKES := 3
var main: Node3D
var heart := Vector3.ZERO
var high := 230.0
var bolt := MeshInstance3D.new()
var bolt_look := ShaderMaterial.new()
var shard_look := ShaderMaterial.new()
var now := -1
var struck := {}
var eye := Vector3.ZERO
var thunder: Array[AudioStreamWAV] = []
var ears: Array[AudioStreamPlayer3D] = []
var waiting := []


func _init(m: Node3D) -> void:
	main = m
	var s: Array = main.place.storm
	heart = Vector3(s[0], s[2], s[1])
	put("storm", Vector4(heart.x, heart.z, heart.y, 1.0))
	bolt_look.shader = load("res://shaders/bolt.gdshader")
	bolt.material_override = bolt_look
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bolt.visible = false
	add_child(bolt)
	crystal()
	if main.meadow:
		main.meadow.combed = Vector3(heart.x, heart.z, 0.8)
	if not main.picturing:
		for i in TAKES:
			thunder.append(AudioStreamWAV.load_from_file("res://sound/thunder_%d.wav" % (i + 1)))
		for i in 3:
			var p := AudioStreamPlayer3D.new()
			p.max_distance = 6000.0
			p.unit_size = 260.0
			p.attenuation_filter_cutoff_hz = 20500.0
			add_child(p)
			ears.append(p)


func put(n: String, v: Vector4) -> void:
	RenderingServer.global_shader_parameter_set(n, v)


func apply(l: Dictionary) -> void:
	var s: Dictionary = l.storm
	var d: Dictionary = l.dust
	high = s.high
	put("dust_set", Vector4(d.thick, d.height, d.bank, d.bank_thick))
	dusty = Color(d.color).srgb_to_linear()
	takes = d.takes
	var c := Color(s.shard).srgb_to_linear() * float(s.shard_energy)
	put("shard_light", Vector4(c.r, c.g, c.b, 1.0))
	c = Color(s.flash).srgb_to_linear()
	put("flash_color", Vector4(c.r, c.g, c.b, 1.0))
	main.mats.sky.set_shader_parameter("storm_dark", Color(s.dark))
	main.mats.sky.set_shader_parameter("storm_pale", Color(s.pale))
	main.mats.sky.set_shader_parameter("storm_high", high)


var dusty := Color.BLACK
var takes := 0.5


func strike(slot: int) -> Dictionary:  # what happens in this slot of time, the same for everybody
	var r := RandomNumberGenerator.new()
	r.seed = hash(slot * 7919 + 31)
	if r.randf() > 0.72:
		return {}
	var a := r.randf() * TAU
	var far := 50.0 + 210.0 * r.randf()
	var x := heart.x + cos(a) * far
	var z := heart.z + sin(a) * far
	return {
		"at": r.randf() * (SLOT - 1.5), "foot": Vector3(x, main.ground_at(x, z), z), "seed": r.randi(), "power": r.randf_range(0.7, 1.0)
	}


func _process(_dt: float) -> void:
	if main.walker:
		look(main.walker.cam.global_position)
	for w: Array in waiting.duplicate():
		if Time.get_ticks_msec() >= w[0]:
			waiting.erase(w)
			sound(w[1], w[2])


func look(from: Vector3) -> void:
	eye = from
	var t: float = main.time
	if main.args.has("strike"):  # for pictures: slot 3 or another one, at its brightest
		t = 0.0
		now = int(main.args.strike)
		struck = strike(now)
		if struck.is_empty():
			return
		show_bolt(1.0)
		return tint()
	var slot := floori(t / SLOT)
	if slot != now:
		now = slot
		struck = strike(slot)
		heard = false
	var k := 0.0
	if not struck.is_empty():
		var since: float = t - slot * SLOT - struck.at
		if since >= 0.0 and since < LONG:
			for i in FLICKER.size() - 1:
				if since < FLICKER[i + 1][0]:
					k = remap(since, FLICKER[i][0], FLICKER[i + 1][0], FLICKER[i][1], FLICKER[i + 1][1])
					break
			if not heard:
				heard = true
				waiting.append([Time.get_ticks_msec() + int(struck.foot.distance_to(eye) / 343.0 * 1000.0), struck.foot, struck.seed])
	show_bolt(k * struck.get("power", 0.0))
	tint()


var heard := false
var drawn := -1
var first := 90  # so many pictures long an invisible bolt is drawn, behind the loading picture: the driver prepares it then and not at the first strike


func tint() -> void:  # the dust is as bright as the day
	var l: float = clampf(main.day.light if main.day else 1.0, 0.05, 1.0)
	put("dust_color", Vector4(dusty.r * l, dusty.g * l, dusty.b * l, takes))


func show_bolt(k: float) -> void:
	bolt_look.set_shader_parameter("power", k)
	first = maxi(first - 1, 0)
	bolt.visible = k > 0.01 or first > 0 and not main.picturing
	if first > 0 and bolt.mesh == null:
		struck = {"foot": heart, "seed": 1}
		draw()
		struck = strike(now)
	if struck.is_empty():
		put("flash_at", Vector4(0, 0, 0, 0))
		return
	var middle: Vector3 = struck.foot + Vector3.UP * high * 0.45
	put("flash_at", Vector4(middle.x, middle.y, middle.z, k))
	var d := (middle + Vector3.UP * high * 0.3 - eye).normalized()
	put("flash_dir", Vector4(d.x, d.y, d.z, 0))
	if k > 0.01 and drawn != now:
		drawn = now
		draw()


func draw() -> void:  # a jagged way down with some side branches; each piece a strip that turns to the eye in the shader
	var r := RandomNumberGenerator.new()
	r.seed = struck.seed
	var top: Vector3 = struck.foot + Vector3(r.randf_range(-45, 45), high + 25.0, r.randf_range(-45, 45))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var way := func(a: Vector3, b: Vector3, steps: int, wild: float, thick: float) -> PackedVector3Array:
		var p := PackedVector3Array()
		var off := Vector3.ZERO
		for i in steps + 1:
			var f := float(i) / steps
			off = (off + Vector3(r.randfn(), r.randfn() * 0.3, r.randfn()) * wild) * 0.86
			p.append(a.lerp(b, f) + off * sin(PI * minf(f * 1.02, 1.0)))
		for i in steps:
			var d := (p[i + 1] - p[i]).normalized()
			var e0 := thick * lerpf(1.0, 0.55, float(i) / steps)
			for q: Array in [[0, -1], [0, 1], [1, 1], [0, -1], [1, 1], [1, -1]]:
				v.append(p[i + q[0]])
				n.append(d)
				c.append(Color(q[1] * 0.5 + 0.5, e0, 0, 1))
		return p
	var trunk: PackedVector3Array = way.call(top, struck.foot, 46, 5.2, 1.0)
	for i in 7:
		var k := r.randi_range(6, 36)
		var from := trunk[k]
		var a := r.randf() * TAU
		var far := r.randf_range(25, 85)
		way.call(from, from + Vector3(cos(a) * far, -r.randf_range(25, 80), sin(a) * far), 14, 3.4, 0.42)
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	s[Mesh.ARRAY_NORMAL] = n
	s[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
	bolt.mesh = m
	bolt.extra_cull_margin = 40.0


func sound(at: Vector3, seed_: int) -> void:
	if ears.is_empty():
		return
	var p: AudioStreamPlayer3D = ears[seed_ % ears.size()]
	var d := at.distance_to(eye)
	if AudioServer.get_bus_index("Sounds") >= 0:
		p.bus = "Sounds"
	p.stream = thunder[seed_ % TAKES]
	p.position = eye + (at - eye).normalized() * 40.0
	p.unit_size = 40.0
	p.volume_db = -3.0 - 14.0 * smoothstep(80.0, 1200.0, d)
	p.attenuation_filter_cutoff_hz = lerpf(9000.0, 700.0, smoothstep(60.0, 900.0, d))
	p.pitch_scale = 0.92 + 0.16 * float(seed_ % 97) / 97.0
	p.play()


func crystal() -> void:  # STAND-IN: one large and four small six-sided crystals
	shard_look.shader = load("res://shaders/red_shard.gdshader")
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var one := func(at: Vector3, size: float, wide: float, lean: Basis) -> void:
		var ring := []
		for i in 6:
			var a := i * TAU / 6.0 + r.randf_range(-0.16, 0.16)
			ring.append(Vector3(cos(a), 0, sin(a)) * wide * r.randf_range(0.8, 1.15))
		var tip := Vector3(wide * 0.25, size, -wide * 0.1)
		var up := []
		for i in 6:
			up.append(ring[i] * 0.86 + Vector3.UP * size * r.randf_range(0.62, 0.80))
		var face := func(p: Array) -> void:
			for k in range(1, p.size() - 1):
				var q := [lean * p[0] + at, lean * p[k] + at, lean * p[k + 1] + at]
				var m: Vector3 = (q[2] - q[0]).cross(q[1] - q[0]).normalized()
				for e: Vector3 in q:
					v.append(e)
					n.append(m)
		for i in 6:
			var j := (i + 1) % 6
			face.call([ring[i] - Vector3.UP * 1.5, up[i], up[j], ring[j] - Vector3.UP * 1.5])
			face.call([up[i], tip, up[j]])
	one.call(Vector3.ZERO, 7.2, 1.05, Basis(Vector3(0, 0, 1), -0.22) * Basis(Vector3(1, 0, 0), 0.08))
	for q: Array in [[1.3, 0.4, 2.3, -0.6, 0.2], [-1.0, 0.8, 1.7, 0.5, 0.4], [0.3, -1.2, 1.9, -0.1, -0.6], [-0.9, -0.7, 1.3, 0.6, -0.3]]:
		one.call(Vector3(q[0], 0, q[1]), q[2], q[2] * 0.17, Basis(Vector3(0, 0, 1), q[3]) * Basis(Vector3(1, 0, 0), q[4]))
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	s[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
	var e := MeshInstance3D.new()
	e.name = "cliff_shard"  # solid, like the rock walls
	e.mesh = m
	e.material_override = shard_look
	# the points themselves are moved: what is solid takes them as they are
	var at := Vector3(heart.x, main.ground_at(heart.x, heart.z), heart.z)
	for i in v.size():
		v[i] += at
	s[Mesh.ARRAY_VERTEX] = v
	m.clear_surfaces()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
	main.add_child(e)
