extends Node3D
# What the oasis remembers: the old kingdom, seen only in the water, and the three signs moon, star, sun, lighting up from left to right.
# The city is painted once by PAINT into one picture; shaders/remembrance_vision.gdshader mirrors it in the water, the journal shows the same picture. Nothing of the world is drawn a second time.
# Also the drawings on the pages of the desert: the map of the archivist and the sketch under the hour.
#     begin()    shows it from the beginning; desert.gd calls tick() while one is in the desert
const PAINT := """shader_type canvas_item;  // the old kingdom from afar. x: -1 to 1, y: 0 to 1 upwards. Alpha: what is not sky
render_mode blend_disabled;
float hash(float n) { return fract(sin(n * 127.1 + 3.7) * 43758.5453); }
float noise1(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n = i.x + i.y * 57.0;
	return mix(mix(hash(n), hash(n + 1.0), f.x), mix(hash(n + 57.0), hash(n + 58.0), f.x), f.y);
}
vec4 over(vec4 a, vec3 c, float k) { return vec4(mix(a.rgb, c, k), max(a.a, k)); }
const float SOFT = 0.0022;
float box(vec2 p, vec2 at, vec2 half_) { vec2 d = abs(p - at) - half_; return 1.0 - smoothstep(-SOFT, SOFT, max(d.x, d.y)); }
float arch(vec2 p, vec2 foot, float half_, float high) {  // a door or window with a round top
	vec2 q = p - foot;
	float d = q.y > high ? length(q - vec2(0.0, high)) - half_ : max(abs(q.x) - half_, -q.y);
	return 1.0 - smoothstep(-SOFT, SOFT, d);
}
const vec3 PALE = vec3(0.98, 0.80, 0.52);
const vec3 SHADE = vec3(0.60, 0.40, 0.27);
const vec3 HOLE = vec3(0.24, 0.17, 0.15);
const vec3 BLUE = vec3(0.10, 0.60, 0.60);
vec3 round_(vec3 a, vec3 b, float x) { return mix(a, b, smoothstep(-0.7, 0.9, x)); }  // light from the left
vec4 dome(vec4 c, vec2 p, vec2 foot, float r) {
	vec2 q = (p - foot) / r;
	c = over(c, round_(PALE, SHADE, q.x), box(p, foot + vec2(0.0, -0.20 * r), vec2(0.94, 0.22) * r));
	for (float i = -3.0; i < 3.5; i++)
		c = over(c, HOLE, arch(p, foot + vec2(i * 0.27, -0.36) * r, 0.065 * r, 0.16 * r));
	float d = length(vec2(q.x, q.y * 0.88)) - 1.0 + 0.10 * max(q.y - 0.75, 0.0);
	vec3 tile = round_(BLUE * 1.35, BLUE * 0.50, q.x) * (0.92 + 0.08 * sin(q.x * 38.0 / max(sqrt(max(1.0 - q.y * q.y * 0.77, 0.02)), 0.1)));
	tile = mix(tile, vec3(1.0, 0.78, 0.34), smoothstep(0.045, 0.03, abs(q.y - 0.10)));
	tile += vec3(0.45, 0.45, 0.35) * exp(-dot(q - vec2(-0.42, 0.55), q - vec2(-0.42, 0.55)) * 14.0);
	c = over(c, tile, q.y > 0.0 ? 1.0 - smoothstep(-SOFT / r, SOFT / r, d) : 0.0);
	c = over(c, vec3(1.0, 0.80, 0.36), box(p, foot + vec2(0.0, 1.22 * r), vec2(0.018, 0.13) * r));
	return over(c, vec3(1.0, 0.84, 0.42), 1.0 - smoothstep(-SOFT, SOFT, length(p - foot - vec2(0.0, 1.30 * r)) - 0.055 * r));
}
vec4 tower(vec4 c, vec2 p, float x, float w, float foot, float top) {
	float s = (p.x - x) / w;
	c = over(c, round_(PALE, SHADE, s), box(p, vec2(x, (foot + top) * 0.5), vec2(w, (top - foot) * 0.5)));
	c = over(c, round_(PALE, SHADE, s) * 1.04, box(p, vec2(x, top - 0.05), vec2(w * 1.35, 0.008)));
	c = over(c, HOLE, arch(p, vec2(x, top - 0.038), w * 0.36, 0.016));
	c = over(c, HOLE, arch(p, vec2(x, (foot + top) * 0.5), w * 0.22, 0.02));
	vec2 q = (p - vec2(x, top)) / w;
	return over(c, round_(BLUE * 1.3, BLUE * 0.5, q.x), q.y > 0.0 && q.y < 2.05 ? 1.0 - smoothstep(-SOFT / w, SOFT / w, abs(q.x) - 1.12 * sqrt(max(1.0 - q.y / 2.1, 0.0))) : 0.0);
}
vec4 houses(vec4 c, vec2 p, float n, float foot, float low, float high, float seed, float wide, vec3 tone) {  // one row of cubes, each of another height
	for (float k = -1.0; k < 1.5; k++) {
		float i = floor(p.x * n) + k, a = hash(i + seed), b = hash(i * 1.7 + seed + 9.0), x = (i + 0.5 + (b - 0.5) * 0.5) / n;
		if (abs(x) > wide)
			continue;
		float w = (0.42 + 0.30 * b) / n, top = foot + mix(low, high, a) * (1.0 - 0.55 * pow(abs(x) / wide, 2.0)), s = (p.x - x) / w;
		vec3 wall = (s > 0.45 ? SHADE : PALE) * tone * (0.88 + 0.18 * hash(i + seed + 3.0)) * (0.94 + 0.08 * noise1(p * 70.0));
		float in_ = box(p, vec2(x, (foot + top) * 0.5), vec2(w, (top - foot) * 0.5));
		c = over(c, wall, in_);
		c = over(c, PALE * tone * 1.05, box(p, vec2(x, top), vec2(w * 1.06, 0.005)));
		vec2 q = vec2((p.x - x) / w * 2.2, (top - 0.030 - p.y) / 0.052);
		vec2 cell = floor(q + vec2(0.5, 0.0));
		if (in_ > 0.5 && abs(cell.x) < 1.5 && cell.y >= 0.0 && s < 0.45 && hash(i * 3.0 + cell.x * 5.0 + cell.y * 11.0 + seed) > 0.35)
			c = over(c, HOLE, arch(p, vec2(x + cell.x * w / 2.2, top - 0.030 - (cell.y + 0.75) * 0.052), 0.0055, 0.013));
	}
	return c;
}
vec4 palm(vec4 c, vec2 p, vec2 foot, float high) {
	vec2 q = (p - foot) / high;
	float bend = 0.10 * q.y * q.y * sign(hash(foot.x * 91.0) - 0.5);
	c = over(c, vec3(0.42, 0.29, 0.18), q.y > 0.0 && q.y < 1.0 ? 1.0 - smoothstep(0.018, 0.034, abs(q.x - bend)) : 0.0);
	vec2 t = q - vec2(bend, 1.0);
	for (float i = 0.0; i < 9.0; i++) {
		float a = 0.35 + (i - 4.0) * 0.62 * 0.5, l = 0.46;
		vec2 dir = vec2(sin(a * 1.5), cos(a * 1.5));
		float s = clamp(dot(t, dir), 0.0, l);
		vec2 on = dir * s - vec2(0.0, 1.5 * s * s);
		c = over(c, mix(vec3(0.36, 0.52, 0.20), vec3(0.13, 0.27, 0.13), smoothstep(0.0, 6.0, i)), 1.0 - smoothstep(0.030, 0.050, length(t - on) + 0.05 * s));
	}
	return c;
}
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	vec4 c = vec4(PALE * 0.7, 0.0);
	c = tower(c, p, -0.62, 0.020, 0.2, 0.62);
	c = tower(c, p, 0.70, 0.022, 0.2, 0.58);
	c = houses(c, p, 13.0, 0.30, 0.10, 0.34, 11.0, 0.92, vec3(0.90, 0.86, 0.90));
	c = dome(c, p, vec2(-0.40, 0.58), 0.065);
	c = dome(c, p, vec2(0.52, 0.56), 0.060);
	c = tower(c, p, -0.17, 0.024, 0.3, 0.82);
	c = tower(c, p, 0.33, 0.024, 0.3, 0.80);
	c = over(c, round_(PALE, SHADE, (p.x - 0.08) / 0.24), box(p, vec2(0.08, 0.48), vec2(0.215, 0.145)));
	for (float i = -3.0; i < 3.5; i++)
		c = over(c, HOLE, arch(p, vec2(0.08 + i * 0.058, 0.50), 0.014, 0.055));
	c = dome(c, p, vec2(0.08, 0.675), 0.160);
	c = houses(c, p, 11.0, 0.22, 0.08, 0.26, 47.0, 0.97, vec3(1.0));
	// the aqueduct, and the water that falls from it
	float a = 0.072, i = floor(p.x / a) + 0.5;
	float wall = box(p, vec2(0.0, 0.175), vec2(0.99, 0.085)) * (1.0 - arch(p, vec2(i * a, 0.09), 0.026, 0.085));
	c = over(c, mix(PALE, SHADE, 0.22) * (0.90 + 0.14 * noise1(p * vec2(60.0, 130.0))), wall);
	c = over(c, SHADE * 0.62, box(p, vec2(0.0, 0.175), vec2(0.99, 0.085)) * arch(p, vec2(i * a, 0.09), 0.026, 0.085));
	c = over(c, PALE * 1.05, box(p, vec2(0.0, 0.262), vec2(1.0, 0.007)));
	for (float k = 0.0; k < 3.0; k++) {
		vec2 at = vec2(-0.47 + k * 0.47, 0.14);
		c = over(c, mix(vec3(0.34, 0.78, 0.80), vec3(0.95, 1.0, 0.98), noise1(vec2(p.x * 170.0, p.y * 9.0))), box(p, at, vec2(0.021 + 0.006 * (0.26 - p.y) / 0.2, 0.125)));
	}
	// gardens
	float hill = 0.060 + 0.055 * noise1(vec2(p.x * 9.0, 1.0)) + 0.030 * noise1(vec2(p.x * 37.0, 5.0));
	float falls = min(min(abs(p.x + 0.47), abs(p.x)), abs(p.x - 0.47));
	hill *= smoothstep(0.015, 0.06, falls);
	c = over(c, mix(vec3(0.16, 0.30, 0.13), vec3(0.45, 0.56, 0.22), noise1(p * vec2(60.0, 90.0)) * smoothstep(-0.05, 0.12, p.y + 0.1 * noise1(p * 24.0))), 1.0 - smoothstep(hill - 0.006, hill, p.y));
	c = over(c, vec3(0.86, 0.36, 0.52), (1.0 - smoothstep(hill - 0.02, hill - 0.012, p.y)) * smoothstep(0.80, 0.86, noise1(p * vec2(130.0, 150.0) + 7.0)) * 0.8);
	for (float k = 0.0; k < 9.0; k++)
		c = palm(c, p, vec2(-0.88 + k * 0.22 + 0.05 * hash(k), 0.05), 0.13 + 0.06 * hash(k + 5.0));
	float ends = smoothstep(1.0, 0.90, abs(p.x));
	COLOR = vec4(c.rgb, c.a * ends);
}
"""
const Vision := preload("vision.gd")
const Threads := preload("threads.gd")
const NOTES := ["note_moon", "note_star", "note_sun"]
const CLEARS := 2.4  # seconds until the city stands in the water
const GOES := 3.0
const GOLD := Color(1.0, 0.78, 0.36)
var quest: Node3D
var main: Node3D
var water := MeshInstance3D.new()
var look: ShaderMaterial
var painting: SubViewport
var t := -1.0  # seconds since it began; under 0: nothing is shown
var way := Vector2.ZERO  # over the water, away from the eye
var said := 0  # how many signs have sounded
var paint: Shader
var task := -1


