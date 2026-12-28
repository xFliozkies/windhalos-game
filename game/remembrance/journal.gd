extends CanvasLayer
# The journal, key J: where one is on the way, what one has found, heard and seen, who goes along, and a hint for whoever asks. Looks like the menu.
# The mouse chooses, or the arrows and Enter. J and Esc close it. The world goes on meanwhile, only the own feet stand still.
const Hud := preload("hud.gd")
const WIDE := 760.0
var quest: Node3D
var main: Node3D
var page := Control.new()
var roll := ScrollContainer.new()
var left := VBoxContainer.new()
var right := VBoxContainer.new()
var foot := HBoxContainer.new()
var asked := {}  # stage: how many hints one has asked for
var sure := false  # "leave this journey" was chosen, the question stands there


func _init(q: Node3D) -> void:
	quest = q
	main = q.main
	layer = 46
	visible = false


func _ready() -> void:
	main.menu.full(page)
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(page)
	var all: ColorRect = main.menu.full(ColorRect.new())
	all.color = Color(0.04, 0.06, 0.09, 0.45)
	all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(all)
	var dark: TextureRect = main.menu.shade(Color(0.07, 0.10, 0.13, 0.86), Color(0.07, 0.10, 0.13, 0.0), Vector2(1, 0))
	page.add_child(main.menu.full(dark))
	roll.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	roll.offset_left = 120
	roll.offset_right = 120 + WIDE + 20
	roll.offset_top = 110
	roll.offset_bottom = -170
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(roll)
	left.custom_minimum_size.x = WIDE
	left.add_theme_constant_override("separation", 8)
	roll.add_child(left)
	right.position = Vector2(1010, 200)
	right.add_theme_constant_override("separation", 8)
	page.add_child(right)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	foot.offset_left = 120
	foot.offset_top = -140
	foot.offset_bottom = -90
	foot.add_theme_constant_override("separation", 44)
	page.add_child(foot)


