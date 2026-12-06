extends SceneTree

const Search := preload("res://dispatch/route_search.gd")
const OLD := "18-reserve-exit.json"
const FINAL := "20-last-shift.json"
const PLAN := [0, 2, 3, 4, 1, 7, 6, 5, 8]
var failures := 0
var station: Control
var screen: Control
var prefix := "user://test-finale-%d" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func _solve(route: DispatchRoute) -> Array[int]:
	var finder := Search.new(route)
	while not finder.finished:
		finder.step()
	return finder.solution


func _layouts() -> void:
	var row := DispatchRoute.new(DispatchLevel.read_file(DispatchLevel.CAMPAIGN[18]))
	_check(row.replay([0]) and row.bays == [0, -1, -1, -1] and row.seats[0] == 2 and row.queue.front() == 2, "№19: красный уже принял двоих, следующим ждёт треугольник")
	var east := row.copy_position()
	var west := row.copy_position()
	_check(east.replay([1]) and east.clearance(3) == DispatchRoute.EMPTY and east.clearance(4) != DispatchRoute.EMPTY, "№19: верхний открывает зелёный ряд")
	_check(west.replay([2]) and west.clearance(4) == DispatchRoute.EMPTY and west.clearance(3) != DispatchRoute.EMPTY, "№19: нижний открывает синий, но очередь не двигается")
	_check(east.replay([3]) and east.queue.size() == 4 and east.bays.count(DispatchRoute.EMPTY) == 3 and not _solve(east).is_empty(), "№19: зелёный обслужил треугольник, доехал сидящий красный")
	_check(not _solve(west).is_empty(), "№19: нижнюю подачу можно исправить, если оставить синий на парковке")
	var premature := west.copy_position()
	_check(premature.replay([4]) and _solve(premature).is_empty(), "№19: если подать открывшегося синего, места на расчистку и выезд зелёного не хватит")
	var finale := DispatchRoute.new(DispatchLevel.read_file(DispatchLevel.CAMPAIGN[19]))
	_check(finale.clearance(0) == DispatchRoute.EMPTY and finale.clearance(1) == DispatchRoute.EMPTY, "№20: оба синих свободны")
	var big := finale.copy_position()
	_check(big.replay([1]) and big.bays == [1, -1, -1] and big.queue.size() == 18 and _solve(big).is_empty(), "№20: ранний большой синий занимает нужное место и лишает победы")
	_check(finale.replay([0, 2, 3]) and finale.bays == [2, 3, -1] and finale.clearance(4) == DispatchRoute.EMPTY, "№20: малый синий ушёл, пара готова и красный свободен")
	_check(finale.replay([4]) and finale.bays.count(DispatchRoute.EMPTY) == 3 and finale.queue.size() == 11 and not _solve(finale).is_empty(), "№20: согласованная посадка освобождает три места")


func _load_scene() -> void:
	station = load("res://dispatch/first_dispatch.tscn").instantiate()
	screen = station.get_node("Dispatch")
	screen.progress = CampaignProgress.new(prefix)
	root.add_child(station)
	await process_frame


func _touch_bus(bus: int) -> void:
	var board: Control = screen.get_node("Parking")
	var rear: Vector2i = screen.route.layout.rear[bus]
	var point: Vector2 = board.get_global_transform_with_canvas() * ((Vector2(rear) + Vector2(0.5, 0.5)) * (board.size.x / screen.route.layout.grid.x))
	for pressed in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.position = point
		ev.pressed = pressed
		root.push_input(ev, true)
	for frame in range(360):
		if not screen.get_node("Routes").disabled:
			break
		await process_frame
	_check(not screen.get_node("Routes").disabled and not screen.route.parking.has(bus), "Рейс 20: касание принято; анимация закончилась для %s" % bus)


func _complete(with_hint: bool) -> void:
	if with_hint:
		screen.get_node("Hint").pressed.emit()
		for frame in range(120):
			if screen.progress.attempts.get(FINAL, {}).get("hints", 0) == 1:
				break
			await process_frame
	for bus in PLAN:
		await _touch_bus(bus)


func _final_screen(stars: int, record: int) -> void:
	_check(screen.route.complete() and screen.get_node("Result").visible and screen.get_node("Result/Title").text == "Северный открыт" and not screen.get_node("Result/Cities").visible, "Победа на №20 открывает Северный, не финал кампании")
	_check(screen.get_node("Result/Award").text.ends_with("%d из 3" % stars) and screen.progress.best_stars.get(FINAL) == record, "Текущая оценка и рекорд не подменяют друг друга")
	_check(screen.get_node("Result/Action").text == "В Северный · рейс 21" and screen.progress.runs.size() == 21 and not screen.progress.endless_unlocked(), "№20 открывает №21, но не новый бесконечный режим")


func _run() -> void:
	if DispatchLevel.CAMPAIGN.size() != 24:
		_check(false, "В кампании должно быть 24 рейса")
		quit(1)
		return
	_layouts()
	var fixture := CampaignProgress.new(prefix)
	for path in DispatchLevel.CAMPAIGN.slice(0, 20):
		fixture.runs[path.get_file()] = []
	fixture.active = FINAL
	fixture.sound_enabled = false
	fixture.changed()
	await _load_scene()
	await _complete(true)
	_final_screen(2, 2)
	screen.get_node("Result/Replay").pressed.emit()
	await _complete(false)
	_final_screen(3, 3)
	screen.get_node("Result/Replay").pressed.emit()
	await _complete(true)
	_final_screen(2, 3)
	station.queue_free()
	await process_frame
	await _load_scene()
	_final_screen(2, 3)
	screen.get_node("Routes").show_popup()
	await process_frame
	var menu: PopupMenu = screen.get_node("Routes").get_popup()
	_check(menu.visible and menu.item_count == DispatchLevel.CAMPAIGN.size() + DispatchLevel.CITIES.size() and not menu.is_item_disabled(menu.get_item_index(20)) and menu.is_item_disabled(menu.get_item_index(21)), "Три группы, №21 открыт, №22 пока закрыт")
	for i in range(21):
		_check(not menu.is_item_disabled(menu.get_item_index(i)), "После финала рейс №%d доступен" % (i + 1))
	menu.hide()
	menu.id_pressed.emit(0)
	_check(screen.level == 0 and screen.progress.best_stars.get(FINAL) == 3, "Из финала можно выбрать первый рейс без потери рекорда")
	station.queue_free()
	await process_frame
	for slot in range(2):
		DirAccess.remove_absolute("%s-%d.json" % [prefix, slot])
	if failures == 0:
		print("№19 и №20: ветви подтверждены; победы 2→3→2, перезапуск, открыт №21, рекорд 3.")
	quit(1 if failures else 0)
