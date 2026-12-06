extends SceneTree

var prefix := "user://test-resume-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var station: Node
var screen: Control
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func _reopen() -> void:
	if station:
		station.free()
	station = load("res://dispatch/first_dispatch.tscn").instantiate()
	screen = station.get_node("Dispatch")
	screen.progress = CampaignProgress.new(prefix)
	root.add_child(station)
	await process_frame


func _send(bus: int) -> void:
	screen._dispatch(bus)
	for frame in range(600):
		await process_frame
		if not screen.get_node("Routes").disabled:
			return
	_check(false, "Анимация хода не завершилась")


func _go(index: int) -> void:
	screen.get_node("Routes").get_popup().id_pressed.emit(index)


func _run() -> void:
	await _reopen()
	var menu: PopupMenu = screen.get_node("Routes").get_popup()
	_check(menu.item_count == DispatchLevel.CAMPAIGN.size() + DispatchLevel.CITIES.size() and menu.is_item_separator(0) and menu.is_item_separator(menu.get_item_index(10) - 1) and menu.is_item_disabled(menu.get_item_index(1)), "В начале открыт только первый рейс")
	await _send(0)
	_check(screen.progress.attempts[screen.progress.active].bounces == 1 and screen.route.moves == 0, "Отскок учитывается отдельно от выездов")
	await _send(1)
	var legacy_path := "%s-%d.json" % [prefix, screen.progress.revision % 2]
	var legacy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(legacy_path))
	legacy.version = 1
	legacy.erase("attempts")
	legacy.erase("best_stars")
	legacy.erase("sound_enabled")
	var file := FileAccess.open(legacy_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	await _reopen()
	_check(screen.get_node("Sound").button_pressed, "При обновлении с 0.6.0 звук включён")
	screen.get_node("Sound").button_pressed = false
	await _reopen()
	_check(not screen.progress.sound_enabled and screen.get_node("Sound").text == "Без звука", "Настройка звука потерялась при перезапуске")
	_check(screen.route.moves == 1 and screen.route.bays == [1, -1, -1] and screen.route.queue == [0, 1, 2, 3], "Потеря позиции после первого выезда")

	screen._dispatch(0)
	for frame in range(600):
		if screen.motion == screen.Motion.BOARD and screen.route.queue.size() == 3:
			break
		await process_frame
	_check(screen.motion == screen.Motion.BOARD and screen.route.queue.size() == 3, "Не достигнута середина посадки")
	screen.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	# Freeze the on-disk files at this frame. Let the old scene finish its
	# tweens on its original files, then cold-start from the captured copy.
	var previous := prefix
	prefix += "-paused"
	for slot in range(2):
		var suffix := "-%d.json" % slot
		_check(DirAccess.copy_absolute(previous + suffix, prefix + suffix) == OK, "Снимок середины посадки")
	while screen.get_node("Routes").disabled:
		await process_frame
	await _reopen()
	for slot in range(2):
		DirAccess.remove_absolute("%s-%d.json" % [previous, slot])
	_check(screen.route.complete() and screen.route.moves == 2 and screen.get_node("Result").visible, "Победа после прерванной посадки")
	menu = screen.get_node("Routes").get_popup()
	_check(screen.progress.best_stars.get(screen.progress.active) == 1 and screen.get_node("Result/Report").text.contains("старого сохранения"), "Оценка завершения старой партии")
	_check(not menu.is_item_disabled(menu.get_item_index(1)) and menu.is_item_disabled(menu.get_item_index(2)), "После восстановления победы должен открыться второй рейс")
	screen.get_node("Undo").pressed.emit()
	await _reopen()
	_check(screen.route.history.size() == 1 and screen.route.bays == [1, -1, -1] and screen.route.seats == [0, 0], "Отмена победы должна сохраниться")
	_go(2)
	_check(screen.level == 0, "Закрытый рейс удалось выбрать")
	_go(1)
	for bus in [1, 2, 3]:
		await _send(bus)
	await _reopen()
	_check(screen.level == 1 and screen.route.stranded() and screen.get_node("Result/Action").text == "Отменить ход", "Проигрыш не восстановился")
	_go(0)
	_check(screen.route.moves == 1 and screen.route.queue == [0, 1, 2, 3], "Другой рейс потерял свою позицию")
	_go(1)
	_check(screen.route.moves == 3 and screen.route.bays == [1, 2, 3], "Проигранный рейс потерял свою позицию")
	screen.get_node("Result/Action").pressed.emit()
	await _reopen()
	_check(screen.route.moves == 2 and screen.route.bays == [1, 2, -1] and screen.route.queue.size() == 8 and not screen.get_node("Result").visible, "Отмена поражения не сохранилась")
	await _send(0)
	await _reopen()
	_check(screen.route.parking == [3] and screen.route.bays == [-1, 2, -1] and screen.route.seats == [2, 2, 1, 0] and screen.route.queue == [5, 6, 7], "Частично заполненный автобус и очередь после запуска")
	var latest := "%s-%d.json" % [prefix, screen.progress.revision % 2]
	var snapshot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(latest))
	snapshot.runs[snapshot.active] = [1, 1]
	# Both syntactically valid impossible moves and truncated JSON must fall back.
	for invalid: String in [JSON.stringify(snapshot), "{"]:
		var damaged := FileAccess.open(latest, FileAccess.WRITE)
		damaged.store_string(invalid)
		damaged.close()
		await _reopen()
		_check(screen.level == 1 and screen.route.moves == 2 and screen.route.bays == [1, 2, -1], "Не восстановилась предыдущая исправная копия")
	screen.get_node("Undo").pressed.emit()
	await _reopen()
	_check(screen.level == 1 and screen.route.moves == 1 and screen.route.bays == [1, -1, -1], "Запись после повреждённой копии")
	# Recover the exact Rush Hour loss without asking for a hint.
	screen._restart()
	for bus in [1, 2, 3]:
		await _send(bus)
	_check(screen.route.stranded(), "Три автобуса должны заполнить перрон")
	screen.get_node("Result/Action").pressed.emit()
	await _reopen()
	_check(screen.progress.attempts.get(screen.progress.active, {}).get("undos") == 1, "Счётчик отмен должен пережить перезапуск")
	for bus in [0, 3]:
		await _send(bus)
	_check(screen.route.moves == 4 and screen.get_node("Result/Award").text.contains("2 из 3"), "Одна отмена при четырёх итоговых ходах даёт две звезды")
	_check(screen.get_node("Result/Report").text.contains("Выезды: 5 из 4 · отмены: 1"), "Итог должен объяснять отменённый выезд")
	screen.get_node("Result/Replay").pressed.emit()
	for bus in [1, 0, 2, 3]:
		await _send(bus)
	_check(screen.get_node("Result/Award").text.contains("3 из 3"), "Точные выезды без подсказок дают три звезды")
	screen.get_node("Result/Replay").pressed.emit()
	await _send(0)
	await _reopen()
	_check(screen.route.moves == 0 and screen.progress.attempts.get(screen.progress.active, {}).get("bounces") == 1, "Отскок должен сохраниться, не добавив ход")
	for bus in [1, 0, 2, 3]:
		await _send(bus)
	await _reopen()
	_check(screen.get_node("Result/Report").text.contains("отскоки: 1") and screen.get_node("Result/Award").text.contains("2 из 3"), "Отскок должен снизить оценку после перезапуска")
	menu = screen.get_node("Routes").get_popup()
	_check(screen.progress.best_stars.get(screen.progress.active) == 3 and menu.get_item_text(menu.get_item_index(1)).ends_with("★★★"), "Худшая партия не должна изменить сохранённый рекорд")

	station.free()
	for slot in range(2):
		DirAccess.remove_absolute("%s-%d.json" % [prefix, slot])
	if failures == 0:
		print("Сохранение проверено на незавершённой посадке, частично заполненном перроне, победе, поражении, выборе рейса, отмене и повреждении файла.")
	quit(1 if failures else 0)
