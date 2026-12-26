extends Node3D
# One thrown word, from the hands to the last glow in the ground (words.gd). Everything follows from its age: no memory, no particles, no real light.
# In the hands and in the air it is the word of the ritual (ritual/word.gdshader). It strikes: the word burns into whatever is there, breaks in two, cracks run out from it (scar.gdshader), stone and dust fly (chips.gdshader).
enum { NONE, HELD, FLIES, STRUCK }
const Gestures := preload("../figure/gestures.gd")
const HIGH := 0.17  # metres, the word between the hands
const LARGE := 2.3  # and where it strikes, with its full strength
const STANDS := 0.10  # so many seconds it stands there whole
const FALLS := 0.42  # then it breaks in two and is gone after so many
const FAST := 58.0  # metres a second
const LASTS := 9.0  # seconds until nothing is left of it in the ground
const SKY := {"rin": 0.95}  # words that are thrown into the sky: seconds until they are in the clouds
const SPAN := 9.0  # metres, the box in which scar.gdshader looks for the ground: wide enough for the longest crack
const HARMS := 20.0  # health a full "tak" costs in its middle (life/life.gd)
const HARMS_LEAST := 12.0  # thrown at once
const HARMS_SMALL := 8.0  # each of the five of "take"
const LEAD := 0.10  # every blow in the sound files comes so many seconds after the beginning
static var box := BoxMesh.new()
static var chips := ArrayMesh.new()
static var pictures := {}  # of the words
static var veil: Texture2D
static var last_take := 0
static var sounds := {}
var main: Node3D
var phase := NONE
var age := 0.0
var charge := 0.0
var power := 0.0
var glows := 0.0
var own := false  # their own hands: these have their own field of view
var quiet := false
var dims := 1.0  # of the light when it strikes: less, where it does so before somebody's own feet
var from := Transform3D.IDENTITY
var goal := Vector3.ZERO
var normal := Vector3.UP
var long := 0.2  # seconds of its flight
var struck := false
var small := 1.0  # its size: "take" throws five small ones (many.gd)
var tone := 1.0  # pitch of its blow
var hushed := false  # it neither hums nor is spoken, one of the others does it
var airy := false  # it struck a body: nothing stays in the ground
var by := -1  # who has thrown it; 0 is this player
var sealed := false  # the sound of the seal has begun
var words: Array[MeshInstance3D] = []
var name_ := "tak"  # which word it is
var paint: ShaderMaterial
var fire: ShaderMaterial  # or it burns, as the words of "rag mulu" do
var glow := MeshInstance3D.new()
var scar := MeshInstance3D.new()
var burst := MeshInstance3D.new()
var hums := AudioStreamPlayer3D.new()
var says := AudioStreamPlayer3D.new()
var breaks := AudioStreamPlayer3D.new()


