extends CanvasLayer
# The loading picture, the menu (Esc) and what the player has chosen. The world goes on behind the menu, so a change shows at once.
# Choices are kept in user://settings.json, the graphics for each graphics chip by itself: a laptop with two of them keeps two choices.
const LEVELS := [["low", "Low", "The same place with fewer blades of grass. For a strong graphics chip inside the processor."], ["medium", "Medium", "For small or older graphics cards."], ["high", "High", "The full picture, for graphics cards."]]
const INK := Color(0.97, 0.95, 0.90); const GOLD := Color(0.95, 0.83, 0.58); const KEEP := "user://settings.json"
var main: Node3D; var kept := {}; var chip := RenderingServer.get_video_adapter_name(); var testing := false; var font := FontFile.new(); var thin := FontFile.new()
var cover: Control; var page: Control; var hint: Label; var rate: Label; var percent: Label; var levels := {}; var open := false; var since := 0.0; var bus := -1

func _init(m: Node3D) -> void:
	main = m; layer = 50; testing = m.picturing or m.args.has("tour"); font.load_dynamic_font("res://assets/ui/Barlow-Medium.ttf"); thin.load_dynamic_font("res://assets/ui/Barlow-Regular.ttf")
	if not testing and FileAccess.file_exists(KEEP): var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(KEEP)); if d is Dictionary: kept = d
func keep() -> void:
	if testing: return
	var f := FileAccess.open(KEEP, FileAccess.WRITE); if f: f.store_string(JSON.stringify(kept, " "))
func level() -> String:      # the player's choice for this chip, or what suits it
	var l: String = kept.get("graphics", {}).get(chip, ""); return l if l in ["low", "medium", "high"] else "high" if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU else "low"
func first_time() -> bool: return not kept.get("graphics", {}).has(chip)      # the graphics driver translates all shaders once, that takes a while

func label(text: String, size: int, at: Vector2, color := INK, f: Font = font) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_override("font", f); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", color); l.position = at; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l
func full(c: Control) -> Control: c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); return c
func shade(a: Color, b: Color, to: Vector2) -> TextureRect:
	var g := Gradient.new(); g.set_color(0, a); g.set_color(1, b); var t := GradientTexture2D.new(); t.gradient = g; t.width = 256; t.height = 256; t.fill_from = Vector2.ZERO; t.fill_to = to; var r := TextureRect.new(); r.texture = t; r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_SCALE; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; return r
func logo(width: float) -> TextureRect:
	var r := TextureRect.new(); var i := Image.load_from_file(ProjectSettings.globalize_path("res://assets/ui/logo.png")); i.generate_mipmaps(); r.texture = ImageTexture.create_from_image(i); r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.size = Vector2(width, width * i.get_height() / i.get_width()); r.modulate = INK; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; return r

# ---- the loading picture: the sky of this place, the name, nothing else
func show_cover() -> void:
	fit(); cover = full(Control.new()); add_child(cover); cover.add_child(full(shade(Color("#5f94c9"), Color("#c3daea"), Vector2(0, 1))))
	var middle := CenterContainer.new(); cover.add_child(full(middle)); var column := VBoxContainer.new(); column.alignment = BoxContainer.ALIGNMENT_CENTER; column.add_theme_constant_override("separation", 34); middle.add_child(column)
	var l := logo(620); l.custom_minimum_size = l.size; column.add_child(l); var t := label("Preparing the land for the first time. This takes a little longer." if first_time() else "Loading", 22, Vector2.ZERO); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; column.add_child(t)
func lift_cover() -> void:
	if cover == null: return
	var t := create_tween(); t.tween_property(cover, "modulate:a", 0.0, 1.1).set_trans(Tween.TRANS_SINE); t.tween_callback(cover.queue_free)

# ---- the menu
func choice(text: String, size := 28) -> Button:
	var b := Button.new(); b.text = text; b.focus_mode = Control.FOCUS_NONE; b.flat = true; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; b.add_theme_font_override("font", font); b.add_theme_font_size_override("font_size", size); var none := StyleBoxEmpty.new(); none.content_margin_top = 6; none.content_margin_bottom = 8
	for s: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]: b.add_theme_stylebox_override(s, none)
	b.add_theme_color_override("font_color", INK); b.add_theme_color_override("font_hover_color", GOLD); b.add_theme_color_override("font_pressed_color", GOLD); b.add_theme_color_override("font_hover_pressed_color", GOLD); return b
