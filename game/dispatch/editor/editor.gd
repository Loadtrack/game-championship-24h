extends Control

signal closed
signal trial_requested(snapshot: Dictionary)
const Draft := preload("res://dispatch/editor/draft.gd")
const Board := preload("res://dispatch/editor/board.gd")
const Symbols := preload("res://art/fonts/EditorSymbols.ttf")
const DIRECTIONS := ["up", "right", "down", "left"]
const ARROWS := ["↑ Вверх", "→ Вправо", "↓ Вниз", "← Влево"]
const GLYPHS := ["◆", "●", "▲", "■"]
const COLORS := [Color("#ff9a89"), Color("#90d8ff"), Color("#a8e7b3"), Color("#e7b7f5")]
const PAPER := Color("#f4eedb")
const SAGE := Color("#c0d7cd")
const GOLD := Color("#ffe098")
const INK := Color("#142b33")

var draft := Draft.new()
var board: Board
var workshop: VBoxContainer
var ticket_page: VBoxContainer
var parking_tab: Button
var queue_tab: Button
var width_pick: OptionButton
var height_pick: OptionButton
var bays_pick: OptionButton
var color_pick: OptionButton
var dir_pick: OptionButton
var cap_pick: OptionButton
var selected := -1
var ticket_selected := -1
var moving := false
var move_button: Button
var remove_bus: Button
var new_bus: Button
var guide: Label
var ticket_count: Label
var ticket_grid: GridContainer
var ticket_left: Button
var ticket_right: Button
var ticket_remove: Button
var add_toggle: Button
var status_label: Label
var save_button: Button
var trial_button: Button
var check_button: Button
var back_button: Button
var snapshot: Dictionary
var serial := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _theme()
	var backdrop := ColorRect.new()
	backdrop.color = INK
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var content := MarginContainer.new()
	add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack := _column(content)
	for edge in ["left", "right", "top", "bottom"]:
		content.add_theme_constant_override("margin_" + edge, 18)
	var heading := _row(stack)
	var title := _label(heading, "Редактор рейса", 44, PAPER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_button = _button(heading, "Назад", &"Back", func(): closed.emit(), false)
	back_button.custom_minimum_size.x = 144
	var tabs := _row(stack)
	parking_tab = _button(tabs, "Парковка", &"ParkingTab", _show_parking)
	queue_tab = _button(tabs, "Билеты", &"TicketsTab", _show_tickets)
	parking_tab.toggle_mode = true
	queue_tab.toggle_mode = true
	var work_area := VBoxContainer.new()
	work_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(work_area)
	workshop = _column(work_area)
	workshop.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var dimensions := _row(workshop)
	width_pick = _picker(dimensions, &"Width", _set_grid.bind(0))
	height_pick = _picker(dimensions, &"Height", _set_grid.bind(1))
	bays_pick = _picker(dimensions, &"Bays", _set_bays)
	for n in range(4, 8):
		width_pick.add_item("Ширина %d" % n)
		height_pick.add_item("Высота %d" % n)
	for n in range(3, 8):
		bays_pick.add_item("Перрон %d" % n)
	board = Board.new()
	board.name = &"DraftBoard"
	board.custom_minimum_size.y = 395
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.clip_contents = true
	workshop.add_child(board)
	board.resized.connect(board.queue_redraw)
	board.cell_tapped.connect(_cell)
	guide = _label(workshop, "", 26, SAGE)
	guide.custom_minimum_size.y = 38
	var tools := _row(workshop)
	color_pick = _picker(tools, &"Color", _bus_option.bind("color"))
	dir_pick = _picker(tools, &"Direction", _bus_option.bind("direction"))
	cap_pick = _picker(tools, &"Capacity", _bus_option.bind("capacity"))
	for i in range(4):
		color_pick.add_item(GLYPHS[i] + " " + Draft.COLOR_NAMES[i])
		dir_pick.add_item(ARROWS[i])
	for i in range(1, 4):
		cap_pick.add_item("Кресел: %d" % i)
	var actions := _row(workshop)
	new_bus = _button(actions, "Новый", &"NewBus", _deselect)
	move_button = _button(actions, "Перенести", &"MoveBus", _move)
	remove_bus = _button(actions, "Убрать", &"DeleteBus", _remove)

	ticket_page = _column(work_area)
	ticket_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ticket_count = _label(ticket_page, "", 32, PAPER)
	var how := _label(ticket_page, "Выберите билет для замены, сдвига или удаления. Без выбора цвет добавляет билет в конец.", 28, SAGE)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var palette := _row(ticket_page)
	for i in range(4):
		var tone := _button(palette, GLYPHS[i], StringName("TicketColor%d" % i), _ticket_color.bind(i))
		tone.tooltip_text = Draft.COLOR_NAMES[i]
		tone.add_theme_color_override("font_color", COLORS[i])
		tone.add_theme_font_size_override("font_size", 40)
	ticket_grid = GridContainer.new()
	ticket_grid.columns = 8
	ticket_grid.add_theme_constant_override("h_separation", 4)
	ticket_grid.add_theme_constant_override("v_separation", 6)
	ticket_page.add_child(ticket_grid)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ticket_page.add_child(spacer)
	var ticket_tools := _row(ticket_page)
	ticket_left = _button(ticket_tools, "←", &"TicketLeft", _shift_ticket.bind(-1))
	ticket_right = _button(ticket_tools, "→", &"TicketRight", _shift_ticket.bind(1))
	ticket_remove = _button(ticket_tools, "Убрать", &"DeleteTicket", _remove_ticket)
	add_toggle = _button(ticket_tools, "+ В конец", &"TicketAppend", _clear_ticket_selection)

	status_label = _label(stack, "", 28, PAPER)
	status_label.name = &"CheckStatus"
	status_label.custom_minimum_size.y = 80
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var footer := _row(stack)
	save_button = _button(footer, "Сохранить", &"SaveDraft", _save)
	check_button = _button(footer, "Проверить", &"CheckDraft", _check)
	trial_button = _button(stack, "Испытать рейс", &"Trial", _start_trial)
	trial_button.add_theme_color_override("font_color", GOLD)
	if FileAccess.file_exists(draft.path) and not draft.restore():
		draft.detail = "Не удалось открыть сохранённый черновик. Начните новый."
	set_process(false)
	_show_parking()
	_refresh_parking()
	_refresh_tickets()
	_refresh_status()
	back_button.grab_focus()


func _theme() -> Theme:
	var style := Theme.new()
	# Avoid platform-dependent system fallback for ticket shapes and arrows.
	var font := ThemeDB.fallback_font.duplicate() as Font
	var fallbacks: Array[Font] = [Symbols]
	font.fallbacks = fallbacks
	style.default_font = font
	style.default_font_size = 29
	for type in ["Button", "OptionButton", "PopupMenu"]:
		style.set_color("font_color", type, PAPER)
		style.set_color("font_hover_color", type, Color.WHITE)
		style.set_color("font_pressed_color", type, GOLD)
		style.set_color("font_disabled_color", type, Color("#84979b"))
		for variant in ["normal", "hover", "pressed", "disabled", "panel"]:
			var box := StyleBoxFlat.new()
			box.bg_color = {"normal": Color("#294750"), "hover": Color("#37606a"), "pressed": Color("#3d6464"), "disabled": Color("#20343d"), "panel": Color("#213e47")}[variant]
			box.set_corner_radius_all(10)
			box.content_margin_left = 10
			box.content_margin_right = 10
			box.content_margin_top = 5
			box.content_margin_bottom = 5
			style.set_stylebox(variant, type, box)
	style.set_constant("v_separation", "PopupMenu", 36)
	return style


func _column(parent: Node) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	return box


func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func _label(parent: Node, text: String, size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Node, caption: String, id: StringName, action: Callable, expand := true) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.custom_minimum_size.y = 86
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if expand else Control.SIZE_FILL
	parent.add_child(button)
	button.pressed.connect(action)
	return button


func _picker(parent: Node, id: StringName, action: Callable) -> OptionButton:
	var picker := OptionButton.new()
	picker.name = id
	picker.fit_to_longest_item = false
	picker.custom_minimum_size.y = 82
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.add_theme_font_size_override("font_size", 27)
	parent.add_child(picker)
	picker.item_selected.connect(action)
	return picker


func _show_parking() -> void:
	workshop.show()
	ticket_page.hide()
	parking_tab.set_pressed_no_signal(true)
	queue_tab.set_pressed_no_signal(false)


func _show_tickets() -> void:
	workshop.hide()
	ticket_page.show()
	parking_tab.set_pressed_no_signal(false)
	queue_tab.set_pressed_no_signal(true)
	_refresh_tickets()


func _set_grid(index: int, axis: int) -> void:
	var n := index + 4
	for bus in draft.data.buses:
		if int(bus.rear[axis]) >= n:
			_refresh_parking()
			_notice("Сначала перенесите автобус с удаляемой полосы.")
			return
	if int(draft.data.grid[axis]) != n:
		draft.data.grid[axis] = n
		_changed()


func _set_bays(index: int) -> void:
	if int(draft.data.bays) != index + 3:
		draft.data.bays = index + 3
		_changed()


func _rear(bus: Dictionary) -> Vector2i:
	return Vector2i(int(bus.rear[0]), int(bus.rear[1]))


func _cell(cell: Vector2i) -> void:
	if moving and selected >= 0:
		moving = false
		draft.data.buses[selected].rear = [cell.x, cell.y]
		_changed()
		return
	for pass_index in range(2):
		for i in range(draft.data.buses.size()):
			var bus: Dictionary = draft.data.buses[i]
			var point := _rear(bus)
			if pass_index == 1:
				point += DispatchLevel.DIRECTIONS[bus.direction]
			if cell == point:
				selected = i
				_refresh_parking()
				return
	if selected >= 0:
		# Explicit New prevents an accidental placement beside the selected bus.
		_notice("Коснитесь «Новый» или «Перенести», затем нужной клетки.")
		return
	if draft.data.buses.size() >= Draft.MAX_BUSES:
		_notice("В черновике помещается до %d автобусов." % Draft.MAX_BUSES)
		return
	draft.data.buses.append({"rear": [cell.x, cell.y], "color": DispatchLevel.COLORS[color_pick.selected], "direction": DIRECTIONS[dir_pick.selected], "capacity": cap_pick.selected + 1})
	selected = draft.data.buses.size() - 1
	_changed()


func _bus_option(index: int, field: String) -> void:
	if selected < 0:
		return
	var value: Variant = index + 1
	if field == "color":
		value = DispatchLevel.COLORS[index]
	elif field == "direction":
		value = DIRECTIONS[index]
	if draft.data.buses[selected][field] != value:
		draft.data.buses[selected][field] = value
		_changed()


func _deselect() -> void:
	selected = -1
	moving = false
	_refresh_parking()


func _move() -> void:
	moving = not moving and selected >= 0
	_refresh_parking()


func _remove() -> void:
	if selected < 0:
		return
	draft.data.buses.remove_at(selected)
	selected = -1
	moving = false
	_changed()


func _refresh_parking() -> void:
	var grid := Vector2i(int(draft.data.grid[0]), int(draft.data.grid[1]))
	width_pick.select(grid.x - 4)
	height_pick.select(grid.y - 4)
	bays_pick.select(int(draft.data.bays) - 3)
	if selected >= 0:
		var bus: Dictionary = draft.data.buses[selected]
		color_pick.select(DispatchLevel.COLORS.find(bus.color))
		dir_pick.select(DIRECTIONS.find(bus.direction))
		cap_pick.select(int(bus.capacity) - 1)
	var empty_hint := "Коснитесь клетки: здесь будет задняя часть."
	guide.text = "Укажите новую заднюю клетку." if moving else ("Автобус %d выбран · меняйте параметры" % (selected + 1) if selected >= 0 else empty_hint)
	move_button.disabled = selected < 0
	move_button.text = "Отмена" if moving else "Перенести"
	remove_bus.disabled = selected < 0
	board.grid = grid
	board.buses = draft.data.buses
	board.selected = selected
	board.placing = moving
	board.queue_redraw()


func _ticket_color(index: int) -> void:
	var color: String = DispatchLevel.COLORS[index]
	if ticket_selected >= 0:
		if draft.data.queue[ticket_selected] == color:
			return
		draft.data.queue[ticket_selected] = color
	elif draft.data.queue.size() < Draft.MAX_TICKETS:
		draft.data.queue.append(color)
	else:
		_notice("В очереди помещается до %d билетов." % Draft.MAX_TICKETS)
		return
	_changed()


func _select_ticket(index: int) -> void:
	ticket_selected = index if index != ticket_selected else -1
	_refresh_tickets()


func _clear_ticket_selection() -> void:
	_select_ticket(-1)


func _shift_ticket(step: int) -> void:
	var next := ticket_selected + step
	if ticket_selected < 0 or next < 0 or next >= draft.data.queue.size():
		return
	var ticket: String = draft.data.queue[ticket_selected]
	draft.data.queue[ticket_selected] = draft.data.queue[next]
	draft.data.queue[next] = ticket
	ticket_selected = next
	_changed()


func _remove_ticket() -> void:
	if ticket_selected < 0:
		return
	draft.data.queue.remove_at(ticket_selected)
	ticket_selected = -1
	_changed()


func _refresh_tickets() -> void:
	for child in ticket_grid.get_children():
		ticket_grid.remove_child(child)
		child.queue_free()
	var n: int = draft.data.queue.size()
	ticket_count.text = "Билетов: %d" % n if ticket_selected < 0 else "Билетов: %d · выбран №%d" % [n, ticket_selected + 1]
	for i in range(n):
		var color := DispatchLevel.COLORS.find(draft.data.queue[i])
		var button := _button(ticket_grid, "%s\n%d" % [GLYPHS[color], i + 1], StringName("Ticket%d" % i), _select_ticket.bind(i))
		button.custom_minimum_size.x = 76
		button.add_theme_font_size_override("font_size", 25)
		button.add_theme_color_override("font_color", COLORS[color])
		button.toggle_mode = true
		button.set_pressed_no_signal(i == ticket_selected)
	ticket_left.disabled = ticket_selected <= 0
	ticket_right.disabled = ticket_selected < 0 or ticket_selected + 1 >= n
	ticket_remove.disabled = ticket_selected < 0
	add_toggle.disabled = ticket_selected < 0


func _changed() -> void:
	draft.edit()
	set_process(false)
	_refresh_parking()
	if ticket_page.visible:
		_refresh_tickets()
	_refresh_status()


func _notice(message: String) -> void:
	status_label.text = message
	status_label.add_theme_color_override("font_color", PAPER)


func _refresh_status() -> void:
	status_label.text = draft.detail
	var color := PAPER
	match draft.state:
		Draft.State.INVALID, Draft.State.IMPOSSIBLE:
			color = Color("#ffb6a8")
		Draft.State.READY:
			color = Color("#b8f1bb")
	status_label.add_theme_color_override("font_color", color)
	trial_button.disabled = draft.state != Draft.State.READY
	check_button.disabled = draft.state == Draft.State.SEARCHING


func _check() -> void:
	serial = draft.revision
	snapshot = draft.data.duplicate(true)
	set_process(draft.begin())
	_refresh_status()


func _process(_delta: float) -> void:
	draft.advance()
	if draft.search and draft.search.finished:
		set_process(false)
		_finish_check.call_deferred(serial, snapshot, draft.search.solution.duplicate())


func _finish_check(result_serial: int, result_snapshot: Dictionary, plan: Array[int]) -> void:
	if draft.finish(result_serial, result_snapshot, plan):
		_refresh_status()


func _save() -> void:
	if draft.save():
		_notice("Черновик сохранён на устройстве.")
	else:
		_notice("Не удалось сохранить черновик.")


func _start_trial() -> void:
	var checked := draft.trial()
	if not checked.is_empty():
		trial_requested.emit(checked)
