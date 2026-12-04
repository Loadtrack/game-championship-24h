extends SceneTree

var screen: Control
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)


func _touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.index = 0
	event.pressed = down
	root.push_input(event, true)


func _tap(cell: Vector2i) -> void:
	var board: Control = screen.get_node("Parking")
	var local := (Vector2(cell) + Vector2(0.5, 0.5)) * (board.size.x / 5.0)
	var point := board.get_global_transform_with_canvas() * local
	_touch(point, true)
	_touch(point, false)


func _run() -> void:
	var station: Node = load("res://dispatch/first_dispatch.tscn").instantiate()
	root.add_child(station)
	screen = station.get_node("Dispatch")
	await process_frame
	var state = screen.get("route")
	_tap(Vector2i(1, 2))
	_tap(Vector2i(3, 1))
	await create_timer(0.7).timeout
	_check(state.moves == 0 and state.parking == [0, 1] and state.bays == [-1, -1, -1], "Отскок изменил парковку или число ходов")
	_check(screen.get("status") == "Выезд перекрыт", "Касание красного не запустило отскок")
	_tap(Vector2i(3, 2))
	await create_timer(0.95).timeout
	_check(state.bays == [1, -1, -1] and state.queue == [0, 1, 2, 3] and state.moves == 1, "Синий должен ждать всю очередь")
	_tap(Vector2i(0, 2))
	_tap(Vector2i(0, 2))
	var history: Array[String] = []
	var deadline := Time.get_ticks_msec() + 7000
	while not screen.get_node("Result").visible and Time.get_ticks_msec() < deadline:
		var record := "%d,%d;%d" % [state.seats[0], state.seats[1], state.bays.count(-1)]
		if history.is_empty() or history.back() != record:
			history.append(record)
		await process_frame
	_check(history == ["0,0;2", "0,0;1", "1,0;1", "2,0;1", "2,0;2", "2,1;2", "2,2;2"], "Неверная последовательность посадки и отправлений: %s" % [history])
	_check(state.moves == 2 and state.complete() and screen.get_node("Result").visible, "Победа ожидается после двух ходов")
	var replay: Button = screen.get_node("Result/Replay")
	var point := replay.get_global_transform_with_canvas() * (replay.size * 0.5)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click, true)
	state = screen.get("route")
	_check(state.moves == 0 and state.queue.size() == 4 and state.parking == [0, 1] and not screen.get_node("Result").visible, "Кнопка повтора должна восстановить исходный рейс")
	if failures == 0:
		print("Первый рейс пройден и начат заново. Касания, очередь, перрон и число ходов проверены.")
	quit(1 if failures else 0)
