extends Node2D

const LEVEL_DIR := "res://levels/campaign/"
const COLORS := {"blue": Color("#35a8df"), "red": Color("#ed665e"), "yellow": Color("#f5c451"), "green": Color("#5dbb91"), "violet": Color("#9b83d8"), "orange": Color("#e99a55")}
const SYMBOLS := {"blue":"●", "red":"▲", "yellow":"◆", "green":"■", "violet":"✦", "orange":"⬟"}
var cell_size := 64.0
var board_origin := Vector2(104, 365)
var levels: Array[Dictionary] = []
var level_index := 0
var level: Dictionary = {}
var state: Dictionary = {}
var screen := "menu"
var selected_bus := -1
var hint_bus := -1
var hint_text := ""
var solution: Dictionary = {}
var history: Array = []
var status_text := ""
var show_settings := false
var sound_enabled := true
var save_data: Dictionary = {}
var solver_busy := false
var font: Font

func _apply_portrait() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_ORIENTATION):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_apply_portrait()

func _ready() -> void:
	_apply_portrait()
	font = ThemeDB.fallback_font
	_load_levels()
	var loaded := SaveManager.load_progress()
	save_data = loaded.get("data", {"unlocked": 1, "completed": {}, "settings": {"sound": true}})
	sound_enabled = bool(save_data.get("settings", {}).get("sound", true))
	AudioManager.set_enabled(sound_enabled)
	if not loaded.get("ok", true): status_text = str(loaded.get("error", "Сохранение сброшено"))
	var saved_state: Variant = save_data.get("current_state")
	if saved_state is Dictionary and not levels.is_empty():
		var saved_index := clampi(int(save_data.get("current_level", 0)), 0, levels.size() - 1)
		var saved_level := levels[saved_index]
		if saved_state.get("buses", []).size() == saved_level.buses.size() and not GameModel.is_won(saved_state, saved_level):
			_start_level(saved_index)
			state = saved_state
			status_text = "Продолжаем последний рейс"
	queue_redraw()

func _load_levels() -> void:
	var dir := DirAccess.open(LEVEL_DIR)
	if dir == null:
		status_text = "Не найдена папка уровней"; return
	dir.list_dir_begin()
	var file := dir.get_next()
	while file != "":
		if file.ends_with(".json"):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEVEL_DIR + file))
			if parsed is Dictionary and GameModel.validate_level(parsed).is_empty():
				var proof := LevelSolver.solve(parsed, {}, 30000)
				if proof.status == "solved": levels.append(parsed)
		file = dir.get_next()
	dir.list_dir_end()
	levels.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.id) < str(b.id))

func _start_level(index: int) -> void:
	if index < 0 or index >= levels.size(): return
	level_index = index; level = levels[index]; state = GameModel.initial_state(level)
	history.clear(); hint_bus = -1; hint_text = ""; selected_bus = -1; solution = {}
	screen = "game"; status_text = "Нажмите на автобус, чтобы отправить его к перрону"
	queue_redraw()

func _draw() -> void:
	_draw_background()
	match screen:
		"menu": _draw_menu()
		"levels": _draw_levels()
		"game": _draw_game()
		"pause": _draw_pause()
		"victory": _draw_result(true)
		"defeat": _draw_result(false)
		"about": _draw_about()
		"tutorial": _draw_tutorial()
		"settings": _draw_settings()

func _draw_background() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(720,1280)), Color("#091b2b"), true)
	draw_circle(Vector2(650,120), 190, Color("#12344a"))
	draw_circle(Vector2(30,1160), 250, Color("#102d40"))
	draw_rect(Rect2(0,0,720,12), Color("#e7b65b"), true)

func _text(pos: Vector2, value: String, size: int = 28, color: Color = Color("#f4f1e8"), width: float = 650) -> void:
	draw_string(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, width, size, color)

func _button(rect: Rect2, label: String, accent: bool = false) -> void:
	draw_rect(rect, Color("#e8b65b") if accent else Color("#18394e"), true)
	draw_rect(rect, Color("#f4d28e") if accent else Color("#31556b"), false, 2)
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 25).x
	_text(Vector2(rect.position.x + (rect.size.x-tw)/2, rect.position.y+rect.size.y/2+9), label, 25, Color("#172838") if accent else Color("#f4f1e8"), rect.size.x)