static func look(file: String, order: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(("res://ritual/%s.gdshader" if file in ["word", "glow"] else "res://words/%s.gdshader") % file)
	m.render_priority = order
	for k: String in preload("../ritual/ritual.gd").WRATH:
		m.set_shader_parameter(k, preload("../ritual/ritual.gd").WRATH[k])
	m.set_shader_parameter(&"word_map", pictures.tak)
	m.set_shader_parameter(&"veil_map", veil)
	return m


static func prepare(main_: Node3D) -> void:
	for n: String in ["tak", "take", "taki", "taku", "rin", "mor", "mulu", "rag", "sen", "lir", "gar", "ren", "tur", "hos"]:
		pictures[n] = main_.picture("res://assets/kirren/%s.png" % n)
	veil = main_.storm.shard_look.get_shader_parameter("veil_map")
	sounds.seal_1 = AudioStreamWAV.load_from_file("res://sound/ritual/seal_1.wav")
	box.size = Vector3(SPAN, 4.0, SPAN)
	chips = _chips()
	var files := ["tak_holds", "tak_spoken", "take_seal", "take_splits", "take_holds", "take_spoken"]  # those of "take", "taki", "taku", "gar" and "ren": tools/word_sounds.py, and the spoken and breaking ones of "tak", "take", "ren": tools/skill_sounds.py
	files += ["taki_seal", "taki_holds", "taki_planted", "taki_waits", "taki_hush", "taki_sinks"]
	files += ["taku_seal", "taku_rises", "taku_holds", "taku_warns", "taku_opens", "taku_leaves", "taku_fails"]
	files += ["gar_seal", "gar_holds", "gar_lashed", "gar_runs", "gar_burns", "gar_burning", "gar_dies"]
	files += ["ren_seal", "ren_holds", "ren_shout"]
	for i in 3:
		files.append("gar_touches_%d" % (i + 1))
		files.append("ren_passes_%d" % (i + 1))
		files.append("taku_catches_%d" % (i + 1))
	for i in 5:
		files.append("take_breaks_%d" % (i + 1))
	for i in 4:
		files.append("taki_breaks_%d" % (i + 1))
		files.append("tak_breaks_%d" % (i + 1))
	for n: String in files:
		var w := AudioStreamWAV.load_from_file("res://sound/words/%s.wav" % n)
		if n.ends_with("_holds") or n in ["taki_waits", "gar_burns", "gar_burning"]:
			var raw := w.data
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			@warning_ignore("integer_division")
			w.loop_end = raw.size() / 2
			raw.append_array(raw.slice(0, 64))  # the engine reads a little past the end when a loop turns
			w.data = raw
		sounds[n] = w
	sounds.tak_breaks = sounds.tak_breaks_1


# Dust, stones and sparks in one mesh. color: luck, luck, luck, kind (0 dust, 0.5 stone, 1 spark); vertex: the way it flies; custom0: the corner
static func _chips() -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 31
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var k := PackedFloat32Array()
	var put := func(way: Vector3, tone: Color, corner: Vector3) -> void:
		v.append(way)
		c.append(tone)
		k.append_array([corner.x, corner.y, corner.z, 0.0])
	for i in 10 + 26 + 44:
		var a := r.randf() * TAU
		var out := sqrt(r.randf())
		var kind := 0.0 if i < 10 else (0.5 if i < 36 else 1.0)
		var way := Vector3(cos(a) * out, r.randf_range(0.10, 0.5) if kind == 0.0 else r.randf_range(0.35, 1.0), sin(a) * out)
		var tone := Color(r.randf(), r.randf(), r.randf(), kind)
		if kind == 0.5:  # a splinter of stone: four corners, four faces
			var p: Array[Vector3] = []
			for j in 4:
				var q := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)) * 0.35
				p.append(q + [Vector3(0, 1.1, 0), Vector3(0.8, -0.4, 0), Vector3(-0.5, -0.4, 0.6), Vector3(-0.4, -0.5, -0.6)][j])
			for f: Array in [[0, 1, 2], [0, 2, 3], [0, 3, 1], [1, 3, 2]]:
				for j: int in f:
					put.call(way, tone, p[j])
		else:
			for q: Vector3 in [
				Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)
			]:
				put.call(way, tone, q)
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	s[Mesh.ARRAY_COLOR] = c
	s[Mesh.ARRAY_CUSTOM0] = k
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


# Lies on the ground: y out of it, -z the way the word flew, so that whoever threw it can read it
static func laid(at: Vector3, out: Vector3, way: Vector3, size: float) -> Transform3D:
	var up := way if absf(out.y) > 0.6 else Vector3.UP  # on a wall it stands upright
	up = (up - out * up.dot(out)).normalized()
	if up.length() < 0.5:
		up = Vector3.FORWARD
	return Transform3D(Basis(up.cross(out), out, -up) * Basis.from_scale(Vector3(size, 1.0, size)), at)


func _ready() -> void:
	top_level = true
	paint = look("word", 2)
	var square := QuadMesh.new()
	for i in 4:  # itself, and three weaker pictures of itself behind it
		var n := MeshInstance3D.new()
		n.mesh = square
		n.material_override = paint
		words.append(n)
	glow.mesh = QuadMesh.new()
	(glow.mesh as QuadMesh).size = Vector2(2, 2)
	glow.material_override = look("glow", 2)  # its values are not for each instance, so each has its own
	scar.mesh = box
	scar.material_override = look("scar", 1)
	burst.mesh = chips
	burst.material_override = look("chips", 3)
	for n: MeshInstance3D in words + ([glow, scar, burst] as Array[MeshInstance3D]):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		n.top_level = true
		if n != scar:
			n.custom_aabb = AABB(Vector3.ONE * -12.0, Vector3.ONE * 24.0)
		add_child(n)
	for p: AudioStreamPlayer3D in [hums, says, breaks]:
		p.top_level = true
		p.unit_size = 1.5
		p.max_db = 0.0
		p.max_distance = 60.0
		p.attenuation_filter_db = -8.0
		p.panning_strength = 0.6
		p.bus = &"Sounds" if AudioServer.get_bus_index(&"Sounds") >= 0 else &"Master"
		add_child(p)
	breaks.unit_size = 9.0  # the blow is heard far over the land: Wrath cannot be quiet
	breaks.max_distance = 260.0
	hums.stream = sounds.tak_holds
	says.stream = sounds.tak_spoken
	breaks.stream = sounds.tak_breaks


