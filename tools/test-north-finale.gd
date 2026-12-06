extends SceneTree

const Search := preload("res://dispatch/route_search.gd")
const Scene := preload("res://dispatch/first_dispatch.tscn")
const R29 := "29-early-berth.json"
const R30 := "30-three-cities.json"
const PLAN := [0, 1, 2, 3, 4, 5]
var failures := 0
var station: Control
var page: Control
var prefix := "user://test-north-finale-%d" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr(description)


func solve(r: DispatchRoute) -> Array[int]:
	var search := Search.new(r)
	while not search.finished:
		search.step()
	return search.solution


func check29(r: DispatchRoute) -> void:
	check(r.replay([0]) and r.bays == [0, -1, -1] and r.clearance(3) == -1 and r.clearance(1) == -1 and r.clearance(2) == -1, "29: green opens plum, both candidates open")
	var red := r.copy_position()
	var blue := r.copy_position()
	check(red.replay([1]) and blue.replay([2]) and red.bays == [0, 1, -1] and blue.bays == [0, 2, -1] and red.queue == blue.queue and red.seats == blue.seats,
		"29: equal free bays and unchanged tickets/seats; only the waiting candidate differs")
	check(red.replay([3]) and red.bays == [-1, -1, -1] and red.queue == [4] and red.seats == [1, 1, 0, 2] and solve(red) == [2],
		"29: plum-red-plum boards with red already waiting; three buses leave, blue can finish")
	check(solve(blue).is_empty(), "29: after choosing blue there is no winning continuation")
	var plum_first := r.copy_position()
	check(plum_first.replay([3, 1, 2]) and plum_first.complete(), "29: plum before either candidate is a separate winning order")
	var red_too_late := blue.copy_position()
	check(blue.replay([3]) and blue.bays == [0, 2, 3] and blue.queue.front() == 1 and blue.seats[3] == 1 and blue.stranded(),
		"29: on the blue branch, plum boards just one; no free bay for the red ticket")
	check(red_too_late.replay([1]) and red_too_late.stranded() and solve(red_too_late).is_empty() and r.bays == [0, -1, -1],
		"29: the other possible third move cannot save blue branch or mutate shared fork")


func check30(r: DispatchRoute) -> void:
	check(r.replay([0]) and r.bays == [0, -1, -1] and r.clearance(1) == -1 and r.clearance(4) == -1 and r.clearance(2) != -1 and r.clearance(3) != -1 and r.clearance(5) != -1,
		"30: first fork, two green/red exits; first red ticket, two useful lines blocked by green")
	var wrong := r.copy_position()
	var right := r.copy_position()
	check(wrong.replay([4]) and wrong.seats[4] == 1 and wrong.clearance(5) == -1 and wrong.clearance(2) != -1 and wrong.clearance(3) != -1 and solve(wrong).is_empty(),
		"30: big red boards now but opens the wrong line (small green), no viable continuation")
	check(right.replay([1]) and right.clearance(2) == -1 and right.clearance(3) == -1 and right.clearance(5) != -1 and right.bays == [0, 1, -1] and right.queue.front() == 1,
		"30: clearing green opens separate short-red and two-seat blue rays, leaves first ticket unchanged")
	var too_early := right.copy_position()
	check(too_early.replay([3]) and too_early.stranded(), "30: the cleared blue line cannot be used before short red")
	check(right.replay([2]) and right.bays == [0, 1, -1] and right.queue == [2, 3, 4, 5, 6, 7, 8, 9] and right.seats == [1, 0, 1, 0, 0, 0],
		"30: short red leaves; remembered blue ray is now the only winning exit")
	var late_wrong := right.copy_position()
	check(late_wrong.replay([4]) and late_wrong.stranded() and solve(right) == [3, 4, 5], "30: big red on the last bay cannot collect the circle")
	check(right.replay([3]) and right.bays == [-1, 1, -1] and right.seats == [2, 1, 1, 2, 0, 0] and right.queue == [6, 7, 8, 9],
		"30: circle/triangle/square/circle board, plum and blue depart, one green seat remains")
	check(right.replay([4]) and right.bays == [-1, -1, -1] and right.clearance(5) == -1 and right.queue == [9] and right.replay([5]) and right.complete(),
		"30: red completes waiting green and opens last short green; last ticket leaves")
	check(r.bays == [0, -1, -1] and r.clearance(3) != -1, "30: independent copies never touch original")


func open() -> void:
	station = Scene.instantiate()
	page = station.get_node("Dispatch")
	page.progress = CampaignProgress.new(prefix)
	root.add_child(station)
	await process_frame


