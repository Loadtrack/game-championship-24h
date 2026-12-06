extends SceneTree

const Search := preload("res://dispatch/route_search.gd")
const SCENE := preload("res://dispatch/first_dispatch.tscn")
var prefix: String
var failures := 0
var page: Control
var station: Control


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)


func _position(route: DispatchRoute) -> Array:
	return [route.queue.duplicate(), route.parking.duplicate(), route.bays.duplicate(), route.seats.duplicate(), route.moves]


func _solvable(route: DispatchRoute) -> bool:
	var solver := Search.new(route)
	while not solver.finished:
		solver.step()
	return route.complete() or not solver.solution.is_empty()


func _launch() -> void:
	station = SCENE.instantiate()
	page = station.get_node("Dispatch")
	page.progress = CampaignProgress.new(prefix)
	root.add_child(station)
	await process_frame


func _close() -> void:
	station.queue_free()
	await process_frame


func _tap(bus: int) -> void:
	var board: Control = page.get_node("Parking")
	var pos: Vector2i = page.route.layout.rear[bus]
	var at: Vector2 = board.get_global_transform_with_canvas() * ((Vector2(pos) + Vector2(0.5, 0.5)) * (board.size.x / page.route.layout.grid.x))
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = pressed
		root.push_input(event, true)
	for i in range(480):
		if not page.get_node("Routes").disabled:
			break
		await process_frame
	_check(not page.get_node("Routes").disabled and not page.route.parking.has(bus), "Касание %d принято и выезд завершился" % bus)


func _report_ready() -> bool:
	for frame in range(180):
		if page.get_node("Result/Review/Return").visible and not page.get_node("Result/Review/Return").disabled:
			return true
		await process_frame
	return false


func _case(level: int, moves: Array, mistake: int, abandoned := -1) -> void:
	prefix = "user://test-loss-%d-%d-%d" % [OS.get_process_id(), level, mistake]
	var seed := CampaignProgress.new(prefix)
	for i in range(level):
		seed.runs[DispatchLevel.CAMPAIGN[i].get_file()] = []
	seed.active = DispatchLevel.CAMPAIGN[level - 1].get_file()
	seed.changed()
	await _launch()
	var expected: Array
	var before: DispatchRoute
	for i in range(moves.size()):
		if i + 1 == mistake:
			before = page.route.copy_position()
			expected = _position(before)
			_check(_solvable(before), "Перед ходом %d решение есть" % mistake)
		if abandoned != -1 and i == 1:
			await _tap(abandoned)
			_check(not _solvable(page.route), "Отменённая ветка уже непроходима")
			page.get_node("Undo").pressed.emit()
		await _tap(moves[i])
		if i + 1 == mistake:
			_check(not _solvable(page.route), "Сразу после хода %d решения нет" % mistake)
			if mistake < moves.size():
				_check(not page.route.stranded() and page.route.bays.has(DispatchRoute.EMPTY) and page.route.clearance(moves.back()) == DispatchRoute.EMPTY, "После ошибки игра ещё принимает следующий выезд")
	_check(page.route.stranded(), "Видимое поражение после %d ходов" % moves.size())
	var lost := _position(page.route)
	var revision: int = page.progress.revision
	var analyze: Button = page.get_node_or_null("Result/Analyze")
	if not analyze:
		_check(false, "Нет действия разбора поражения на рейсе %d" % level)
		await _close()
		return
	_check(analyze.visible and page.get_node("Result/Action").text == "Отменить ход", "Доступны обе операции")
	analyze.pressed.emit()
	_check(await _report_ready(), "Поиск завершился за отведённое число кадров")
	var fits := false
	for frame in range(12):
		await process_frame # minimum size and container sorting are deferred
		var panel: Rect2 = page.get_node("Result").get_global_rect()
		var button: Rect2 = page.get_node("Result/Review/Back").get_global_rect()
		if panel.grow(-8.0).encloses(button):
			fits = true
			break
	_check(fits, "Нижняя кнопка помещается в панели с полями")
	var headline: String = page.get_node("Result/Review/Title").text
	var identity: String = page.get_node("Result/Review/Bus").text
	var bus: int = moves[mistake - 1]
	var rear: Vector2i = before.layout.rear[bus]
	var color: String = ["Красный", "Синий", "Зелёный", "Сиреневый"][before.layout.colors[bus]]
	_check(headline == "Ошибка на ходу %d" % mistake and identity.contains(color) and identity.contains("ряд %d, столбец %d" % [rear.y + 1, rear.x + 1]), "Указан ход, цвет и положение именно ошибочного автобуса")
	_check(_position(page.route) == lost and page.progress.revision == revision and page.progress.runs[seed.active] == moves, "Просмотр не меняет партию и не пишет сохранение")
	page.get_node("Result/Review/Back").pressed.emit()
	_check(analyze.visible and _position(page.route) == lost, "Назад возвращает к видимому поражению")
	await _close()
	await _launch()
	_check(_position(page.route) == lost, "Перезапуск после просмотра восстанавливает поражение")
	page.get_node("Result/Analyze").pressed.emit()
	_check(await _report_ready(), "После перезапуска разбор снова доступен")
	page.get_node("Result/Review/Return").pressed.emit()
	var undos: int = moves.size() - mistake + 1 + int(abandoned != -1)
	_check(_position(page.route) == expected, "Восстановлены очередь, парковка, перрон, посадка и число ходов")
	var active_log: Array[int] = []
	active_log.assign(page.progress.runs[seed.active])
	_check(active_log == moves.slice(0, mistake - 1), "Активный журнал обрезан до найденной позиции")
	_check(page.progress.attempts[seed.active].get("undos", 0) == undos and page.progress.attempts[seed.active].get("hints", 0) == 0, "Возврат учитывает все снятые выезды и не считается подсказкой")
	await _close()
	await _launch()
	_check(_position(page.route) == expected, "После повторного запуска восстановлена исправленная позиция")
	if level == 18 and abandoned == -1:
		for next in [2, 1, 3, 4]:
			await _tap(next)
		_check(page.route.complete() and page.get_node("Result/Award").text.ends_with("2 из 3"), "Победа после возврата: две звезды")
	print("№%02d: %s → ошибка %d, поражение %d, возврат %s" % [level, str(moves), mistake, moves.size(), str(expected)])
	await _close()
	for i in range(2):
		DirAccess.remove_absolute("%s-%d.json" % [prefix, i])


func _run() -> void:
	await _case(18, [0, 3, 2], 2)
	await _case(2, [1, 2, 3], 3)
	await _case(18, [0, 2, 3], 3, 3)
	quit(1 if failures else 0)
