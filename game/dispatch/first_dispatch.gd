extends Control

const Search := preload("res://dispatch/route_search.gd")
const COLOR_NAMES := ["красный", "синий", "зелёный", "сиреневый"]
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
var progress := CampaignProgress.new()
var level := 0
var search: Search
var route: Route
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
	$Hint.pressed.connect(_request_hint)
	$Result/Action.pressed.connect(_result_action)
	$Routes.get_popup().id_pressed.connect(_select_level)
	$Routes.add_theme_font_override("font", bold)
	$Routes.add_theme_color_override("font_color", CREAM)
	$Routes.icon = $Routes.get_theme_icon("arrow", "OptionButton")
	$Routes.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var menu: PopupMenu = $Routes.get_popup()
	var panel := StyleBoxFlat.new()
	panel.bg_color = INK
	panel.set_corner_radius_all(8)
	panel.content_margin_left = 12
	panel.content_margin_right = 12
	menu.add_theme_stylebox_override("panel", panel)
	menu.add_theme_color_override("font_color", CREAM)
	menu.add_theme_color_override("font_disabled_color", Color("#a5b4af"))
	menu.add_theme_font_size_override("font_size", 25)
	menu.add_theme_constant_override("v_separation", 35)
	for path: String in DispatchLevel.CAMPAIGN:
		var definition := DispatchLevel.read_file(path)
		menu.add_radio_check_item("%02d   %s" % [menu.item_count + 1, definition.title])
	progress.load_saved()
	level = DispatchLevel.CAMPAIGN.find("res://levels/" + progress.active)
	_fit_page()
	_open_level()
	_request_portrait()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		_request_portrait()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST] and is_node_ready():
		parking.cancel_press()
		progress.flush()
		queue_redraw()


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
	var board_center := Vector2(size.x * 0.5, 620 + (size.y - 645) * 0.5)
	var grid := Vector2(route.layout.grid) if route else Vector2.ONE
	parking.size = grid * (side / maxf(grid.x, grid.y))
	parking.position = board_center - parking.size * 0.5
	result.size = Vector2(minf(size.x - 120, 570), 349)
	result.position = board_center - result.size * 0.5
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
		for button: Button in [replay, $Undo, $Hint, $Result/Action]:
			button.add_theme_stylebox_override(state, style)
	$Hint.add_theme_font_size_override("font_size", 23)
	$Undo.add_theme_font_size_override("font_size", 23)
	$Result/Action.add_theme_font_size_override("font_size", 28)
	replay.add_theme_font_size_override("font_size", 28)
	replay.add_theme_color_override("font_color", CREAM)


func _select_level(index: int) -> void:
	if index == level or $Routes.disabled or index < 0 or index >= DispatchLevel.CAMPAIGN.size():
		return
	var id: String = DispatchLevel.CAMPAIGN[index].get_file()
	if not progress.runs.has(id):
		return
	level = index
	progress.active = id
	progress.changed()
	_open_level()


func _update_menu() -> void:
	$Routes.text = "ПРИРЕЧНЫЙ   /   РЕЙС %02d ИЗ %02d" % [level + 1, DispatchLevel.CAMPAIGN.size()]
	var menu: PopupMenu = $Routes.get_popup()
	for i in range(menu.item_count):
		menu.set_item_checked(i, i == level)
		menu.set_item_disabled(i, not progress.runs.has(DispatchLevel.CAMPAIGN[i].get_file()))


func _restart() -> void:
	progress.runs[progress.active] = []
	progress.changed()
	_open_level()


func _open_level() -> void:
	_clear_hint()
	var definition := DispatchLevel.read_file(DispatchLevel.CAMPAIGN[level])
	route = Route.new(definition) if definition.error.is_empty() else null
	$Hint.visible = route != null
	$Hint.disabled = false
	if route and not route.replay(progress.runs[progress.active]):
		route = null
		definition.error = "Не удалось восстановить рейс."
	_update_menu()
	$Routes.disabled = false
	parking.route = route
	parking.locked = route == null
	parking.cancel_press()
	motion = Motion.IDLE
	animated_bus = Route.EMPTY
	$Undo.hide()
	$Result/Action.visible = route != null or level != 0
	if not route:
		push_error(definition.error)
		$Result/Title.text = "Ошибка уровня"
		$Result/Report.text = definition.error
		$Result/Action.text = "К первому рейсу"
		result.show()
	else:
		result.hide()
		_show_settled()
		if route.moves == 0:
			status = "В автобусе 2 кресла" if definition.capacities.count(2) == definition.capacities.size() else "Число на крыше — места"
	_layout()
	parking.queue_redraw()
	queue_redraw()


