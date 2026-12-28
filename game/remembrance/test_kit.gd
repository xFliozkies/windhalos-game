extends SceneTree
# alone: it measures how long the main thread is held
# The things and the sounds of Remembrance without a picture: is every model there with its moving parts, does everything have its surface, can one hear every sound?
# uv run play.py remembrance
const Kit := preload("kit.gd")
const Audio := preload("audio.gd")
# Where the kit has put the points round which its parts move, metres (Inventory.csv and the files of the kit). Every other model is one Body at zero
const PARTS := {
	"Sun_Door": {"Body": Vector3.ZERO, "Swing": Vector3(-0.609, 0, 0)},
	"Caravan_Chest": {"Body": Vector3.ZERO, "Lid": Vector3(0, 0.46, -0.262)},
	"Time_Tablet": {"Left": Vector3(-0.3, 0.198, 0), "Center": Vector3(0, 0.198, 0), "Right": Vector3(0.311, 0.198, 0)},
	"Sun_Dial": {"Body": Vector3.ZERO, "Dial": Vector3(0, 0.858, 0)},
	"Solar_Seal": {"Body": Vector3.ZERO, "Compass": Vector3(0, 0.12, 0)},
	"Obelisk_Moon": {"Body": Vector3.ZERO, "Collar": Vector3(0, 0.963, 0), "Mirror": Vector3(0, 1.919, 0.46)},
	"Obelisk_Star": {"Body": Vector3.ZERO, "Collar": Vector3(0, 0.963, 0), "Mirror": Vector3(0, 1.919, 0.46)},
	"Obelisk_Sun": {"Body": Vector3.ZERO, "Collar": Vector3(0, 0.963, 0), "Mirror": Vector3(0, 1.919, 0.46)},
	"Plate_Moon": {"Body": Vector3.ZERO, "Trigger": Vector3(0, 0.089, 0)},
	"Plate_Star": {"Body": Vector3.ZERO, "Trigger": Vector3(0, 0.089, 0)},
	"Plate_Sun": {"Body": Vector3.ZERO, "Trigger": Vector3(0, 0.089, 0)},
	"Plate_Water": {"Body": Vector3.ZERO, "Trigger": Vector3(0, 0.089, 0)},
	"Celestial_Rings":
	{"Body": Vector3.ZERO, "Orbit_1": Vector3(0, 2.65, 0), "Orbit_2": Vector3(0, 2.65, 0), "Orbit_3": Vector3(0, 2.65, 0)},
	"Chimes":
	{
		"Body": Vector3.ZERO,
		"Bell_1": Vector3(-0.903, 1.623, 0),
		"Bell_2": Vector3(-0.645, 1.623, 0),
		"Bell_3": Vector3(-0.387, 1.623, 0),
		"Bell_4": Vector3(-0.129, 1.623, 0),
		"Bell_5": Vector3(0.129, 1.623, 0),
		"Bell_6": Vector3(0.387, 1.623, 0),
		"Bell_7": Vector3(0.645, 1.623, 0),
		"Bell_8": Vector3(0.903, 1.623, 0),
	},
	# of the Expedition pack (tools/expedition.py)
	"Ancient_Book_Open": {"Body": Vector3.ZERO, "Left": Vector3.ZERO, "Right": Vector3.ZERO},
	"Ancient_Book_Closed": {"Body": Vector3.ZERO, "Cover": Vector3(-0.108, 0.074, 0)},
	"Fragment_Left": {"Body": Vector3(0, 0.2, 0)},
	"Fragment_Center": {"Body": Vector3.ZERO},
	"Fragment_Right": {"Body": Vector3(0, -0.2, 0)},
	"Shadow_Guide":
	{
		"Mantle": Vector3(0, 1.28, 0),
		"Hood": Vector3(0, 1.34, 0),
		"SleeveL": Vector3(-0.17, 1.24, 0),
		"SleeveR": Vector3(0.17, 1.24, 0),
		"BootL": Vector3(-0.146, 0.19, 0),
		"BootR": Vector3(0.146, 0.19, 0)
	},
	"Solar_Mirror": {"Body": Vector3.ZERO, "Collar": Vector3(0, 1.04, 0), "Reflector": Vector3(0, 1.66, 0)},
	"Sanctuary_Door": {"Body": Vector3.ZERO, "LeafL": Vector3(-0.83, 0, 0), "LeafR": Vector3(0.83, 0, 0)},
	"Trail_Banner": {"Body": Vector3.ZERO, "Cloth": Vector3(0, 1.07, 0)},
	"Travellers_Compass": {"Body": Vector3.ZERO, "Needle": Vector3(0, 0.065, 0)},
	"Door_Tiles_Village":
	{
		"Body": Vector3.ZERO,
		"Tile_01": Vector3(-0.333333, 0.333333, 0.055),
		"Tile_02": Vector3(0, 0.333333, 0.055),
		"Tile_03": Vector3(0.333333, 0.333333, 0.055),
		"Tile_04": Vector3(-0.333333, 0, 0.055),
		"Tile_05": Vector3(0, 0, 0.055),
		"Tile_06": Vector3(0.333333, 0, 0.055),
		"Tile_07": Vector3(-0.333333, -0.333333, 0.055),
		"Tile_08": Vector3(0, -0.333333, 0.055)
	},
	"Door_Tiles_Shard":
	{
		"Body": Vector3.ZERO,
		"Tile_01": Vector3(-0.375, 0.375, 0.055),
		"Tile_02": Vector3(-0.125, 0.375, 0.055),
		"Tile_03": Vector3(0.125, 0.375, 0.055),
		"Tile_04": Vector3(0.375, 0.375, 0.055),
		"Tile_05": Vector3(-0.375, 0.125, 0.055),
		"Tile_06": Vector3(-0.125, 0.125, 0.055),
		"Tile_07": Vector3(0.125, 0.125, 0.055),
		"Tile_08": Vector3(0.375, 0.125, 0.055),
		"Tile_09": Vector3(-0.375, -0.125, 0.055),
		"Tile_10": Vector3(-0.125, -0.125, 0.055),
		"Tile_11": Vector3(0.125, -0.125, 0.055),
		"Tile_12": Vector3(0.375, -0.125, 0.055),
		"Tile_13": Vector3(-0.375, -0.375, 0.055),
		"Tile_14": Vector3(-0.125, -0.375, 0.055),
		"Tile_15": Vector3(0.125, -0.375, 0.055)
	}
}
const SINGLE := [
	"Archivist_Desk",
	"Spindle_Chair",
	"Village_Bench",
	"Round_Stool",
	"Archive_Shelves",
	"Daybed",
	"Merchant_Counter",
	"Shade_Canopy",
	"Indigo_Carpet",
	"Floor_Cushion",
	"Courtyard_Table",
	"Teal_Amphora",
	"Clay_Cistern",
	"Ink_Vase",
	"Serving_Dish",
	"Dates_Tray",
	"Woven_Basket",
	"Supply_Crate",
	"Bound_Folio",
	"Sealed_Scroll",
	"Village_Map",
	"Reed_Inkwell",
	"Beeswax_Candles",
	"Pierced_Lantern",
	"Memory_Hoop",
	"Hanging_Bell",
	"Plaster_Wall_2m",
	"Flagstone_2m",
	"Mosaic_2m",
	"Lattice_Window",
	"Sun_Banner",
	"Sanctuary_Column",
	"Vaulted_Arch",
	"Coordinate_Tablet",
	"Wind_Marker",
	"Shard_Platform",
	"Remembrance_Shard",
	"Mural_Spring",
	"Mural_Kingdom",
	"Mural_Fracture",
	"Mural_Burial",
	"Readers_Gloves",
	"Book_Pedestal",
	"Assembly_Pedestal",
	"Solar_Receiver",
	"Pilgrim_Sundial",
	"Church_Mural_Village",
	"Church_Mural_Shard",
	"Cairn",
	"Ruined_Arch"
]
# These have a plain color in the kit. All others need their three pictures
const PLAIN := ["Gold", "Jet", "Light", "Mirror", "Quartz", "Wax"]
var fails := 0
var kit: Kit
var audio: Audio


