extends RefCounted
# Large pictures for the shaders. The build has packed them for the graphics card (pack.gd, packed.txt): there they take a quarter of the memory, and the start has nothing to unpack.
# What is not packed is taken as it is.
# They go to the card piece by piece. Given to the engine as ImageTexture, a packed picture needs a buffer of four times its size (4.8), and the engine keeps that until the game ends.
const OnCard := preload("res://on_card.gd")
const FOLDER := "res://data/packed/"
const KINDS := {  # format of an image -> on the card: for numbers, for colors
	Image.FORMAT_BPTC_RGBA: [RenderingDevice.DATA_FORMAT_BC7_UNORM_BLOCK, RenderingDevice.DATA_FORMAT_BC7_SRGB_BLOCK],
	Image.FORMAT_DXT1: [RenderingDevice.DATA_FORMAT_BC1_RGB_UNORM_BLOCK, RenderingDevice.DATA_FORMAT_BC1_RGB_SRGB_BLOCK],
	Image.FORMAT_RGTC_RG: [RenderingDevice.DATA_FORMAT_BC5_UNORM_BLOCK, RenderingDevice.DATA_FORMAT_BC5_UNORM_BLOCK]
}


static func packed(path: String) -> String:  # where the packed one lies
	return FOLDER + path.trim_prefix("res://").replace("/", "~") + ".bin"


# ---------- on the lowest setting ("less" in quality.gd) every large picture leaves out its finest size: a quarter of the memory. ----------
# Not the maps of the lands (data/): they are numbers, and not the carved words. When the setting changes, each picture is read again on another core and takes the place of the old one.
static var less := 0  # how many sizes are left out
static var known: Array[Dictionary] = []  # who: the picture (weak), from: where it was read, less: what was left out
static var queue: Array[Dictionary] = []
static var now := {}  # the one that is being changed. It is no longer in the queue, and is always finished, even if the setting changes meanwhile
static var task := -1
static var got := {}


static func remember(t: Texture, from: Variant) -> void:
	if from is Array or (from as String).begins_with("res://assets/") and not "/kirren/" in from:
		known.append({"who": weakref(t), "from": from, "less": less})


static func fewer(n: int) -> void:  # quality.gd
	if n == less:
		return
	less = n
	known = known.filter(func(k: Dictionary) -> bool: return k.who.get_ref() != null)
	queue = known.filter(func(k: Dictionary) -> bool: return k.less != less and not is_same(k, now))


static func tick() -> void:  # every frame: one picture, or one layer of many
	if task >= 0:
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			task = -1
			if change(now, got):
				if now.who.get_ref() != null and now.less != less:  # somebody has changed the setting again
					queue.append(now)
				now = {}
			got = {}
		return
	if now.is_empty():
		if queue.is_empty():
			return
		now = queue.pop_front()
		if now.who.get_ref() == null or now.less == less:
			now = {}
			return
	got = {}
	task = WorkerThreadPool.add_task(fetch.bind(now, got, less))


static func busy() -> bool:
	return not (queue.is_empty() and now.is_empty())


static func fetch(k: Dictionary, into: Dictionary, off: int) -> void:  # any thread
	if k.from is Array:
		into.layer = layer(k.from[k.get("at", 0)])
		return
	into.less = off
	var i := image(k.from)
	if i == null:
		i = Image.load_from_file(ProjectSettings.globalize_path(k.from))
		i.generate_mipmaps()
	into.image = i


static func change(k: Dictionary, new: Dictionary) -> bool:  # -> is it finished?
	var t: Texture = k.who.get_ref()
	if t == null:
		if k.has("card"):
			RenderingServer.get_rendering_device().free_rid(k.card)
		return true
	if k.from is Array:  # layer by layer, and only the finished one is shown
		var rd := RenderingServer.get_rendering_device()
		if not k.has("card"):
			k.at = 0
			k.to = less
			k.card = blank(Image.FORMAT_BPTC_RGBA, new.layer.wide >> k.to, new.layer.wide >> k.to, k.from.size())
		rd.texture_update(k.card, k.at, cut(new.layer.data, Image.FORMAT_BPTC_RGBA, new.layer.wide, new.layer.wide, k.to))
		k.at += 1
		if k.at < k.from.size():
			return false
		swap(t, k.card)
		k.less = k.to
		k.erase("card")
		k.erase("at")
	else:
		var i: Image = new.image
		if t is OnCard:
			var kind := i.get_format()
			var card := blank(kind, i.get_width() >> new.less, i.get_height() >> new.less, 1)
			RenderingServer.get_rendering_device().texture_update(card, 0, cut(i.get_data(), kind, i.get_width(), i.get_height(), new.less))
			swap(t, card)
		else:
			for n: int in new.less:
				i.shrink_x2()
			(t as ImageTexture).set_image(i)
		k.less = new.less
	return true


static func swap(t: Texture, card: RID) -> void:
	var old: RID = t.card
	t.card = card
	t.texture_rd_rid = card
	RenderingServer.get_rendering_device().free_rid(old)