func take(own_: bool, which := "tak") -> void:
	stop()
	quiet = false
	by = -1
	dims = 1.0
	small = 1.0
	tone = 1.0
	hushed = false
	burns(false)
	hums.stream = sounds[which + "_holds"] if which in ["take", "taki", "taku", "gar", "ren"] else sounds.tak_holds
	breaks.stream = sounds.tak_breaks
	breaks.max_db = 0.0
	says.unit_size = 1.5
	if which != name_:
		name_ = which
		paint.set_shader_parameter(&"word_map", pictures[which])
	phase = HELD
	own = own_
	charge = 0.0
	glows = 0.0


func burns(on: bool) -> void:
	if on and fire == null:
		fire = look("ward_word", 2)
	if on:
		fire.set_shader_parameter(&"word_map", pictures[name_])
	for n in words:
		n.material_override = fire if on else paint


func stop() -> void:
	phase = NONE
	age = 0.0
	struck = false
	for n: MeshInstance3D in words + ([glow, scar, burst] as Array[MeshInstance3D]):
		n.visible = false
	for p: AudioStreamPlayer3D in [hums, says, breaks]:
		p.stop()


static func _another() -> AudioStreamWAV:  # one of the four takes of a breaking "tak", never the same twice in a row
	last_take = (last_take + randi_range(1, 3)) % 4
	return sounds["tak_breaks_%d" % (last_take + 1)]


func gone_out() -> bool:
	if glows > 0.0:
		return false
	stop()
	return true


func shines() -> float:
	return (0.35 + 0.65 * charge) * glows if phase == HELD else 0.0


func _zoom() -> float:
	return tan(deg_to_rad(main.walker.cam.fov) * 0.5) / tan(deg_to_rad(50.0) * 0.5) if own else 1.0


func _shows(i: int, at: Transform3D, written: float, strength: float) -> void:
	var n := words[i]
	n.visible = strength > 0.003
	n.global_transform = at
	n.set_instance_shader_parameter(&"written", written)
	n.set_instance_shader_parameter(&"strength", strength)
	n.set_instance_shader_parameter(&"moment", age)
	n.set_instance_shader_parameter(&"broken", 0.0)
	n.set_instance_shader_parameter(&"melts", 0.0)
	n.set_instance_shader_parameter(&"flare", 0.0)


func _lights(at: Vector3, radius: float, strength: float, star: float, before := 0.0) -> void:
	glow.visible = strength > 0.003
	glow.global_position = at
	var m: ShaderMaterial = glow.material_override
	m.set_shader_parameter(&"radius", radius)
	m.set_shader_parameter(&"strength", strength)
	m.set_shader_parameter(&"star", star)
	m.set_shader_parameter(&"before", before)


# The hands make their seal, or wait with the word ready: only a light between them. now: see Gestures._cast()
func wait(now: float, seat: Vector3, dt: float) -> void:
	charge = 0.0
	age = 0.0  # the word writes itself from the beginning
	words[0].visible = false
	hums.stop()
	var y := now - Gestures.GATHERS
	var to := 0.0
	if now >= Gestures.GATHERS:
		to = maxf(2.2 * Gestures.spark(y), 0.45 * smoothstep(0.46, 0.7, y))
		if y > 0.45 - LEAD and not sealed and y < 0.6:
			says.stream = sounds[name_ + "_seal"] if name_ in ["take", "taki", "taku", "gar", "ren"] else sounds.seal_1
			says.pitch_scale = 1.0
			says.position = seat
			says.play()
			sealed = true
	elif now > 0.0:
		to = 0.45 + 0.06 * sin(main.time * 2.3)
	if now < Gestures.GATHERS or y < 0.1:
		sealed = false
	glows = move_toward(glows, to, dt * (16.0 if to > glows else 4.0))
	_lights(seat, 0.24 * _zoom(), glows * 0.55, 0.0)