func text(t: String, size: int, c: Color = main.menu.INK, font: Font = main.menu.font) -> Label:
	var l: Label = main.menu.label(t, quest.hud.size_of(size), Vector2.ZERO, c, font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = WIDE if size != 23 else 560.0
	return l


func button(t: String, does: Callable, size := 26) -> Button:
	var b: Button = main.menu.choice(t, quest.hud.size_of(size))
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_color_override("font_focus_color", main.menu.GOLD)
	b.pressed.connect(does)
	return b


func gap(into: Control, high: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = high
	into.add_child(c)


const Slides := preload("res://remembrance/slides.gd")
var board: Control
var side := 0
var frame: CenterContainer
var last := "-"
var viewing := false
var history: Array[int] = []
var undoing := false
var previous: Array = []


func puzzle(n: int, reference := false) -> void:
	if visible:
		close()
	open()
	page.hide()
	side = n
	viewing = reference
	history.clear()
	previous.clear()
	undoing = false
	frame = main.menu.full(CenterContainer.new())
	add_child(frame)
	var panel := PanelContainer.new()
	frame.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	column.add_child(text(tr("PICTURE_NAME" if n == 3 else "COUNT_NAME"), 26, main.menu.GOLD))
	board = preload("res://remembrance/slider.gd").new()
	board.calm = quest.calm()
	column.add_child(board)
	if reference:
		board.setup(n, [], true)
	else:
		board.moved.connect(push_tile)
		var actions := HBoxContainer.new()
		actions.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_child(actions)
		actions.add_child(button(tr("UNDO_TILE"), undo_tile, 21))
		actions.add_child(button(tr("RESET_STONES"), push_tile.bind(-1), 21))
	column.add_child(button(tr("DO_CLOSE"), close, 21))
	refresh_board()
	if not reference and board:
		board.grab_focus()


func undo_tile() -> void:
	if history.is_empty():
		return
	undoing = true
	push_tile(history.back())


func push_tile(index: int) -> void:
	if index == -1:
		history.clear()
		previous.clear()
		undoing = false
	quest.do("slide", {"side": side, "before": last, "index": index, "reset": index == -1})
	if board:
		board.grab_focus()


func refresh_board() -> void:
	if viewing or not board:
		return
	var key := "picture" if side == 3 else "inscription"
	var encoded: String = quest.snap.get(key, "")
	if encoded == last:
		return
	last = encoded
	var cells := Slides.initial(side) if encoded == "" else Slides.unpack(encoded, side)
	if not previous.is_empty():
		var gap := previous.find(0)
		var test := previous.duplicate()
		if Slides.shift(test, side, cells.find(0)) and test == cells:
			if undoing and not history.is_empty() and history.back() == cells.find(0):
				history.pop_back()
			else:
				history.append(gap)
				if history.size() > 128:
					history.pop_front()
			quest.play("sand", null, false)
		else:
			history.clear()
	undoing = false
	previous = cells.duplicate()
	board.setup(side, cells, false)
	if cells == Slides.solved(side):
		var water := side == 3
		close()
		quest.play("right", null, false)
		if water:
			quest.do.call_deferred("inspect_oasis")


func open() -> void:
	visible = true
	sure = false
	main.menu.typing = true  # as if one wrote: nobody walks, throws or opens the menu
	if not main.menu.testing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	fresh()
	page.modulate.a = 0.0
	create_tween().tween_property(page, "modulate:a", 1.0, 0.16)


func close() -> void:
	if not visible:
		return
	if frame:
		frame.queue_free()
		frame = null
		board = null
		last = "-"
		page.show()
	visible = false
	main.menu.typing = false
	if not main.menu.testing and not main.menu.open and not main.walker.held:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func ask() -> void:  # one more hint, the gentlest first
	var stage: String = quest.snap.get("stage", "idle")
	asked[stage] = mini(asked.get(stage, 0) + 1, quest.State.quest.hints[stage].size())
	fresh()


func fresh() -> void:
	if frame:
		refresh_board()
		return
	if not visible:
		return
	for box: Control in [left, right, foot]:
		for c: Node in box.get_children():
			box.remove_child(c)
			c.queue_free()
	var menu: CanvasLayer = main.menu
	var soft := Color(menu.INK, 0.72)
	var stage: String = quest.snap.get("stage", "idle")
	var clues: Array = quest.snap.get("mine", {}).get("clues", [])
	var travels: bool = quest.snap.get("id", "") != ""
	left.add_child(text(tr("QUEST"), 21, soft, menu.thin))
	left.add_child(text(tr("JOURNAL"), 44))
	gap(left, 14)
	if travels:
		left.add_child(text(tr("STAGE_" + stage.to_upper()), 30, menu.GOLD))
		left.add_child(text(tr("GOAL_" + stage.to_upper()), 24, menu.INK, menu.thin))
	elif quest.snap.get("mine", {}).get("books", []).size() > 0:
		var found: int = quest.snap.mine.books.size()
		var count := 0
		for i in 4:
			count += (int(quest.snap.mine.get("levers", 0)) >> i) & 1
		left.add_child(text(tr("CHURCH_PROGRESS") % [found, count], 24, menu.GOLD))
		left.add_child(text(tr("CHURCH_STONE" if count == 4 else "GOAL_IDLE"), 24, soft, menu.thin))
	elif clues.is_empty():
		left.add_child(text(tr("JOURNAL_EMPTY"), 24, soft, menu.thin))
	if quest.snap.get("mine", {}).get("rewarded", false):
		left.add_child(text(tr("SHARD_FULL"), 24, menu.GOLD))
	var hints: Array = quest.State.quest.hints[stage]
	var shown: int = asked.get(stage, 0)
	for i in shown:
		left.add_child(text(tr(hints[i]), 24, Color(menu.GOLD, 0.9), menu.thin))
	if not clues.is_empty():
		gap(left, 18)
		left.add_child(text(tr("JOURNAL_FOUND"), 21, soft, menu.thin))
		for c: String in clues:
			var words := tr("CLUE_" + c.to_upper())
			left.add_child(text(words, 24))
			if not quest.companions().is_empty() and quest.State.shows(stage, c):
				left.add_child(button(tr("DO_SHOW_CLUE"), quest.do.bind("show_clue", {"clue": c}), 21))
	if not quest.kept.is_empty():
		right.add_child(text(tr("JOURNAL_KEPT"), 23, soft, menu.thin))
		for line: String in quest.kept:
			right.add_child(button(tr(line), quest.kept[line], 23))
		gap(right, 18)
	if stage == "trial":  # for whoever cannot see what the water shows. Off, until somebody wants it
		var on: bool = menu.wants("sign")
		right.add_child(button(tr("SIGN_ON" if on else "SIGN_OFF"), sign_.bind(not on), 23))
		gap(right, 18)
	var others: Array = quest.companions()
	if travels:
		right.add_child(text(tr("JOURNAL_WITH") if not others.is_empty() else tr("JOURNAL_ALONE"), 23, soft, menu.thin))
		for n: String in others:
			right.add_child(text(n, 23))
	if sure:
		foot.add_child(button(tr("LEAVE_YES"), leave))
		foot.add_child(button(tr("LEAVE_NO"), func() -> void: question(false)))
		gap(left, 18)
		left.add_child(text(tr("LEAVE_ASK"), 24, menu.GOLD))
	else:
		if shown < hints.size():
			foot.add_child(button(tr("DO_HINT"), ask))
		if quest.can_return():
			foot.add_child(button(tr("DO_RETURN"), back))
		if travels:
			foot.add_child(button(tr("DO_LEAVE_RUN"), func() -> void: question(true)))
		foot.add_child(button(tr("DO_CLOSE"), close))
	var first: Button = foot.get_child(1 if sure else 0)
	first.grab_focus()


func sign_(on: bool) -> void:
	main.menu.kept.sign = on
	main.menu.keep()
	fresh()


func question(on: bool) -> void:
	sure = on
	fresh()


func leave() -> void:
	sure = false
	quest.leave_run()
	close()


func back() -> void:
	close()
	var city: Node3D = quest.parts[quest.PARTS.find("kingdom")]
	if city.inside:  # by its light, to where one came from
		city.back()
	else:
		quest.outside()


func _process(_dt: float) -> void:
	if visible and (main.menu.open or main.walker.held):  # the world has ended, or somebody has come into another one
		close()


func _input(e: InputEvent) -> void:
	if not visible or not e is InputEventKey:
		return
	if e.pressed and not e.echo and e.physical_keycode in [KEY_ESCAPE, KEY_J]:
		if sure and e.physical_keycode == KEY_ESCAPE:
			question(false)
		else:
			close()
		get_viewport().set_input_as_handled()
	elif e.physical_keycode == KEY_V:  # the microphone works here too
		pass
	elif not e.physical_keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_TAB]:
		get_viewport().set_input_as_handled()
