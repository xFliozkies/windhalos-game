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


static func read(path: String) -> Texture2D:
	var i := image(path)
	return send(i) if i else plain(path)


static func plain(path: String) -> Texture2D:
	var i := Image.load_from_file(ProjectSettings.globalize_path(path))
	i.generate_mipmaps()
	return ImageTexture.create_from_image(i)


static func image(path: String) -> Image:  # the packed one, or null. Any thread may ask
	var file := packed(path)
	if not FileAccess.file_exists(file) or "--unpacked" in OS.get_cmdline_user_args():  # --unpacked 1: to compare
		return null
	var b := FileAccess.get_file_as_bytes(file)
	return Image.create_from_data(
		b.decode_u32(0), b.decode_u32(4), true, b.decode_u32(8), b.slice(16).decompress(b.decode_u32(12), FileAccess.COMPRESSION_ZSTD)
	)


static func keep(path: String, i: Image) -> void:  # pack.gd
	var data := i.get_data()
	var f := FileAccess.open(packed(path), FileAccess.WRITE)
	for n: int in [i.get_width(), i.get_height(), i.get_format(), data.size()]:
		f.store_32(n)
	f.store_buffer(data.compress(FileAccess.COMPRESSION_ZSTD))


static func send(i: Image) -> Texture2D:
	if KINDS.has(i.get_format()) and i.has_mipmaps() and OS.get_thread_caller_id() == OS.get_main_thread_id():
		var card := to_card(i.get_format(), i.get_width(), i.get_height(), 1, func(_layer: int) -> PackedByteArray: return i.get_data())
		if card.is_valid():
			var t := OnCard.new()
			t.card = card
			t.texture_rd_rid = card
			return t
	return ImageTexture.create_from_image(i)


# read: number of a layer -> all its sizes as bytes. Only on the main thread. An empty RID: this card cannot take them, or there is none
static func to_card(kind: Image.Format, wide: int, high: int, layers: int, read_: Callable) -> RID:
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
	var card := rd.texture_create(f, RDTextureView.new())
	for i in layers:
		rd.texture_update(card, i, read_.call(i))
	return card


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
