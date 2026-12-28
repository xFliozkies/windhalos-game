extends RefCounted
# A large map of which the game asks for single points (what lies under a foot). It lies here in small squares, each packed: 6 MB instead of 33.
# The points are exactly those of the picture. The newest squares stay unpacked. Only for the main thread.
const WIDE := 64
const OPEN := 48  # squares that stay unpacked, 16 KB each
var wide := 0
var high := 0
var across := 0
var squares: Array[PackedByteArray] = []
var open_ := {}  # number of the square -> its points; the oldest comes first


static func of(i: Image) -> RefCounted:  # any thread may do this
	var m := new()
	var all := i.duplicate() as Image
	all.clear_mipmaps()
	all.convert(Image.FORMAT_RGBA8)
	m.wide = all.get_width()
	m.high = all.get_height()
	m.across = ceili(m.wide / float(WIDE))
	for y in ceili(m.high / float(WIDE)):
		for x in m.across:
			var one := Image.create(WIDE, WIDE, false, Image.FORMAT_RGBA8)
			one.blit_rect(all, Rect2i(x * WIDE, y * WIDE, WIDE, WIDE), Vector2i.ZERO)
			m.squares.append(small(one.get_data()))
	return m


static func small(b: PackedByteArray) -> PackedByteArray:  # packed. The engine leaves the result as much room as it could have needed at worst; only a part of it is cut to size
	var c := b.compress(FileAccess.COMPRESSION_ZSTD)
	c.append(0)
	return c.slice(0, c.size() - 1)


static func read(path: String) -> RefCounted:
	return of(Image.load_from_file(ProjectSettings.globalize_path(path)))


func at(x: int, y: int) -> Color:
	var n := (y / WIDE) * across + x / WIDE
	var b: PackedByteArray
	if open_.has(n):
		b = open_[n]
	else:
		b = squares[n].decompress(WIDE * WIDE * 4, FileAccess.COMPRESSION_ZSTD)
		if open_.size() >= OPEN:
			open_.erase(open_.keys()[0])
		open_[n] = b
	var i := ((y % WIDE) * WIDE + x % WIDE) * 4
	return Color8(b[i], b[i + 1], b[i + 2], b[i + 3])