func _init(q: Node3D) -> void:
	quest = q
	main = q.main
	task = WorkerThreadPool.add_task(prepare, true)  # reading a shader takes the engine longer than a picture may wait


func _exit_tree() -> void:
	Threads.over = true
	_finish()
	if water.get_parent() == null:  # never built
		water.free()


func _finish() -> void:
	if task >= 0:
		Threads.finish(task)
		task = -1


func prepare() -> void:  # on a thread
	paint = Shader.new()
	paint.code = PAINT
	paint.get_shader_uniform_list()


func read() -> bool:  # only then build() has not to wait
	return task < 0 or WorkerThreadPool.is_task_completed(task)


func build() -> void:
	_finish()
	painting = SubViewport.new()
	painting.size = Vector2i(1024, 512)
	painting.transparent_bg = true
	painting.disable_3d = true
	painting.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sheet := ColorRect.new()
	sheet.size = painting.size
	sheet.material = ShaderMaterial.new()
	sheet.material.shader = paint
	painting.add_child(sheet)
	add_child(painting)
	look = ShaderMaterial.new()
	look.shader = load("res://shaders/remembrance_vision.gdshader")
	look.set_shader_parameter("city", painting.get_texture())
	var pond: Dictionary = main.dune.place.pond
	var q := PlaneMesh.new()
	q.size = Vector2(pond.rx, pond.rz) * 2.6
	water.mesh = q
	water.position = Vector3(pond.x, pond.level, pond.z)
	water.material_override = look
	look.render_priority = 2
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.visible = false
	add_child(water)


