extends RefCounted

const ATLAS := preload("res://art/route-signs.svg")
const NAMES := ["Ромб", "Круг", "Треугольник", "Квадрат"]


static func paint(canvas: CanvasItem, color: int, center: Vector2, side: float, tint := Color.WHITE) -> void:
	var size := Vector2.ONE * side
	var source := Rect2(64 * color, 0, 64, 64)
	canvas.draw_texture_rect_region(ATLAS, Rect2(center - size * 0.5, size), source, tint)
