extends Node3D
# The Ancient Book in the hands: a thing before the eye, with its words on its pages. Key B opens and closes it, the arrows and the mouse wheel turn its pages. The feet go on meanwhile.
# Everybody reads their own: which page lies open is kept in the own file (store.gd, bookmark) and goes to nobody. What is to be done now stands on every page: task() in quest.gd.
# It goes away for everything else that wants the hands or the eyes: a thing one uses with E, the journal, the menu, a scene.
# Two sheets are written: "now", what lies open, and "next", what comes up while a leaf turns. Each is drawn once, when something on it changes.
#     take_up()   close()   show_spread(i)   warm(on)    behind the loading picture: written and drawn once, so that nothing has to be prepared later
const Vision := preload("vision.gd")
const State := preload("state.gd")
const MODELS := {"shut": "Ancient_Book_Closed", "open": "Ancient_Book_Open", "hands": "Readers_Gloves", "stand": "Book_Pedestal"}  # of the kit
const FACE := "res://assets/ui/FacultyGlyphic-Regular.ttf"  # what the book is written in. What it lacks comes from the font of the game
const PAGE := Vector2(0.213, 0.29)  # metres, one page
const BLOCK := 0.0335  # so high over the middle of the model its leaves end: there lie the pages one reads
const SHEET := Vector2i(1200, 800)  # both pages, points
const EDGE := 64
const PLACE := Vector3(0, -0.185, -0.54)  # before the eye: its upper edge stays under the middle of the view
const LEANS := 66.0  # degrees towards the eye
const SMALL := 0.4  # all of it so much smaller and so much nearer: it looks the same, and no wall one stands at reaches it
const RISES := 0.22  # seconds until it is up
const TURNS := 0.34
const INK := Color(0.17, 0.10, 0.06)
const RED := Color(0.50, 0.13, 0.07)
const PAPER := """shader_type spatial;  // a page: lit like the things of the kit, but never so dark that one cannot read it
render_mode ambient_light_disabled, cull_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/place.gdshaderinc"
#include "res://shaders/lamps.gdshaderinc"
uniform sampler2D page : source_color, filter_linear;
uniform sampler2D behind : source_color, filter_linear;  // the other side of a leaf that turns
uniform float leaf = 0.0;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 c = FRONT_FACING || leaf < 0.5 ? texture(page, UV).rgb : texture(behind, vec2(1.0 - UV.x, UV.y)).rgb;
	vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = c * (max(ambient(n), vec3(0.46, 0.42, 0.35)) + lamp_light(world, n));
}
void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * LIGHT_COLOR * ATTENUATION * 0.6 / PI;
}
"""
var quest: Node3D
var main: Node3D
var open := false
var spread := 0  # the page that lies open, or the one that is just being turned to
var turning := -1.0  # seconds; under 0: no leaf turns
var forward := true
var up := 0.0  # 0: out of sight, 1: before the eye
var face := FontFile.new()
var held := Node3D.new()  # hangs on the camera
var leaf := Node3D.new()
var now: Sheet
var next: Sheet
var lies := {}  # left, right, leaf: the materials of the paper
var warming := false
var owned := false  # is it mine already? Who takes it need not be told of news in it
var last := ""  # what was to be done when one last heard of it


func _init(q: Node3D) -> void:
	quest = q
	main = q.main


func _ready() -> void:
	now = Sheet.new(self)
	next = Sheet.new(self)
	face.load_dynamic_font(FACE)
	face.fallbacks = [main.menu.font]
	for s: Sheet in [now, next]:
		add_child(s)
	held.visible = false
	held.scale = Vector3.ONE * SMALL
	main.walker.cam.add_child(held)
	held.add_child(leaf)  # at once, or it stays behind when the game is closed while it loads


func _exit_tree() -> void:
	if is_instance_valid(held):
		held.queue_free()
	if is_instance_valid(main.walker):
		main.walker.note.visible = true