func _initialize() -> void:
	kit = Kit.new()
	root.add_child(kit)
	audio = Audio.new()
	root.add_child(audio)
	kit.begin()
	audio.begin()
	var began := Time.get_ticks_msec()
	while not (kit.done and audio.done) and Time.get_ticks_msec() - began < 120000:
		await process_frame
	print(
		(
			"after %d ms; longest hold of the main thread: things %.1f ms, sounds %.1f ms"
			% [Time.get_ticks_msec() - began, kit.held / 1000.0, audio.held / 1000.0]
		)
	)
	ok("everything comes", kit.done and audio.done)
	ok("the game does not wait for it", kit.held < 10000 and audio.held < 10000)
	if fails == 0:
		for m: Dictionary in get_method_list():
			if m.name.begins_with("test_"):
				print(m.name.trim_prefix("test_").replace("_", " "))
				call(m.name)
	print("All good." if fails == 0 else "%d faults." % fails)
	kit.free()
	audio.free()
	await create_timer(0.3).timeout  # the thread of the sounds lets go of what it still plays
	quit(0 if fails == 0 else 1)


func ok(what: String, good: bool) -> void:
	fails += 0 if good else 1
	print("  %s  %s" % ["pass" if good else "FAIL", what])


func all(what: String, faults: Array) -> void:
	ok(what if faults.is_empty() else "%s: %s" % [what, ", ".join(faults)], faults.is_empty())


