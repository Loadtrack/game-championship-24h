extends SceneTree

const Search := preload("res://dispatch/route_search.gd")
const SCENE := preload("res://dispatch/first_dispatch.tscn")
const PAIR := "У перрона одно место. Этот синий заберёт двух первых пассажиров и сразу уедет."
const EXITS := "Зелёный освободит выезд красному."
var failures := 0
var page: Control
var station: Control
var prefix: String

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		printerr(text)

func state() -> Array:
	var r: DispatchRoute = page.route
	return [r.parking.duplicate(), r.queue.duplicate(), r.bays.duplicate(), r.seats.duplicate(), r.moves, r.history.duplicate(true), page.progress.runs[page.progress.active].duplicate()]

func _solve(r: DispatchRoute) -> Array[int]:
	var s := Search.new(r)
	while not s.finished:
		s.step()
	return s.solution

func open(level: int, log: Array) -> void:
	prefix = "user://test-expl-%d-%d" % [OS.get_process_id(), level]
	var seed := CampaignProgress.new(prefix)
	seed.sound_enabled = false
	for i in range(level):
		seed.runs[DispatchLevel.CAMPAIGN[i].get_file()] = []
	seed.active = DispatchLevel.CAMPAIGN[level - 1].get_file()
	seed.runs[seed.active] = log
	seed.changed()
	await resume()

func resume() -> void:
	station = SCENE.instantiate()
	page = station.get_node("Dispatch")
	page.progress = CampaignProgress.new(prefix)
	root.add_child(station)
	await process_frame

func close(delete := false) -> void:
	station.queue_free()
	await process_frame
	if delete:
		for i in range(2):
			DirAccess.remove_absolute("%s-%d.json" % [prefix, i])

func ask(expected: String, bus: int) -> void:
	var previous := state()
	var count: int = page.progress.attempts.get(page.progress.active, {}).get("hints", 0)
	page.get_node("Hint").pressed.emit()
	for i in range(180):
		await process_frame
		if page.search == null:
			break
	check(page.search == null, "Short hint search completed")
	check(page.progress.attempts.get(page.progress.active, {}).get("hints", 0) == count + 1, "Exactly one request counted")
	check(page.parking.hinted_bus == bus and state() == previous, "Highlight only; no position, history or log mutation")
	var note = page.get_node_or_null("HintCard/Explanation")
	check(note != null and (note.is_visible_in_tree() and note.text == expected if not expected.is_empty() else not note.is_visible_in_tree()), "Expected visible explanation: %s" % expected)

func tap(bus: int) -> void:
	var board: Control = page.get_node("Parking")
	var at: Vector2 = board.get_global_transform_with_canvas() * ((Vector2(page.route.layout.rear[bus]) + Vector2(0.5, 0.5)) * (board.size.x / page.route.layout.grid.x))
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = pressed
		root.push_input(event, true)
	for i in range(480):
		if not page.get_node("Routes").disabled:
			break
		await process_frame
	check(not board.route.parking.has(bus) and not page.get_node("Routes").disabled, "Highlighted bus is tappable and move settled")

func _run() -> void:
	await open(14, [0, 1])
	var start: DispatchRoute = page.route.copy_position()
	var small := start.copy_position()
	var large := start.copy_position()
	check(start.bays.count(DispatchRoute.EMPTY) == 1 and start.layout.tickets[start.queue[0]] == start.layout.tickets[start.queue[1]], "One slot and paired tickets")
	check(small.replay([2]) and large.replay([3]), "Both blue exits initially permitted")
	check(start.queue.size() - small.queue.size() == 1 and start.queue.size() - large.queue.size() == 2 and not large.bays.has(3), "Only the suggested comparison takes both, then the large blue leaves")
	await ask(PAIR, 3)
	var card: Control = page.get_node_or_null("HintCard")
	var has_card := card != null
	if card:
		await process_frame
		check(not card.get_global_rect().intersects(page.parking.get_global_rect()), "Hint never overlaps the board")
	await tap(3)
	check(page.route.queue == large.queue and page.route.bays == large.bays and page.route.seats == large.seats, "Actual boarding matches the trial")
	check(card == null or not card.visible, "Text disappears after a move")
	page.get_node("Undo").pressed.emit()
	check(card == null or not card.visible, "Text not resurrected by undo")
	await ask(PAIR, 3)
	await close()
	await resume()
	check((not page.get_node("HintCard").visible if has_card else true) and page.route.queue == start.queue, "Restart restores position, not transient text")
	await ask(PAIR, 3)
	await close(true)
	await open(14, [1, 0])
	await ask(PAIR, 3)
	for bus in [3, 4, 2]:
		await tap(bus)
	check(page.route.complete() and page.get_node("Result/Award").text.ends_with("2 из 3"), "One hint removes only the independent star")
	check(page.get_node("Result/Replay").is_visible_in_tree(), "Replay is available after victory")
	page.get_node("Result/Replay").pressed.emit()
	check(page.route.moves == 0 and not page.get_node("HintCard").visible and page.parking.hinted_bus == DispatchRoute.EMPTY, "Replay resets the route and clears hint UI")
	check(page.progress.attempts.get(page.progress.active, {}).get("hints", 0) == 0, "Replay starts a fresh attempt")
	for bus in [0, 1]:
		await tap(bus)
	await ask(PAIR, 3)
	await close(true)
	await open(16, [])
	var green: DispatchRoute = page.route.copy_position()
	var plum: DispatchRoute = page.route.copy_position()
	check(green.clearance(2) != DispatchRoute.EMPTY and green.replay([0]) and green.clearance(2) == DispatchRoute.EMPTY and not _solve(green).is_empty(), "Green actually opens red and can win")
	check(plum.replay([1]) and not _solve(plum).is_empty(), "Plum branch can also win")
	await ask(EXITS, 0)
	await close(true)
	await open(18, [0, 3])
	await ask("", DispatchRoute.EMPTY)
	check(page.status == "Пути нет · отмените ход", "Unchanged dead-end message")
	await tap(2)
	page.get_node("Result/Analyze").pressed.emit()
	for i in range(180):
		await process_frame
		if page.get_node("Result/Review/Return").is_visible_in_tree():
			break
	check(page.get_node("Result/Review/Title").text == "Ошибка на ходу 2", "Loss review points to the purple exit")
	await close(true)
	print("№14: %s\n№16: %s\n№18: %s" % [PAIR, EXITS, "Пути нет · отмените ход"])
	await process_frame
	quit(1 if failures else 0)