func build() -> void:  # one of the jobs of desert.gd: now the kit is there
	var shader := Shader.new()
	shader.code = PAPER
	for n: String in ["left", "right", "leaf"]:
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("leaf", 1.0 if n == "leaf" else 0.0)
		lies[n] = m
		var e := MeshInstance3D.new()
		e.mesh = paper(-1.0 if n == "left" else 1.0, 0.0 if n == "leaf" else 0.006)
		e.material_override = m
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(leaf if n == "leaf" else held).add_child(e)
	leaf.position.y = 0.004
	leaf.visible = false
	for n: String in [MODELS.open, MODELS.hands]:
		var thing: Node3D = quest.kit.make(n)
		if thing == null:
			continue
		thing.position.y = -BLOCK
		if n == MODELS.hands:
			thing.scale.x = 1.08  # a little further apart: the thumbs lie on the edge of the pages, not on the words
		held.add_child(thing)
		for e: GeometryInstance3D in thing.find_children("*", "GeometryInstance3D", true, false):
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s: Sheet in [now, next]:
		s.parchment.texture = quest.kit.painting("Papyrus")
	spread = bookmark()
	put_down()


static func paper(side: float, bulge: float) -> ArrayMesh:  # a page beside the spine: it rises out of the fold and sinks to its edge
	const N := 14
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in N + 1:
		var k := float(i) / N
		for z: float in [-0.5, 0.5]:
			t.set_uv(Vector2(0.5 + side * k * 0.5, z + 0.5))
			t.add_vertex(Vector3(side * k * PAGE.x, bulge * sin(PI * pow(k, 0.55)), z * PAGE.y))
	for i in N:
		var a := i * 2
		var quad := [a, a + 2, a + 1, a + 1, a + 2, a + 3]
		if side < 0.0:
			quad.reverse()
		for k: int in quad:
			t.add_index(k)
	t.generate_normals()
	return t.commit()


# ---- which page
static func pages() -> Array:
	return State.quest.book.pages


func bookmark() -> int:  # where one was last; for whoever has never read: where they are on the way
	var at: int = quest.bridge.store.bookmark
	return at if at >= 0 else pages().find(where())


func where() -> String:
	match quest.snap.get("stage", "idle"):
		"idle":
			return "lectern"
		"tablet":
			return "survey"
		"veyrath":
			return "homes" if "hidden" in quest.snap.fragments.values() else "table"
		"dunes":
			return "footsteps" if quest.snap.get("cairn", 0) < int(quest.State.quest.markers) else "water"
		"oasis":
			return "cleft"
		"court":
			return "light"
		"seal":
			return "stone"
	return "below"


func keep() -> void:
	if quest.bridge.store.bookmark != spread:
		quest.bridge.store.bookmark = spread
		quest.bridge.store.state.dirty = true  # it is written in a moment, on a thread


func turn(by: int) -> void:
	land()
	var to := clampi(spread + by, 0, pages().size() - 1)
	if to == spread:
		return
	if quest.calm():
		show_spread(to)
		return
	spread = to
	keep()
	forward = by > 0
	next.write(spread)
	turning = 0.0
	dress()


func show_spread(i: int) -> void:
	turning = -1.0
	spread = i
	keep()
	now.write(spread)
	put_down()


func land() -> void:  # the leaf lies on the other side
	if turning < 0.0:
		return
	turning = -1.0
	var was := now
	now = next
	next = was
	put_down()


func put_down() -> void:
	leaf.visible = false
	if lies.is_empty():
		return
	for n: String in ["left", "right"]:
		lies[n].set_shader_parameter("page", now.get_texture())


func dress() -> void:  # while a leaf turns: under it lies already what comes, on it stands on one side what was
	var old := now.get_texture()
	var new := next.get_texture()
	lies.left.set_shader_parameter("page", old if forward else new)
	lies.right.set_shader_parameter("page", new if forward else old)
	lies.leaf.set_shader_parameter("page", old if forward else new)
	lies.leaf.set_shader_parameter("behind", new if forward else old)
	leaf.rotation.z = 0.0 if forward else PI
	leaf.visible = true


# ---- in the hands
func take_up() -> void:
	if open or not quest.snap.get("mine", {}).get("book", false):
		return
	quest.hud.card.visible = false
	open = true
	show_spread(bookmark())


func close() -> void:
	if open:
		land()
		open = false


func follow() -> void:  # something in the run is new: the words change, the page never
	var task: String = quest.task()
	var fresh := last != "" and task != last
	last = task
	if open:
		now.write(spread)
		if turning >= 0.0:
			next.write(spread)
	elif fresh and owned and not quest.warming:
		quest.say("BOOK_NEW")
	owned = quest.snap.get("mine", {}).get("book", false)


