extends SceneTree

const Search := preload("res://dispatch/route_search.gd")
const PAIRED := "14-paired-tickets.json"
const EARLY := "15-early-dispatch.json"
const LANES := "16-two-exits.json"
var failures := 0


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


func _open_exits(route: DispatchRoute) -> Array[int]:
	var open: Array[int] = []
	for bus in route.parking:
		if route.clearance(bus) == DispatchRoute.EMPTY:
			open.append(bus)
	return open


func _test_early_dispatch() -> void:
	var layout := DispatchLevel.read_file("res://levels/" + EARLY)
	_check(layout.error.is_empty(), layout.error)
	if not layout.error.is_empty():
		return
	var start := DispatchRoute.new(layout)
	_check(_open_exits(start) == [0, 1, 3], "№15: красный, синий и сиреневый выезжают, зелёный заперт")
	var blue := start.copy_position()
	var plum := start.copy_position()
	_check(blue.replay([1]) and blue.bays == [1, -1, -1] and blue.seats[1] == 0 and blue.queue == start.queue, "№15: ожидающий синий не забирает билет вне очереди")
	blue.dock(0)
	_check(blue.next_boarding_bus() == 0, "№15: первый красный садится первым")
	blue.board(0)
	_check(blue.next_boarding_bus() == 0 and blue.bays == [1, 0, -1], "№15: второму красному не мешает ожидающий синий")
	blue.board(0)
	_check(blue.next_boarding_bus() == 1 and blue.bays == [1, 0, -1], "№15: второй красный оплачен; синий всё ещё занимает свой слот")
	blue.board(1)
	_check(blue.seats[1] == 1 and blue.bays == [1, 0, -1], "№15: последнее кресло занято, слот освобождается только отправлением")
	blue.depart(1)
	_check(blue.bays == [-1, 0, -1] and blue.queue.size() == 6 and blue.queue.front() == 3 and _open_exits(blue) == [2, 3], "№15: синий уехал, впереди зелёный, два слота и зелёный выезд свободны")
	var settled := start.copy_position()
	_check(settled.replay([1, 0]) and settled.bays == blue.bays and settled.queue == blue.queue and settled.seats == blue.seats, "№15: штатная посадка даёт тот же результат")
	_check(plum.replay([3, 0]) and plum.bays == [3, 0, -1] and plum.queue.size() == 7 and plum.queue.front() == 2 and _open_exits(plum) == [1], "№15: с сиреневым остаются синий билет, один слот и запертый зелёный")


func _test_two_exits() -> void:
	var layout := DispatchLevel.read_file("res://levels/" + LANES)
	_check(layout.error.is_empty(), layout.error)
	if not layout.error.is_empty():
		return
	var start := DispatchRoute.new(layout)
	_check(_open_exits(start) == [0, 1], "№16: в исходной позиции ровно две открытые линии")
	var green := start.copy_position()
	var plum := start.copy_position()
	_check(green.replay([0]) and _open_exits(green) == [1, 2] and green.queue == start.queue, "№16: зелёный открывает красного и пока ждёт пассажира")
	_check(plum.replay([1]) and _open_exits(plum) == [0, 3] and plum.queue == start.queue, "№16: сиреневый открывает синего, не красного")
	_check(green.replay([2]) and green.queue.size() == 5 and green.queue.front() == 2 and green.bays.count(DispatchRoute.EMPTY) == 2 and _solve(green) == [1, 3], "№16: красный забрал два билета; дальше сиреневый и синий")
	var trap := plum.copy_position()
	_check(trap.replay([3]) and trap.queue == start.queue and trap.bays.count(DispatchRoute.EMPTY) == 1 and _solve(trap).is_empty(), "№16: ранний синий ждёт зря; ещё один выезд заблокирует перрон для красного")
	_check(_solve(plum) == [0, 2, 3] and plum.replay([0, 2, 3]) and plum.complete(), "№16: после сиреневого можно выиграть, если отложить синий")


func _test_load_0100() -> void:
	if DispatchLevel.CAMPAIGN.find("res://levels/" + LANES) != 15:
		_check(false, "Два выезда должны остаться рейсом №16")
		return
	for spec in [["open", [], {}, false], ["started", [0, 1], {}, false],
			["log", [0, 1, 3, 4, 2], {}, true], ["record", [], {PAIRED: 3}, true]]:
		var prefix := "user://test-lines-%d-%s" % [OS.get_process_id(), spec[0]]
		var runs := {}
		for i in range(14):
			runs[DispatchLevel.CAMPAIGN[i].get_file()] = []
		runs[PAIRED] = spec[1]
		var active := "02-rush-hour.json"
		var file := FileAccess.open(prefix + "-1.json", FileAccess.WRITE)
		file.store_string(JSON.stringify({"version": 2, "revision": 1, "active": active,
			"runs": runs, "attempts": {PAIRED: {"undos": 1}}, "best_stars": spec[2], "sound_enabled": false}))
		file.close()
		var progress := CampaignProgress.new(prefix)
		progress.load_saved()
		_check(progress.active == active and not progress.sound_enabled and progress.attempts[PAIRED].undos == 1
			and progress.runs[PAIRED].map(func(move): return int(move)) == spec[1]
			and int(progress.best_stars.get(PAIRED, 0)) == int(spec[2].get(PAIRED, 0)), "Старая партия и оценка: %s" % spec[0])
		_check(progress.runs.has(EARLY) == spec[3] and not progress.runs.has(LANES), "Доступ №15/16 после загрузки %s" % spec[0])
		for slot in range(2):
			DirAccess.remove_absolute("%s-%d.json" % [prefix, slot])


func _run() -> void:
	_test_early_dispatch()
	_test_two_exits()
	_test_load_0100()
	if failures == 0:
		print("№15: проверены порядок посадки и освобождение места; №16: две выигрышные ветви и ранний синий без решения; миграция 0.10.0 проверена.")
	quit(1 if failures else 0)
