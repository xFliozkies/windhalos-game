extends SceneTree
# Packs raw squares for the graphics card (BC7, four to one, every card for the desktop reads it), with all smaller sizes. Only press.py starts this.
# LIST: lines "raw file <tab> how wide <tab> finished file"


func _init() -> void:
	var list := FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]).strip_edges().split("\n")
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void: press(list[i].split("\t")), list.size(), 4)
	WorkerThreadPool.wait_for_group_task_completion(job)
	quit()


func press(q: PackedStringArray) -> void:
	var wide := int(q[1])
	var one := Image.create_from_data(wide, wide, false, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes(q[0]))
	one.generate_mipmaps()
	if one.compress_from_channels(Image.COMPRESS_BPTC, Image.USED_CHANNELS_RGBA) != OK or one.get_format() != Image.FORMAT_BPTC_RGBA:
		printerr("not packed: ", q[2])
		return
	var data := one.get_data()
	var f := FileAccess.open(q[2], FileAccess.WRITE)
	f.store_32(wide)
	f.store_32(data.size())
	f.store_buffer(data.compress(FileAccess.COMPRESSION_ZSTD))
