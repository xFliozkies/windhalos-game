extends RefCounted
# The round of day and night. Everything follows from one number, the seconds since the start, so that later all players of a world see the same sky.
# The sun and the moon take the same way (land/ground.py, EAST and HIGH), one half a round behind the other; only one of them lights the land, and they change over while both give no light.
var main: Node3D
var day: Dictionary
var rows := [[], [], []]  # the moments of the highland, of the red land and of the desert; main.share and main.sand say how much of which
var plain: Array[Color] = []  # the light of the approved afternoon in both
var angle := 0.0
var ahead := 0.0
var light := 1.0
var gloom := 0.0  # a storm that a player has called takes the light away: the land lies in that of the red land, and darker (words/wake.gd)
var told := Vector3.UP
var fixed := -1.0
# in the sanctuary neither sun nor sky: this much light comes from candles and walls to whoever stands there. The hour outside goes on
const CLOSED := {"shade": Color(0.17, 0.13, 0.10), "bounce": Color(0.12, 0.07, 0.04), "sky": Color(0.05, 0.035, 0.025)}
# the kingdom remembered (main.golden) has one golden afternoon for ever, with the light of the desert and more haze. The clock goes on as everywhere: only what is drawn is told another angle
const REMEMBERED := 139.0
const HAZE := Vector2(1.0 / 620.0, 0.88)  # see air_set
const EAST := Vector3(1, 0, 0)
var high := Vector3.UP


func _init(m: Node3D) -> void:
	# begins in the approved light
	main = m
	day = main.read("res://day.json")
	var s := Vector3(main.place.sun[0], main.place.sun[1], main.place.sun[2])
	high = Vector3(0, s.y, s.z).normalized()
	day.start = rad_to_deg(atan2(Vector2(s.y, s.z).length(), s.x))
	if main.args.has("sun"):
		fixed = float(main.args.sun)
	read(0, day, main.look)
	read(1, main.read("res://day_red.json"), main.look_red)
	read(2, main.read("res://day_dune.json"), main.look_dune)


func read(land: int, from: Dictionary, look: Dictionary) -> void:  # the rows in linear light, each complete
	plain.append(bright(look.sun) + bright(look.shade))
	for m: Dictionary in from.moments:
		var row := {"at": float(m.at), "stars": float(m.stars), "glow": bright(m.get("glow", {"color": "#ffc890", "energy": 0.0}))}
		for part: String in ["air", "sky", "sky_sheet"]:
			var d: Dictionary = look[part].duplicate()
			d.merge(m.get(part, {}), true)
			for k: String in d:
				if d[k] is String:
					row[part + "_" + k] = Color(d[k]).srgb_to_linear()
		for part: String in ["sun", "shade", "bounce"]:
			row[part] = bright(m.get(part, look[part]))
		var a: Dictionary = look.air.duplicate()
		a.merge(m.get("air", {}), true)
		row.air_set = Vector4(1.0 / a.distance, a.most, a.height, a.begin)
		rows[land].append(row)


func bright(d: Dictionary) -> Color:
	var c := Color(d.color).srgb_to_linear() * float(d.energy)
	c.a = 1.0
	return c


func way(a: float) -> Vector3:
	return cos(deg_to_rad(a)) * EAST + sin(deg_to_rad(a)) * high


func angle_at(seconds: float) -> float:  # the sun on its way, 0..360
	if fixed >= 0.0:
		return fixed
	var by: float = day.minutes_of_light * 60.0
	var night: float = day.minutes_of_night * 60.0
	var t := fposmod(seconds + ahead + day.start / 180.0 * by, by + night)
	return t / by * 180.0 if t < by else 180.0 + (t - by) / night * 180.0


func days(seconds: float) -> float:  # how many have gone by since the start
	return (seconds + ahead) / ((day.minutes_of_light + day.minutes_of_night) * 60.0)


func hour() -> float:
	return fposmod(6.0 + angle / 15.0, 24.0)


func clock() -> String:
	var m := int(hour() * 60.0)
	return "%d:%02d %s" % [(m / 60 + 11) % 12 + 1, m % 60, "AM" if m < 720 else "PM"]


func at(a: float, land: int) -> Dictionary:
	var all: Array = rows[land]
	var i := all.size() - 1
	while i >= 0 and all[i].at > a:
		i -= 1
	var p: Dictionary = all[i]
	var q: Dictionary = all[(i + 1) % all.size()]
	var to: float = q.at if q.at > p.at else q.at + 360.0
	var k := smoothstep(0.0, 1.0, (a - p.at) / (to - p.at))
	var r := {}
	for n: String in p:
		r[n] = lerp(p[n], q[n], k)
	return r