func written() -> String:  # everything that stands on the open pages
	return (next if turning >= 0.0 else now).words()


func fits() -> bool:
	return now.fits()


func warm(on: bool) -> void:
	warming = on
	if on:
		for i in pages().size():  # every letter once
			now.write(i)
		next.write(1)
		dress()
		leaf.rotation.z = 1.0
		up = 1.0
	else:
		up = 0.0
		put_down()


func _process(dt: float) -> void:
	if open and not quest.may():
		close()
	var gone: bool = main.walker.held or main.menu.open or quest.journal.visible or main.walker.rooted
	up = 1.0 if warming else 0.0 if gone else float(open) if quest.calm() else move_toward(up, float(open), dt / RISES)
	held.visible = up > 0.0
	main.walker.note.visible = not open  # the row of keys would stand on the pages
	quest.hud.make_room(open)
	if not held.visible:
		return
	var k := smoothstep(0.0, 1.0, up)
	held.position = (PLACE + Vector3(0, -0.42, 0.1) * (1.0 - k)) * SMALL
	held.rotation.x = deg_to_rad(LEANS - 34.0 * (1.0 - k))
	if turning >= 0.0:
		turning += dt
		var s := smoothstep(0.0, 1.0, turning / TURNS)
		leaf.rotation.z = PI * (s if forward else 1.0 - s)
		if turning >= TURNS:
			land()


func _input(e: InputEvent) -> void:  # before the wheel reaches the words and the arrows anything else
	if not open or not quest.may():
		return
	var by := 0
	if e is InputEventKey and e.pressed and not e.echo:
		var key: int = e.physical_keycode if e.physical_keycode else e.keycode
		by = 1 if key == KEY_RIGHT else -1 if key == KEY_LEFT else 0
	elif e is InputEventMouseButton and e.pressed:
		by = 1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0
		if e.button_index == MOUSE_BUTTON_LEFT:  # the hands are wanted for a word
			close()
	if by:
		turn(by)
		get_viewport().set_input_as_handled()


# ---- what stands on two pages
class Sheet:
	extends SubViewport
	var book: Node3D
	var title: Label
	var text: Label
	var foot: Label
	var number: Label
	var now: Label
	var task: Label
	var drawing: Drawing
	var parchment := TextureRect.new()

	func _init(b: Node3D) -> void:
		book = b
		size = SHEET
		disable_3d = true
		render_target_update_mode = SubViewport.UPDATE_DISABLED

	func _ready() -> void:
		parchment.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		parchment.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		parchment.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		parchment.size = SHEET
		add_child(parchment)
		drawing = Drawing.new()
		drawing.quest = book.quest
		drawing.size = SHEET
		add_child(drawing)
		var half := SHEET.x * 0.5
		title = label(book.face, RED, Rect2(EDGE, 56, half - EDGE * 1.75, 60))
		text = label(book.face, INK, Rect2(EDGE, 150, half - EDGE * 1.75, 550))
		foot = label(book.face, Color(INK, 0.75), Rect2(EDGE, 730, half - EDGE * 1.75, 34))
		now = label(book.face, RED, Rect2(half + EDGE * 0.75, 56, half - EDGE * 1.75, 34))
		task = label(book.face, INK, Rect2(half + EDGE * 0.75, 98, half - EDGE * 1.75, 236))
		number = label(book.face, Color(INK, 0.75), Rect2(half + EDGE * 0.75, 730, half - EDGE * 1.75, 34))
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	func label(font: Font, color: Color, at: Rect2) -> Label:
		var l := Label.new()
		l.add_theme_font_override("font", font)
		l.add_theme_color_override("font_color", color)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.position = at.position
		l.size = at.size
		add_child(l)
		return l

	func write(i: int) -> void:
		var id: String = State.quest.book.pages[i]
		var key := id.to_upper()
		var large: float = 1.22 if book.main.menu.wants("large") else 1.0
		for q: Array in [[title, 40], [text, 38], [foot, 25], [number, 25], [now, 27], [task, 34]]:
			q[0].add_theme_font_size_override("font_size", roundi(q[1] * large * 0.94))  # its letters are wider than those of the game
			q[0].add_theme_constant_override("line_spacing", -4)
		title.text = tr("EXPEDITION_FOLIO_TITLE_" + key)
		text.text = tr("EXPEDITION_FOLIO_" + key)
		text.position.y = title.position.y + title.get_line_count() * title.get_line_height() + 36  # large letters may need two lines for the title
		foot.text = tr("BOOK_FOOT")
		number.text = "%d / %d" % [i + 1, State.quest.book.pages.size()]
		now.text = tr("BOOK_TASK")
		task.text = book.quest.task()
		drawing.id = id
		drawing.queue_redraw()
		render_target_update_mode = SubViewport.UPDATE_ONCE

	func words() -> String:
		return "\n".join([title, text, foot, number, now, task].map(func(l: Label) -> String: return l.text))

	func fits() -> bool:  # does every text stay in its place?
		var ends := func(l: Label) -> float: return l.position.y + l.get_line_count() * l.get_line_height()
		return (
			title.get_line_count() <= 2
			and ends.call(title) < text.position.y
			and ends.call(text) < foot.position.y
			and ends.call(task) < 345
		)