func _draw_menu() -> void:
	_text(Vector2(56,260), "АВТОВОКЗАЛ 55", 52, Color("#f4d28e"))
	_text(Vector2(58,310), "ПОСЛЕДНИЙ РЕЙС", 28, Color("#9bc7d7"))
	_draw_bus_art(Vector2(120,390), Color("#35a8df"), 2)
	_draw_bus_art(Vector2(310,390), Color("#ed665e"), 2)
	_draw_bus_art(Vector2(500,390), Color("#5dbb91"), 2)
	_text(Vector2(60,570), "Ты — диспетчер городского автовокзала.", 25)
	_text(Vector2(60,610), "Выпускай автобусы в правильном порядке,", 23, Color("#b7cbd4"))
	_text(Vector2(60,645), "чтобы пассажиры добрались домой.", 23, Color("#b7cbd4"))
	_button(Rect2(90,760,540,82), "НАЧАТЬ КАМПАНИЮ", true)
	_button(Rect2(90,865,255,72), "ОБ ИГРЕ")
	_button(Rect2(375,865,255,72), "НАСТРОЙКИ")
	_text(Vector2(60,1120), "ОМСК • ИРТЫШСКИЙ МАРШРУТ", 18, Color("#7f9eae"))

func _draw_bus_art(pos: Vector2, color: Color, seats: int) -> void:
	draw_rect(Rect2(pos, Vector2(110,185)), color, true)
	draw_rect(Rect2(pos+Vector2(12,18), Vector2(86,55)), Color("#c9e8ed"), true)
	for i in range(seats): draw_circle(pos+Vector2(28+i*52,115), 10, Color("#fff0c8"))
	draw_rect(Rect2(pos+Vector2(8,155), Vector2(94,18)), Color("#183247"), true)

func _draw_levels() -> void:
	_text(Vector2(48,120), "ВЫБОР МАРШРУТА", 38, Color("#f4d28e"))
	for i in range(levels.size()):
		var col := i % 2; var row := int(i / 2)
		var r := Rect2(48+col*322, 190+row*118, 294, 92)
		var unlocked := i < int(save_data.get("unlocked", 1))
		_button(r, ("%02d  %s" % [i+1, str(levels[i].get("title", "Рейс"))]) if unlocked else ("%02d  ЗАКРЫТ" % [i+1]), i == level_index)
	_button(Rect2(48,1090,624,76), "НАЗАД")

