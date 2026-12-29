extends CanvasLayer
# The five places at the right below: key, picture, and while a skill rests a shadow that runs round and the seconds. Above it the shards of Desert Resonance and what is going on.
# K: the list of all skills. Choose a place below, then a skill, and it stands there. The mouse, or the arrows and Enter; K and Esc close it. The world goes on meanwhile.
const Catalog := preload("catalog.gd")
const NAMES := ["1", "2", "3", "4", "R"]
const SIDE := 62.0
const GAP := 12.0
var skills: Node
var main: Node3D
var bar := Control.new()
var line := Label.new()
var under := Label.new()
var page := Control.new()
var grid := GridContainer.new()
var row := HBoxContainer.new()
var title: Label
var tells: Label
var spoken: Label
var slot := 0
var stays := 0.0
var idle := 0.0
var flash := 0.0
var dark := 0.0  # how far one sees the bar


func _init(s: Node) -> void:
	skills = s
	main = s.main
	layer = 42


func _label(l: Label, size: int, at: Vector2) -> void:
	l.add_theme_font_override("font", main.menu.font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", main.menu.INK)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	l.offset_left = at.x - 700.0
	l.offset_right = at.x
	l.offset_top = at.y - 34.0
	l.offset_bottom = at.y
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)


func _ready() -> void:
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	bar.offset_left = -110.0 - 5.0 * SIDE - 5.0 * GAP
	bar.offset_right = -110.0
	bar.offset_top = -84.0 - SIDE - 30.0  # above the line of keys
	bar.offset_bottom = -84.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(_draws)
	add_child(bar)
	_label(line, 24, Vector2(-110, -220))
	_label(under, 20, Vector2(-110, -192))
	_page()


# ---- what one always sees
func say(text: String) -> void:
	line.text = text
	under.text = ""
	stays = 1.8


func casts(id: int, ready := false) -> void:  # the name in letters everybody can read, and how it is spoken
	var d := Catalog.definition(id)
	line.text = d.name
	under.text = ("Hold the left button: charge      Let go: throw" if id == 4 else "Left button: cast it") if ready else d.phrase
	stays = 1.6


func ready_five() -> void:
	flash = 1.0
	say("Desert Resonance: the next blow is stronger")


func _process(dt: float) -> void:
	stays -= dt
	flash = maxf(flash - dt * (0.6 if main.menu.wants("dim") else 1.0), 0.0)
	var hides: bool = (
		main.menu.at_home
		or main.menu.open
		or main.walker.held
		or main.walker.rides != null
		or is_open()
		or main.hom.open > 0.0
		or not skills.holding()
	)  # only with the God Shard of Memory
	if main.dev and main.dev.parts.clear:
		hides = true
	var busy: bool = skills.binds() or stays > 0.0 or skills.stacks > 0 or skills.loadout.count(0) > 0
	for id: int in skills.loadout:
		busy = busy or skills.left(id) > 0.0
	idle = 0.0 if busy else idle + dt
	dark = move_toward(dark, 0.0 if hides else 1.0 if idle < 4.0 else 0.45, dt * 4.0)
	bar.modulate.a = dark
	bar.visible = dark > 0.0
	if bar.visible:
		bar.queue_redraw()
	var on: bool = (stays > 0.0 or skills.lies_ready()) and not main.menu.open and not main.menu.at_home and not is_open()
	line.modulate.a = move_toward(line.modulate.a, 1.0 if on else 0.0, dt * 6.0)
	under.modulate.a = line.modulate.a
	if is_open() and (main.menu.open or main.walker.held or not skills.holding()):
		close()


