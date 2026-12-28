extends Control
# How far the axe has come (cut.gd): a round slice of wood at the lower edge of the view, one notch of its ring for each blow, and in the middle how many are left until the wood turns into logs.
# Only while one has the axe in the hand and stands at that wood. Everybody who does sees the same count, whoever struck.
const INK := Color(0.97, 0.95, 0.90)
const GOLD := Color("#ffcf6b")
const NEAR := 4.5  # metres
const ROUND := 50.0  # pixels, the middle of the ring
const THICK := 11.0
const ENDS := 0.9  # seconds: the last blow opens the ring
var main: Node3D
var craft: Node3D
var font: Font
var thin: Font
var it := {}  # what cut.gd told last: at, blows, need, whole
var shown := 0.0
var fill := 0.0  # notches, running after the blows
var knock := 0.0  # 1 at a blow, then it calms down
var over := -1.0  # seconds since the last blow


func _init(m: Node3D, c: Node3D) -> void:
	main = m
	craft = c
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	font = main.menu.font
	thin = main.menu.thin
	visible = false


func _process(dt: float) -> void:
	var now: Dictionary = craft.cut.left
	if over >= 0.0:
		over += dt
		if over > ENDS:
			over = -1.0
			shown = 0.0
			it = {}
	if not now.is_empty() and over < 0.0:
		if it.is_empty() or it.at != now.at or it.blows > now.blows:  # another place: it begins anew
			fill = 0.0
			knock = 1.0
		elif now.blows > it.blows:
			knock = 1.0
		it = now
		if now.blows >= now.need:  # it is wood now
			craft.cut.left = {}
			if shown > 0.0:
				over = 0.0
			else:
				it = {}
	elif now.is_empty() and over < 0.0 and shown == 0.0:
		it = {}
	var here := over >= 0.0
	if not here and not now.is_empty() and craft.held.on() and not craft.on() and main.hom.open == 0.0 and not main.menu.open:
		var off: Vector3 = main.things.tree.transform * (now.at as Vector3) - main.walker.cam.global_position
		here = off.length() < NEAR
	shown = move_toward(shown, 1.0 if here else 0.0, dt * 5.0)
	visible = shown > 0.0 and not it.is_empty()
	if visible:
		knock = move_toward(knock, 0.0, dt * 3.5)
		fill = move_toward(fill, it.blows, dt * 9.0)
		queue_redraw()


func _draw() -> void:
	if it.is_empty():
		return
	var last := clampf(over / ENDS, 0.0, 1.0) if over >= 0.0 else 0.0
	var seen := shown * (1.0 - smoothstep(0.35, 1.0, last))
	var c := Vector2(size.x * 0.5, size.y - 250.0)
	var r := ROUND + 4.0 * knock * knock + 26.0 * smoothstep(0.1, 1.0, last)
	var many: int = it.need
	var gap := 0.075  # radians between two notches
	var one := TAU / many
	for i in many:
		var a := -PI * 0.5 + i * one + gap * 0.5
		var b := a + one - gap
		draw_arc(c + Vector2(0, 1.5), r, a, b, 14, Color(0, 0, 0, 0.30 * seen), THICK + 3.0, true)
		draw_arc(c, r, a, b, 14, Color(INK, 0.34 * seen), THICK, true)
		var much := clampf(fill - i, 0.0, 1.0)
		if much > 0.0:
			var glow := GOLD.lerp(Color.WHITE, 0.6 * knock * (1.0 if i == int(it.blows) - 1 else 0.0) + 0.5 * last)
			draw_arc(c, r, a, a + (b - a) * much, 14, Color(glow, seen), THICK, true)
	var rest := maxi(it.need - it.blows, 0)
	if rest > 0:
		_says(str(rest), c + Vector2(0, 15), 44, font, seen)
		_says("until the tree is logs" if it.whole else "until this limb is logs", c + Vector2(0, ROUND + 44), 25, thin, seen)


func _says(t: String, at: Vector2, high: int, f: Font, seen: float) -> void:
	var p := at - Vector2(f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x * 0.5, 0)
	draw_string(f, p + Vector2(0, 1.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, high, Color(0, 0, 0, 0.55 * seen))
	draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, high, Color(INK, seen))