func _draw_game() -> void:
	var board_w := int(level.board.width); var board_h := int(level.board.height)
	cell_size = minf(64.0, 520.0 / maxf(float(board_w), float(board_h)))
	board_origin = Vector2((720.0-board_w*cell_size)/2.0, 365.0)
	_text(Vector2(36,78), "АВТОВОКЗАЛ 55", 26, Color("#f4d28e"))
	_text(Vector2(36,125), "РЕЙС %02d  •  %s" % [level_index+1, str(level.get("city_label", "Иртышский маршрут"))], 22)
	_button(Rect2(570,55,112,62), "ПАУЗА")
	var passengers: Array = level.passengers
	_text(Vector2(40,215), "ОЧЕРЕДЬ ПАССАЖИРОВ", 19, Color("#9bc7d7"))
	for i in range(mini(8, passengers.size()-int(state.queue_index))):
		var p: Dictionary = passengers[int(state.queue_index)+i]
		var pos := Vector2(50+i*76,245)
		draw_circle(pos, 24, COLORS.get(str(p.color), Color.WHITE))
		_text(pos+Vector2(-12,10), SYMBOLS.get(str(p.color), "●"), 20, Color("#10283a"), 30)
	_text(Vector2(40,330), "ПАРКОВКА", 19, Color("#9bc7d7"))
	for y in range(board_h):
		for x in range(board_w):
			var cell := Rect2(board_origin+Vector2(x*cell_size,y*cell_size), Vector2(cell_size-3,cell_size-3))
			draw_rect(cell, Color("#17384c"), true)
			draw_rect(cell, Color("#244d62"), false, 1)
	for i in range(state.buses.size()):
		var bus: Dictionary = state.buses[i]
		if not bus.on_board: continue
		var size := Vector2(cell_size*int(bus.length)-5,cell_size-5) if bus.orientation == "horizontal" else Vector2(cell_size-5,cell_size*int(bus.length)-5)
		var rect := Rect2(board_origin+Vector2(int(bus.x)*cell_size,int(bus.y)*cell_size)+Vector2(2,2),size)
		var color: Color = COLORS.get(str(bus.color), Color.WHITE)
		draw_rect(rect, color, true)
		draw_rect(rect, Color("#f7e7c7") if i == hint_bus else Color("#ffffff"), false, 4 if i == hint_bus else 2)
		var arrow: String = {"right":"→", "left":"←", "up":"↑", "down":"↓"}.get(str(bus.direction), "→")
		_text(rect.position+Vector2(10,rect.size.y/2+9), "%s  %s" % [SYMBOLS.get(str(bus.color),"●"),arrow], 26, Color("#10283a"), rect.size.x-8)
	_text(Vector2(40,900), "МЕСТА У ПЕРРОНА  %d / %d" % [GameModel.platform_count(state), int(level.platform_slots)], 20, Color("#9bc7d7"))
	var platform_buses: Array = []
	for bus in state.buses:
		if bus.on_platform: platform_buses.append(bus)
	for i in range(int(level.platform_slots)):
		var r := Rect2(42+i*91,925,78,78)
		draw_rect(r, Color("#153448"), true)
		if i < platform_buses.size():
			var parked: Dictionary = platform_buses[i]
			draw_rect(r.grow(-5), COLORS.get(str(parked.color),Color.WHITE), true)
			_text(r.position+Vector2(23,51), "%d/%d" % [int(parked.load),int(parked.capacity)], 17, Color("#10283a"), 60)
	_text(Vector2(40,1055), status_text, 18, Color("#e8c77d"), 640)
	_button(Rect2(40,1110,195,76), "ОТМЕНИТЬ")
	_button(Rect2(262,1110,195,76), "ПОДСКАЗКА", true)
	_button(Rect2(484,1110,195,76), "УРОВНИ")
	if hint_bus >= 0:
		_text(Vector2(40,1085), hint_text, 15, Color("#9bc7d7"), 650)

func _draw_pause() -> void:
	_text(Vector2(70,300), "ПАУЗА", 48, Color("#f4d28e"))
	_button(Rect2(90,470,540,80), "ПРОДОЛЖИТЬ", true)
	_button(Rect2(90,575,540,80), "ПЕРЕЗАПУСТИТЬ")
	_button(Rect2(90,680,540,80), "ВЫБОР УРОВНЕЙ")

func _draw_result(won: bool) -> void:
	_text(Vector2(60,300), "РЕЙС ЗАВЕРШЁН" if won else "АВТОВОКЗАЛ ВСТАЛ", 42, Color("#f4d28e") if won else Color("#ed8178"))
	_text(Vector2(60,390), "Все пассажиры на своих маршрутах." if won else status_text, 22)
	if won:
		var stars := _stars()
		_text(Vector2(220,520), "★".repeat(stars) + "☆".repeat(3-stars), 60, Color("#f4d28e"))
		_text(Vector2(100,610), "Ходы: %d    Оптимум: %d" % [state.moves,int(solution.get("moves", state.moves))], 22)
		_text(Vector2(100,660), "Ошибки: %d    Подсказки: %d    Отмены: %d" % [state.blocked,state.hints,state.undos], 20)
	if won:
		_button(Rect2(90,800,540,80), "СЛЕДУЮЩИЙ УРОВЕНЬ" if level_index + 1 < levels.size() else "К ВЫБОРУ МАРШРУТА", true)
	else:
		_button(Rect2(90,800,540,80), "ОТМЕНИТЬ ПОСЛЕДНИЙ ХОД", true)
	_button(Rect2(90,905,540,80), "К СПИСКУ УРОВНЕЙ")

