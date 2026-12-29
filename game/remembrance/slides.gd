extends RefCounted

const DIGITS := "0123456789abcdef"
static var starts := {3: scramble(3, 18), 4: scramble(4, 36)}  # it takes some milliseconds. Made when this file is loaded, and from then on only read, so that a thread may ask too


static func pack(cells: Array) -> String:
	var text := ""
	for cell: int in cells:
		text += DIGITS[cell]
	return text


static func unpack(text: String, side: int) -> Array:
	if text.length() != side * side:
		return []
	var cells := []
	for symbol in text:
		var index := DIGITS.find(symbol)
		if index < 0 or index >= side * side or index in cells:
			return []
		cells.append(index)
	return cells


static func initial(side: int) -> Array:
	return starts[side].duplicate()  # shift() changes what it is given


static func solved(side: int) -> Array:
	return range(1, side * side) + [0]


static func adjacent(side: int, a: int, b: int) -> bool:
	return abs(a - b) == side or (abs(a - b) == 1 and a / side == b / side)


static func shift(cells: Array, side: int, index: int) -> bool:
	var gap := cells.find(0)
	if gap < 0 or index < 0 or index >= cells.size() or not adjacent(side, gap, index):
		return false
	cells[gap] = cells[index]
	cells[index] = 0
	return true


# Each move can be undone. Avoid immediate reversals and cycles on the way out.
static func scramble(side: int, steps: int, undo := []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7351 + side
	var cells := solved(side)
	var seen := {str(cells): true}
	for i in steps:
		var options := []
		for index in cells.size():
			var candidate := cells.duplicate()
			if shift(candidate, side, index) and not seen.has(str(candidate)):
				options.append(candidate)
		if options.is_empty():
			break
		undo.push_front(cells.find(0))
		cells = options[rng.randi_range(0, options.size() - 1)]
		seen[str(cells)] = true
	return cells