func every() -> Array:
	return PARTS.keys() + SINGLE


func test_every_model_has_its_parts_where_the_kit_has_them() -> void:
	var faults := []
	for n: String in every():
		var m := kit.make(n)
		if m == null:
			faults.append(n + " is missing")
			continue
		var must: Dictionary = PARTS.get(n, {"Body": Vector3.ZERO})
		var names := m.get_children().map(func(p: Node) -> String: return p.name)
		if names.size() != must.size():
			faults.append("%s has the parts %s" % [n, names])
		for p: String in must:
			var part: MeshInstance3D = m.get_node_or_null(p)
			if part == null or part.position.distance_to(must[p]) > 0.0006 or not part.basis.is_equal_approx(Basis()):
				faults.append("%s/%s" % [n, p])
		m.free()
	all("%d models" % every().size(), faults)
	ok("a name nobody knows gives nothing", kit.make("Fridge") == null)


func test_every_surface_has_its_pictures() -> void:
	var faults := []
	var seen := {}
	for n: String in every():
		for look: String in Kit.LOOKS:
			var m := kit.make(n, look)
			for p: MeshInstance3D in m.get_children():
				for s in p.mesh.get_surface_count():
					if p.mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_TANGENT == 0:
						faults.append("%s/%s has no direction for its relief" % [n, p.name])
					var made: ShaderMaterial = p.get_surface_override_material(s)
					if made == null:
						faults.append("%s/%s has no surface" % [n, p.name])
						continue
					var kind: String = made.resource_name
					seen[kind] = true
					for k: String in [] if kind in PLAIN else ["base"] if kind in Kit.PAINTED else ["base", "relief", "orm"]:
						var t: Texture2D = made.get_shader_parameter(k)
						if t == null or t.get_width() < 1024:
							faults.append("%s of %s" % [k, kind])
						elif not t.get_image().is_compressed() or not t.get_image().has_mipmaps():
							faults.append("%s of %s is not packed for the card" % [k, kind])
			m.free()
	all("%d surfaces in %d looks" % [seen.size(), Kit.LOOKS.size()], faults)
	ok("all 24 of the kit are used, and the 5 that came with the Expedition pack", seen.size() == 29)


func test_pictures_are_there_once() -> void:
	var a := kit.make("Archivist_Desk")
	var b := kit.make("Village_Bench", "hall")
	var one: ShaderMaterial = a.get_node("Body").get_surface_override_material(0)
	var two: ShaderMaterial = null
	for s in b.get_node("Body").mesh.get_surface_count():
		if b.get_node("Body").get_surface_override_material(s).resource_name == one.resource_name:
			two = b.get_node("Body").get_surface_override_material(s)
	ok("two models, two looks, one picture", two != null and one.get_shader_parameter("base") == two.get_shader_parameter("base"))
	a.free()
	b.free()


func seen_at(e: MeshInstance3D, surface: String) -> AABB:  # where this surface of a part is, in the thing
	var made: PackedStringArray = e.mesh.get_meta("made")
	var points: PackedVector3Array = e.mesh.surface_get_arrays(made.find(surface))[Mesh.ARRAY_VERTEX]
	var out := AABB(e.transform * points[0], Vector3.ZERO)
	for p in points:
		out = out.expand(e.transform * p)
	return out


