extends SceneTree

const Search := preload("res://dispatch/route_search.gd")
const SHIFT := "12-shift-change.json"
const RELAY := "13-ticket-relay.json"
const EXPRESS := "14-paired-tickets.json"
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


func _test_queue_relay() -> void:
	var layout := DispatchLevel.read_file("res://levels/" + RELAY)
	_check(layout.error.is_empty(), layout.error)
	if not layout.error.is_empty():
		return
	var initial := DispatchRoute.new(layout)
	_check(initial.clearance(1) == DispatchRoute.EMPTY and initial.clearance(3) == DispatchRoute.EMPTY, "№13: синий и зелёный готовы выехать")
	var early_green := initial.copy_position()
	var early_blue := initial.copy_position()
	_check(early_green.replay([3]) and not early_green.stranded() and _solve(early_green).is_empty(), "№13: ранний зелёный отнимает место у сиреневого, хотя сразу поражения нет")
	_check(early_blue.replay([1]) and _solve(early_blue) == [0, 2, 3], "№13: после синего остаётся порядок красный, сиреневый, зелёный")


func _test_blue_capacity() -> void:
	var layout := DispatchLevel.read_file("res://levels/" + EXPRESS)
	_check(layout.error.is_empty(), layout.error)
	if not layout.error.is_empty():
		return
	var start := DispatchRoute.new(layout)
	_check(start.replay([0, 1]) and start.bays == [0, 1, -1] and start.queue.front() == 2, "№14: после красного и зелёного свободно одно место, впереди два синих билета")
	_check(layout.colors[2] == layout.colors[3] and layout.capacities[2] == 1 and layout.capacities[3] == 2 and start.clearance(2) == DispatchRoute.EMPTY and start.clearance(3) == DispatchRoute.EMPTY, "№14: оба синих выезда свободны, вместимость 1 и 2")
	var small := start.copy_position()
	var large := start.copy_position()
	_check(small.replay([2]) and small.queue.size() == 6 and small.queue.front() == 3 and small.bays == [0, 1, -1] and small.seats[2] == 1, "№14: одноместный уехал, но второй синий билет остался первым")
	_check(not small.stranded() and _solve(small).is_empty(), "№14: после одноместного решатель не находит выигрыша до формального поражения")
	_check(small.replay([3]) and small.bays == [0, 1, 3] and small.seats[3] == 1 and small.queue.front() == 4 and small.stranded(), "№14: двухместный с одним пассажиром перекрыл доступ сиреневому")
	_check(large.replay([3]) and large.queue.size() == 5 and large.queue.front() == 4 and large.bays == [0, 1, -1] and large.seats[3] == 2, "№14: двухместный забрал оба синих и оставил место для сиреневого")
	_check(_solve(large) == [4, 2] and large.replay([4, 2]) and large.complete(), "№14: сиреневый и одноместный завершают партию")


func _test_load() -> void:
	var shift_index := DispatchLevel.CAMPAIGN.find("res://levels/" + SHIFT)
	if shift_index != 11:
		_check(false, "Пересменка должна остаться рейсом №12")
		return
	for spec in [["open", [], {}, false], ["started", [0, 1], {}, false],
			["log", [0, 1, 2, 3, 4], {}, true], ["record", [], {SHIFT: 2}, true]]:
		var prefix := "user://test-factory-%d-%s" % [OS.get_process_id(), spec[0]]
		var runs := {}
		for i in range(12):
			runs[DispatchLevel.CAMPAIGN[i].get_file()] = []
		runs[SHIFT] = spec[1]
		var active := "02-rush-hour.json"
		var file := FileAccess.open(prefix + "-1.json", FileAccess.WRITE)
		file.store_string(JSON.stringify({"version": 2, "revision": 1, "active": active,
			"runs": runs, "attempts": {SHIFT: {"undos": 1}}, "best_stars": spec[2], "sound_enabled": false}))
		file.close()
		var progress := CampaignProgress.new(prefix)
		progress.load_saved()
		_check(progress.active == active and not progress.sound_enabled and progress.attempts[SHIFT].undos == 1 and progress.runs[SHIFT].size() == spec[1].size() and progress.best_stars.size() == spec[2].size() and int(progress.best_stars.get(SHIFT, 0)) == int(spec[2].get(SHIFT, 0)), "Миграция %s не меняет старую партию и настройки" % spec[0])
		_check(progress.runs.has(RELAY) == spec[3] and not progress.runs.has(EXPRESS), "Доступ №13/14 после загрузки %s" % spec[0])
		for slot in range(2):
			DirAccess.remove_absolute("%s-%d.json" % [prefix, slot])


func _run() -> void:
	_test_queue_relay()
	_test_blue_capacity()
	_test_load()
	if failures == 0:
		print("№13: ранний зелёный не продолжить; №14: одноместный — 6 билетов, решения нет; двухместный — 5 билетов, место для сиреневого, решение; миграция №12 проверена.")
	quit(1 if failures else 0)
