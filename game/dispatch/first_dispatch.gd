extends Control

const Route := preload("res://dispatch/first_route.gd")
const Parking := preload("res://dispatch/parking.gd")
const TERMINAL := preload("res://art/terminal.webp")
const PASSENGERS := [
	preload("res://art/passenger_1.svg"), preload("res://art/passenger_2.svg"),
	preload("res://art/passenger_3.svg"), preload("res://art/passenger_4.svg"),
	preload("res://art/passenger_green.svg"), preload("res://art/passenger_plum.svg")
]
const INK := Color("#172e32")
const CREAM := Color("#fff4d9")
const PAPER := Color("#f3efdf")
const SAGE := Color("#dfe4d7")
const FOREST := Color("#49675c")
const GOLD := Color("#e0b56d")
const ASPHALT := Color("#26393c")

enum Motion { IDLE, ARRIVE, BOARD, DEPART }

@onready var parking: Parking = $Parking
@onready var result: Panel = $Result
@onready var replay: Button = $Result/Replay
var level := 0
var route := Route.new()
var bold := FontVariation.new()
var motion := Motion.IDLE
var animated_bus := Route.EMPTY
var phase := 0.0
var status := "В автобусе 2 кресла"


func _ready() -> void:
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.65
	_style_result()
	parking.bus_tapped.connect(_dispatch)
	get_parent_control().resized.connect(_fit_page)
	resized.connect(_layout)
	replay.pressed.connect(_restart)
	$Undo.pressed.connect(_undo)
	$Result/Action.pressed.connect(_result_action)
	_fit_page()
	_restart()
	_request_portrait()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		_request_portrait()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		parking.cancel_press()


func _request_portrait() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_ORIENTATION):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)


func _fit_page() -> void:
	var width := minf(960.0, get_parent_control().size.x)
	offset_left = -width * 0.5
	offset_right = width * 0.5
	_layout()


func _layout() -> void:
	var side := minf(size.x - 84, size.y - 655)
	parking.size = Vector2.ONE * side
	parking.position = Vector2((size.x - side) * 0.5, 620 + (size.y - 645 - side) * 0.5)
	result.size = Vector2(minf(size.x - 120, 570), 349)
	result.position = parking.position + (parking.size - result.size) * 0.5
	queue_redraw()


func _style_result() -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = PAPER
	panel.set_corner_radius_all(18)
	panel.border_width_top = 6
	panel.border_color = GOLD
	result.add_theme_stylebox_override("panel", panel)
	for label: Label in [$Result/Title, $Result/Report]:
		label.add_theme_color_override("font_color", INK)
	$Result/Title.add_theme_font_override("font", bold)
	for state: String in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = FOREST if state == "hover" else INK
		style.set_corner_radius_all(10)
		for button: Button in [replay, $Undo, $Result/Action]:
			button.add_theme_stylebox_override(state, style)
	$Undo.add_theme_font_size_override("font_size", 23)
	$Result/Action.add_theme_font_size_override("font_size", 28)
	replay.add_theme_font_size_override("font_size", 28)
	replay.add_theme_color_override("font_color", CREAM)


func _restart() -> void:
	route = Route.new(level)
	parking.route = route
	parking.locked = false
	parking.cancel_press()
	motion = Motion.IDLE
	animated_bus = Route.EMPTY
	result.hide()
	$Undo.hide()
	status = "В автобусе 2 кресла"
	parking.queue_redraw()
	queue_redraw()


func _undo() -> void:
	if route.history.is_empty() or (parking.locked and not result.visible):
		return
	route.undo()
	result.hide()
	parking.locked = false
	parking.cancel_press()
	$Undo.visible = not route.history.is_empty()
	$Undo.disabled = false
	status = "Ход отменён"
	parking.queue_redraw()
	queue_redraw()


func _result_action() -> void:
	if route.stranded():
		_undo()
	else:
		level = 1 - level
		_restart()


func _dispatch(bus: int) -> void:
	if parking.locked or not route.parking.has(bus):
		return
	parking.locked = true
	$Undo.disabled = true
	var gap := route.clearance(bus)
	status = "Выезд перекрыт" if gap != Route.EMPTY else "Автобус выезжает"
	queue_redraw()
	await parking.slide(bus, gap)
	if gap != Route.EMPTY:
		parking.locked = false
		$Undo.disabled = false
		return
	route.dock(bus)
	await _animate(Motion.ARRIVE, bus, 0.25)
	var boarding_bus := route.next_boarding_bus()
	while boarding_bus != Route.EMPTY:
		status = "Идёт посадка"
		await _animate(Motion.BOARD, boarding_bus, 0.34)
		route.board(boarding_bus)
		if route.seats[boarding_bus] == Route.CAPACITY:
			status = "Автобус отправляется"
			await _animate(Motion.DEPART, boarding_bus, 0.42)
			route.depart(boarding_bus)
		boarding_bus = route.next_boarding_bus()
	$Undo.visible = true
	$Undo.disabled = false
	if route.complete() or route.stranded():
		if route.complete():
			status = "Парковка свободна"
			$Result/Title.text = "Рейс завершён"
			$Result/Report.text = "Пассажиров: %d · Ходов: %d" % [route.tickets.size(), route.moves]
			$Result/Action.text = "Следующий рейс" if level == 0 else "К первому рейсу"
		else:
			status = "Перрон заполнен"
			$Result/Title.text = "Мест больше нет"
			var colors := ["красный", "синий", "зелёный", "сиреневый"]
			$Result/Report.text = "Очередь ждёт %s автобус." % colors[route.tickets[route.queue.front()]]
			$Result/Action.text = "Отменить ход"
			$Undo.hide()
		result.show()
		$Result/Action.grab_focus()
	else:
		status = "Пассажиры ждут"
		parking.locked = false
	queue_redraw()