func begin() -> void:
	t = 0.0
	said = 0
	way = Vector2.ZERO


func end() -> void:
	t = -1.0
	water.visible = false


static func strength(at: float, i: int) -> float:  # of a sign, 0 to 1. They stay together for a while, then all go
	var s: Dictionary = preload("state.gd").quest.seconds
	return smoothstep(0.0, 0.7, at - CLEARS - i * s.symbol) * (1.0 - smoothstep(0.0, GOES, at - last()))


static func last() -> float:
	var s: Dictionary = preload("state.gd").quest.seconds
	return CLEARS + 3.0 * s.symbol + s.symbols_linger


func tick(dt: float) -> void:
	if t < 0.0:
		return
	t += dt
	if t > last() + GOES:
		end()
		return
	var pond := quest.place("oasis") as Vector3
	var eye: Vector3 = main.walker.cam.global_position
	var to := Vector2(pond.x - eye.x, pond.z - eye.z)
	if way == Vector2.ZERO:
		way = to.normalized()
	way = Vector2.from_angle(lerp_angle(way.angle(), to.angle(), 1.0 - exp(-dt * 1.5)))  # it turns with whoever walks along the bank
	var shore: float = quest.State.to_shore(Vector3(eye.x, pond.y, eye.z))
	var middle := Vector2(eye.x, eye.z) + way * minf(shore + 4.6, to.length())
	water.visible = true
	look.set_shader_parameter("shows", shows(t))
	look.set_shader_parameter("stand", Vector4(pond.x, pond.z, way.x, way.y))
	look.set_shader_parameter("signs_at", Vector4(middle.x, middle.y, 2.5, 0.82))
	look.set_shader_parameter("fine", 0.0 if main.level == "low" else 1.0)
	if said < 3 and strength(t, said) > 0.02:
		quest.play(NOTES[said], Vector3(middle.x, pond.y, middle.y), false)
		said += 1