func _draws() -> void:
	var font: Font = main.menu.font
	var icons: Dictionary = skills.show_.effects.cache.icons if skills.show_.effects.cache.loaded else {}
	var speaks: int = skills.casting().get("id", 0)
	for i in 5:
		var id: int = skills.loadout[i]
		var at := Vector2((SIDE + GAP) * i + (GAP if i == 4 else 0.0), 0.0)
		var box := Rect2(at, Vector2.ONE * SIDE)
		var left: float = skills.left(id)
		bar.draw_rect(box.grow(2.0), Color(0.05, 0.04, 0.03, 0.55))
		if icons.has(id):
			bar.draw_texture_rect(icons[id], box, false, Color.WHITE if left <= 0.0 else Color(0.55, 0.53, 0.50))
		else:  # the picture is not there: its first letters
			bar.draw_string(
				font, at + Vector2(0, 40), Catalog.definition(id).name.left(3), HORIZONTAL_ALIGNMENT_CENTER, SIDE, 24, main.menu.INK
			)
		if left > 0.0:
			_rests(box, left / skills.cools[id][1])
			var t := "%d" % ceili(left) if left >= 1.0 else "%.1f" % left
			bar.draw_string_outline(font, at + Vector2(0, 41), t, HORIZONTAL_ALIGNMENT_CENTER, SIDE, 27, 8, Color(0, 0, 0, 0.75))
			bar.draw_string(font, at + Vector2(0, 41), t, HORIZONTAL_ALIGNMENT_CENTER, SIDE, 27, main.menu.INK)
		var gold: bool = speaks == id or i == 4 and left <= 0.0
		bar.draw_rect(box, main.menu.GOLD if gold else Color(main.menu.INK, 0.35), false, 3.0 if speaks == id else 1.5)
		var goes := _goes(id)
		if goes > 0.0:  # it is at work: a line that grows shorter
			bar.draw_rect(Rect2(at + Vector2(0, SIDE - 5), Vector2(SIDE * goes, 5)), Color(0.35, 0.95, 0.88))
		bar.draw_string_outline(font, at + Vector2(0, SIDE + 24), NAMES[i], HORIZONTAL_ALIGNMENT_CENTER, SIDE, 20, 6, Color(0, 0, 0, 0.6))
		bar.draw_string(font, at + Vector2(0, SIDE + 24), NAMES[i], HORIZONTAL_ALIGNMENT_CENTER, SIDE, 20, main.menu.INK)
	for i in Catalog.STACKS:  # Desert Resonance: one shard for each cast that struck
		var p := Vector2((SIDE + GAP) * 5.0 + GAP - 10.0 - (Catalog.STACKS - 1 - i) * 22.0 - SIDE * 0.1, -16.0)
		var s := 7.0 + 4.0 * flash
		var shape := PackedVector2Array(
			[p + Vector2(0, -s * 1.3), p + Vector2(s * 0.75, 0), p + Vector2(0, s * 1.3), p + Vector2(-s * 0.75, 0)]
		)
		if i < skills.stacks:
			bar.draw_colored_polygon(shape, main.menu.GOLD.lightened(0.5 * flash))
		elif skills.stacks > 0:
			shape.append(shape[0])
			bar.draw_polyline(shape, Color(main.menu.INK, 0.45), 1.5, true)


func _goes(id: int) -> float:  # how much of an own cast is left
	for c: Dictionary in skills.show_.live.values():
		if c.who == main.net.me and c.id == id and c.begun and c.d.duration > 1.5:
			return clampf(1.0 - c.t / c.d.duration, 0.0, 1.0)
	return 0.0


func _rests(box: Rect2, part: float) -> void:  # the shadow over what is still to wait, clockwise from above
	var mid := box.get_center()
	var many := ceili(40 * part)
	var before := Vector2.ZERO
	for i in many + 1:  # one triangle after the other: a polygon with a side of no length would not be drawn at all
		var a := lerpf(1.0 - part, 1.0, float(i) / many) * TAU
		var way := Vector2(sin(a), -cos(a))
		var at := mid + way * SIDE * 0.5 / maxf(absf(way.x), absf(way.y))
		if i > 0:
			bar.draw_primitive([mid, before, at], [Color(0.02, 0.02, 0.03, 0.62)], [])
		before = at


# ---- the list
func is_open() -> bool:
	return page.visible