func _animate(action: Motion, bus: int, seconds: float) -> void:
	motion = action
	animated_bus = bus
	_update_phase(0.0)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(_update_phase, 0.0, 1.0, seconds)
	await tween.finished
	motion = Motion.IDLE
	animated_bus = Route.EMPTY
	queue_redraw()


func _update_phase(value: float) -> void:
	phase = value
	queue_redraw()


func _text(at: Vector2, words: String, height: int, color: Color, heavy := false, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font: Font = bold if heavy else ThemeDB.fallback_font
	draw_string(font, at, words, align, width, height, color)


func _draw() -> void:
	if not is_node_ready():
		return
	var w := size.x
	draw_rect(Rect2(Vector2.ZERO, size), ASPHALT)
	draw_rect(Rect2(0, 0, w, 52), INK)
	_text(Vector2(33, 35), "АВТОВОКЗАЛ   /   ПРИРЕЧНЫЙ", 23, CREAM, true)
	_text(Vector2(w - 181, 35), "Ходы   %02d" % route.moves, 23, GOLD, true, 146, HORIZONTAL_ALIGNMENT_RIGHT)
	var banner := Rect2(0, 52, w, 175)
	var crop_height := TERMINAL.get_width() * banner.size.y / w
	draw_texture_rect_region(TERMINAL, banner, Rect2(0, (TERMINAL.get_height() - crop_height) * 0.39, TERMINAL.get_width(), crop_height))
	_text(Vector2(30, 124), "Первый" if level == 0 else "Час", 65, INK, true)
	_text(Vector2(30, 191), "рейс" if level == 0 else "пик", 74, INK, true)
	draw_rect(Rect2(0, 227, w, 5), GOLD)
	draw_rect(Rect2(0, 232, w, 191), PAPER)
	_text(Vector2(34, 274), "Очередь", 34, INK, true)
	var n := route.queue.size()
	var totals := ["Пусто", "1 пассажир", "2 пассажира", "3 пассажира", "4 пассажира", "5 пассажиров", "6 пассажиров", "7 пассажиров", "8 пассажиров"]
	_text(Vector2(w - 202, 272), totals[n], 22, FOREST, false, 167, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(35, 285), Vector2(w - 35, 285), Color("#c9c7b5"), 2)
	_draw_queue()
	draw_rect(Rect2(0, 423, w, 141), SAGE)
	_text(Vector2(34, 465), "Перрон", 34, INK, true)
	_text(Vector2(w - 227, 462), "Свободно %d / 3" % route.bays.count(Route.EMPTY), 22, FOREST, false, 192, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in range(route.bays.size()):
		_draw_bay(i)
	draw_rect(Rect2(0, 562, w, 5), GOLD.darkened(0.15))
	_text(Vector2(34, 608), "Парковка", 34, CREAM, true)
	_text(Vector2(w - 338, 606), status, 21, GOLD if status == "Выезд перекрыт" else SAGE, false, 303, HORIZONTAL_ALIGNMENT_RIGHT)
	if motion == Motion.BOARD:
		var target := _bay_rect(route.bays.find(animated_bus)).get_center()
		var current := _queue_center(0).lerp(target, phase)
		current.y -= 35.0 * sin(phase * PI)
		var dimensions := Vector2(88, 98) * lerpf(1.0, 0.34, phase)
		draw_texture_rect(_passenger(route.queue.front()), Rect2(current - dimensions * 0.5, dimensions), false)


func _queue_center(index: float) -> Vector2:
	return Vector2(34 + (index + 0.5) * (size.x - 68) / route.tickets.size(), 341)


func _passenger(ticket: int) -> Texture2D:
	var bus := route.tickets[ticket]
	if bus < 2:
		return PASSENGERS[bus * 2 + ticket % 2]
	return PASSENGERS[bus + 2]


func _draw_queue() -> void:
	for i in range(route.queue.size()):
		if motion == Motion.BOARD and i == 0:
			continue
		var offset := phase if motion == Motion.BOARD else 0.0
		var center := _queue_center(i - offset)
		var dimensions := Vector2(88, 98) * minf(1.0, (size.x - 68) / route.tickets.size() / 90.0)
		draw_texture_rect(_passenger(route.queue[i]), Rect2(center - dimensions * 0.5, dimensions), false)
	if not route.queue.is_empty():
		_text(Vector2(_queue_center(0).x - 55, 413), "Первый", 20, INK, true, 110, HORIZONTAL_ALIGNMENT_CENTER)


func _bay_rect(index: int) -> Rect2:
	var span := (size.x - 92) / 3.0
	return Rect2(34 + index * (span + 12), 477, span, 70)


func _draw_bay(index: int) -> void:
	var slot := _bay_rect(index)
	draw_rect(slot, Color("#d1dbcc"))
	draw_rect(slot.grow(-2), Color("#849987"), false, 2)
	var bus := route.bays[index]
	var number := "%02d" % (index + 1)
	if bus == Route.EMPTY:
		_text(Vector2(slot.position.x, 522), number, 28, FOREST, true, slot.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var texture_size := Vector2(110, 48)
	var center := slot.get_center() - Vector2(24, 0)
	var tint := Color.WHITE
	if bus == animated_bus and motion == Motion.ARRIVE:
		center.y += 14 * (1.0 - phase)
		tint.a = phase
	elif bus == animated_bus and motion == Motion.DEPART:
		center.x += 40 * phase
		tint.a = 1.0 - phase
	draw_texture_rect(Parking.VEHICLES[bus], Rect2(center - texture_size * 0.5, texture_size), false, tint)
	_text(Vector2(slot.end.x - 52, 518), "%d/2" % route.seats[bus], 20, INK, true)