func test_a_tile_takes_its_picture_along() -> void:
	for q: Array in [["Door_Tiles_Village", "Village", 8, 1.0 / 3.0], ["Door_Tiles_Shard", "Shard", 15, 0.25]]:
		var m := kit.make(q[0])
		var last: MeshInstance3D = m.get_node("Tile_%02d" % q[2])
		var others: Array = m.get_children().filter(func(e: Node) -> bool: return e != last)
		var before: Array = others.map(func(e: MeshInstance3D) -> Transform3D: return e.transform)
		var art := seen_at(last, q[1])
		last.position.x += q[3]  # into the gap
		var now := seen_at(last, q[1])
		ok("%s: the art lies on the stone" % q[0], now.position.z > seen_at(last, "Limestone").position.z + 0.03)
		ok("and goes one place on", now.position.is_equal_approx(art.position + Vector3(q[3], 0, 0)) and now.size.is_equal_approx(art.size))
		ok("inside the frame", now.end.x < 0.5 and now.position.y > -0.5)
		ok("nothing else moves", before == others.map(func(e: MeshInstance3D) -> Transform3D: return e.transform))
		m.free()


func test_three_pieces_are_one_tablet() -> void:
	var whole := AABB()
	var ink := 0
	for n: String in ["Fragment_Left", "Fragment_Center", "Fragment_Right"]:
		var m := kit.make(n)
		var e: MeshInstance3D = m.get_node("Body")
		var stone := seen_at(e, "Limestone")
		whole = stone if ink == 0 else whole.merge(stone)
		ink += 1 if stone.grow(0.01).encloses(seen_at(e, "Ink")) else 0
		m.free()
	ok("as large as the frame of the pedestal holds", whole.size.is_equal_approx(Vector3(0.54, 0.66, 0.044)))
	ok("each carries its part of the drawing", ink == 3)


func test_shapes_to_bump_into() -> void:
	var faults := []
	for n: String in every():
		var m := kit.make(n)
		var shapes: Dictionary = kit.solid(n)
		for p: String in shapes:
			var around: AABB = m.get_node(p).mesh.get_aabb().grow(0.03)
			for q: Array in shapes[p]:
				var it: AABB = q[1] * q[0].get_debug_mesh().get_aabb()
				if not around.encloses(it):
					faults.append("%s/%s: %s stands out of %s" % [n, p, it, around])
		m.free()
	all("none is larger than its thing", faults)
	for n: String in [
		"Archivist_Desk", "Sanctuary_Column", "Obelisk_Sun", "Plaster_Wall_2m", "Shard_Platform", "Book_Pedestal", "Assembly_Pedestal"
	]:
		ok("%s is solid" % n, not kit.solid(n).is_empty())
	ok("one walks over the carpet", kit.solid("Indigo_Carpet").is_empty())
	# the walker is 0.64 m wide; through the open door, under the canopy and the arch, between the posts of the chimes nothing may stand
	var way := {
		"Sun_Door": AABB(Vector3(-0.55, 0.05, -1), Vector3(1.1, 2.1, 2)), "Vaulted_Arch": AABB(Vector3(-1, 0.05, -1), Vector3(2, 0.9, 2))
	}
	way.Ruined_Arch = AABB(Vector3(-1.1, 0.05, -1), Vector3(2.2, 2.4, 2))
	way.Shade_Canopy = AABB(Vector3(-0.9, 0.05, -1), Vector3(1.8, 1.9, 2))
	for n: String in way:
		var free_ := true
		for q: Array in kit.solid(n).get("Body", []):
			free_ = free_ and not (q[1] * q[0].get_debug_mesh().get_aabb()).intersects(way[n])
		ok("one gets through: " + n, free_)


func test_light_fade_and_glow_reach_the_model() -> void:
	var m := kit.make("Plate_Moon", "memory")
	kit.tell(m, "woken", Color(1, 0.7, 0.3, 0.5))
	kit.tell(m, "seen", 0.25)
	ok("each part glows", m.get_node("Trigger").get_instance_shader_parameter("woken") == Color(1, 0.7, 0.3, 0.5))
	ok("a memory can fade", m.get_node("Body").get_instance_shader_parameter("seen") == 0.25)
	kit.wear(m, "hall")
	kit.light("hall", {"hall_up": Color(0.1, 0.2, 0.3)})
	var made: ShaderMaterial = m.get_node("Body").get_surface_override_material(0)
	ok(
		"the hall has its own light",
		made.get_shader_parameter("hall_up") == Color(0.1, 0.2, 0.3) and made.get_shader_parameter("hall") == 1.0
	)
	var out := kit.make("Plate_Moon")
	ok("the desert keeps its own", out.get_node("Body").get_surface_override_material(0).get_shader_parameter("hall_up") == null)
	m.free()
	out.free()


