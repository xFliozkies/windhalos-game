extends CanvasLayer
# What Remembrance writes over the picture: what E would do, a line for each sound and voice, and what stands on a thing one reads.
# Never an arrow, a distance or an answer. How large, and whether sounds are written: menu.gd, wants().
const LONG := 4.5  # seconds a line stays
const MOST := 3
var quest: Node3D
var main: Node3D
var prompt := HBoxContainer.new()
var does: Label
var edge := plate(0.72)  # of the key: it fills with gold while one holds it
var lines := VBoxContainer.new()
var card := PanelContainer.new()
var column := VBoxContainer.new()
var card_at := Vector3.INF  # where the thing stands that one reads


func _init(q: Node3D) -> void:
	quest = q
	main = q.main
	layer = 42


static func plate(dark: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.08, 0.11, dark)
	s.set_corner_radius_all(4)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 7
	s.content_margin_bottom = 8
	return s


func size_of(n: int) -> int:
	return roundi(n * (1.3 if main.menu.wants("large") else 1.0))


func text(t: String, size: int, c: Color = main.menu.INK, font: Font = main.menu.font) -> Label:
	var l: Label = main.menu.label(t, size_of(size), Vector2.ZERO, c, font)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _ready() -> void:
	for c: Control in [prompt, lines, card]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	hang(card, Control.PRESET_CENTER_BOTTOM, 300)
	hang(prompt, Control.PRESET_CENTER_BOTTOM, 232)
	hang(lines, Control.PRESET_CENTER_BOTTOM, 84)
	prompt.add_theme_constant_override("separation", 12)
	prompt.modulate.a = 0.0
	var key := PanelContainer.new()
	edge.border_color = Color(main.menu.INK, 0.55)
	edge.set_border_width_all(1)
	edge.border_width_bottom = 3
	key.add_theme_stylebox_override("panel", edge)
	key.add_child(text("E", 22))
	prompt.add_child(key)
	does = text("", 24)
	prompt.add_child(does)
	card.add_theme_stylebox_override("panel", plate(0.78))
	card.add_child(column)
	card.visible = false


static func hang(c: Control, where: Control.LayoutPreset, far: int) -> void:
	c.set_anchors_and_offsets_preset(where, Control.PRESET_MODE_MINSIZE, far)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_END if where == Control.PRESET_CENTER_TOP else Control.GROW_DIRECTION_BEGIN


var roomy := 0


func make_room(book: bool) -> void:  # the open book fills the lower half: the lines go to the upper edge, what E does stands over the pages. Before the stones of the door it stands under them
	var now := 1 if book else 2 if quest.at_stones() else 0
	if now == roomy:
		return
	roomy = now
	hang(lines, Control.PRESET_CENTER_TOP if now else Control.PRESET_CENTER_BOTTOM, 60 if now == 1 else 24 if now else 84)
	hang(prompt, Control.PRESET_CENTER_BOTTOM, [232, 520, 84][now])


func offer(o: Dictionary, full := 0.0) -> void:  # what one stands at, or {}. While one reads, the same key closes the page
	if not o.is_empty():
		does.text = o.words if o.has("words") else tr("DO_CLOSE" if card.visible else o.text)
	wanted = 0.0 if o.is_empty() else 1.0
	edge.bg_color = Color(0.05, 0.08, 0.11, 0.72).lerp(Color(main.menu.GOLD, 0.9), clampf(full, 0.0, 1.0))


var wanted := 0.0


func sound(line: String) -> void:  # a sound is heard; also when it is muted
	if main.menu.wants("subtitles"):
		say(tr(line), Color(main.menu.INK, 0.86), main.menu.thin)


func say(t: String, c: Color = main.menu.INK, font: Font = main.menu.font) -> void:
	for l: Node in lines.get_children():  # the same once more: it only stays longer
		if l.get_meta("text") == t:
			l.set_meta("left", LONG)
			return
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", plate(0.55))
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(text(t, 23, c, font))
	box.set_meta("text", t)
	box.set_meta("left", LONG + t.length() * 0.03)
	lines.add_child(box)
	while lines.get_child_count() > MOST:
		var o := lines.get_child(0)
		lines.remove_child(o)
		o.queue_free()


var leaves := PackedStringArray()
var leaf := 0
var cover := ""


func volume(id: String) -> void:
	if card.visible:
		card.visible = false
		return
	cover = tr("VOLUME_" + id)
	var paragraphs := tr("PAGES_" + id).split("\n\n")
	leaves.clear()
	for i in range(0, paragraphs.size(), 2):
		leaves.append("\n\n".join(paragraphs.slice(i, mini(i + 2, paragraphs.size()))))
	show_leaf(0)


func show_leaf(index: int) -> void:
	leaf = index
	var pages := leaves.duplicate()
	card.visible = false
	var counter := "    [<]  %d / %d  [>]" % [leaf + 1, pages.size()] if pages.size() > 1 else ""
	read(cover + counter, "", pages[leaf], main.walker.position)
	leaves = pages


func _input(event: InputEvent) -> void:
	if not card.visible or leaves.size() < 2 or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode if event.physical_keycode else event.keycode
	if key in [KEY_LEFT, KEY_RIGHT]:
		show_leaf(wrapi(leaf + (1 if key == KEY_RIGHT else -1), 0, leaves.size()))
		get_viewport().set_input_as_handled()


func read(title: String, big: String, note: String, at: Vector3, picture: Control = null) -> void:
	if card.visible:
		card.visible = false
		if picture:
			picture.free()
		return
	leaves.clear()
	for c: Node in column.get_children():
		column.remove_child(c)
		c.queue_free()
	column.add_child(text(title, 21, Color(main.menu.INK, 0.72), main.menu.thin))
	if picture:
		picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(picture)
	if big != "":
		column.add_child(text(big, 40, main.menu.GOLD))
	var l := text(note, 22)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 620
	column.add_child(l)
	card.reset_size()
	card.modulate.a = 0.0
	card.visible = true
	card_at = at


func _process(dt: float) -> void:
	visible = not main.walker.held and not main.menu.open
	prompt.modulate.a = move_toward(prompt.modulate.a, wanted, dt * 6.0)
	for l: Control in lines.get_children():
		var left: float = l.get_meta("left") - dt
		l.set_meta("left", left)
		l.modulate.a = clampf(left / 0.6, 0.0, 1.0)
		if left <= 0.0:
			l.queue_free()
	card.modulate.a = move_toward(card.modulate.a, 1.0, dt * 5.0)
	if card.visible and (main.walker.position.distance_to(card_at) > 4.5 or quest.journal.visible):
		card.visible = false
