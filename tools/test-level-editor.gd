extends SceneTree

const Draft := preload("res://dispatch/editor/draft.gd")
const Factory := preload("res://dispatch/generation/endless_factory.gd")
const Scene := preload("res://dispatch/first_dispatch.tscn")
const Search := preload("res://dispatch/route_search.gd")
var failures := 0
var prefix := "user://test-editor-%d" % OS.get_process_id()
var station: Control
var page: Control
var editor: Control


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr(label)


func press(id: String) -> void:
	var button := editor.find_child(id, true, false) as Button
	check(button != null and not button.disabled, "Control is actionable: " + id)
	if button:
		button.pressed.emit()


func choose(id: String, index: int) -> void:
	var button := editor.find_child(id, true, false) as OptionButton
	button.select(index)
	button.item_selected.emit(index)


func cell(x: int, y: int) -> void:
	editor.board.cell_tapped.emit(Vector2i(x, y))


func verify(wanted: int, contains: String) -> void:
	press("CheckDraft")
	for i in range(300):
		if editor.draft.state != Draft.State.SEARCHING:
			break
		await process_frame
	check(editor.draft.state == wanted and editor.status_label.text.contains(contains), "Expected '%s', found '%s'" % [contains, editor.status_label.text])
	check(editor.trial_button.disabled == (wanted != Draft.State.READY), "Trial enabled iff checked solvable")


func dispatch(bus: int) -> void:
	var board: Control = page.parking
	var p: Vector2 = board.get_global_transform_with_canvas() * ((Vector2(page.route.layout.rear[bus]) + Vector2(0.5, 0.5)) * (board.size.x / page.route.layout.grid.x))
	for held in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = p
		touch.pressed = held
		root.push_input(touch, true)
	for i in range(400):
		if not page.get_node("EditorEntry").disabled:
			break
		await process_frame
	check(not page.route.parking.has(bus), "Ordinary trial scene accepts bus %d" % (bus + 1))


func hashes() -> Array[String]:
	return [FileAccess.get_sha256(prefix + "-0.json"), FileAccess.get_sha256(prefix + "-1.json")]


