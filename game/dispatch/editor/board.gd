extends Control

signal cell_tapped(cell: Vector2i)
const Parking := preload("res://dispatch/parking.gd")
const Sign := preload("res://dispatch/route_sign.gd")
var grid := Vector2i(4, 4)
var buses: Array = []
var selected := -1
var placing := false


func field() -> Rect2:
	var cell := minf((size.x - 20) / grid.x, (size.y - 20) / grid.y)
	var used := Vector2(grid) * cell
	return Rect2((size - used) * 0.5, used)


func _draw() -> void:
	var bounds := field()
	var cell := bounds.size.x / grid.x
	draw_rect(bounds.grow(4), Color("#66868b"))
	for y in range(grid.y):
		for x in range(grid.x):
			var rect := Rect2(bounds.position + Vector2(x, y) * cell, Vector2.ONE * cell)
			draw_rect(rect.grow(-0.75), Color("#d1e3df") if (x + y) % 2 == 0 else Color("#b8ceca"))
	var occupied := {}
	var bad := {}
	for i in range(buses.size()):
		var bus: Dictionary = buses[i]
		var rear := Vector2i(int(bus.rear[0]), int(bus.rear[1]))
		var step: Vector2i = DispatchLevel.DIRECTIONS[bus.direction]
		for p: Vector2i in [rear, rear + step]:
			if not Rect2i(Vector2i.ZERO, grid).has_point(p):
				bad[rear] = true
			elif occupied.has(p):
				bad[p] = true
			occupied[p] = true
		_paint_bus(bus, bounds, cell, i == selected)
	for p: Vector2i in bad:
		draw_rect(Rect2(bounds.position + Vector2(p) * cell, Vector2.ONE * cell).grow(-3), Color("#f66b69"), false, 6)
	if placing:
		draw_rect(bounds.grow(5), Color("#ffe098"), false, 5)


func _paint_bus(bus: Dictionary, bounds: Rect2, cell: float, chosen: bool) -> void:
	var rear := Vector2(bus.rear[0], bus.rear[1])
	var step := Vector2(DispatchLevel.DIRECTIONS[bus.direction])
	var color := DispatchLevel.COLORS.find(bus.color)
	var center := bounds.position + (rear + Vector2.ONE * 0.5 + step * 0.5) * cell
	var dim := Vector2(1.9, 0.78) * cell
	var body := Rect2(-dim * 0.5, dim)
	draw_set_transform(center, step.angle())
	draw_texture_rect(Parking.VEHICLES[color], body, false)
	if chosen:
		draw_rect(body, Color("#ffe098"), false, 5)
	draw_set_transform(Vector2.ZERO)
	Sign.paint(self, color, center - step * cell * 0.54, cell * 0.44)
	var label := str(int(bus.capacity))
	var point := center + step * cell * 0.54
	var font := ThemeDB.fallback_font
	var n := roundi(cell * 0.31)
	draw_rect(Rect2(point - Vector2.ONE * n * 0.46, Vector2.ONE * n * 0.92), Color("#172e32"))
	draw_string(font, point + Vector2(-font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x * 0.5, n * 0.31), label, HORIZONTAL_ALIGNMENT_LEFT, -1, n, Color.WHITE)


func _gui_input(event: InputEvent) -> void:
	# Use the single emulated mouse click from touch, as the editor's buttons do.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var bounds := field()
		if bounds.has_point(event.position):
			var local: Vector2 = (event.position - bounds.position) / (bounds.size.x / grid.x)
			cell_tapped.emit(Vector2i(local.floor()))
			accept_event()
