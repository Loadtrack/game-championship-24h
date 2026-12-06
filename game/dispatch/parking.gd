extends Control

signal bus_tapped(bus: int)

const Route := preload("res://dispatch/first_route.gd")
const Sign := preload("res://dispatch/route_sign.gd")
var industrial := false
var winter := false

const GRID := preload("res://art/parking.svg")
const VEHICLES := [preload("res://art/bus_red.svg"), preload("res://art/bus_blue.svg"),
	preload("res://art/bus_green.svg"), preload("res://art/bus_plum.svg")]

var route: Route
var locked := false
var pressed_bus := Route.EMPTY
var pointer := -2
var hinted_bus := Route.EMPTY
var moving_bus := Route.EMPTY
var displacement := 0.0
var blocked_edge := PackedVector2Array()


func _draw() -> void:
	if route == null:
		return
	var cell := size.x / route.layout.grid.x
	if winter:
		_draw_snow(cell)
	else:
		# The texture spans five cells on each axis.
		var source_size := GRID.get_size() * Vector2(route.layout.grid) / 5.0
		draw_texture_rect_region(GRID, Rect2(Vector2.ZERO, size), Rect2(Vector2.ZERO, source_size), Color("#dfc0ba") if industrial else Color.WHITE, false, false)
	var show_capacity := route.layout.capacities.count(2) != route.layout.capacities.size()
	for bus in route.parking:
		var direction := Vector2(route.layout.direction[bus])
		var center := (Vector2(route.layout.rear[bus]) + Vector2(0.5, 0.5) + direction * 0.5) * cell
		if bus == moving_bus:
			center += direction * displacement * cell
		var dimensions := Vector2(240, 104) * (cell / 124.0)
		draw_set_transform(center, direction.angle())
		var body := Rect2(-dimensions * 0.5, dimensions)
		draw_texture_rect(VEHICLES[route.layout.colors[bus]], body, false)
		if bus == hinted_bus:
			var outline := body.grow(-cell * 0.025)
			draw_rect(outline, Color("#172e32"), false, cell * 0.10, true)
			draw_rect(outline, Color("#ffe196"), false, cell * 0.055, true)
		draw_set_transform(Vector2.ZERO)
		# The exit arrow rotates with the chassis. The ticket stays upright.
		Sign.paint(self, route.layout.colors[bus], center - direction * cell * 0.54, cell * 0.55)
		if show_capacity:
			_draw_capacity(center, direction, cell, route.layout.capacities[bus])
	if not blocked_edge.is_empty():
		var start := blocked_edge[0] * cell
		var end := blocked_edge[1] * cell
		draw_line(start, end, Color("#172e32"), cell * 0.15, true)
		draw_line(start, end, Color("#ee775f") if winter else Color("#ffd299"), cell * 0.075, true)


func _draw_snow(cell: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#c6dce7"))
	for y in range(route.layout.grid.y):
		for x in range(route.layout.grid.x):
			if (x + y) % 2 == 0:
				draw_rect(Rect2(Vector2(x, y) * cell, Vector2.ONE * cell), Color("#d8e9ee"))
	for x in range(route.layout.grid.x + 1):
		draw_line(Vector2(x * cell, 0), Vector2(x * cell, size.y), Color("#668696"), maxf(1.0, cell * 0.016))
	for y in range(route.layout.grid.y + 1):
		draw_line(Vector2(0, y * cell), Vector2(size.x, y * cell), Color("#668696"), maxf(1.0, cell * 0.016))
	for i in range(route.layout.grid.x):
		var x := (i + 0.35) * cell
		var y := cell * (0.08 + 0.03 * (i % 3))
		draw_line(Vector2(x - cell * 0.19, y), Vector2(x + cell * 0.20, y), Color("#f7fbfa"), cell * 0.045, true)
		draw_line(Vector2(x, size.y - y), Vector2(x + cell * 0.30, size.y - y), Color("#f7fbfa"), cell * 0.04, true)


func _draw_capacity(center: Vector2, direction: Vector2, cell: float, capacity: int) -> void:
	var font_size := maxi(12, roundi(cell * 0.32))
	var font := ThemeDB.fallback_font
	var label := str(capacity)
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + cell * 0.12
	var badge_size := Vector2(width, font.get_height(font_size))
	var anchor := center + direction * cell * 0.72
	var badge := Rect2(anchor - badge_size * 0.5, badge_size)
	draw_rect(badge, Color("#172e32"))
	draw_string(font, badge.position + Vector2(0, font.get_ascent(font_size)), label, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, Color("#fff4d9"))


func _gui_input(event: InputEvent) -> void:
	if locked or route == null or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		_handle_pointer(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_pointer(-1, event.position, event.pressed, event.canceled)


func _handle_pointer(id: int, point: Vector2, pressed: bool, canceled: bool) -> void:
	var cell := Vector2i((point / (size.x / route.layout.grid.x)).floor())
	var bus := route.bus_at(cell)
	if pressed and (pointer == -2 or pointer == id):
		pointer = id
		pressed_bus = bus
	elif not pressed and pointer == id:
		var trigger := not canceled and bus != Route.EMPTY and pressed_bus == bus
		cancel_press()
		if trigger:
			bus_tapped.emit(bus)
	accept_event()


func cancel_press() -> void:
	pressed_bus = Route.EMPTY
	pointer = -2


func slide(bus: int, gap: int) -> void:
	moving_bus = bus
	var motion := create_tween().set_trans(Tween.TRANS_QUAD)
	if gap == Route.EMPTY:
		# Distance from the rear of the bus to the exit, in cells.
		var tail: Vector2i = route.layout.rear[bus]
		var dir := route.layout.direction[bus]
		var distance: int
		if dir.x != 0:
			distance = route.layout.grid.x - tail.x if dir.x > 0 else tail.x + 1
		else:
			distance = route.layout.grid.y - tail.y if dir.y > 0 else tail.y + 1
		motion.tween_method(_place_bus, 0.0, float(distance), 0.38).set_ease(Tween.EASE_IN)
	else:
		var direction := Vector2(route.layout.direction[bus])
		var edge := Vector2(route.layout.rear[bus]) + Vector2(0.5, 0.5) + direction * (gap + 1.5)
		var half_width := direction.orthogonal() * 0.35
		blocked_edge = PackedVector2Array([edge - half_width, edge + half_width])
		var contact := gap + 0.17
		motion.tween_method(_place_bus, 0.0, contact, 0.17).set_ease(Tween.EASE_IN)
		motion.tween_method(_place_bus, contact, 0.0, 0.23).set_ease(Tween.EASE_OUT)
	await motion.finished
	moving_bus = Route.EMPTY
	displacement = 0.0
	queue_redraw()


func _place_bus(value: float) -> void:
	displacement = value
	queue_redraw()