# In the hands. now: how far it is charged, 0: it goes out
func keep(now: float, shaky: float, seat: Vector3, eye: Vector3, dt: float) -> void:
	age += dt
	glows = move_toward(glows, 1.0 if now > 0.0 else 0.0, dt * (9.0 if now > 0.0 else 5.0))
	charge = now if now > 0.0 else charge
	var away := (eye - seat).normalized()
	var side := Vector3.UP.cross(away).normalized()
	var z := _zoom()
	var tall := HIGH * small * z * (0.72 + 0.28 * charge)
	# a hurried word does not hold still
	var tremble := (0.0010 + 0.011 * minf(shaky, 1.0)) * z
	var at := (
		seat + side * tremble * (sin(age * 61.0) + 0.7 * sin(age * 97.0)) + Vector3.UP * tremble * (sin(age * 73.0) + 0.6 * sin(age * 47.0))
	)
	from = Transform3D(Basis(side * tall * 140.0 / 240.0, away.cross(side) * tall, away), at)
	_shows(0, from, smoothstep(0.02, 0.32, age), glows * (0.62 + 0.75 * charge))
	_lights(at, 0.30 * z * (0.8 + 0.4 * charge), glows * (0.30 + 0.75 * charge), 0.0)
	if quiet or hushed:
		return
	if not hums.playing and now > 0.0:
		hums.play()
	hums.position = seat
	glows = minf(glows, 1.0)
	hums.volume_db = linear_to_db(maxf(glows * (0.10 + 0.55 * charge), 0.0001))
	hums.pitch_scale = 0.84 + 0.42 * charge


func fly(to: Vector3, out: Vector3, power_: float) -> void:
	goal = to
	normal = out
	power = power_
	phase = FLIES
	age = 0.0
	struck = false
	long = SKY.get(name_, 0.05 + from.origin.distance_to(to) / FAST)
	hums.stop()
	if quiet or hushed:
		return
	if name_ != "tak":  # wake.gd speaks
		return
	says.stream = sounds.tak_spoken
	says.pitch_scale = 1.0
	says.position = from.origin
	says.play(LEAD - 0.03)


# Into the sky: it is flung out, gathers speed, and its light grows as it goes, so that one sees it to the end
func _climb() -> void:
	var u := age / long
	if u >= 1.0:
		stop()
		return
	var eye: Vector3 = main.walker.cam.global_position
	for i in 4:
		var v := clampf(u - i * 0.0035, 0.0, 1.0)
		var at := from.origin.lerp(goal, pow(v, 2.3))
		var tall := maxf(from.basis.get_scale().y, eye.distance_to(at) * 0.052) * (1.0 - 0.55 * u)
		var away := (eye - at).normalized()
		var side := Vector3.UP.cross(away).normalized()
		var strength: float = [1.7, 0.6, 0.3, 0.15][i]
		_shows(i, Transform3D(Basis(side * tall * 140.0 / 240.0, away.cross(side) * tall, away), at), 1.0, strength)
	var there := words[0].global_position
	_lights(there, maxf(0.5, eye.distance_to(there) * 0.075), 1.6, 1.2)