func _draw_tutorial() -> void:
	_text(Vector2(55,150), "ПЕРВЫЙ РЕЙС", 42, Color("#f4d28e"))
	_text(Vector2(55,260), "1. Найди автобус, у которого свободен", 23)
	_text(Vector2(55,300), "весь путь до края парковки.", 23, Color("#b7cbd4"))
	_text(Vector2(55,390), "2. Выпусти его на свободное место", 23)
	_text(Vector2(55,430), "у перрона.", 23, Color("#b7cbd4"))
	_text(Vector2(55,520), "3. Пассажиры садятся только по очереди", 23)
	_text(Vector2(55,560), "и только в автобус своего цвета.", 23, Color("#b7cbd4"))
	_text(Vector2(55,650), "4. Заполненный автобус отправляется.", 23)
	_text(Vector2(55,740), "Не занимай все места у перрона!", 24, Color("#f4d28e"))
	_button(Rect2(60,990,600,80), "К ВЫБОРУ УРОВНЯ", true)

func _draw_settings() -> void:
	_text(Vector2(55,180), "НАСТРОЙКИ", 42, Color("#f4d28e"))
	_button(Rect2(60,350,600,82), "ЗВУК: " + ("ВКЛЮЧЁН" if sound_enabled else "ВЫКЛЮЧЕН"), true)
	_button(Rect2(60,1000,600,80), "НАЗАД")

func _draw_about() -> void:
	_text(Vector2(55,180), "ОБ ИГРЕ", 42, Color("#f4d28e"))
	_text(Vector2(55,280), "Авторская логическая игра о городском", 23)
	_text(Vector2(55,320), "автовокзале Омска и последнем рейсе.", 23)
	_text(Vector2(55,410), "Освобождай парковку, соблюдай очередь", 22, Color("#b7cbd4"))
	_text(Vector2(55,450), "и не занимай все места у перрона.", 22, Color("#b7cbd4"))
	_text(Vector2(55,550), "Автобус выезжает только при свободном", 21, Color("#b7cbd4"))
	_text(Vector2(55,590), "пути до края поля. Пассажиры садятся", 21, Color("#b7cbd4"))
	_text(Vector2(55,630), "строго по очереди и только по цвету.", 21, Color("#b7cbd4"))
	_button(Rect2(60,1000,600,80), "НАЗАД")

func _stars() -> int:
	var optimal := int(solution.get("moves", state.moves))
	var penalty := int(state.blocked) + int(state.hints) + int(state.undos)
	if state.moves <= optimal and penalty == 0: return 3
	if state.moves <= optimal + 2 and penalty <= 2: return 2
	return 1

func _input(event: InputEvent) -> void:
	var point := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed: point = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: point = event.position
	else: return
	_handle_tap(point)

func _handle_tap(p: Vector2) -> void:
	if solver_busy: return
	if screen == "menu":
		if Rect2(90,760,540,82).has_point(p): screen = "tutorial"
		elif Rect2(90,865,255,72).has_point(p): screen = "about"
		elif Rect2(375,865,255,72).has_point(p): screen = "settings"
	elif screen == "tutorial":
		if Rect2(60,990,600,80).has_point(p): screen = "levels"
	elif screen == "settings":
		if Rect2(60,350,600,82).has_point(p): sound_enabled = not sound_enabled; AudioManager.set_enabled(sound_enabled); AudioManager.play("click"); _persist_progress()
		elif Rect2(60,1000,600,80).has_point(p): screen = "menu"
	elif screen == "about": screen = "menu"
	elif screen == "levels":
		if Rect2(48,1090,624,76).has_point(p): screen = "menu"
		else:
			var col := int((p.x-48)/322); var row := int((p.y-190)/118); var index := row*2+col
			if p.x >= 48 and p.x < 670 and p.y >= 190 and index >= 0 and index < levels.size() and index < int(save_data.get("unlocked", 1)): _start_level(index)
	elif screen == "pause":
		if Rect2(90,470,540,80).has_point(p): screen = "game"
		elif Rect2(90,575,540,80).has_point(p): _start_level(level_index)
		elif Rect2(90,680,540,80).has_point(p): screen = "levels"
	elif screen in ["victory", "defeat"]:
		if Rect2(90,800,540,80).has_point(p):
			if screen == "defeat": _undo()
			elif level_index + 1 < levels.size(): _start_level(level_index + 1)
			else: screen = "levels"
		elif Rect2(90,905,540,80).has_point(p): screen = "levels"
	elif screen == "game":
		if Rect2(570,55,112,62).has_point(p): screen = "pause"
		elif Rect2(40,1110,195,76).has_point(p): _undo()
		elif Rect2(262,1110,195,76).has_point(p): _hint()
		elif Rect2(484,1110,195,76).has_point(p): screen = "levels"
		elif Rect2(board_origin,Vector2(int(level.board.width)*cell_size,int(level.board.height)*cell_size)).has_point(p):
			var cell := Vector2i(int((p.x-board_origin.x)/cell_size), int((p.y-board_origin.y)/cell_size))
			for i in range(state.buses.size()):
				var bus: Dictionary = state.buses[i]
				if bus.on_board and GameModel.bus_cells(bus).has(cell): _try_move(i); break
	queue_redraw()

