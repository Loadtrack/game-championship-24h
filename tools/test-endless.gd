extends SceneTree

const Scene := preload("res://dispatch/first_dispatch.tscn")
const Factory := preload("res://dispatch/generation/endless_factory.gd")
const Generator := preload("res://dispatch/generation/level-generator.gd")
var failures := 0
var screen: Control
var scene: Control
var prefix := "user://test-endless-%d" % OS.get_process_id()
var last: String = DispatchLevel.CAMPAIGN.back().get_file()
var plan := [0, 2, 3, 4, 1, 7, 6, 5, 8]


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr(label)


func old_save(log: Array, selected: String, best: Dictionary) -> void:
	for slot in range(2):
		DirAccess.remove_absolute("%s-%d.json" % [prefix, slot])
	var runs := {}
	for path: String in DispatchLevel.CAMPAIGN:
		runs[path.get_file()] = []
	runs[last] = log
	var file := FileAccess.open(prefix + "-1.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 2, "revision": 1, "runs": runs, "active": selected,
		"best_stars": best, "attempts": {}, "sound_enabled": false}))


func open() -> void:
	scene = Scene.instantiate()
	screen = scene.get_node("Dispatch")
	screen.progress = CampaignProgress.new(prefix)
	root.add_child(scene)
	await process_frame
	screen.generation_rng.seed = 59193


func close() -> void:
	scene.queue_free()
	await process_frame


func menu(index: int) -> void:
	screen.get_node("Routes").get_popup().id_pressed.emit(index)


func menu_has_endless() -> bool:
	return screen.get_node("Routes").get_popup().get_item_index(10000) >= 0


func wait_idle() -> void:
	for i in range(2500):
		if screen.jobs.is_empty():
			return
		OS.delay_msec(1)
		await process_frame
	check(false, "Generation did not finish")


func touch(bus: int) -> void:
	var b: Control = screen.parking
	var at: Vector2 = b.get_global_transform_with_canvas() * ((Vector2(screen.route.layout.rear[bus]) + Vector2(0.5, 0.5)) * (b.size.x / screen.route.layout.grid.x))
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = pressed
		root.push_input(event, true)
	for i in range(400):
		if not screen.get_node("Routes").disabled:
			break
		await process_frame
	check(not screen.route.parking.has(bus), "Tap dispatches the bus")


func snapshot() -> Array:
	var r: DispatchRoute = screen.route
	return [r.parking.duplicate(), r.queue.duplicate(), r.bays.duplicate(), r.seats.duplicate(), r.history.duplicate(true)]


func losing_path(r: DispatchRoute) -> Array[int]:
	if not r.bays.has(DispatchRoute.EMPTY):
		return []
	for bus in r.parking:
		if r.clearance(bus) != DispatchRoute.EMPTY:
			continue
		var next := r.copy_position()
		next.dock(bus, false)
		next.settle_boarding()
		if next.stranded():
			return [bus]
		var suffix := losing_path(next)
		if not suffix.is_empty():
			suffix.push_front(bus)
			return suffix
	return []