func _undo() -> void:
	if route.history.is_empty() or (parking.locked and not result.visible):
		return
	_clear_hint()
	$Hint.show()
	$Hint.disabled = false
	route.undo()
	progress.runs[progress.active].pop_back()
	progress.changed()
	result.hide()
	parking.locked = false
	parking.cancel_press()
	$Undo.visible = not route.history.is_empty()
	$Undo.disabled = false
	status = "Ход отменён"
	parking.queue_redraw()
	queue_redraw()


func _clear_hint() -> void:
	search = null
	set_process(false)
	parking.hinted_bus = Route.EMPTY
	parking.queue_redraw()


func _request_hint() -> void:
	if not route or parking.locked or result.visible:
		return
	_clear_hint()
	search = Search.new(route)
	status = "Ищем ход…"
	set_process(true)
	queue_redraw()


func _process(_delta: float) -> void:
	if not search:
		return
	var deadline := Time.get_ticks_usec() + 1500
	while not search.finished and Time.get_ticks_usec() < deadline:
		search.step()
	if not search.finished:
		return
	if search.solution.is_empty():
		status = "Пути нет · отмените ход" if not route.history.is_empty() else "Нет пути к победе"
	else:
		var bus := search.solution[0]
		parking.hinted_bus = bus
		status = "Выпустите %s" % COLOR_NAMES[route.layout.colors[bus]]
	search = null
	set_process(false)
	parking.queue_redraw()
	queue_redraw()


func _result_action() -> void:
	if not route:
		_select_level(0)
	elif route.stranded():
		_undo()
	else:
		var next := (level + 1) % DispatchLevel.CAMPAIGN.size()
		if next == 0:
			# Completing the city starts a new first run, retaining all unlocks.
			progress.runs[DispatchLevel.CAMPAIGN[0].get_file()] = []
		_select_level(next)


func _dispatch(bus: int) -> void:
	if parking.locked or not route.parking.has(bus):
		return
	_clear_hint()
	$Hint.disabled = true
	parking.locked = true
	$Undo.disabled = true
	$Routes.disabled = true
	var gap := route.clearance(bus)
	if gap == Route.EMPTY:
		# Commit at acceptance, before yielding to the exit or boarding animation.
		progress.runs[progress.active].append(bus)
		progress.changed()
	status = "Выезд перекрыт" if gap != Route.EMPTY else "Автобус выезжает"
	queue_redraw()
	await parking.slide(bus, gap)
	if gap != Route.EMPTY:
		$Routes.disabled = false
		parking.locked = false
		$Undo.disabled = false
		$Hint.disabled = false
		return
	route.dock(bus)
	await _animate(Motion.ARRIVE, bus, 0.25)
	var boarding_bus := route.next_boarding_bus()
	while boarding_bus != Route.EMPTY:
		status = "Идёт посадка"
		await _animate(Motion.BOARD, boarding_bus, 0.34)
		route.board(boarding_bus)
		if route.seats[boarding_bus] == route.layout.capacities[boarding_bus]:
			status = "Автобус отправляется"
			await _animate(Motion.DEPART, boarding_bus, 0.42)
			route.depart(boarding_bus)
		boarding_bus = route.next_boarding_bus()
	_show_settled()