class Drawing:  # beside the words. What would be an answer is drawn only when the run has found it
	extends Control
	const MIDDLE := Vector2(890, 545)  # of the free space under what is to be done: that stands high, where no line of the game covers it
	var quest: Node3D
	var id := ""

	func knows(clue: String) -> bool:
		return clue in quest.snap.get("mine", {}).get("clues", [])

	func measure() -> Array:  # as on the edge of the stone: an edge and its groups. Never as a number: counting them is left to the reader
		return [["W", [8, 4, 7]], ["N", [0, 3, 2]]] if id == "survey" and knows("coord_147w_032n") else []

	func line(points: Array, wide := 5.0) -> void:
		draw_polyline(PackedVector2Array(points.map(func(p: Vector2) -> Vector2: return MIDDLE + p)), INK, wide, true)

	func ring(at: Vector2, r: float, wide := 5.0) -> void:
		draw_arc(MIDDLE + at, r, 0.0, TAU, 40, INK, wide, true)

	func bow(at: Vector2, r: float) -> void:
		draw_arc(MIDDLE + at, r, PI, TAU, 28, INK, 5.0, true)

	func _draw() -> void:
		draw_rect(Rect2(28, 28, SHEET.x * 0.5 - 56, SHEET.y - 56), Color(INK, 0.35), false, 2.0)
		draw_rect(Rect2(SHEET.x * 0.5 + 28, 28, SHEET.x * 0.5 - 56, SHEET.y - 56), Color(INK, 0.35), false, 2.0)
		for i in 9:  # the fold is darker
			draw_rect(Rect2(SHEET.x * 0.5 - 27 + i * 3, 0, 54 - i * 6, SHEET.y), Color(0.25, 0.14, 0.05, 0.035))
		line([Vector2(-240, -190), Vector2(240, -190)], 2.0)
		match id:
			"lectern":
				rose(Vector2(-110, 0), 92.0)
				heel(Vector2(110, 30), 1.6)
				line([Vector2(180, -90), Vector2(180, 100)], 4.0)
				for i in 6:
					line([Vector2(180, -90 + i * 38), Vector2(200, -90 + i * 38)], 4.0)
			"survey":
				var edges := measure()
				for i in edges.size():
					cuts(edges[i][0], edges[i][1], -100.0 + i * 130.0)
				if edges.is_empty():
					rose(Vector2(0, 0), 120.0)
			"homes":
				var all: Dictionary = quest.snap.get("fragments", {})
				var names := ["left", "center", "right"]
				for i in 3:
					var x := -165.0 + i * 165.0
					line(
						[
							Vector2(x - 58, 80),
							Vector2(x - 58, -30),
							Vector2(x, -86),
							Vector2(x + 58, -30),
							Vector2(x + 58, 80),
							Vector2(x - 58, 80)
						]
					)
					if all.get(names[i], "hidden") != "hidden":
						draw_rect(Rect2(MIDDLE + Vector2(x - 20, 0), Vector2(40, 54)), RED)
			"table":
				var all: Dictionary = quest.snap.get("fragments", {})
				var upper := [Vector2(-106, -16), Vector2(-14, -60), Vector2(35, -31), Vector2(106, -69)]
				var lower := [Vector2(-106, 59), Vector2(-55, 25), Vector2(16, 65), Vector2(106, 29)]
				var parts := {
					"left": [Vector2(106, -130), Vector2(-106, -130)] + upper,
					"center": upper + [lower[3], lower[2], lower[1], lower[0]],
					"right": lower + [Vector2(106, 130), Vector2(-106, 130)]
				}
				for f: String in parts:
					if all.get(f, "hidden") == "placed":
						draw_colored_polygon(
							PackedVector2Array(parts[f].map(func(p: Vector2) -> Vector2: return MIDDLE + p)), Color(RED, 0.4)
						)
				line([Vector2(-106, -130), Vector2(106, -130), Vector2(106, 130), Vector2(-106, 130), Vector2(-106, -130)])
				if all.values().any(func(f: String) -> bool: return f != "hidden"):
					line(upper, 3.0)
					line(lower, 3.0)
			"footsteps":
				for i in 7:
					heel(Vector2(-200 + i * 64, 90 - i * 26 + (34 if i % 2 else 0)), 0.75, 1.05)
			"water":
				for i in 4:
					line(range(25).map(func(k: int) -> Vector2: return Vector2(-220 + k * 18, 40 + i * 30 + 8.0 * sin(k * 0.8 + i))), 3.0)
				if knows("order_moon_star_sun"):
					signs(-60.0)
			"cleft":
				line([Vector2(-230, 120), Vector2(-120, -110), Vector2(-40, -70), Vector2(-14, 120)])
				line([Vector2(14, 120), Vector2(34, -84), Vector2(130, -120), Vector2(230, 120)])
				if quest.snap.get("canyon_seen", false):
					signs(150.0, 0.45)
			"light":
				line([Vector2(-180, 70), Vector2(180, 70)])
				line([Vector2(0, 70), Vector2(0, -110)], 8.0)
				line([Vector2(0, 70), Vector2(8, 108)], 8.0)  # its short shadow
				for s: float in [-1.0, 1.0]:
					line([Vector2(s * 40, 78), Vector2(s * 78, 122)])
				if knows("order_moon_star_sun"):
					signs(170.0, 0.45)
			"stone":
				bow(Vector2(0, -20), 130.0)
				line([Vector2(-130, -20), Vector2(-130, 140), Vector2(130, 140), Vector2(130, -20)])
				line([Vector2(0, -150), Vector2(0, 140)], 3.0)
			"below":
				for i in 6:
					line(
						[Vector2(-200 + i * 66, -100 + i * 42), Vector2(-134 + i * 66, -100 + i * 42), Vector2(-134 + i * 66, -58 + i * 42)]
					)

	func write(at: Vector2, what: String, large: int, how := HORIZONTAL_ALIGNMENT_LEFT, wide := -1.0) -> void:
		draw_string(quest.book.face, MIDDLE + at, what, how, wide, large, INK)

	func rose(at: Vector2, r: float) -> void:  # north is up
		draw_colored_polygon(Vision.star(MIDDLE + at, r, 4, 0.22), INK)
		ring(at, r * 0.55, 2.0)
		write(at + Vector2(-9, -r - 8), "N", 30)

	func heel(at: Vector2, large: float, lean := 0.0) -> void:  # the print of a bare foot
		for q: Array in [[Vector2(0, 26), 13.0], [Vector2(2, 8), 11.0], [Vector2(3, -12), 16.0]]:
			draw_circle(MIDDLE + at + q[0].rotated(lean) * large, q[1] * large, INK)
		for i in 5:
			draw_circle(MIDDLE + at + Vector2(-12 + i * 7, -36 + absf(i - 1.0) * 3.0).rotated(lean) * large, 4.0 * large, INK)

	func cuts(edge: String, digits: Array, y: float) -> void:  # in groups, an empty ring for none
		write(Vector2(-240, y + 58), edge, 46)
		var x := -160.0
		for d: int in digits:
			if d == 0:
				ring(Vector2(x + 14, y + 40), 14.0, 4.0)
				x += 30.0
			for i in d:
				line([Vector2(x + i * 15, y + 8), Vector2(x + i * 15 - 5, y + 74)])
			x += d * 15 + 34

	func signs(y: float, large := 1.0) -> void:
		draw_colored_polygon(Vision.moon(MIDDLE + Vector2(-140, y), 46.0 * large), RED)
		draw_colored_polygon(Vision.star(MIDDLE + Vector2(0, y), 50.0 * large, 5, 0.42), RED)
		draw_colored_polygon(Vision.star(MIDDLE + Vector2(140, y), 54.0 * large, 8, 0.52), RED)