func test_every_line_of_text_has_its_sound() -> void:
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://remembrance/strings.json")).en
	var lines := words.keys().filter(func(k: String) -> bool: return k.begins_with("SOUND_"))
	all("%d lines" % lines.size(), lines.filter(func(k: String) -> bool: return not k in Audio.LINES.values()))
	all("no sound without a line", Audio.LINES.keys().filter(func(n: String) -> bool: return not Audio.LINES[n] in lines))
	var must := "note_moon note_star note_sun note_water wrong right gust sand laughter_fades bell_wind door mirror water seal reward market"
	must += " bell_1 bell_2 bell_3 bell_4 bell_5 bell_6 bell_7 bell_8"
	all("all that the quest needs", Array(must.split(" ")).filter(func(n: String) -> bool: return not audio.streams.has(n)))


func wave(n: String) -> PackedFloat32Array:
	var s: AudioStreamWAV = audio.streams[n]
	var out := PackedFloat32Array()
	var step := 4 if s.stereo else 2
	var raw := s.data  # once: each asking makes a copy
	for i in range(0, raw.size() - 1, step):
		out.append(raw.decode_s16(i) / 32768.0)
	return out


func test_sounds_can_be_heard_and_do_not_clip() -> void:
	var faults := []
	for n: String in audio.streams:
		var w := wave(n)
		var most := 0.0
		var sum := 0.0
		var mean := 0.0
		for v in w:
			most = maxf(most, absf(v))
			sum += v * v
			mean += v
		var rms := sqrt(sum / w.size())
		mean /= w.size()
		if most > 0.95 or rms < 0.01 or absf(mean) > 0.01:
			faults.append("%s: peak %.2f, rms %.3f, middle %.3f" % [n, most, rms, mean])
		var s: AudioStreamWAV = audio.streams[n]
		if s.loop_mode == AudioStreamWAV.LOOP_DISABLED and (absf(w[0]) > 0.02 or absf(w[w.size() - 1]) > 0.02):
			faults.append("%s begins or ends with a click" % n)
	all("%d sounds" % audio.streams.size(), faults)


func pitch(n: String) -> float:  # the strongest tone, Hz
	var s: AudioStreamWAV = audio.streams[n]
	var w := wave(n).slice(int(s.mix_rate * 0.03), int(s.mix_rate * 0.2))
	var best := 0.0
	var at := 0.0
	var f := 110.0
	while f < 2400.0:
		var c := 2.0 * cos(TAU * f / s.mix_rate)
		var a := 0.0
		var b := 0.0
		for v in w:
			var t := v + c * a - b
			b = a
			a = t
		var power := a * a + b * b - c * a * b
		if power > best:
			best = power
			at = f
		f *= 1.018
	return at


func test_the_four_notes_cannot_be_mistaken() -> void:
	var found := ["note_moon", "note_star", "note_sun", "note_water"].map(pitch)
	print("  moon, star, sun, water: %s Hz" % [found.map(func(f: float) -> int: return roundi(f))])
	var faults := []
	for i in 4:
		for j in i:
			if absf(log(found[i] / found[j]) / log(2.0) * 12.0) < 3.0:
				faults.append("%d and %d" % [j, i])
	all("at least three half tones apart", faults)
	ok("the moon is the lowest, the star the brightest", found.min() == found[0] and found.max() == found[1])
	var bells := range(1, 9).map(func(i: int) -> float: return pitch("bell_%d" % i))
	print("  bells: %s Hz" % [bells.map(func(f: float) -> int: return roundi(f))])
	all("the shorter the bell, the higher", range(1, 8).filter(func(i: int) -> bool: return bells[i] < bells[i - 1] * 1.05))


func test_the_words_come_also_without_a_sound() -> void:
	var said := []
	audio.sounded.connect(func(line: String) -> void: said.append(line))
	AudioServer.set_bus_mute(0, true)
	audio.play("note_moon")
	audio.play("door", Vector3(1, 2, 3))
	var empty := Audio.new()
	empty.sounded.connect(func(line: String) -> void: said.append(line))
	ok("nothing loaded yet: no player, no fault", empty.play("seal") == null)
	AudioServer.set_bus_mute(0, false)
	ok("all three lines were said", said == ["SOUND_NOTE_MOON", "SOUND_DOOR", "SOUND_SEAL"])
	empty.free()
