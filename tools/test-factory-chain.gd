extends SceneTree

const Search := preload("res://dispatch/route_search.gd")
const LANES := "16-two-exits.json"
const CHAIN := "17-boarding-chain.json"
const BRANCH := "18-reserve-exit.json"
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


func _test_boarding_chain() -> void:
	var layout := DispatchLevel.read_file("res://levels/" + CHAIN)
	_check(layout.error.is_empty(), layout.error)
	if not layout.error.is_empty():
		return
	var start := DispatchRoute.new(layout)
	_check(start.clearance(0) != DispatchRoute.EMPTY and start.clearance(1) == DispatchRoute.EMPTY
		and start.clearance(2) == DispatchRoute.EMPTY and start.clearance(3) == DispatchRoute.EMPTY, "№17: три автобуса доступны для подготовки; красный пока заперт")
	var prepared := start.copy_position()
	_check(prepared.replay([1, 2]) and prepared.bays == [1, 2, -1] and prepared.queue == start.queue and prepared.seats == [0, 0, 0, 0] and prepared.clearance(0) == DispatchRoute.EMPTY, "№17: два пустых автобуса ждут, девять билетов не сдвинулись")
	var observed := prepared.copy_position()
	observed.dock(0)
	var boarded: Array[int] = []
	var departed: Array[int] = []
	var free_before_departure: Array[int] = []
	var bus := observed.next_boarding_bus()
	while bus != DispatchRoute.EMPTY:
		boarded.append(bus)
		observed.board(bus)
		if observed.seats[bus] == layout.capacities[bus]:
			free_before_departure.append(observed.bays.count(DispatchRoute.EMPTY))
			departed.append(bus)
			observed.depart(bus)
		bus = observed.next_boarding_bus()
	_check(boarded == [0, 0, 1, 2, 1, 2] and departed == [1, 2] and free_before_departure == [0, 1], "№17: посадки красный, красный, синий, зелёный, синий, зелёный; отправления синий → зелёный")
	_check(prepared.replay([0]) and prepared.bays == [-1, -1, 0] and prepared.queue == [6, 7, 8] and prepared.seats == [2, 2, 2, 0], "№17: штатная цепочка оставляет три билета и ровно два свободных места")
	_check(prepared.queue == observed.queue and prepared.bays == observed.bays and _solve(prepared) == [3], "№17: штатная посадка совпадает с наблюдаемыми шагами, осталось подать сиреневого")
	var wrong := start.copy_position()
	_check(wrong.replay([1, 3]) and not wrong.stranded() and wrong.clearance(0) != DispatchRoute.EMPTY and _solve(wrong).is_empty(), "№17: ранний сиреневый вместо зелёного оставляет красного запертым; расчистка займёт последнее место")


func _test_reserve_exit() -> void:
	var layout := DispatchLevel.read_file("res://levels/" + BRANCH)
	_check(layout.error.is_empty(), layout.error)
	if not layout.error.is_empty():
		return
	var start := DispatchRoute.new(layout)
	_check(start.replay([0]) and start.queue.front() == 1 and start.bays == [0, -1, -1] and start.clearance(2) == DispatchRoute.EMPTY and start.clearance(3) == DispatchRoute.EMPTY, "№18: после красного две ветви свободны, впереди круг")
	var wrong := start.copy_position()
	_check(wrong.replay([3]) and wrong.bays == [0, 3, -1] and wrong.queue.size() == 7 and not wrong.stranded(), "№18: после сиреневого остался один слот и формального поражения нет")
	_check(wrong.clearance(1) != DispatchRoute.EMPTY and wrong.clearance(2) == DispatchRoute.EMPTY and wrong.clearance(4) == DispatchRoute.EMPTY and _solve(wrong).is_empty(), "№18: сиреневый открыл нижнего красного, не синего; доступные ходы не спасают")
	var correct := start.copy_position()
	_check(correct.replay([2]) and correct.bays == [0, 2, -1] and correct.clearance(1) == DispatchRoute.EMPTY and correct.clearance(4) != DispatchRoute.EMPTY, "№18: при тех же местах зелёный открывает нужного синего")
	_check(_solve(correct) == [1, 3, 4] and correct.replay([1, 3, 4]) and correct.complete(), "№18: синий, сиреневый, нижний красный завершают выигрышную ветвь")


func _test_upgrade() -> void:
	if DispatchLevel.CAMPAIGN.size() < 18:
		_check(false, "В кампании отсутствуют рейсы 17–18")
		return
	for spec in [["partial", [0, 2], {}, false], ["log", [0, 2, 1, 3], {}, true], ["record", [], {LANES: 3}, true]]:
		var prefix := "user://test-chain-%d-%s" % [OS.get_process_id(), spec[0]]
		var runs := {}
		for i in range(16):
			runs[DispatchLevel.CAMPAIGN[i].get_file()] = []
		runs[LANES] = spec[1]
		var active: String = LANES if not spec[3] else "01-first-dispatch.json"
		var file := FileAccess.open(prefix + "-1.json", FileAccess.WRITE)
		file.store_string(JSON.stringify({"version": 2, "revision": 1, "active": active,
			"runs": runs, "attempts": {}, "best_stars": spec[2], "sound_enabled": false}))
		file.close()
		var progress := CampaignProgress.new(prefix)
		progress.load_saved()
		_check(progress.active == active and not progress.sound_enabled and progress.runs[LANES].map(func(move): return int(move)) == spec[1]
			and int(progress.best_stars.get(LANES, 0)) == int(spec[2].get(LANES, 0)), "№16: активный рейс, партия и рекорд сохранены (%s)" % spec[0])
		_check(progress.runs.has(CHAIN) == spec[3] and not progress.runs.has(BRANCH), "Доступ №17/18 соответствует победе №16 (%s)" % spec[0])
		for slot in range(2):
			DirAccess.remove_absolute("%s-%d.json" % [prefix, slot])


func _run() -> void:
	_test_boarding_chain()
	_test_reserve_exit()
	_test_upgrade()
	if failures == 0:
		print("№17: цепочка посадок, отправления и свободные места; №18: обе ветви из одной позиции; миграция 0.11.0.")
	quit(1 if failures else 0)
