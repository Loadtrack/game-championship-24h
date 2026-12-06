extends SceneTree

var screen: Control
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)


func _touch(point: Vector2, down: bool, finger := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.index = finger
	event.pressed = down
	root.push_input(event, true)


func _cell_point(cell: Vector2i, within_cell: Vector2) -> Vector2:
	var board: Control = screen.get_node("Parking")
	var local: Vector2 = (Vector2(cell) + within_cell) * (board.size.x / screen.route.layout.grid.x)
	return board.get_global_transform_with_canvas() * local


func _tap(cell: Vector2i, within_cell := Vector2(0.5, 0.5)) -> void:
	var point := _cell_point(cell, within_cell)
	_touch(point, true)
	_touch(point, false)


func _run() -> void:
	var station: Node = load("res://dispatch/first_dispatch.tscn").instantiate()
	screen = station.get_node("Dispatch")
	var test_prefix := "user://test-campaign-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	screen.progress = CampaignProgress.new(test_prefix)
	root.add_child(station)
	await process_frame
	var state = screen.get("route")
	await _hint()
	_check(screen.parking.hinted_bus == 1 and state.moves == 0, "Подсказка на старте должна выделить синий без изменения игры")
	_click_button("Hint")
	_click_button("Sound")
	_check(not screen.progress.sound_enabled, "Переключение в тихий режим")
	_tap(Vector2i(1, 2))
	_tap(Vector2i(3, 1))
	await create_timer(0.7).timeout
	_check(state.moves == 0 and state.parking == [0, 1] and state.bays == [-1, -1, -1], "Отскок изменил парковку или число ходов")
	_check(screen.parking.hinted_bus == -1, "Просроченная подсказка после отскока")
	_check(screen.get("status") == "Выезд перекрыт", "Касание красного не запустило отскок")
	var barrier: PackedVector2Array = screen.parking.blocked_edge
	_check(barrier.size() == 2 and ((barrier[0] + barrier[1]) * 0.5).is_equal_approx(Vector2(3, 2.5)), "На границе с синим автобусом должна остаться стоп-линия")
	_click_button("Sound")
	_tap(Vector2i(3, 2))
	await create_timer(0.95).timeout
	_check(screen.parking.blocked_edge.is_empty(), "Стоп-линия должна исчезнуть после следующего выезда")
	_check(state.bays == [1, -1, -1] and state.queue == [0, 1, 2, 3] and state.moves == 1, "Синий должен ждать всю очередь")
	await _hint()
	_check(screen.parking.hinted_bus == 0, "После первого хода нужен красный")
	_click_button("Hint")
	_click_button("Undo")
	await process_frame
	_check(state.moves == 0 and screen.parking.hinted_bus == -1 and screen.search == null, "Отмена должна остановить поиск и убрать выделение")
	_tap(Vector2i(3, 2))
	await _settle()
	_tap(Vector2i(0, 2))
	_tap(Vector2i(0, 2))
	var history: Array[String] = []
	var deadline := Time.get_ticks_msec() + 7000
	while not screen.get_node("Result").visible and Time.get_ticks_msec() < deadline:
		var record := "%d,%d;%d" % [state.seats[0], state.seats[1], state.bays.count(-1)]
		if history.is_empty() or history.back() != record:
			history.append(record)
		await process_frame
	_check(history == ["0,0;2", "0,0;1", "1,0;1", "2,0;1", "2,0;2", "2,1;2", "2,2;2"], "Неверная последовательность посадки и отправлений: %s" % [history])
	_check(state.moves == 2 and state.complete() and screen.get_node("Result").visible, "Победа ожидается после двух ходов")
	_click_button("Result/Action")
	await process_frame
	await _check_rush_hour()
	for level in range(2, DispatchLevel.CAMPAIGN.size()):
		_click_button("Result/Action")
		await process_frame
		_check(screen.level == level and screen.route.moves == 0, "Переход к рейсу %d" % (level + 1))
		await _play_by_hints()
		_check(screen.progress.best_stars.get(screen.progress.active) == 2, "Оценка за точные выезды с подсказками")
		if level == 9:
			_check(screen.get_node("Result/Action").text == "В Заводской · рейс 11" and screen.get_node("Result/Title").text == "Заводской открыт", "Победа на Закате открывает Заводской")
		if level == 10:
			_check(screen.get_node("Routes").text == "ЗАВОДСКОЙ / 11 ИЗ %d" % DispatchLevel.CAMPAIGN.size() and screen.get_node("Result/Action").text == "Следующий рейс · 12", "Смена города и переход к рейсу 12")
		if failures:
			quit(1)
			return
	_check(screen.get_node("Result/Title").text == "Кампания пройдена", "Итог последнего рейса")
	_check(screen.get_node("Result/Action").text == "К расписанию", "После финала возвращаемся через расписание")
	var menu: PopupMenu = screen.get_node("Routes").get_popup()
	var first_id: String = DispatchLevel.CAMPAIGN[0].get_file()
	var first_before: Array = screen.progress.runs[first_id].duplicate()
	_click_button("Result/Action")
	await process_frame
	_check(menu.visible and screen.progress.runs[first_id] == first_before, "Расписание не сбрасывает первый рейс")
	menu.hide()
	menu.id_pressed.emit(0)
	_click_button("Result/Replay")
	await process_frame
	_tap(Vector2i(3, 2))
	await _settle()
	_tap(Vector2i(0, 2))
	await _settle()
	_click_button("Result/Replay")
	state = screen.get("route")
	_check(state.moves == 0 and state.queue.size() == 4 and state.parking == [0, 1] and not screen.get_node("Result").visible, "Кнопка повтора должна восстановить исходный рейс")
	# With --fixed-fps the campaign can finish before the audio thread has
	# mixed the final bell. Leave the player alive until it has drained.
	var audio: AudioStreamPlayer = screen.get_node("Departure")
	var audio_deadline := Time.get_ticks_msec() + 2000
	while audio.playing and Time.get_ticks_msec() < audio_deadline:
		await process_frame
	station.free()
	await process_frame
	if failures == 0:
		print("Кампания пройдена до финала. Проверены подсказки, отмена, тупик, посадка и повтор.")
	for slot in range(2):
		DirAccess.remove_absolute("%s-%d.json" % [test_prefix, slot])
	quit(1 if failures else 0)


func _click_button(path: String, within_button := Vector2(0.5, 0.5)) -> void:
	var replay: Button = screen.get_node(path)
	var point := replay.get_global_transform_with_canvas() * (replay.size * within_button)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click, true)


