extends SceneTree

const Scene := preload("res://dispatch/first_dispatch.tscn")
const Search := preload("res://dispatch/route_search.gd")
const Factory := preload("res://dispatch/generation/endless_factory.gd")
const PLAN := [0, 2, 3, 4, 1, 7, 6, 5, 8]
const OLD := "20-last-shift.json"
const NORTH := "21-circle-in-snow.json"
const FINAL := "22-deceptive-circle.json"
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
		check(saved.endless_unlocked() and page.get_node("Routes").disabled and page.route.moves < 5,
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
	var fork := new_route(FINAL)
	check(fork.replay([0]) and fork.queue.size() == 6 and fork.bays == [0, -1, -1] and fork.seats[0] == 1, "Shared northern fork")
	check(fork.clearance(1) == -1 and fork.clearance(2) == -1 and fork.clearance(3) != -1 and fork.clearance(4) != -1, "Two exits from a common position")
	var wrong := fork.copy_position()
	check(wrong.replay([1]) and wrong.queue.size() == 5 and wrong.bays == [0, 1, -1] and wrong.seats[1] == 1 and wrong.clearance(3) != -1 and solve(wrong).is_empty(), "Big blue boards one but opens no exit; no victory")
	var right := fork.copy_position()
	check(right.replay([2]) and right.queue.size() == 6 and right.bays == [0, 2, -1] and right.seats[2] == 0 and right.clearance(3) == -1 and solve(right) == [3, 4, 1], "Red boards nobody and opens the small blue; victory exists")
	check(right.replay([3]) and right.clearance(4) == -1 and right.queue.size() == 5 and right.bays == [0, 2, -1], "Small blue departs opening plum, leaving one bay")
	check(right.replay([4]) and right.bays == [-1, -1, -1] and right.queue.size() == 2, "Plum starts the triple departure")


func _run() -> void:
	check_design()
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
		await drive(bus, bus == 1)
	check(page.progress.best_stars[FINAL] == 3 and page.progress.endless_unlocked() and page.get_node("Result/Title").text == "Кампания пройдена", "New finale grants persistent access")
	page.progress.reset_run(FINAL)
	page.progress.best_stars.erase(FINAL) # The achievement does not depend on recalculating the current boundary.
	page.progress.changed()
	await close()
	await open()
	check(page.progress.endless_unlocked(), "An earned achievement remains valid without recomputed win evidence")
	await close()
	erase()
	if failures == 0:
		print("Northern routes: shared fork, first two clean wins, v3 migrations and atomic permanent entitlement passed")
	quit(1 if failures else 0)
