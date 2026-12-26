extends Control
## Gold leaf insignia drawn in UI space so the edges stay crisp when scaled.

var motif: String
var ink: Color

func _init(symbol: String, side: float, tint := Color("f5ce86")) -> void:
	motif = symbol
	ink = tint
	custom_minimum_size = Vector2.ONE * side
	mouse_filter = MOUSE_FILTER_IGNORE

func _line(points: PackedVector2Array, weight := 1.6) -> void:
	draw_polyline(points, ink, weight, true)

func _gem(x: float, y: float, r: float) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x, y - r), Vector2(x + r * 0.7, y), Vector2(x, y + r), Vector2(x - r * 0.7, y)]), ink)

func _draw() -> void:
	var k := minf(size.x, size.y) / 32.0
	draw_set_transform(size / 2, 0.0, Vector2.ONE * k)
	match motif:
		"crown":
			for side in [-1, 1]:
				draw_set_transform(size / 2, 0.0, Vector2(side, 1) * k)
				_line([Vector2(0, -8), Vector2(6, 0), Vector2(13, -5), Vector2(10, 6), Vector2(0, 6)], 1.25)
				_line([Vector2(0, 9), Vector2(10, 9)], 0.8)
				_gem(13, -8, 1.35)
				if k > 1.5:
					draw_arc(Vector2.ZERO, 15.5, -1.1, 0.46, 40, ink, 0.32, true)
					_line([Vector2(15, 2), Vector2(30, 2), Vector2(35, 0), Vector2(56, 0)], 0.45)
					_line([Vector2(18, -1), Vector2(30, -1)], 0.28)
					_gem(39, 0, 1.2)
			_gem(0, -12, 2.4)
			_gem(0, 0.8, 2.8)
		"attack":
			_line([Vector2(-6, 2), Vector2(6, -10), Vector2(12, -12), Vector2(10, -6), Vector2(-2, 6)])
			_line([Vector2(-10, -1), Vector2(1, 10)], 2.5)
			_line([Vector2(-4, 4), Vector2(-11, 11)], 2.5)
			_gem(-11, 11, 3)
		"skill":
			_line([Vector2(0, -14), Vector2(4, -4), Vector2(12, 0), Vector2(4, 4), Vector2(0, 14), Vector2(-4, 4), Vector2(-12, 0), Vector2(-4, -4), Vector2(0, -14)])
			_gem(0, 0, 4)
			_gem(10, -10, 3)
			_gem(-10, 10, 3)
		"item":
			_line([Vector2(-4, -11), Vector2(-4, -5), Vector2(-10, 2), Vector2(-8, 10), Vector2(8, 10), Vector2(10, 2), Vector2(4, -5), Vector2(4, -11)])
			_line([Vector2(-7, -11), Vector2(7, -11)], 3)
			_line([Vector2(-9, 2), Vector2(9, 2)])
		"wait":
			_line([Vector2(0, -12), Vector2(10, -8), Vector2(8, 5), Vector2(0, 12), Vector2(-8, 5), Vector2(-10, -8), Vector2(0, -12)])
			_gem(0, -1, 6)
		"back":
			_line([Vector2(-4, -12), Vector2(-12, -4), Vector2(-4, 4)], 2.2)
			_line([Vector2(-11, -4), Vector2(6, -4), Vector2(11, 1), Vector2(11, 6), Vector2(6, 11), Vector2(-4, 11)], 2.2)