func _settle() -> void:
	await process_frame
	var board = screen.get_node("Parking")
	var deadline := Time.get_ticks_msec() + 8500
	while board.locked and not screen.get_node("Result").visible and Time.get_ticks_msec() < deadline:
		await process_frame


func _check_rush_hour() -> void:
	var state = screen.get("route")
	_check(state.layout.tickets.size() == 8 and state.moves == 0, "Второй рейс должен открыться с пустым перроном")
	# The plum bus touches the lower-right corner. Tap the tip rather than the
	# middle of its sprite, then undo near the right border of the button.
	_tap(Vector2i(4, 4), Vector2(0.5, 0.92))
	await _settle()
	_check(state.moves == 1 and state.bays == [3, -1, -1], "Касание носа крайнего автобуса")
	_click_button("Undo", Vector2(0.985, 0.03))
	_check(state.moves == 0 and state.bays == [-1, -1, -1], "Правая граница кнопки отмены")
	# Explore the losing green/plum branch first, then verify every move
	# of the winning branch against the live dispatch/boarding rules.
	var original: DispatchRoute = state.copy_position()
	original.parking.assign([2, 3, 1, 0])
	var search := preload("res://dispatch/route_search.gd").new(original)
	while not search.finished:
		search.step()
	_check(original.moves == 0 and original.queue.size() == 8 and original.history.is_empty(), "Поиск изменил исходную позицию")
	for bus in search.solution:
		if not original.parking.has(bus) or original.clearance(bus) != -1 or not original.bays.has(-1):
			_check(false, "Решение содержит недоступный выезд")
			break
		original.dock(bus)
		var rider := original.next_boarding_bus()
		while rider != -1:
			original.board(rider)
			if original.seats[rider] == original.layout.capacities[rider]:
				original.depart(rider)
			rider = original.next_boarding_bus()
	_check(original.complete(), "Решение после возврата из тупиковой ветви не приводит к победе")
	_tap(Vector2i(1, 0))
	await _settle()
	_tap(Vector2i(4, 3))
	await _settle()
	await _hint()
	_check(screen.parking.hinted_bus == -1 and screen.status.contains("отмените") and state.moves == 2, "Поиск должен обнаружить тупик до заполнения последнего места")
	_click_button("Undo")
	_click_button("Undo")
	for cell in [Vector2i(3, 2), Vector2i(1, 0), Vector2i(4, 3)]:
		_tap(cell)
		await _settle()
	_check(state.stranded() and state.bays == [1, 2, 3] and screen.get_node("Result").visible, "Три автобуса заполнили перрон перед красным билетом")
	_click_button("Result/Action")
	_check(not state.stranded() and state.moves == 2 and state.bays == [1, 2, -1], "Отмена поражения должна освободить последнее место")
	await _dispatch_under_taps()
	_click_button("Undo")
	_click_button("Sound")
	await _dispatch_under_taps()
	_click_button("Sound")
	_check(not state.stranded() and state.seats == [2, 2, 1, 0] and state.queue == [5, 6, 7], "После заполнения перрона нужно завершить возможную посадку")
	_click_button("Undo")
	_check(state.queue.size() == 8 and state.seats == [0, 0, 0, 0] and state.parking == [0, 3] and state.bays == [1, 2, -1], "Отмена должна вернуть всю цепочку посадок")
	_click_button("Undo")
	_check(state.parking == [0, 2, 3] and state.moves == 1, "Повторная отмена должна вернуть предыдущую позицию")
	for cell in [Vector2i(1, 0), Vector2i(0, 2), Vector2i(4, 3)]:
		_tap(cell)
		await _settle()
	_check(state.complete() and state.moves == 4 and screen.get_node("Result").visible, "Исправленный второй рейс должен завершиться победой")

	_check(screen.progress.best_stars[screen.progress.active] == 1, "Отмена и подсказка оставляют звезду за победу")
	_click_button("Result/Replay")
	for cell in [Vector2i(3, 2), Vector2i(0, 2), Vector2i(1, 0), Vector2i(4, 3)]:
		_tap(cell)
		await _settle()
	_check(screen.progress.best_stars[screen.progress.active] == 3 and screen.get_node("Result/Award").text.contains("3 из 3"), "Чистая победа в час пик")
	_click_button("Result/Replay")
	await _play_by_hints()
	_check(screen.get_node("Result/Award").text.contains("2 из 3") and screen.progress.best_stars[screen.progress.active] == 3, "Худший повтор сохранил лучшую оценку")

