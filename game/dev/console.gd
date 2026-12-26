extends Control
# "/" while playing: one line at the bottom, as in Minecraft. It takes the commands of the developer tool (tool.gd), shows above it what one can write, and is gone after Enter: one plays on at once.
# Tab takes the marked suggestion, the arrows go through them, or, in an empty line, through what was typed before. Esc closes it.
const MANY := 8  # suggestions at the same time
const ROW := 24.5
const STAYS := 5.0  # seconds that the answer can be read
var dev: CanvasLayer
var line := LineEdit.new()
var list := RichTextLabel.new()
var back := StyleBoxFlat.new()
var answer: Label
var offers: Array[Array] = []  # [the whole line, what it does]
var at := 0
var said := 0.0


func _init(d: CanvasLayer) -> void:
	dev = d
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func _build() -> void:
	back.bg_color = Color(0.07, 0.10, 0.13, 0.84)
	back.set_corner_radius_all(8)
	back.set_content_margin_all(12)
	list.bbcode_enabled = true
	list.scroll_active = false
	list.mouse_filter = MOUSE_FILTER_IGNORE
	list.add_theme_font_override("normal_font", dev.main.menu.font)
	list.add_theme_font_size_override("normal_font_size", 20)
	list.add_theme_stylebox_override("normal", back)
	add_child(list)
	dev.Panel_.dress(line)
	add_child(line)
	line.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	line.position = Vector2(40, -96)
	line.offset_left = 40
	line.offset_right = 940
	line.offset_top = -96
	line.offset_bottom = -48
	answer = dev.text("", 21, dev.GOLD)
	answer.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	answer.add_theme_stylebox_override("normal", back)
	add_child(answer)
	answer.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	answer.offset_left = 40
	answer.offset_right = 41
	answer.offset_top = -100
	answer.offset_bottom = -48
	line.text_changed.connect(func(_t: String) -> void: _offer())
	line.text_submitted.connect(_enter)
	line.gui_input.connect(_keys)
	line.focus_exited.connect(close)


func begin() -> void:
	if answer == null:
		_build()
	dev.main.menu.typing = true
	answer.visible = false
	line.visible = true
	line.text = "/"
	line.grab_focus()
	line.caret_column = 1
	_offer()


func close() -> void:
	if answer == null or not line.visible:
		return
	line.visible = false
	list.visible = false
	line.release_focus()
	# a moment later, or the same Enter opens the chat
	get_tree().create_timer(0.05).timeout.connect(func() -> void: dev.main.menu.typing = line.visible)


func is_open() -> bool:
	return answer != null and line.visible


func _offer() -> void:
	offers = dev.offers(line.text)
	at = 0
	_draw_list()


func _draw_list() -> void:
	list.visible = not offers.is_empty()
	if offers.is_empty():
		return
	var from := clampi(at - MANY + 1, 0, offers.size())
	var rows: Array[String] = []
	for i in range(from, mini(from + MANY, offers.size())):
		var tone: Color = dev.GOLD if i == at else dev.INK
		rows.append(
			(
				"[color=#%s]%s[/color]   [color=#%s]%s[/color]"
				% [tone.to_html(), offers[i][0].replace("[", "[lb]"), Color(dev.INK, 0.5).to_html(), offers[i][1].replace("[", "[lb]")]
			)
		)
	list.text = "\n".join(rows)
	var high := rows.size() * ROW + 24.0
	list.size = Vector2(900, high)
	list.position = Vector2(40, size.y - 104 - high)


func _keys(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed):
		return
	if e.keycode == KEY_TAB:
		if offers:
			_write(offers[at][0] + " ")
			_offer()
		line.accept_event()
	elif e.keycode in [KEY_UP, KEY_DOWN]:
		var step := 1 if e.keycode == KEY_DOWN else -1
		if line.text in ["", "/"] and step < 0 and dev.past or line.text.trim_prefix("/") in dev.past:
			var i: int = dev.past.find(line.text.trim_prefix("/"))
			i = dev.past.size() - 1 if i < 0 else clampi(i + step, 0, dev.past.size() - 1)
			_write("/" + dev.past[i])
			offers.clear()
			_draw_list()
		elif offers:
			at = posmod(at + step, offers.size())
			_draw_list()
		line.accept_event()
	elif e.keycode == KEY_ESCAPE:
		line.accept_event()
		close()


func _write(t: String) -> void:
	line.text = t
	line.caret_column = t.length()


func _enter(t: String) -> void:
	t = t.trim_prefix("/").strip_edges()
	close()
	if t:
		tell(dev.typed(t))


func tell(t: String) -> void:
	answer.text = t
	answer.visible = true
	answer.modulate.a = 1.0
	said = STAYS


func _process(dt: float) -> void:
	if said <= 0.0:
		return
	said -= dt
	answer.modulate.a = clampf(said / 0.6, 0.0, 1.0)
	answer.visible = said > 0.0 and not is_open()