static func shows(at: float) -> Vector4:
	return Vector4(
		strength(at, 0), strength(at, 1), strength(at, 2), smoothstep(0.0, CLEARS, at) * (1.0 - smoothstep(0.0, GOES, at - last()))
	)


# ---- pictures on a page
func card() -> Control:  # the same out of the journal
	return Card.new(self)


func map() -> Control:
	return Map.new(main, quest.snap.get("oasis_seen", false))


func sketch() -> Control:
	return Sketch.new()


func carving() -> Control:
	return Sketch.new(true)


static func moon(at: Vector2, r: float) -> PackedVector2Array:  # a circle without another one, from tip to tip and back
	const LEAN := 0.13
	var other := at + Vector2.from_angle(LEAN) * r * 0.46
	var tip := acos((0.46 * 0.46 + 1.0 - 0.64) / (2.0 * 0.46))
	var inner := (at + Vector2.from_angle(LEAN + tip) * r - other).angle() - LEAN
	var p := PackedVector2Array()
	for i in 29:
		p.append(at + Vector2.from_angle(LEAN + lerpf(tip, TAU - tip, i / 28.0)) * r)
	for i in range(1, 24):
		p.append(other + Vector2.from_angle(LEAN + lerpf(TAU - inner, inner, i / 24.0)) * r * 0.8)
	return p