func _run() -> void:
	old_save([], last, {})
	await open()
	check(not menu_has_endless(), "Unlocked finale is not a win")
	await close()
	old_save(plan.slice(0, 2), last, {})
	await open()
	check(not menu_has_endless() and screen.route.moves == 2, "V2 unfinished finale still locked; move history restored")
	for bus in plan.slice(2):
		await touch(bus)
	check(menu_has_endless() and screen.get_node("Result/Action").text == "Бесконечные рейсы", "Winning the campaign exposes both entries")
	await close()
	var selected: String = DispatchLevel.CAMPAIGN[13].get_file()
	old_save(plan, selected, {last: 2, selected: 3})
	await open()
	check(menu_has_endless() and screen.progress.active == selected and screen.progress.best_stars[last] == 2, "V2 already won unlocks inline without changing selection or record")
	menu(10000)
	check(screen.preparing and not screen.get_node("Routes").disabled, "Preparation leaves schedule interactive")
	menu(0)
	await wait_idle()
	check(not screen.progress.in_endless and screen.level == 0 and screen.progress.endless.is_empty(), "Canceled worker cannot publish a late result")
	menu(10000)
	await wait_idle()
	if not screen.progress.in_endless:
		check(false, "Cannot enter endless")
		quit(1)
		return
	var first: Dictionary = screen.progress.endless.layout.duplicate(true)
	var key: String = screen.progress.endless.key
	var flipped: Dictionary = first.duplicate(true)
	var rotated: Dictionary = first.duplicate(true)
	for bus in flipped.buses:
		bus.rear[0] = 5 - bus.rear[0]
		bus.direction = {"left": "right", "right": "left"}.get(bus.direction, bus.direction)
	for bus in rotated.buses:
		bus.rear = [5 - bus.rear[1], bus.rear[0]]
		bus.direction = {"up": "right", "right": "down", "down": "left", "left": "up"}[bus.direction]
	check(Factory.geometry_key(DispatchLevel.from_data(flipped)) == key and Factory.geometry_key(DispatchLevel.from_data(rotated)) == key,
		"D4 equivalence transforms arrows with the field")
	var path := Generator.solve(screen.route).solution
	for bus in path.slice(0, 2):
		await touch(bus)
	var middle := snapshot()
	screen.progress.endless.factory_version = 90
	screen.progress.changed()
	await close()
	await open()
	check(screen.progress.in_endless and snapshot() == middle and screen.progress.endless.layout == JSON.parse_string(JSON.stringify(first)) and screen.get_node("Undo").visible,
		"Restart replays frozen layout from another generator version and reconstructs undo")
	menu(13)
	check(not screen.progress.in_endless and screen.progress.active == selected, "Campaign remains selectable")
	menu(10000)
	check(snapshot() == middle and screen.progress.active == selected, "Returning restores the same in-progress generated route")
	screen.get_node("Undo").pressed.emit()
	check(screen.route.moves == 1 and screen.progress.endless.log.size() == 1, "Undo after load commits to endless only")
	for bus in path.slice(1):
		await touch(bus)
	check(screen.route.complete() and screen.progress.endless.stars == 2, "Win after undo uses usual stars")
	var pressed: Signal = screen.get_node("Result/Action").pressed
	pressed.emit()
	pressed.emit()
	await wait_idle()
	check(screen.progress.endless.number == 2 and screen.progress.endless.key != key and screen.progress.endless.recent.size() == 2,
		"Double next advances exactly once, different geometry")
	var bad := losing_path(screen.route)
	check(not bad.is_empty(), "An accepted fallible route has a loss")
	for bus in bad:
		await touch(bus)
	check(screen.route.stranded(), "Ordinary loss is reachable")
	screen.get_node("Result/Analyze").pressed.emit()
	for i in range(500):
		if screen.get_node("Result/Review/Return").is_visible_in_tree():
			break
		await process_frame
	check(screen.get_node("Result/Review/Return").is_visible_in_tree(), "Loss review works with the generated layout and log")
	screen.get_node("Result/Review/Back").pressed.emit()
	var bad_key: String = screen.progress.endless.key
	screen.get_node("Result/Replay").pressed.emit()
	check(screen.progress.endless.key == bad_key and screen.route.moves == 0 and screen.progress.endless.counters.is_empty(), "Loss replay keeps the geometry")
	screen.get_node("Hint").pressed.emit()
	for i in range(500):
		if not screen.search:
			break
		await process_frame
	check(screen.get_node("HintCard").visible and screen.progress.endless.counters.get("hints") == 1 and screen.route.moves == 0,
		"Generated route has a nonmutating explanatory hint")
	check(screen.progress.runs.size() == DispatchLevel.CAMPAIGN.size() and screen.progress.best_stars.size() == 2 and screen.progress.best_stars[last] == 2 and screen.progress.best_stars[selected] == 3, "Authored schedule and stars remain separate")
	await close()
	for slot in range(2):
		DirAccess.remove_absolute("%s-%d.json" % [prefix, slot])
	if failures == 0:
		print("Endless: old data, intro, thread cancel, D4, two exits, relaunch, undo, double next, loss/replay/hint passed")
	quit(1 if failures else 0)