func tell(seconds: float) -> void:
	angle = angle_at(seconds)
	var share: float = lerpf(main.share, 1.0, gloom)
	var s := at(angle, 0 if share < 1.0 else 1)
	if share > 0.0 and share < 1.0:
		var t := at(angle, 1)
		for n: String in s:
			s[n] = lerp(s[n], t[n], share)
	var dry: float = main.sand
	if dry > 0.0:
		var t := at(angle, 2)
		for n: String in s:
			s[n] = lerp(s[n], t[n], dry)
	if gloom > 0.0:
		for n: String in ["sun", "shade", "bounce", "air_near", "air_far", "sky_low", "sky_10", "sky_25", "sky_45", "sky_top"]:
			s[n] = s[n] * (1.0 - (0.75 if n == "sun" else 0.38) * gloom)
	var turn := angle  # of the heaven one sees
	if main.get("golden"):
		turn = REMEMBERED
		s = at(turn, 2)
		s.air_set.x = HAZE.x
		s.air_set.y = HAZE.y
	elif main.get("space") == 3:
		shut(s)
	var a := turn if turn < 180.0 else turn - 180.0
	var d := way(a)
	var set := RenderingServer.global_shader_parameter_set
	var v := func(c: Color, w := 1.0) -> Vector4: return Vector4(c.r, c.g, c.b, w)
	var over := smoothstep(0.0, 5.0, minf(a, 180.0 - a))
	var beam: Color = s.sun * over
	light = clampf((s.sun.g * over * 0.9 + s.shade.g) / 1.1, 0.0, 1.0)
	set.call("air_set", s.air_set)
	set.call("air_near", v.call(s.air_near))
	set.call("air_far", v.call(s.air_far))
	for k: String in ["low", "10", "25", "45", "top"]:
		set.call("sky_" + k, v.call(s["sky_" + k]))
	set.call("shade_color", v.call(s.shade))
	set.call("bounce_color", v.call(s.bounce))
	set.call("sun_dir", Vector4(d.x, d.y, d.z, 0))
	set.call("sun_arc", Vector4(a, 0, 0, 0))
	var sun_ := way(turn)
	set.call("sky_sun", Vector4(sun_.x, sun_.y, sun_.z, 1.0))
	set.call("sky_glow", v.call(s.glow))
	set.call("sky_stars", Vector4(s.stars, deg_to_rad(turn), 0, 0))
	set.call("sky_halo", v.call(halo(turn)))
	var l := plain[0].lerp(plain[1], share).lerp(plain[2], dry)
	set.call("day_tint", Vector4((beam.r + s.shade.r) / l.r, (beam.g + s.shade.g) / l.g, (beam.b + s.shade.b) / l.b, 1.0))
	var sheet: ShaderMaterial = main.mats.sky
	sheet.set_shader_parameter("cloud", s.sky_sheet_cloud.linear_to_srgb())
	sheet.set_shader_parameter("cloud_low", s.sky_sheet_cloud_low.linear_to_srgb())
	sheet.set_shader_parameter("sand", dry)
	var strong := maxf(maxf(beam.r, beam.g), maxf(beam.b, 0.0001))
	var c := Color(beam.r / strong, beam.g / strong, beam.b / strong)
	main.sun.light_color = c.linear_to_srgb()
	main.sun.light_energy = strong
	main.sun.visible = strong > 0.001
	main.sun.look_at_from_position(d * 10.0, Vector3.ZERO)
	if main.meadow and not main.get("golden"):  # nothing of it grows there, and it must not be sown anew for that sun
		main.meadow.arc = a
		if told.angle_to(d) > 0.004:
			told = d
			main.meadow.sun = d
			main.meadow.changed()


func shut(s: Dictionary) -> void:
	for n: String in s:
		if n.begins_with("sky_") or n.begins_with("air_") and n != "air_set":
			s[n] = CLOSED.sky
	s.air_set.y = 0.0
	s.shade = CLOSED.shade
	s.bounce = CLOSED.bounce
	s.sun = Color.BLACK
	s.glow = Color.BLACK
	s.stars = 0.0


func halo(a: float) -> Color:  # the light round the sun: white by day, orange when it is low, gone when it is down
	var h := minf(a, 180.0 - a) if a < 180.0 else -minf(a - 180.0, 360.0 - a)
	return (
		Color(1.0, 0.93, 0.80).lerp(Color(1.0, 0.62, 0.30), 1.0 - smoothstep(4.0, 26.0, h))
		* (smoothstep(-9.0, -1.0, h) * (1.0 + 0.8 * (1.0 - smoothstep(4.0, 26.0, h))))
	)