func step(dt: float) -> void:
	if phase == NONE or phase == HELD:
		return
	age += dt
	if SKY.has(name_):
		_climb()
		return
	var after := age - long
	var size := lerpf(0.62, 1.0, power)
	var way := (goal - from.origin).normalized()
	var end := laid(goal, normal, way, 1.0)
	# as a picture it stands upright; in the ground its height lies along -z
	var tall := LARGE * size * small
	var last := Basis(end.basis.x * tall * 140.0 / 240.0, -end.basis.z * tall, end.basis.y)
	var foot := goal + normal * 0.12
	if normal.y > 0.6:  # on the ground it comes down standing, its face to whoever threw it, so that no grass hides it
		var face := (from.origin - goal) * Vector3(1, 0, 1)
		face = face.normalized() if face.length() > 0.1 else Vector3.BACK
		last = Basis(Vector3.UP.cross(face) * tall * 140.0 / 240.0, Vector3.UP * tall, face)
		foot = goal + Vector3.UP * tall * 0.40
	var strikes := power > 0.0
	var broken := smoothstep(STANDS, FALLS, after)
	if after < FALLS:
		for i in 4:
			var u := clampf((age - i * 0.018) / long, 0.0, 1.0)
			var k := u * (0.55 + 0.45 * u)
			var turned := from.basis.orthonormalized().get_rotation_quaternion()
			if strikes:
				turned = turned.slerp(last.orthonormalized().get_rotation_quaternion(), smoothstep(0.60, 1.0, u))
			var big := from.basis.get_scale().lerp(last.get_scale(), pow(k, 0.7))
			var there := (1.0 - broken) * (1.0 if i == 0 or after < 0.03 else 0.0) if strikes else (1.0 - smoothstep(0.65, 1.0, u))
			var at := from.origin.lerp(foot, k) + Vector3.DOWN * 0.35 * tall * broken * broken
			_shows(
				i, Transform3D(Basis(turned) * Basis.from_scale(Vector3(big.x, big.y, 1.0)), at), 1.0, [1.5, 0.55, 0.30, 0.15][i] * there
			)
			words[i].set_instance_shader_parameter(&"broken", broken)
	else:
		for n in words:
			n.visible = false
	if after < 0.0:
		var fade := 1.0 if strikes else 1.0 - smoothstep(0.65, 1.0, age / long)
		_lights(words[0].global_position, small * lerpf(0.4, 1.3, age / long), 0.9 * fade, 0.0, 0.2)
		return
	if not strikes:
		stop()
		return
	if not struck:
		struck = true
		phase = STRUCK
		airy = main.words.in_air(goal)
		if airy and goal.distance_to(main.walker.cam.global_position) < 2.0:  # this player is the one: hit, not blind
			dims = minf(dims, 0.3)
		scar.global_transform = Transform3D(end.basis * Basis.from_scale(Vector3.ONE * small), goal)
		scar.set_instance_shader_parameter(&"shrunk", small)
		scar.set_instance_shader_parameter(&"kind", 0.0)
		scar.set_instance_shader_parameter(&"size", size)
		scar.set_instance_shader_parameter(&"luck", fposmod(goal.x * 7.13 + goal.z * 3.71, 50.0))
		burst.global_transform = Transform3D(end.basis, goal)
		burst.set_instance_shader_parameter(&"size", size * sqrt(small))
		burst.set_instance_shader_parameter(&"red", main.share_at(goal.x, goal.z))
		if not quiet:
			main.words.knocks(
				goal,
				(1.6 + 0.9 * power) * lerpf(0.5, 1.0, small),
				3.0 * sqrt(small),
				(4.0 + 3.0 * power) * sqrt(small),
				3.4 * sqrt(small),
				int(goal.x * 7.0),
				by,
				-1,
				HARMS_SMALL if small < 0.8 else lerpf(HARMS_LEAST, HARMS, power)
			)  # a push, no more: the storm is what throws people
			if breaks.stream == sounds.tak_breaks:
				breaks.stream = _another()
			breaks.position = goal
			breaks.pitch_scale = (1.12 - 0.17 * power) * tone
			breaks.volume_db = lerpf(-5.0, 0.0, power) + linear_to_db(lerpf(0.3, 1.0, small))
			if main.words.guard.all.values().any(func(s: RefCounted) -> bool: return s.hit == main.time):
				breaks.max_db = -10.0  # "taku" has caught it: it stops dead, and is heard from there. So near only the upper limit counts
			breaks.play(LEAD - 0.01)
	_lights(foot, 3.6 * size * small * (0.35 + 0.65 * dims), 2.6 * dims * exp(-after / 0.16), 0.5 * dims * exp(-after / 0.07), 0.6)
	scar.visible = after < LASTS and not airy
	scar.set_instance_shader_parameter(&"age", after)
	scar.set_instance_shader_parameter(&"strength", 1.0 - smoothstep(LASTS * 0.55, LASTS, after))
	burst.visible = after < 2.6
	burst.set_instance_shader_parameter(&"age", after)
	if after > LASTS:
		stop()
