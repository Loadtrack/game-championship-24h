extends SceneTree

const Scene := preload("res://dispatch/first_dispatch.tscn")
const Search := preload("res://dispatch/route_search.gd")
const Factory := preload("res://dispatch/generation/endless_factory.gd")
const PLAN := [0, 2, 3, 4, 1, 7, 6, 5, 8]
const OLD := "20-last-shift.json"
const NORTH := "21-circle-in-snow.json"
const OLD_NORTH := "22-deceptive-circle.json"
const R23 := "23-crossing-tracks.json"
const R24 := "24-one-bay-two-shuttles.json"
const R25 := "25-two-red-tracks.json"
const R26 := "26-space-to-clear.json"
const R27 := "27-second-ticket.json"
const R28 := "28-one-seat-to-spare.json"
const R29 := "29-early-berth.json"
const FINAL := "30-three-cities.json"
var prefix := "user://north-v3-%d" % OS.get_process_id()
var failures := 0
var scene: Control
var page: Control


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func erase() -> void:
	for slot in range(2):
		DirAccess.remove_absolute("%s-%d.json" % [prefix, slot])


func v3(active: String, log: Array, stars: Dictionary, endless := {}) -> void:
	erase()
	var logs := {}
	for path: String in DispatchLevel.CAMPAIGN.slice(0, 20):
		logs[path.get_file()] = []
	logs[OLD] = log
	var file := FileAccess.open(prefix + "-1.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 3, "revision": 1, "active": active, "runs": logs,
		"attempts": {}, "best_stars": stars, "sound_enabled": false, "endless": endless, "in_endless": not endless.is_empty()}))


func open() -> void:
	scene = Scene.instantiate()
	page = scene.get_node("Dispatch")
	page.progress = CampaignProgress.new(prefix)
	root.add_child(scene)
	await process_frame


func close() -> void:
	scene.queue_free()
	await process_frame


func solve(r: DispatchRoute) -> Array[int]:
	var search := Search.new(r)
	while not search.finished:
		search.step()
	return search.solution


func new_route(path: String) -> DispatchRoute:
	return DispatchRoute.new(DispatchLevel.read_file("res://levels/" + path))


func state(r: DispatchRoute) -> Array:
	return [r.queue.duplicate(), r.parking.duplicate(), r.bays.duplicate(), r.seats.duplicate(), r.history.duplicate(true)]


func menu(index: int) -> void:
	page.get_node("Routes").get_popup().id_pressed.emit(index)


func button(path: String) -> void:
	page.get_node(path).pressed.emit()


func drive(bus: int, last := false) -> void:
	var board: Control = page.parking
	var at: Vector2 = board.get_global_transform_with_canvas() * ((Vector2(page.route.layout.rear[bus]) + Vector2(0.5, 0.5)) * (board.size.x / page.route.layout.grid.x))
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = pressed
		root.push_input(event, true)
	if last:
		var saved := CampaignProgress.new(prefix)
		saved.load_saved()
		check(saved.endless_unlocked() and page.get_node("Routes").disabled and page.route.moves < page.route.layout.rear.size(),
			"Achievement committed with accepted final departure, before animation")
	for frame in range(480):
		if not page.get_node("Routes").disabled:
			break
		await process_frame
	check(not page.route.parking.has(bus), "Touch accepted: #%d" % bus)


