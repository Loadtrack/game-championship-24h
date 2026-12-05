extends Control

signal bus_tapped(bus: int)

const Route := preload("res://dispatch/first_route.gd")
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


func _draw() -> void:
	if route == null:
		return
	# The texture spans five cells on each axis.
	var source_size := GRID.get_size() * Vector2(route.layout.grid) / 5.0
	draw_texture_rect_region(GRID, Rect2(Vector2.ZERO, size), Rect2(Vector2.ZERO, source_size), Color.WHITE, false, false)
	var cell := size.x / route.layout.grid.x
	for bus in route.parking:
		var direction := Vector2(route.layout.direction[bus])
		var center := (Vector2(route.layout.rear[bus]) + Vector2(0.5, 0.5) + direction * 0.5) * cell
		if bus == moving_bus:
			center += direction * displacement * cell
		var dimensions := Vector2(240, 104) * (cell / 124.0)
		draw_set_transform(center, direction.angle())
		if bus == hinted_bus:
			var outline := Rect2(-dimensions * 0.5, dimensions).grow(cell * 0.015)
			draw_rect(outline, Color("#ffe196"), false, maxf(2.0, cell * 0.05), true)
		draw_texture_rect(VEHICLES[route.layout.colors[bus]], Rect2(-dimensions * 0.5, dimensions), false)
		draw_set_transform(Vector2.ZERO)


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
