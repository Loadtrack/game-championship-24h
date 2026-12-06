extends SceneTree

const Search := preload("res://dispatch/route_search.gd")
const SUNSET := "10-sunset.json"
const FACTORY := "11-factory-gate.json"
const SHIFT := "12-shift-change.json"
const SUNSET_WIN := [6, 7, 5, 1, 0, 3, 4, 2]
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func _fixture(suffix: String, moves: Array, stars: Dictionary, current := SUNSET) -> CampaignProgress:
	var prefix := "user://test-cities-%d-%s" % [OS.get_process_id(), suffix]
	var runs := {}
	for i in range(10):
		runs[DispatchLevel.CAMPAIGN[i].get_file()] = []
	runs[SUNSET] = moves
	var payload := {"version": 2, "revision": 1, "active": current, "runs": runs,
		"attempts": {SUNSET: {"hints": 1}}, "best_stars": stars, "sound_enabled": false}
	var file := FileAccess.open(prefix + "-1.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(payload))
	file.close()
	var progress := CampaignProgress.new(prefix)
	progress.load_saved()
	return progress


func _solve(route: DispatchRoute) -> Array[int]:
	var search := Search.new(route)
	while not search.finished:
		search.step()
	return search.solution


func _run() -> void:
	var partial := _fixture("partial", [6], {"01-first-dispatch.json": 3})
	_check(partial.active == SUNSET and partial.runs[SUNSET].size() == 1 and int(partial.runs[SUNSET].front()) == 6 and not partial.runs.has(FACTORY), "Незавершённый Закат не открывает Заводской")
	_check(partial.attempts[SUNSET].hints == 1 and not partial.sound_enabled, "Настройки и события старой партии сохраняются")
	var won := _fixture("winning-log", SUNSET_WIN, {}, "01-first-dispatch.json")
	_check(won.runs.has(FACTORY) and not won.runs.has(SHIFT) and won.active == "01-first-dispatch.json", "Завершённый журнал без записи звёзд открывает №11 даже из другого рейса")
	var record := _fixture("record", [], {SUNSET: 2, "01-first-dispatch.json": 3})
	var reload := CampaignProgress.new(record.prefix)
	reload.load_saved()
	_check(reload.best_stars == record.best_stars and reload.best_stars.get(SUNSET) == 2 and reload.runs.has(FACTORY) and reload.runs[SUNSET].is_empty(), "Рекорд завершённого Заката открывает №11 даже после сброса его текущей партии")
	for progress in [partial, won, record]:
		for slot in range(2):
			DirAccess.remove_absolute("%s-%d.json" % [progress.prefix, slot])

	var gate := DispatchRoute.new(DispatchLevel.read_file(DispatchLevel.CAMPAIGN[10]))
	_check(gate.clearance(0) != DispatchRoute.EMPTY and gate.replay([1]) and gate.clearance(0) == DispatchRoute.EMPTY, "У Проходной именно зелёный открывает путь синему")
	_check(gate.replay([0, 2, 3]) and gate.complete(), "Решение Проходной после чтения двух синих билетов")

	var layout := DispatchLevel.read_file(DispatchLevel.CAMPAIGN[11])
	var route := DispatchRoute.new(layout)
	_check(route.replay([0, 1]) and route.bays == [0, 1, -1] and route.seats == [1, 1, 0, 0, 0], "После двух посадок одно место свободно")
	_check(route.clearance(2) == DispatchRoute.EMPTY and route.clearance(3) == DispatchRoute.EMPTY, "На развилке оба выезда свободны")
	var bad := DispatchRoute.new(layout)
	_check(bad.replay([0, 1, 3]) and bad.stranded() and _solve(bad).is_empty(), "Сиреневый занимает третье место: решения нет")
	var good := DispatchRoute.new(layout)
	_check(good.replay([0, 1, 2]) and good.bays == [-1, 1, -1] and _solve(good) == [3, 4], "Зелёный челнок выпустил красный и оставил путь к победе")
	var premature := DispatchRoute.new(layout)
	_check(premature.replay([3]) and _solve(premature).is_empty(), "Сиреневый лишает решения даже до заполнения перрона")
	if failures == 0:
		print("Проверены миграция Заката, рекорды, развилка Пересменки и обе ветви решателя.")
	quit(1 if failures else 0)