static func layer(path: String) -> Dictionary:  # of the pictures of the town (tools/town/press.py), with all its sizes. Any thread
	var b := FileAccess.get_file_as_bytes(path)
	return {"wide": b.decode_u32(0), "data": b.slice(8).decompress(b.decode_u32(4), FileAccess.COMPRESSION_ZSTD)}


static func cut(data: PackedByteArray, kind: Image.Format, wide: int, high: int, off: int) -> PackedByteArray:  # without its finest sizes
	var from := 0
	for n in off:
		from += ceili((wide >> n) / 4.0) * ceili((high >> n) / 4.0) * (8 if kind == Image.FORMAT_DXT1 else 16)
	return data.slice(from) if from else data


static func read(path: String) -> Texture2D:
	var i := image(path)
	return send(i) if i else plain(path)


static func plain(path: String) -> Texture2D:
	var i := Image.load_from_file(ProjectSettings.globalize_path(path))
	i.generate_mipmaps()
	if i.get_width() < 1024 or not path.begins_with("res://assets/") or "/kirren/" in path:
		return ImageTexture.create_from_image(i)
	for n in less:
		i.shrink_x2()
	var t := ImageTexture.create_from_image(i)
	remember(t, path)
	return t


static func image(path: String) -> Image:  # the packed one, or null. Any thread may ask
	var file := packed(path)
	if not FileAccess.file_exists(file) or "--unpacked" in OS.get_cmdline_user_args():  # --unpacked 1: to compare
		return null
	var b := FileAccess.get_file_as_bytes(file)
	var i := Image.create_from_data(
		b.decode_u32(0), b.decode_u32(4), true, b.decode_u32(8), b.slice(16).decompress(b.decode_u32(12), FileAccess.COMPRESSION_ZSTD)
	)
	i.set_meta("from", path)
	return i


static func keep(path: String, i: Image) -> void:  # pack.gd
	var data := i.get_data()
	var f := FileAccess.open(packed(path), FileAccess.WRITE)
	for n: int in [i.get_width(), i.get_height(), i.get_format(), data.size()]:
		f.store_32(n)
	f.store_buffer(data.compress(FileAccess.COMPRESSION_ZSTD))


static func send(i: Image) -> Texture2D:
	if KINDS.has(i.get_format()) and i.has_mipmaps() and OS.get_thread_caller_id() == OS.get_main_thread_id():
		var card := to_card(
			i.get_format(),
			i.get_width(),
			i.get_height(),
			1,
			func(_layer: int) -> PackedByteArray: return i.get_data(),
			fits(i.get_meta("from", ""))
		)
		if card.is_valid():
			var t := OnCard.new()
			t.card = card
			t.texture_rd_rid = card
			remember(t, i.get_meta("from", ""))
			return t
	return ImageTexture.create_from_image(i)


static func fits(path: String) -> int:  # how many sizes this one leaves out now
	return less if path.begins_with("res://assets/") and not "/kirren/" in path else 0


# read: number of a layer -> all its sizes as bytes. Only on the main thread. An empty RID: this card cannot take them, or there is none
static func to_card(kind: Image.Format, wide: int, high: int, layers: int, read_: Callable, off := 0) -> RID:
	var card := blank(kind, wide >> off, high >> off, layers)
	if card.is_valid():
		for i in layers:
			RenderingServer.get_rendering_device().texture_update(card, i, cut(read_.call(i), kind, wide, high, off))
	return card


static func blank(kind: Image.Format, wide: int, high: int, layers: int) -> RID:
	var rd := RenderingServer.get_rendering_device()
	var use := RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	if rd == null or not rd.texture_is_format_supported_for_usage(KINDS[kind][0], use):
		return RID()
	var f := RDTextureFormat.new()
	f.format = KINDS[kind][0]
	f.width = wide
	f.height = high
	f.array_layers = layers
	f.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY if layers > 1 else RenderingDevice.TEXTURE_TYPE_2D
	f.mipmaps = floori(log(maxi(wide, high)) / log(2.0) + 0.001) + 1
	f.usage_bits = use
	for q: RenderingDevice.DataFormat in KINDS[kind]:
		f.add_shareable_format(q)
	return rd.texture_create(f, RDTextureView.new())


# ---------- pictures inside a model (.glb), each named by its material and by what it holds: base, orm, bumps ----------
static func inside(state: GLTFState) -> Array:  # [material, what it holds, number of the picture]
	var out := []
	for m: Dictionary in state.json.materials:
		var p: Dictionary = m.pbrMetallicRoughness
		if p.has("baseColorTexture"):
			out.append([m.name, "base", int(p.baseColorTexture.index)])
			out.append([m.name, "orm", int(p.metallicRoughnessTexture.index)])
			out.append([m.name, "bumps", int(m.normalTexture.index)])
	return out


static func out_of(state: GLTFState, number: int) -> Image:
	var json: Dictionary = state.json
	var from: Dictionary = json.images[json.textures[number].source]
	var v: Dictionary = json.bufferViews[from.bufferView]
	var at := int(v.get("byteOffset", 0))
	var data := state.glb_data.slice(at, at + int(v.byteLength))
	var i := Image.new()
	if from.mimeType == "image/png":
		i.load_png_from_buffer(data)
	else:
		i.load_jpg_from_buffer(data)
	return i
