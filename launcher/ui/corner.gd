extends BaseButton
# The two signs at the top right: put the window away, close it.
const INK := Color(0.97, 0.95, 0.90)
var cross := false


func _init(is_cross: bool) -> void:
	cross = is_cross
	size = Vector2(52, 44)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var hot := is_hovered()
	if hot:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.75, 0.22, 0.20, 0.95) if cross else Color(INK, 0.18))
	var m := size / 2.0
	for shadow in [true, false]:
		var c := Color(0, 0, 0, 0.35) if shadow else INK
		var o := Vector2(0, 1.5) if shadow else Vector2.ZERO
		if cross:
			draw_line(m + Vector2(-7, -7) + o, m + Vector2(7, 7) + o, c, 2.0, true)
			draw_line(m + Vector2(7, -7) + o, m + Vector2(-7, 7) + o, c, 2.0, true)
		else:
			draw_line(m + Vector2(-8, 0) + o, m + Vector2(8, 0) + o, c, 2.0)
