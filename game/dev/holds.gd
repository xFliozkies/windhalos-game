extends RefCounted
# What the scripts of the game hold in memory: lists of numbers, texts and pictures, added up by the place where they lie. --memory 1 prints it when the game is ready.
# A list that several hold counts once, for the first that is found. What only the engine holds (shapes to bump into, sounds that play) does not show here.
var sums := {}  # place -> bytes
var known := {}  # what was there already
var tables := {}  # how many entries -> tables and lists that were counted
var first := {}  # a list is the same one if its size, its first and its last bytes are


func tell(root: Node, many := 40) -> void:
	walk(root, "game", 0)
	var all := 0
	for k: String in sums:
		all += sums[k]
	var groups := {}  # town/kit.gd: pieces.chimney.levels -> town/kit.gd: pieces
	for k: String in sums:
		var g: String = k.get_slice(".", 0) + "." + k.get_slice(".", 1) if ".gd" in k else k
		groups[g] = groups.get(g, 0) + sums[k]
	var large := groups.keys()
	large.sort_custom(func(a: String, b: String) -> bool: return groups[a] > groups[b])
	for g: String in large.slice(0, 25):
		print("HOLDS all %7.1f MB  %s" % [groups[g] / 1e6, g])
	var order := sums.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return sums[a] > sums[b])
	print("HOLDS %.0f MB together" % (all / 1e6))
	for k: String in order.slice(0, many):
		print("HOLDS %7.1f MB  %s" % [sums[k] / 1e6, k])


func add(at: String, bytes: int) -> void:
	sums[at] = sums.get(at, 0) + bytes


func walk(v: Variant, at: String, deep: int) -> void:
	if deep > 14:
		return
	match typeof(v):
		TYPE_OBJECT:
			if not is_instance_valid(v) or known.has(v.get_instance_id()):
				return
			known[v.get_instance_id()] = true
			thing(v, at, deep)
		TYPE_ARRAY:
			if again(v):
				return
			add(at, v.size() * 24)
			for x: Variant in v:
				if typeof(x) >= TYPE_OBJECT:
					walk(x, at, deep + 1)
		TYPE_DICTIONARY:
			if again(v):
				return
			add(at, v.size() * 72)
			for k: Variant in v:
				if typeof(v[k]) >= TYPE_OBJECT:
					walk(v[k], "%s.%s" % [at, k] if deep < 5 and k is String else at, deep + 1)
		TYPE_PACKED_BYTE_ARRAY:
			packed(v, at, 1)
		TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_FLOAT32_ARRAY:
			packed(v, at, 4)
		TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_VECTOR2_ARRAY:
			packed(v, at, 8)
		TYPE_PACKED_VECTOR3_ARRAY:
			packed(v, at, 12)
		TYPE_PACKED_COLOR_ARRAY, TYPE_PACKED_VECTOR4_ARRAY:
			packed(v, at, 16)
		TYPE_PACKED_STRING_ARRAY:
			packed(v, at, 40)


func again(v: Variant) -> bool:  # houses know their doors and doors their house: every table only once
	var place: Array = tables.get_or_add(v.size(), [])
	for o: Variant in place:
		if is_same(o, v):
			return true
	if place.size() < 3000:
		place.append(v)
	return false


func packed(v: Variant, at: String, each: int) -> void:
	var n: int = v.size()
	if n * each < 2048:
		add(at, n * each)
		return
	var mark := hash([n, v[0], v[n / 7], v[n / 3], v[n / 2], v[n - 1], each])
	if first.has(mark):
		return
	first[mark] = true
	add(at, n * each)


func thing(o: Object, at: String, deep: int) -> void:
	if o is Image:
		add(at + " (picture)", o.get_data_size())
		return
	if o is AudioStreamWAV:
		add(at + " (sound)", o.data.size())
		return
	if o is ConcavePolygonShape3D:
		packed(o.get_faces(), at + " (faces)", 12)
		return
	if o is HeightMapShape3D:
		packed(o.map_data, at + " (heights)", 4)
		return
	if o is Animation:
		var n := 0
		for t: int in o.get_track_count():
			n += o.track_get_key_count(t) * 40
		add(at + " (movement)", n)
		return
	if o is Mesh or o is Texture:
		return
	var s: Script = o.get_script()
	var name_ := s.resource_path.trim_prefix("res://") if s and s.resource_path else at
	for p: Dictionary in o.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.type != TYPE_STRING:
			walk(o.get(p.name), "%s: %s" % [name_, p.name], deep + 1)
	for m: StringName in o.get_meta_list():
		walk(o.get_meta(m), "meta %s" % m, deep + 1)
	if s:
		var fixed := s.get_script_constant_map()
		for k: String in fixed:
			if fixed[k] is Script:
				statics(fixed[k])
	if o is CollisionShape3D:
		walk(o.shape, at + " shape", deep + 1)
	if o is AnimationMixer:
		for l: StringName in o.get_animation_library_list():
			for a: StringName in o.get_animation_library(l).get_animation_list():
				walk(o.get_animation(a), "movements", deep + 1)
	if o is Node:
		for c: Node in o.get_children(true):
			walk(c, "nodes", 1)


func statics(s: Script) -> void:
	if known.has(s.get_instance_id()):
		return
	known[s.get_instance_id()] = true
	for p: Dictionary in s.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			walk(s.get(p.name), "%s: %s" % [s.resource_path.trim_prefix("res://"), p.name], 2)
	var fixed := s.get_script_constant_map()
	for k: String in fixed:
		if fixed[k] is Script:
			statics(fixed[k])