static func star(at: Vector2, r: float, points: int, notch: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in points * 2:
		p.append(at + Vector2.from_angle(-PI / 2.0 + i * PI / points) * r * (1.0 if i % 2 == 0 else notch))
	return p


class Card:
	extends Control
	const WIDE := 760.0
	const HIGH := 400.0
	var vision: Node3D
	var t := 0.0
	var said := 0

	func _init(v: Node3D) -> void:
		vision = v
		custom_minimum_size = Vector2(WIDE, HIGH)
		clip_contents = true

	func _process(dt: float) -> void:
		t += dt
		if said < 3 and vision.strength(t, said) > 0.02:
			vision.quest.play(NOTES[said], null, false)
			said += 1
		if t > vision.last():  # it stays as long as one looks
			t = vision.last()
		queue_redraw()

	func _draw() -> void:
		var s: Vector4 = vision.shows(t)
		draw_rect(Rect2(0, 0, WIDE, HIGH), Color(0.05, 0.17, 0.20))
		# in strips that sway against each other, as in water
		var still: bool = vision.quest.calm()
		var from: Texture2D = vision.painting.get_texture()
		const N := 56
		for i in N:
			var sway := 0.0 if still else sin(t * 1.3 + i * 0.55) * (1.0 + i * 0.05)
			var at := Rect2(sway, 262.0 * i / N, WIDE, 262.0 / N + 0.6)
			draw_texture_rect_region(from, at, Rect2(0, 512.0 * (N - 1 - i) / N, 1024, 512.0 / N), Color(0.80, 0.92, 0.94, s.w * 0.95))
		var glyphs := [
			Vision.moon(Vector2(190, 330), 44.0),
			Vision.star(Vector2(380, 330), 48.0, 5, 0.42),
			Vision.star(Vector2(570, 330), 52.0, 8, 0.52)
		]
		for i in 3:
			if s[i] > 0.0:
				draw_colored_polygon(glyphs[i], Color(GOLD, s[i]))
		if s.z > 0.0:
			draw_arc(Vector2(570, 330), 17.0, 0.0, TAU, 40, Color(0.32, 0.22, 0.08, s.z), 4.0, true)


class Map:  # north is up. Only what the archivist knew: no arrow, no distance
	extends Control
	const SIZE := Vector2(760, 480)
	const MIDDLE := Vector2(-265, 127)  # of the desert, in the middle of the sheet
	const SCALE := 0.56
	const INK := Color(0.23, 0.15, 0.09)
	var main: Node3D
	var drunk := false  # has the run looked into the water? Before, its place is one of those the ink has lost

	func _init(m: Node3D, seen: bool) -> void:
		main = m
		drunk = seen
		custom_minimum_size = SIZE
		clip_contents = true

	func at(x: float, z: float) -> Vector2:
		return SIZE * 0.5 + (Vector2(x, z) - MIDDLE) * SCALE

	func words(p: Vector2, key: String, size: int, soft := 1.0) -> void:
		var f: Font = main.menu.thin if soft < 1.0 else main.menu.font
		draw_string(f, p, tr(key), HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(INK, soft))

	func house(p: Vector2) -> void:
		draw_rect(Rect2(p + Vector2(-9, -9), Vector2(18, 13)), INK, false, 2.0)
		draw_line(p + Vector2(-3, 4), p + Vector2(-3, -4), INK, 2.0)
		draw_line(p + Vector2(3, 4), p + Vector2(3, -4), INK, 2.0)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.80, 0.68, 0.47))
		for i in 26:  # the stains of the sheet, always the same
			var p := Vector2(fposmod(i * 211.7, SIZE.x), fposmod(i * 131.3, SIZE.y))
			draw_circle(p, 26.0 + fposmod(i * 17.3, 46.0), Color(0.62, 0.47, 0.28, 0.07))
		for i in 7:  # crests of dunes
			var line := PackedVector2Array()
			for k in 26:
				line.append(
					at(-190.0 + i * 74.0 + k * 3.4, 60.0 + fposmod(i * 97.0, 170.0) - 13.0 * sin(k / 25.0 * PI) + 4.0 * sin(k * 0.5 + i))
				)
			draw_polyline(line, Color(INK, 0.30), 1.6, true)
		for road: Array in main.dune.place.ways:
			var line := PackedVector2Array()
			for k in range(0, road.size(), 3):
				if road[k][0] > -70.0:  # towards the lost village the ink has run
					line.append(at(road[k][0], road[k][1]))
				if line.size() == 9:
					draw_polyline(line, Color(INK, 0.75), 2.4, true)
					line = PackedVector2Array()
		var stone := at(1, 268)
		draw_colored_polygon(Vision.star(stone, 21.0, 8, 0.5), Color(0.62, 0.20, 0.10))
		draw_circle(stone, 6.0, Color(0.80, 0.68, 0.47))
		words(stone + Vector2(28, -2), "MAP_SURVEY", 23)
		words(stone + Vector2(28, 21), "SURVEY_INSCRIPTION", 20)
		var gate := at(4, 318)
		draw_arc(gate, 13.0, PI, TAU, 20, INK, 4.0, true)
		words(gate + Vector2(24, 2), "MAP_GATE", 18, 0.8)
		for q: Array in [[314, -58], [322, -72], [334, -62]]:
			house(at(q[0], q[1]))
		words(at(322, -64) + Vector2(-58, 40), "PLACE_AZHARA", 23)
		if drunk:
			var lies: Dictionary = main.dune.place.pond
			var pond := at(lies.x, lies.z)
			draw_arc(pond, 15.0, 0.0, TAU, 30, Color(0.10, 0.33, 0.40), 3.0, true)
			draw_arc(pond, 8.0, 0.3, PI - 0.3, 14, Color(0.10, 0.33, 0.40), 2.0, true)
			words(pond + Vector2(-74, -24), "PLACE_OASIS", 18, 0.8)
		var arch := at(92, 150)
		draw_arc(arch, 17.0, PI, TAU, 20, INK, 7.0, true)
		words(arch + Vector2(-46, 24), "PLACE_ARCH", 18, 0.8)
		for i in 9:
			draw_circle(
				at(-846, 236) + Vector2(sin(i * 2.4) * 22.0, cos(i * 3.1) * 13.0), 15.0 + 7.0 * sin(i * 1.9), Color(0.20, 0.16, 0.15, 0.30)
			)
		words(at(-846, 236) + Vector2(-66, 52), "MAP_LOST", 17, 0.7)
		# the rose: north is up, and the sun comes out of the east
		var rose := Vector2(672, 392)
		draw_colored_polygon(Vision.star(rose, 36.0, 4, 0.22), Color(INK, 0.85))
		draw_string(main.menu.font, rose + Vector2(-7, -43), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, INK)
		draw_string(main.menu.font, rose + Vector2(-65, 8), "W", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, INK)
		var east := rose + Vector2(56, 0)
		draw_circle(east, 6.0, INK)
		for i in 8:
			draw_line(east + Vector2.from_angle(i * TAU / 8.0) * 9.0, east + Vector2.from_angle(i * TAU / 8.0) * 14.0, INK, 2.0)


