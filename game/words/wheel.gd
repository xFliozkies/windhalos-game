extends CanvasLayer
# What the mouse wheel shows (words.gd): the chosen word in the script of Kirren, small below it how it is spoken and what it means, dim beside it the next ones. It slides, and is gone after a moment.
const STAYS := 1.1  # seconds
const FAR := 190.0  # pixels between two words
var row := Control.new()
var signs: Array[Label] = []
var under := Label.new()
var list := []
var place := 0.0  # where the row stands, in words
var goal := 0.0
var left := 0.0
static var kirren: FontFile


func _init(main: Node3D) -> void:
	layer = 41
	if kirren == null:
		kirren = FontFile.new()
		kirren.load_dynamic_font("res://assets/kirren/Kirren.ttf")
	add_child(row)
	row.set_anchors_preset(Control.PRESET_CENTER_TOP)
	row.modulate.a = 0.0
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 5:
		var l := Label.new()
		l.add_theme_font_override("font", kirren)
		l.add_theme_font_size_override("font_size", 150)
		l.add_theme_color_override("font_color", Color(1.0, 0.93, 0.89))
		l.add_theme_color_override("font_shadow_color", Color(0.55, 0.02, 0.03, 0.55))
		l.add_theme_constant_override("shadow_outline_size", 10)
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size = Vector2(240, 230)
		l.pivot_offset = l.size * 0.5
		row.add_child(l)
		signs.append(l)
	under.add_theme_font_override("font", main.menu.font)
	under.add_theme_font_size_override("font_size", 28)
	under.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90, 0.95))
	under.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	under.size = Vector2(500, 34)
	under.position = Vector2(-250, 330)
	row.add_child(under)


func show_word(list_: Array, chosen: int, means: String) -> void:
	if list_.size() != list.size():  # a word was won meanwhile: begin anew where it stands now
		goal = chosen
		place = chosen
	list = list_
	var n := list.size()
	if left <= 0.0:
		place = goal
	goal += posmod(chosen - roundi(goal) + n / 2, n) - n / 2  # the short way round
	left = STAYS
	under.text = means


func say(text: String) -> void:  # only a line below the word that stands there
	left = STAYS
	under.text = text


func _process(dt: float) -> void:
	left -= dt
	row.modulate.a = move_toward(row.modulate.a, 1.0 if left > 0.0 else 0.0, dt * (9.0 if left > 0.0 else 3.0))
	row.visible = row.modulate.a > 0.0
	if not row.visible or list.is_empty():
		return
	place = lerpf(place, goal, 1.0 - exp(-dt * 18.0))
	var middle := roundi(place)
	for i in 5:
		var k := middle + i - 2
		var off := k - place
		var near := maxf(1.0 - absf(off), 0.0)
		signs[i].text = list[posmod(k, list.size())]
		var wide := signs[i].get_minimum_size().x  # two words stand beside each other and need more room
		signs[i].size.x = maxf(240.0, wide)
		signs[i].pivot_offset.x = signs[i].size.x * 0.5
		signs[i].position = Vector2(off * FAR - signs[i].size.x * 0.5, 100.0)
		signs[i].scale = Vector2.ONE * (0.55 + 0.45 * near)
		signs[i].modulate.a = (0.28 + 0.72 * near) * clampf(2.0 - absf(off), 0.0, 1.0)
