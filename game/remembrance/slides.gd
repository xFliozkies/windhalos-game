extends RefCounted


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
static func scramble(side: int, steps: int) -> Array:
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
		cells = options[rng.randi_range(0, options.size() - 1)]
		seen[str(cells)] = true
	return cells