func _show_settled() -> void:
	$Routes.disabled = false
	$Undo.visible = not route.history.is_empty()
	$Undo.disabled = false
	$Hint.disabled = false
	parking.locked = route.complete() or route.stranded()
	if parking.locked:
		$Hint.hide()
		if route.complete():
			if level + 1 < DispatchLevel.CAMPAIGN.size():
				var next_id: String = DispatchLevel.CAMPAIGN[level + 1].get_file()
				if not progress.runs.has(next_id):
					progress.runs[next_id] = []
					progress.changed()
					_update_menu()
			status = "Парковка свободна"
			$Result/Title.text = "Приречный пройден" if level == DispatchLevel.CAMPAIGN.size() - 1 else "Рейс завершён"
			$Result/Report.text = "Пассажиров: %d · Ходов: %d" % [route.layout.tickets.size(), route.moves]
			$Result/Action.text = "Следующий рейс" if level + 1 < DispatchLevel.CAMPAIGN.size() else "К первому рейсу"
		else:
			status = "Перрон заполнен"
			$Result/Title.text = "Мест больше нет"
			$Result/Report.text = "Очередь ждёт %s автобус." % COLOR_NAMES[route.layout.tickets[route.queue.front()]]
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
	if not is_node_ready() or not route:
		return
	var w := size.x
	draw_rect(Rect2(Vector2.ZERO, size), ASPHALT)
	draw_rect(Rect2(0, 0, w, 52), INK)
	_text(Vector2(w - 181, 35), "Сбой записи" if progress.dirty else "Ходы   %02d" % route.moves, 23, GOLD, true, 146, HORIZONTAL_ALIGNMENT_RIGHT)
	var banner := Rect2(0, 52, w, 175)
	var crop_height := TERMINAL.get_width() * banner.size.y / w
	draw_texture_rect_region(TERMINAL, banner, Rect2(0, (TERMINAL.get_height() - crop_height) * 0.39, TERMINAL.get_width(), crop_height))
	var lines := route.layout.title.split(" ", false, 1)
	_text(Vector2(30, 124), lines[0], 65, INK, true)
	if lines.size() > 1:
		_text(Vector2(30, 191), lines[1], 74, INK, true)
	draw_rect(Rect2(0, 227, w, 5), GOLD)
	draw_rect(Rect2(0, 232, w, 191), PAPER)
	_text(Vector2(34, 274), "Очередь", 34, INK, true)
	var n := route.queue.size()
	var total := "%d пассажиров" % n
	if n == 0:
		total = "Пусто"
	elif n % 100 < 11 or n % 100 > 14:
		if n % 10 == 1:
			total = "%d пассажир" % n
		elif n % 10 in [2, 3, 4]:
			total = "%d пассажира" % n
	_text(Vector2(w - 202, 272), total, 22, FOREST, false, 167, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(35, 285), Vector2(w - 35, 285), Color("#c9c7b5"), 2)
	_draw_queue()
	draw_rect(Rect2(0, 423, w, 141), SAGE)
	_text(Vector2(34, 465), "Перрон", 34, INK, true)
	_text(Vector2(w - 227, 462), "Свободно %d / %d" % [route.bays.count(Route.EMPTY), route.bays.size()], 22, FOREST, false, 192, HORIZONTAL_ALIGNMENT_RIGHT)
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
	return Vector2(34 + (index + 0.5) * (size.x - 68) / mini(8, route.layout.tickets.size()), 341)


func _passenger(ticket: int) -> Texture2D:
	var color := route.layout.tickets[ticket]
	if color < 2:
		return PASSENGERS[color * 2 + ticket % 2]
	return PASSENGERS[color + 2]


func _draw_queue() -> void:
	for i in range(mini(8, route.queue.size())):
		if motion == Motion.BOARD and i == 0:
			continue
		var offset := phase if motion == Motion.BOARD else 0.0
		var center := _queue_center(i - offset)
		var dimensions := Vector2(88, 98) * minf(1.0, (size.x - 68) / mini(8, route.layout.tickets.size()) / 90.0)
		draw_texture_rect(_passenger(route.queue[i]), Rect2(center - dimensions * 0.5, dimensions), false)
	if not route.queue.is_empty():
		_text(Vector2(_queue_center(0).x - 55, 413), "Первый", 20, INK, true, 110, HORIZONTAL_ALIGNMENT_CENTER)
	if route.queue.size() > 8:
		_draw_later_tickets()


func _draw_later_tickets() -> void:
	var remaining := route.queue.size() - 8
	var available := floori((size.x - 238) / 35.0)
	var shown := mini(remaining, available)
	var x := size.x - 34.0 - 35.0 * shown
	if remaining > shown:
		x -= 30
		_text(Vector2(size.x - 60, 412), "…", 20, FOREST)
	_text(Vector2(x - 73, 412), "Далее", 20, FOREST)
	for index in range(shown):
		var ticket := _passenger(route.queue[index + 8])
		var target := Rect2(x + 35 * index, 390, 32, 26)
		draw_texture_rect_region(ticket, target, Rect2(2, 47, 41, 33))


func _bay_rect(index: int) -> Rect2:
	var span := (size.x - 68 - 12 * (route.bays.size() - 1)) / route.bays.size()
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
	var compact := slot.size.x < 154
	var texture_size := Vector2(110, 48) * minf(1.0, (slot.size.x - 12) / 184.0) if compact else Vector2(110, 48)
	var center := slot.get_center() - (Vector2(0, 10) if compact else Vector2(24, 0))
	var tint := Color.WHITE
	if bus == animated_bus and motion == Motion.ARRIVE:
		center.y += 14 * (1.0 - phase)
		tint.a = phase
	elif bus == animated_bus and motion == Motion.DEPART:
		center.x += 40 * phase
		tint.a = 1.0 - phase
	draw_texture_rect(Parking.VEHICLES[route.layout.colors[bus]], Rect2(center - texture_size * 0.5, texture_size), false, tint)
	var load_text := "%d/%d" % [route.seats[bus], route.layout.capacities[bus]]
	if compact:
		_text(Vector2(slot.position.x, 539), load_text, 18, INK, true, slot.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_text(Vector2(slot.end.x - 54, 518), load_text, 20, INK, true)