func build() -> void:
	page = full(Control.new()); page.visible = false; page.mouse_filter = Control.MOUSE_FILTER_STOP; add_child(page); if cover: move_child(cover, -1)
	var dark := shade(Color(0.07, 0.10, 0.13, 0.86), Color(0.07, 0.10, 0.13, 0.0), Vector2(1, 0)); page.add_child(dark); dark.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE); dark.offset_right = 1250
	var l := logo(400); l.position = Vector2(112, 120); page.add_child(l); var y := 372.0
	var go := choice("Continue"); go.position = Vector2(120, y); go.pressed.connect(close); page.add_child(go); y += 84
	page.add_child(label("Graphics", 28, Vector2(120, y + 6))); var x := 300.0; var group := ButtonGroup.new()
	for q: Array in LEVELS:
		var b := choice(q[1]); b.flat = false; b.toggle_mode = true; b.button_group = group; b.position = Vector2(x, y); var line := StyleBoxFlat.new(); line.bg_color = Color.TRANSPARENT; line.border_color = GOLD; line.border_width_bottom = 2; line.content_margin_top = 6; line.content_margin_bottom = 6
		for s: String in ["pressed", "hover_pressed"]: b.add_theme_stylebox_override(s, line)
		b.add_theme_color_override("font_color", Color(INK, 0.62)); b.pressed.connect(choose.bind(q[0])); b.mouse_entered.connect(func() -> void: hint.text = q[2]); b.mouse_exited.connect(tell); page.add_child(b); levels[q[0]] = b; x += b.get_minimum_size().x + 38
	hint = label("", 19, Vector2(300, y + 54), Color(INK, 0.78), thin); page.add_child(hint); y += 122
	page.add_child(label("Sound", 28, Vector2(120, y + 6))); var s := HSlider.new(); s.min_value = 0; s.max_value = 100; s.step = 1; s.position = Vector2(300, y + 16); s.size = Vector2(300, 20); s.focus_mode = Control.FOCUS_NONE; s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for k: Array in [["slider", Color(INK, 0.30)], ["grabber_area", GOLD], ["grabber_area_highlight", GOLD]]: var f := StyleBoxFlat.new(); f.bg_color = k[1]; f.content_margin_top = 1.5; f.content_margin_bottom = 1.5; f.set_corner_radius_all(2); s.add_theme_stylebox_override(k[0], f)
	var dot := Image.create(22, 22, false, Image.FORMAT_RGBA8); for i in 22: for j in 22: dot.set_pixel(i, j, Color(INK, clampf(9.5 - Vector2(i - 10.5, j - 10.5).length(), 0.0, 1.0)))
	for k: String in ["grabber", "grabber_highlight", "grabber_disabled"]: s.add_theme_icon_override(k, ImageTexture.create_from_image(dot))
	percent = label("", 22, Vector2(620, y + 10), Color(INK, 0.78)); page.add_child(percent); s.value = float(kept.get("sound", 100)); percent.text = "%d" % s.value; s.value_changed.connect(func(v: float) -> void: kept.sound = v; percent.text = "%d" % v; loudness()); s.drag_ended.connect(func(_c: bool) -> void: keep()); page.add_child(s); y += 100
	var end := choice("Leave the game"); end.position = Vector2(120, y); end.pressed.connect(func() -> void: get_tree().quit()); page.add_child(end)
	rate = label("", 19, Vector2(120, y + 96), Color(INK, 0.62), thin); page.add_child(rate); page.add_child(label("W A S D  walk      Shift  run      Space  jump      Hold T  time runs faster      Esc  menu      F3  FPS", 19, Vector2(120, y + 128), Color(INK, 0.62), thin))
func fit() -> void: var w := get_window(); w.content_scale_factor = maxf(w.size.y / 1080.0, 0.3)      # the same size on every screen
func choose(n: String) -> void:
	if n != main.level: main.quality(n)
	if not kept.has("graphics"): kept.graphics = {}
	kept.graphics[chip] = n; keep(); tell()
func tell() -> void: for q: Array in LEVELS: if q[0] == main.level: hint.text = q[2]
func loudness(part := 1.0) -> void:
	bus = AudioServer.get_bus_index("Sounds"); if bus >= 0: var v: float = pow(float(kept.get("sound", 100)) / 100.0, 1.6) * part; AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(v, 0.0001))); AudioServer.set_bus_mute(bus, v <= 0.0001)
func begin() -> void:      # the land is ready: the picture lifts and the sound rises with it
	get_window().size_changed.connect(fit); lift_cover(); var t := create_tween(); t.tween_method(loudness, 0.0, 1.0, 2.5)
	if not kept.get("graphics", {}).has(chip): choose(main.level)
func show_menu() -> void:
	open = true; page.visible = true; page.modulate.a = 0.0; create_tween().tween_property(page, "modulate:a", 1.0, 0.18); levels[main.level].button_pressed = true; tell(); if not testing: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
func close() -> void:
	open = false; page.visible = false; if not testing: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _process(dt: float) -> void:
	since += dt; if open and since > 0.25: since = 0.0; rate.text = "%d FPS on %s" % [Engine.get_frames_per_second(), chip]
func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE and page:
		if open: close()
		else: show_menu()
		get_viewport().set_input_as_handled()
