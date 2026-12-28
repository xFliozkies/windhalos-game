extends SceneTree
# Packs the pictures of packed.txt for the graphics card, with all their smaller sizes: play.py runs this when the land is built (step "engine pictures"). pictures.gd reads them.
# LEAST: a picture that would lose more than that is not packed, and the build says so. At 42 dB the mean fault of a color is about one step of 255.
const Pictures := preload("res://pictures.gd")
const LEAST := 42.0


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Pictures.FOLDER))
	for file in FileAccess.get_file_as_string("res://packed.txt").strip_edges().split("\n"):
		if file.ends_with(".glb"):
			model("res://" + file)
			continue
		var i := Image.load_from_file(ProjectSettings.globalize_path("res://" + file))
		if i == null:
			printerr("picture missing: ", file)
			quit(1)
			return
		pack("res://" + file, i)
	quit()


func pack(path: String, i: Image) -> void:  # BC7
	var was := i.duplicate() as Image
	var see_through := i.detect_alpha() != Image.ALPHA_NONE
	i.generate_mipmaps()
	i.compress_from_channels(Image.COMPRESS_BPTC, Image.USED_CHANNELS_RGBA if see_through else Image.USED_CHANNELS_RGB)
	finish(path, was, i, Image.FORMAT_RGBA8, LEAST)


func finish(path: String, was: Image, i: Image, compare: Image.Format, least: float) -> void:
	var back := Image.create_from_data(i.get_width(), i.get_height(), true, i.get_format(), i.get_data())
	back.decompress()
	back.clear_mipmaps()
	back.convert(compare)
	was.convert(compare)
	var good: float = was.compute_image_metrics(back, false).peak_snr
	if good < least:
		print("%s stays unpacked: %.1f dB" % [path, good])
		return
	Pictures.keep(path, i)
	print("%s: %.1f dB" % [path, good])


func model(path: String) -> void:  # the pictures in it. Two numbers of the relief are enough, the shaders work out the third
	var state := GLTFState.new()
	state.handle_binary_image_mode = GLTFState.HANDLE_BINARY_IMAGE_MODE_DISCARD_TEXTURES
	GLTFDocument.new().append_from_file(ProjectSettings.globalize_path(path), state)
	var dragon := path.ends_with("dragon.glb")
	for q: Array in Pictures.inside(state):
		var i := Pictures.out_of(state, q[2])
		var was := i.duplicate() as Image
		var n := "%s~%s~%s" % [path, q[0], q[1]]
		if q[1] == "bumps":
			i.generate_mipmaps(true)
			i.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_NORMAL)
			finish(n, was, i, Image.FORMAT_RG8, 0.0 if dragon else LEAST)
		elif dragon:  # 4096 wide: half of what BC7 takes. This is how it was approved
			i.generate_mipmaps()
			i.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB if q[1] == "base" else Image.COMPRESS_SOURCE_GENERIC)
			finish(n, was, i, Image.FORMAT_RGB8, 0.0)
		elif q[1] == "orm":  # the shader of the figure reads two of its three numbers
			i.generate_mipmaps()
			i.compress_from_channels(Image.COMPRESS_S3TC, Image.USED_CHANNELS_RG)
			finish(n, was, i, Image.FORMAT_RG8, LEAST)
		else:
			pack(n, i)