func run() -> void:
	var profile := CampaignProgress.new(prefix)
	profile.sound_enabled = false
	profile.best_stars[profile.active] = 3
	profile.runs[DispatchLevel.CAMPAIGN[1].get_file()] = []
	var fixture := Factory.build(3987, 4, [])
	var solution := Search.new(DispatchRoute.new(DispatchLevel.from_data(fixture.layout)))
	while not solution.finished:
		solution.step()
	fixture.log = solution.solution.slice(0, 2)
	fixture.recent.append(fixture.key)
	profile.endless = fixture
	profile.earned_endless = true
	profile.in_endless = true
	profile.changed()
	var before := hashes()
	station = Scene.instantiate()
	page = station.get_node("Dispatch")
	page.progress = CampaignProgress.new(prefix)
	page.editor_draft_path = prefix + "-draft.json"
	root.add_child(station)
	await process_frame
	var history: Array = page.route.history.duplicate(true)
	var real: CampaignProgress = page.progress
	page.get_node("EditorEntry").pressed.emit()
	await process_frame
	editor = station.get_node("LevelEditor")
	check(editor.visible and not page.visible, "Editor is reachable from active endless")
	choose("Width", 1)
	choose("Height", 1)
	choose("Bays", 1)
	check(editor.board.grid == Vector2i(5, 5) and int(editor.draft.data.bays) == 4, "Adjust field and bays")
	choose("Width", 0)
	choose("Height", 0)
	choose("Bays", 0)
	choose("Direction", 1)
	cell(0, 1)
	press("SaveDraft")
	var reload := Draft.new(prefix + "-draft.json")
	check(reload.restore() and reload.data.buses.size() == 1 and reload.data.queue.is_empty(), "Incomplete unbalanced draft reloads")
	await verify(Draft.State.INVALID, "Красный: мест 1, билетов 0")
	press("NewBus")
	choose("Color", 1)
	choose("Direction", 3)
	cell(3, 1)
	choose("Capacity", 1)
	choose("Capacity", 0)
	press("NewBus")
	choose("Color", 2)
	choose("Direction", 1)
	cell(0, 3)
	press("DeleteBus")
	cell(0, 1)
	press("MoveBus")
	cell(2, 1)
	await verify(Draft.State.INVALID, "пересечение с автобусом 1 в клетке (3, 1)")
	press("SaveDraft")
	check(reload.restore() and int(reload.data.buses[0].rear[0]) == 2 and int(reload.data.buses[0].rear[1]) == 1, "Unfinished overlapping buses persist")
	press("MoveBus")
	cell(0, 1)
	cell(3, 1)
	choose("Direction", 1)
	await verify(Draft.State.INVALID, "клетка (4, 1) за границей поля")
	choose("Direction", 3)
	press("TicketsTab")
	press("TicketColor0")
	press("TicketColor1")
	press("Ticket1")
	press("TicketLeft")
	press("TicketRight")
	press("TicketColor2")
	press("DeleteTicket")
	press("TicketColor1")
	check(editor.draft.data.queue == ["red", "blue"], "Queue replacement, reorder, removal and append")
	await verify(Draft.State.IMPOSSIBLE, "Нет пути к победе")
	press("ParkingTab")
	# A delayed callback scheduled for a successful search cannot unlock an edited draft.
	choose("Direction", 2)
	press("CheckDraft")
	var late: Dictionary = editor.snapshot.duplicate(true)
	var late_id: int = editor.serial
	while not editor.draft.search.finished:
		editor.draft.advance()
	var stale: Array[int] = editor.draft.search.solution.duplicate()
	choose("Direction", 3)
	editor._finish_check(late_id, late, stale)
	check(not stale.is_empty() and editor.draft.state == Draft.State.EDITED and editor.trial_button.disabled, "Late successful result ignored after geometry mutation")
	choose("Direction", 2)
	await verify(Draft.State.READY, "Решение есть")
	check(editor.draft.data.buses[0].rear == [0, 1] and editor.draft.data.buses[1].rear == [3, 1], "Edge correction did not move neighbour or rear")
	var winning: Dictionary = editor.draft.data.duplicate(true)
	press("SaveDraft")
	press("Trial")
	check(page.visible and not editor.visible and page.progress != real and page.route.queue == [0, 1], "Verified snapshot becomes isolated normal game")
	page.get_node("Hint").pressed.emit()
	for i in range(100):
		if page.parking.hinted_bus >= 0:
			break
		await process_frame
	check(page.parking.hinted_bus >= 0, "Trial uses the standard hint path")
	await dispatch(1)
	page.get_node("Undo").pressed.emit()
	check(page.route.moves == 0 and page.route.queue == [0, 1] and page.route.parking.has(1), "Trial undo restores its snapshot without touching real history")
	await dispatch(1)
	await dispatch(0)
	check(page.route.complete() and page.get_node("Result/Title").text == "Испытание пройдено", "User layout won without a campaign award")
	page.get_node("Result/Action").pressed.emit()
	check(editor.visible and editor.draft.data == winning and page.progress == real and page.route.history == history, "Victory returns to unchanged draft, real undo stack reconstructed")
	press("Trial")
	await dispatch(1)
	page.get_node("EditorEntry").pressed.emit()
	check(editor.visible and editor.draft.data == winning, "Manual exit restores same draft")
	press("TicketsTab")
	press("TicketColor0")
	check(editor.trial_button.disabled and editor.draft.trial().is_empty(), "Any queue mutation invalidates checked version")
	var other: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DispatchLevel.CAMPAIGN[1]))
	other.title = "Мой рейс"
	editor.draft.data = other
	editor.draft.edit()
	await verify(Draft.State.READY, "Решение есть")
	press("Trial")
	for bus in [1, 2, 3]:
		await dispatch(bus)
	check(page.route.stranded() and page.get_node("Result/Title").text == "Испытание не пройдено", "Losing a solvable trial uses normal gameplay result")
	page.get_node("Result/Action").pressed.emit()
	check(editor.visible and editor.draft.data == other and editor.draft.data.queue.size() == 8, "Loss also returns original full draft")
	check(page.progress == real and page.progress.in_endless and page.route.history == history and hashes() == before, "Campaign, stars, locks and endless disk bytes unchanged")
	station.queue_free()
	await process_frame
	check(reload.restore() and reload.data == JSON.parse_string(JSON.stringify(winning)), "Saved winning layout survives closing; unsaved loss fixture did not overwrite it")
	for end in ["-0.json", "-1.json", "-draft.json"]:
		DirAccess.remove_absolute(prefix + end)
	if failures == 0:
		print("Editor: incomplete save, data errors, blocked/solvable, stale search, edge bus, ticket edit, win/loss/manual exit, disk isolation and reload")
	quit(1 if failures else 0)