class Sketch:  # scratched by a child: a high sun, a staff, and the little that is left of its shadow between two cuts. carved: the same on the stone at the split rock, under the three signs
	extends Control
	const LINE := Color(0.95, 0.83, 0.58, 0.92)
	var carved := false

	func _init(on_the_rock := false) -> void:
		carved = on_the_rock
		custom_minimum_size = Vector2(520, 230)

	func scratch(points: Array, wide := 3.0) -> void:  # twice and not quite straight, as a nail scratches
		for k in 2:
			var line := PackedVector2Array()
			for i in points.size():
				line.append(points[i] + Vector2(sin(i * 3.7 + k * 2.0), cos(i * 2.3 + k * 4.0)) * (0.6 if carved else 1.5))
			draw_polyline(line, Color(LINE, 0.92 - k * 0.45), wide - k, true)

	func _draw() -> void:
		var foot := Vector2(260, 176)
		if carved:
			draw_colored_polygon(Vision.moon(Vector2(150, 42), 27.0), LINE)
			draw_colored_polygon(Vision.star(Vector2(260, 42), 29.0, 5, 0.42), LINE)
			draw_colored_polygon(Vision.star(Vector2(370, 42), 31.0, 8, 0.52), LINE)
			scratch([Vector2(110, 176), Vector2(260, 176), Vector2(380, 176), Vector2(510, 176)])
		else:
			var sun := Vector2(266, 26)
			scratch(range(21).map(func(i: int) -> Vector2: return sun + Vector2.from_angle(i / 20.0 * TAU) * 13.0))
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8.0)
				scratch([sun + d * 18.0, sun + d * (30.0 if i % 2 == 0 else 25.0)], 2.6)
			scratch([Vector2(60, 178), Vector2(150, 174), Vector2(260, 177), Vector2(370, 173), Vector2(460, 178)])
		scratch([foot, foot + Vector2(1, -46), foot + Vector2(0, -92 if carved else -98)], 5.0)
		scratch([foot, foot + Vector2(3, 14), foot + Vector2(5, 26)], 5.0)
		for s: float in [-1.0, 1.0]:
			scratch([foot + Vector2(s * 34, 4), foot + Vector2(s * 50, 24), foot + Vector2(s * 66, 46)], 3.4)