func check_design() -> void:
	var intro := new_route(NORTH)
	check(intro.clearance(0) == -1 and intro.clearance(1) != -1 and intro.replay([0]), "Visible blue exit blocks green")
	check(intro.queue == [2, 3, 4] and intro.bays == [-1, -1, -1] and intro.clearance(1) == -1, "Blue takes the pair and opens the green exit")
	var fork := new_route(OLD_NORTH)
	check(fork.replay([0]) and fork.queue.size() == 6 and fork.bays == [0, -1, -1] and fork.seats[0] == 1, "Shared northern fork")
	check(fork.clearance(1) == -1 and fork.clearance(2) == -1 and fork.clearance(3) != -1 and fork.clearance(4) != -1, "Two exits from a common position")
	var wrong := fork.copy_position()
	check(wrong.replay([1]) and wrong.queue.size() == 5 and wrong.bays == [0, 1, -1] and wrong.seats[1] == 1 and wrong.clearance(3) != -1 and solve(wrong).is_empty(), "Big blue boards one but opens no exit; no victory")
	var right := fork.copy_position()
	check(right.replay([2]) and right.queue.size() == 6 and right.bays == [0, 2, -1] and right.seats[2] == 0 and right.clearance(3) == -1 and solve(right) == [3, 4, 1], "Red boards nobody and opens the small blue; victory exists")
	check(right.replay([3]) and right.clearance(4) == -1 and right.queue.size() == 5 and right.bays == [0, 2, -1], "Small blue departs opening plum, leaving one bay")
	check(right.replay([4]) and right.bays == [-1, -1, -1] and right.queue.size() == 2, "Plum starts the triple departure")


func check_previous_boundary(count: int, winning_log: Array, won: bool, include_record: bool = true) -> void:
	erase()
	var saves := CampaignProgress.new(prefix)
	var early := "14-paired-tickets.json"
	var old_finale: String = DispatchLevel.CAMPAIGN[count - 1].get_file()
	var next: String = DispatchLevel.CAMPAIGN[count].get_file()
	var locked: String = DispatchLevel.CAMPAIGN[count + 1].get_file()
	for path: String in DispatchLevel.CAMPAIGN.slice(0, count):
		saves.runs[path.get_file()] = []
	saves.active = early if won else old_finale
	saves.best_stars[early] = 3
	saves.earned_endless = won
	saves.sound_enabled = false
	saves.runs[old_finale] = ([] if include_record else winning_log) if won else winning_log.slice(0, 2)
	if won and include_record:
		saves.best_stars[old_finale] = 3
	saves.changed()
	await open()
	check(page.progress.active == saves.active and page.progress.best_stars.size() == saves.best_stars.size() and page.progress.endless_unlocked() == won,
		"Previous v4: keep active, records and achievement")
	for id in saves.best_stars:
		check(int(page.progress.best_stars.get(id, 0)) == saves.best_stars[id], "Previous v4: unchanged record for " + id)
	check(page.progress.runs.has(next) == won and not page.progress.runs.has(locked), "Previous v4: confirmed victory opens exactly one route")
	if not won:
		var previous := new_route(old_finale)
		previous.replay(winning_log.slice(0, 2))
		check(state(previous) == state(page.route), "Previous v4: active unfinished finale keeps boarding and undo")
	await close()