func _dispatch_under_taps() -> void:
	# The plum bus can exit. Tapping it during the red bus's turn must
	# neither queue a departure nor leave an armed finger after unlock.
	var state: DispatchRoute = screen.route
	var nose := _cell_point(Vector2i(4, 4), Vector2(0.5, 0.8))
	var tail := _cell_point(Vector2i(4, 3), Vector2(0.5, 0.5))
	var phases: Dictionary = {}
	var queue_sizes: Array[int] = []
	_tap(Vector2i(0, 2))
	_touch(nose, true, 3)
	var deadline := Time.get_ticks_msec() + 8500
	while screen.parking.locked and Time.get_ticks_msec() < deadline:
		var action: int = screen.motion
		if not phases.has(action):
			phases[action] = true
			for i in range(4):
				_touch(nose, true, 1)
				_touch(tail, true, 2)
				_touch(nose, false, 1)
				_touch(tail, false, 2)
		if queue_sizes.is_empty() or queue_sizes.back() != state.queue.size():
			queue_sizes.append(state.queue.size())
			_check(state.queue == range(8 - state.queue.size(), 8), "Нарушена очередь при быстрых касаниях")
		await process_frame
	_touch(nose, false, 3)
	_check(phases.size() == 4 and queue_sizes.slice(0, 5) == [8, 7, 6, 5, 4], "Не проверены все этапы выезда и посадки")
	_check(state.queue == [5, 6, 7] and state.parking == [3] and state.history.size() == 3, "Лишний ход при быстрых касаниях")
	_check(screen.progress.runs[screen.progress.active] == [1, 2, 0], "Лишний выезд попал в сохранение")


func _hint() -> void:
	_click_button("Hint")
	var deadline := Time.get_ticks_msec() + 3000
	while screen.search != null and Time.get_ticks_msec() < deadline:
		await process_frame

func _play_by_hints() -> void:
	var state: DispatchRoute = screen.route
	for turn in range(state.parking.size()):
		await _hint()
		var bus: int = screen.parking.hinted_bus
		if not state.parking.has(bus):
			_check(false, "Подсказка для рейса %s, ход %d" % [state.layout.title, turn + 1])
			return
		_tap(state.layout.rear[bus])
		await _settle()
		_check(state.moves == turn + 1, "Касание автобуса должно выпустить его к перрону")
	_check(state.complete() and screen.get_node("Result").visible, "Завершение рейса %s" % state.layout.title)