func tap(bus: int) -> void:
	var board: Control = page.parking
	var point: Vector2 = board.get_global_transform_with_canvas() * ((Vector2(page.route.layout.rear[bus]) + Vector2(0.5, 0.5)) * (board.size.x / page.route.layout.grid.x))
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.pressed = pressed
		root.push_input(event, true)
	for i in range(400):
		if not page.get_node("Routes").disabled:
			break
		await process_frame
	check(not page.route.parking.has(bus), "Interface accepts touch for bus %d" % (bus + 1))


func play(hint: bool) -> void:
	if hint:
		page.get_node("Hint").pressed.emit()
		for i in range(120):
			if int(page.progress.current_counters().get("hints", 0)) == 1:
				break
			await process_frame
	for bus in PLAN:
		await tap(bus)


func award(stars: int, record: int) -> void:
	check(page.get_node("Result").visible and page.get_node("Result/Title").text == "Кампания пройдена" and page.get_node("Result/Cities").text == "Авторские рейсы: 30 из 30", "Whole campaign completed, distinct from rating")
	check(page.get_node("Result/Award").text.begins_with("Попытка") and page.get_node("Result/Award").text.ends_with("%d из 3" % stars), "Last-attempt rating is explicitly labeled")
	var best := page.get_node_or_null("Result/Record") as Label
	check(best != null and best.visible and best.text == "Рекорд рейса 30: %d из 3" % record and int(page.progress.best_stars.get(R30, 0)) == record, "Current rating and record coexist without overwriting each other")
	check(page.progress.endless_unlocked() and page.get_node("Result/Action").text == "Бесконечные рейсы", "Any win, including 2 of 3, grants endless")


func check_ui() -> void:
	var save := CampaignProgress.new(prefix)
	for path: String in DispatchLevel.CAMPAIGN:
		save.runs[path.get_file()] = []
	save.active = R30
	save.sound_enabled = false
	save.changed()
	await open()
	check(not page.progress.endless_unlocked(), "Opening final without a win does not grant endless")
	await play(true)
	award(2, 2)
	page.get_node("Result/Replay").pressed.emit()
	await play(false)
	award(3, 3)
	page.get_node("Result/Replay").pressed.emit()
	await play(true)
	award(2, 3)
	station.queue_free()
	await process_frame
	await open()
	award(2, 3)
	var schedule := page.get_node_or_null("Result/Schedule") as Button
	check(schedule != null and schedule.visible and schedule.text == "К расписанию", "Dedicated final schedule action")
	if schedule:
		schedule.pressed.emit()
		await process_frame
		var menu: PopupMenu = page.get_node("Routes").get_popup()
		check(menu.visible and menu.item_count == 34 and menu.get_item_id(menu.item_count - 1) == 10000, "Three groups, all 30 routes, endless row last")
		for i in range(30):
			var item := menu.get_item_index(i)
			check(item >= 0 and not menu.is_item_disabled(item), "Unlocked: %d" % (i + 1))
		menu.hide()
	page.get_node("Result/Action").pressed.emit()
	for i in range(2500):
		if page.jobs.is_empty():
			break
		OS.delay_msec(1)
		await process_frame
	check(page.progress.in_endless and page.progress.active == R30 and int(page.progress.best_stars.get(R30, 0)) == 3, "Final action opens separate endless mode without losing campaign record")
	station.queue_free()
	await process_frame
	for slot in range(2):
		DirAccess.remove_absolute("%s-%d.json" % [prefix, slot])


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2:
		for i in range(2):
			var layout := DispatchLevel.read_file(args[i])
			check(layout.error.is_empty(), layout.error)
			if layout.error.is_empty():
				if i == 0:
					check29(DispatchRoute.new(layout))
				else:
					check30(DispatchRoute.new(layout))
	else:
		var routes: Array = DispatchLevel.CAMPAIGN.duplicate()
		var registered: bool = routes.size() == 30 and routes[28].ends_with(R29) and routes[29].ends_with(R30)
		check(registered, "30 authored routes ending with 29 and 30")
		if registered:
			check29(DispatchRoute.new(DispatchLevel.read_file(routes[28])))
			check30(DispatchRoute.new(DispatchLevel.read_file(routes[29])))
			await check_ui()
	if failures == 0:
		print("29: identical vacancy, different waiters; 30: first geometry unlock and late chained boarding")
		if args.is_empty():
			print("Registered UI: wins 2->3->2, reload, both actions")
	quit(1 if failures else 0)