func _run() -> void:
	check_design()
	await check_previous_boundary(22, [0, 2, 3, 4, 1], true)
	await check_previous_boundary(22, [0, 2, 3, 4, 1], true, false)
	await check_previous_boundary(22, [0, 2, 3, 4, 1], false)
	await check_previous_boundary(24, [0, 1, 2, 3, 4], true)
	await check_previous_boundary(24, [0, 1, 2, 3, 4], true, false)
	await check_previous_boundary(24, [0, 1, 2, 3, 4], false)
	await check_previous_boundary(26, [0, 1, 2, 3, 4, 5], true)
	await check_previous_boundary(26, [0, 1, 2, 3, 4, 5], true, false)
	await check_previous_boundary(26, [0, 1, 2, 3, 4, 5], false)
	await check_previous_boundary(28, [0, 1, 2, 4, 5, 3], true)
	await check_previous_boundary(28, [0, 1, 2, 4, 5, 3], true, false)
	await check_previous_boundary(28, [0, 1, 2, 4, 5, 3], false)
	var early := "14-paired-tickets.json"
	v3(early, [], {OLD: 2, early: 3})
	await open()
	check(page.progress.active == early and page.progress.best_stars[OLD] == 2 and page.progress.endless_unlocked() and page.progress.runs.has(NORTH), "V3 record with a reset old final grants both; active author retained")
	await close()
	await open()
	check(page.progress.endless_unlocked(), "Migrated achievement persists after reload")
	await close()
	v3(early, PLAN, {})
	await open()
	check(page.progress.endless_unlocked() and page.progress.runs.has(NORTH), "Winning v3 journal without stars is proof")
	await close()
	var e := Factory.build(23317, 15, [])
	check(not e.has("error"), "Deterministic endless fixture")
	e.recent.append(e.key)
	var saved_board := DispatchRoute.new(DispatchLevel.from_data(e.layout))
	e.log = solve(saved_board).slice(0, 2)
	check(saved_board.replay(e.log), "Two exits in old endless fixture")
	v3(early, PLAN, {OLD: 3}, e)
	await open()
	check(page.progress.in_endless and page.progress.endless_unlocked() and page.progress.runs.has(NORTH) and state(page.route) == state(saved_board) and page.get_node("Undo").visible, "Full endless position and undo restored independently of new finale")
	menu(20)
	check(page.level == 20 and page.parking.winter and page.progress.endless_unlocked(), "New route can be selected later")
	menu(10000)
	check(page.progress.in_endless and state(page.route) == state(saved_board), "Retained access restores unchanged endless position")
	await close()
	# A valid legacy endless run proves the entitlement even without stars or a winning author log.
	v3(early, [], {}, e)
	await open()
	check(page.progress.in_endless and page.progress.endless_unlocked() and state(page.route) == state(saved_board), "Running legacy endless alone proves entitlement")
	await close()
	v3(early, [], {}, e)
	var file := FileAccess.open(prefix + "-1.json", FileAccess.READ_WRITE)
	var inactive: Dictionary = JSON.parse_string(file.get_as_text())
	inactive.in_endless = false
	file.resize(0)
	file.seek(0)
	file.store_string(JSON.stringify(inactive))
	file.close()
	await open()
	check(not page.progress.in_endless and page.progress.endless_unlocked() and page.progress.active == early, "Inactive legacy endless alone proves entitlement without changing mode")
	await close()
	v3(OLD, [], {})
	await open()
	check(not page.progress.endless_unlocked() and not page.progress.runs.has(NORTH), "Open old finale alone is not proof")
	await close()
	v3(OLD, PLAN.slice(0, 2), {})
	await open()
	var before := new_route(OLD)
	before.replay(PLAN.slice(0, 2))
	check(not page.progress.endless_unlocked() and state(page.route) == state(before), "Incomplete old finale survives and is locked")
	for bus in PLAN.slice(2):
		await drive(bus)
	check(not page.progress.endless_unlocked() and page.progress.runs.has(NORTH) and page.get_node("Result/Action").text == "В Северный · рейс 21", "Fresh win at 20 opens 21 only")
	button("Result/Action")
	for bus in [0, 1, 2]:
		await drive(bus)
	check(page.progress.best_stars[NORTH] == 3 and not page.progress.endless_unlocked(), "Intro clean win opens 22, not endless")
	button("Result/Action")
	for bus in [0, 2, 3, 4, 1]:
		await drive(bus)
	check(page.progress.best_stars[OLD_NORTH] == 3 and not page.progress.endless_unlocked() and page.get_node("Result/Action").text == "Следующий рейс · 23", "Old northern finale opens 23 only in a fresh expanded campaign")
	button("Result/Action")
	for bus in [0, 1, 2, 3]:
		await drive(bus)
	check(page.progress.best_stars[R23] == 3 and not page.progress.endless_unlocked() and page.get_node("Result/Action").text == "Следующий рейс · 24", "23 clean win opens 24, not endless")
	button("Result/Action")
	for bus in [0, 1, 2]:
		await drive(bus)
	var between := state(page.route)
	await close()
	await open()
	check(page.progress.active == R24 and state(page.route) == between and page.get_node("Undo").visible and not page.progress.endless_unlocked(), "24 between short shuttles survives reload")
	for bus in [3, 4]:
		await drive(bus)
	check(page.progress.best_stars[R24] == 3 and not page.progress.endless_unlocked() and page.get_node("Result/Action").text == "Следующий рейс · 25", "Former finale opens 25, not endless")
	button("Result/Action")
	for bus in [0, 1, 3, 4, 2]:
		await drive(bus)
	check(page.progress.best_stars[R25] == 3 and not page.progress.endless_unlocked() and page.get_node("Result/Action").text == "Следующий рейс · 26", "25 clean win opens 26, not endless")
	button("Result/Action")
	for bus in [0, 1, 2, 3]:
		await drive(bus)
	var clearing := state(page.route)
	await close()
	await open()
	check(page.progress.active == R26 and state(page.route) == clearing and page.route.bays == [3, -1, -1] and page.route.clearance(4) == -1 and page.route.clearance(5) == 0,
		"26 restored during clearing: same bays and same available arrow")
	for bus in [4, 5]:
		await drive(bus)
	check(page.progress.best_stars[R26] == 3 and not page.progress.endless_unlocked() and page.get_node("Result/Action").text == "Следующий рейс · 27", "26 clean win opens 27, not endless")
	button("Result/Action")
	for bus in [0, 1, 3, 4, 2]:
		await drive(bus)
	check(page.progress.best_stars[R27] == 3 and not page.progress.endless_unlocked() and page.get_node("Result/Action").text == "Следующий рейс · 28", "27 clean win opens 28, not endless")
	button("Result/Action")
	for bus in [0, 1]:
		await drive(bus)
	var rescue := state(page.route)
	await close()
	await open()
	check(page.progress.active == R28 and state(page.route) == rescue and page.route.seats == [1, 1, 0, 0, 0, 0], "28 restored at rescue fork; both buses still half-full")
	for bus in [2, 4, 5, 3]:
		await drive(bus)
	var counters: Dictionary = page.progress.attempts.get(R28, {})
	var log: Array = page.progress.runs.get(R28, [])
	check(log.map(func(bus): return int(bus)) == [0, 1, 2, 4, 5, 3] and int(counters.get("hints", 0)) == 0
		and int(counters.get("undos", 0)) == 0, "Risky then rescue path won without undo or hints: %s %s" % [log, counters])
	check(page.progress.best_stars[R28] == 3 and not page.progress.endless_unlocked() and page.get_node("Result/Action").text == "Следующий рейс · 29", "28 clean win opens 29, not endless")
	button("Result/Action")
	for bus in [0, 1, 3, 2]:
		await drive(bus)
	check(page.progress.best_stars[R29] == 3 and not page.progress.endless_unlocked() and page.get_node("Result/Action").text == "Следующий рейс · 30", "29 clean win opens 30, not endless")
	button("Result/Action")
	for bus in [0, 1, 2, 3, 4, 5]:
		await drive(bus, bus == 5)
	check(page.progress.best_stars[FINAL] == 3 and page.progress.endless_unlocked() and page.get_node("Result/Title").text == "Кампания пройдена", "New finale grants persistent access")
	check(page.get_node("Result/Cities").text == "Авторские рейсы: 30 из 30", "Finale shows the current campaign total")
	page.progress.reset_run(FINAL)
	page.progress.best_stars.erase(FINAL) # The achievement does not depend on recalculating the current boundary.
	page.progress.changed()
	await close()
	await open()
	check(page.progress.endless_unlocked(), "An earned achievement remains valid without recomputed win evidence")
	await close()
	erase()
	if failures == 0:
		print("Northern routes: v3/v4 upgrades, clean wins #21–30, replay during shuttling, clearing and rescue and atomic permanent entitlement passed")
	quit(1 if failures else 0)