func _page() -> void:
	main.menu.full(page)
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	page.visible = false
	add_child(page)
	var all: ColorRect = main.menu.full(ColorRect.new())
	all.color = Color(0.05, 0.05, 0.05, 0.45)
	all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(all)
	page.add_child(main.menu.full(main.menu.shade(Color(0.13, 0.10, 0.07, 0.90), Color(0.13, 0.10, 0.07, 0.0), Vector2(1, 0))))
	page.add_child(main.menu.label("Desert Sorcerer", 44, Vector2(120, 80)))
	(
		page
		. add_child(
			(
				main
				. menu
				. label(
					"Choose a place below, then the skill for it. Its key begins the ritual, then the left button casts it. Only a blow, the menu or the wheel break it off.",
					23,
					Vector2(120, 142),
					Color(main.menu.INK, 0.72),
					main.menu.thin
				)
			)
		)
	)
	grid.columns = 7
	grid.position = Vector2(120, 210)
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	page.add_child(grid)
	title = main.menu.label("", 32, Vector2(1010, 210), main.menu.GOLD)
	spoken = main.menu.label("", 24, Vector2(1010, 254), Color(main.menu.INK, 0.8), main.menu.thin)
	tells = main.menu.label("", 24, Vector2(1010, 300), main.menu.INK, main.menu.thin)
	tells.size = Vector2(560, 300)
	tells.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for l: Label in [title, spoken, tells]:
		page.add_child(l)
	row.position = Vector2(120, 690)
	row.add_theme_constant_override("separation", 16)
	page.add_child(row)


func open() -> void:
	page.visible = true
	main.menu.typing = true
	if not main.menu.testing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fresh()


func close() -> void:
	if not page.visible:
		return
	page.visible = false
	main.menu.typing = false
	if not main.menu.testing and not main.menu.open and not main.walker.held:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func hears(e: InputEvent) -> void:  # while the list is open
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode in [KEY_ESCAPE, KEY_K]:
			close()
			get_viewport().set_input_as_handled()
		elif e.physical_keycode in skills.KEYS:
			slot = skills.KEYS.find(e.physical_keycode)
			_fresh()
			get_viewport().set_input_as_handled()


func _picture(id: int, side: float, gold: bool, does: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2.ONE * side
	b.icon = skills.show_.effects.cache.icons.get(id)
	b.expand_icon = true
	b.text = "" if b.icon else Catalog.definition(id).name.left(3)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for s: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0, 0, 0, 0.25)
		box.border_color = main.menu.GOLD if gold or s in ["hover", "focus"] else Color(main.menu.INK, 0.25)
		box.set_border_width_all(3 if gold else 2)
		box.set_content_margin_all(3)
		b.add_theme_stylebox_override(s, box)
	b.mouse_entered.connect(_explain.bind(id))
	b.focus_entered.connect(_explain.bind(id))
	b.pressed.connect(does)
	return b


func _explain(id: int) -> void:
	var d := Catalog.definition(id)
	title.text = d.name
	spoken.text = d.phrase
	var parts: PackedStringArray = [d.description, ""]
	if d.category == "passive":
		(
			parts
			. append(
				"Always with you. A cast that hurts somebody brings one shard, up to five. With five, the next normal skill that hurts is a tenth stronger."
			)
		)
	else:
		parts.append(
			"After the ritual hold the left button to charge, let go to throw" if id == 4 else "After the ritual the left button casts it"
		)
		parts.append("A ritual of %.1f s, ready again after %d s" % [Catalog.rite(id), d.cooldown])
	if d.range > 0.0:
		parts.append("Reaches %d m" % d.range)
	if d.damage > 0.0:
		parts.append("%d damage%s" % [d.damage, " each time" if d.interval > 0.0 or id in [6, 13, 14] else ""])
	tells.text = "\n".join(parts)


func _fresh() -> void:
	for box: Control in [grid, row]:
		for c: Node in box.get_children():
			box.remove_child(c)
			c.queue_free()
	for id in range(1, 18):
		var fits := Catalog.normal(id) if slot < 4 else Catalog.ultimate(id)
		var b := _picture(id, 104.0, id in skills.loadout, _choose.bind(id))
		b.modulate = Color.WHITE if fits or id == Catalog.RESONANCE else Color(1, 1, 1, 0.35)
		grid.add_child(b)
	for i in 5:
		var box := VBoxContainer.new()
		box.add_child(_picture(skills.loadout[i], 120.0, i == slot, _place.bind(i)))
		var l: Label = main.menu.label(NAMES[i], 24, Vector2.ZERO, main.menu.GOLD if i == slot else main.menu.INK)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
		row.add_child(box)
	_explain(skills.loadout[slot])


func _place(i: int) -> void:
	slot = i
	_fresh()


func _choose(id: int) -> void:
	if Catalog.normal(id) and slot == 4:
		slot = 0
	elif Catalog.ultimate(id):
		slot = 4
	skills.choose(slot, id)
	_fresh()