func _try_move(index: int) -> void:
	var result := GameModel.apply_move(state, index, level)
	if not result.ok:
		AudioManager.play("blocked")
		if result.get("blocked", false): state = result.state
		status_text = str(result.reason)
		if result.get("blocked", false): status_text += " • попытка не засчитана"
		_persist_progress()
		return
	history.append(state.duplicate(true)); state = result.state
	AudioManager.play("depart")
	hint_bus = -1; hint_text = ""
	if GameModel.is_won(state, level):
		solution = LevelSolver.solve(level); screen = "victory"; status_text = "Последний рейс отправлен!"
		AudioManager.play("victory")
		var completed: Dictionary = save_data.get("completed", {})
		completed[str(level.id)] = maxi(int(completed.get(str(level.id), 0)), _stars())
		save_data["completed"] = completed
		save_data["unlocked"] = maxi(int(save_data.get("unlocked", 1)), mini(level_index+2, levels.size()))
		_persist_progress()
	elif GameModel.is_lost(state, level):
		screen = "defeat"; status_text = "Перрон заполнен, а пассажиру первого цвета некуда сесть. Отмените ход."
		AudioManager.play("defeat")
	else:
		_persist_progress()
		status_text = "Проверяем, осталось ли решение..."
		solver_busy = true
		queue_redraw()
		var reachability := await LevelSolver.solve_async(level, state, self, 30000)
		solver_busy = false
		if reachability.status == "unsolvable":
			screen = "defeat"; status_text = "Из этого состояния победа недостижима. Отмените последний ход."
			AudioManager.play("defeat")
		else:
			status_text = "Автобус прибыл. Посадка выполняется по очереди."
	queue_redraw()

func _persist_progress() -> void:
	save_data["current_level"] = level_index
	save_data["current_state"] = null if state.is_empty() or GameModel.is_won(state, level) else state
	save_data["settings"] = {"sound": sound_enabled}
	SaveManager.save_progress(save_data)

func _undo() -> void:
	if history.is_empty(): status_text = "Нет хода для отмены"; return
	state = history.pop_back(); state.undos = int(state.undos)+1
	screen = "game"; hint_bus = -1; status_text = "Предыдущее состояние восстановлено"
	_persist_progress()

func _hint() -> void:
	solver_busy = true
	status_text = "Ищем следующий безопасный ход..."
	queue_redraw()
	var result := await LevelSolver.solve_async(level, state, self, 30000)
	solver_busy = false
	if result.status == "solved" and not result.path.is_empty():
		hint_bus = int(result.path[0]); state.hints = int(state.hints)+1
		var bus: Dictionary = state.buses[hint_bus]
		var preview: Dictionary = state.duplicate(true)
		preview.buses[hint_bus].on_board = false
		preview.buses[hint_bus].on_platform = true
		var opened: Array[String] = []
		for i in range(state.buses.size()):
			if i == hint_bus or not state.buses[i].on_board: continue
			if not GameModel.can_exit(state, i, level) and GameModel.can_exit(preview, i, level): opened.append(str(state.buses[i].id))
		if not opened.is_empty():
			hint_text = "Выпустите %s автобус: он освободит путь для %s." % [str(bus.color), ", ".join(opened)]
		else:
			var first_color := str(level.passengers[int(state.queue_index)].color) if int(state.queue_index) < level.passengers.size() else "пассажиров"
			hint_text = "Выпустите %s автобус: он нужен для обслуживания очереди; следующий пассажир — %s." % [str(bus.color), first_color]
		status_text = hint_text
		_persist_progress()
	elif result.status == "limit": status_text = "Поиск занял слишком много состояний; попробуйте ещё раз."
	else: status_text = "Из текущего состояния решения не найдено. Можно отменить ход."
	queue_redraw()

