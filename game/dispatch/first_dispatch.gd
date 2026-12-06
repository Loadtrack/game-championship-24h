extends Control

const Endless := preload("res://dispatch/generation/endless_factory.gd")
const ENDLESS_MENU := 10000
const Editor := preload("res://dispatch/editor/editor.gd")

# Trial counters and journal are ephemeral; no write entry point reaches disk.
class TrialProgress extends CampaignProgress:
	func changed() -> void:
		pass

	func flush() -> void:
		pass

# Avoid flashing the loading message on very fast devices. Menu remains live.
const PREPARING_MS := 350

const HintExplanation := preload("res://dispatch/hint_explanation.gd")
const LossReview := preload("res://dispatch/loss_review.gd")
const Search := preload("res://dispatch/route_search.gd")
const Sign := preload("res://dispatch/route_sign.gd")
const EXIT_NAMES := {Vector2i.LEFT: "влево", Vector2i.RIGHT: "вправо", Vector2i.UP: "вверх", Vector2i.DOWN: "вниз"}
const COLOR_NAMES := ["красный", "синий", "зелёный", "сиреневый"]
const Route := preload("res://dispatch/first_route.gd")
const Parking := preload("res://dispatch/parking.gd")
const WINTER := preload("res://art/northern-station.svg")
const FACTORY := preload("res://art/zavodskoy-gate.svg")
const TERMINAL := preload("res://art/terminal.webp")
const STARS_FONT := preload("res://art/fonts/DejaVuStars.ttf")
const PASSENGERS := [
	preload("res://art/passenger_1.svg"), preload("res://art/passenger_2.svg"),
	preload("res://art/passenger_3.svg"), preload("res://art/passenger_4.svg"),
	preload("res://art/passenger_green.svg"), preload("res://art/passenger_plum.svg")
]
const INK := Color("#172e32")
const CREAM := Color("#fff4d9")
const PAPER := Color("#f3efdf")
const SAGE := Color("#dfe4d7")
const FOREST := Color("#49675c")
const GOLD := Color("#e0b56d")
const ASPHALT := Color("#26393c")

enum Motion { IDLE, ARRIVE, BOARD, DEPART }

@onready var parking: Parking = $Parking
@onready var result: Panel = $Result
@onready var replay: Button = $Result/Replay
var progress := CampaignProgress.new()
var level := 0
var editor: Editor
var editor_draft_path := "user://editor-draft.json"
var trial_layout: DispatchLevel
var suspended_progress: CampaignProgress
var generation_rng := RandomNumberGenerator.new()
var jobs: Array[Dictionary] = []
var token := 0
var preparing := false
var retry_number := 0
var search: Search
var loss_review: LossReview
var route: Route
var bold := FontVariation.new()
var finale_summary := false
var motion := Motion.IDLE
var animated_bus := Route.EMPTY
var phase := 0.0
var status := "В автобусе 2 кресла"
var clear_override := false
var original_clear := Color.BLACK


func _ready() -> void:
	bold.base_font = ThemeDB.fallback_font
	bold.fallbacks = [STARS_FONT]
	bold.variation_embolden = 0.65
	_style_result()
	_style_hint_card()
	$HintCard.minimum_size_changed.connect(_fit_hint_card)
	parking.bus_tapped.connect(_dispatch)
	get_parent_control().resized.connect(_fit_page)
	resized.connect(_layout)
	replay.pressed.connect(_restart)
	$Undo.pressed.connect(_undo)
	$Hint.pressed.connect(_request_hint)
	$Result/Action.pressed.connect(_result_action)
	$Result/Schedule.pressed.connect($Routes.show_popup)
	$EditorEntry.pressed.connect(_editor_entry)
	$Result/Analyze.pressed.connect(_start_review)
	$Result/Review/Back.pressed.connect(_close_review)
	$Result/Review/Return.pressed.connect(_restore_review)
	$Result/Review.minimum_size_changed.connect(_fit_review)
	$Routes.get_popup().id_pressed.connect(_select_level)
	$Routes.add_theme_font_override("font", bold)
	$Routes.add_theme_color_override("font_color", CREAM)
	$Routes.icon = $Routes.get_theme_icon("arrow", "OptionButton")
	$Routes.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var menu: PopupMenu = $Routes.get_popup()
	var panel := StyleBoxFlat.new()
	panel.bg_color = INK
	panel.set_corner_radius_all(8)
	panel.content_margin_left = 12
	panel.content_margin_right = 12
	menu.add_theme_stylebox_override("panel", panel)
	menu.add_theme_color_override("font_color", CREAM)
	menu.add_theme_color_override("font_disabled_color", Color("#a5b4af"))
	menu.add_theme_font_size_override("font_size", 25)
	menu.add_theme_font_override("font_separator", bold)
	menu.add_theme_font_size_override("font_separator_size", 25)
	menu.add_theme_color_override("font_separator_color", GOLD)
	var menu_hover := StyleBoxFlat.new()
	menu_hover.bg_color = Color("#345153")
	menu_hover.set_corner_radius_all(5)
	menu.add_theme_stylebox_override("hover", menu_hover)
	for index in range(DispatchLevel.CAMPAIGN.size()):
		var city: int = DispatchLevel.city_index(index)
		var group: Dictionary = DispatchLevel.CITIES[city]
		if index == group.first:
			menu.add_separator(group.title, DispatchLevel.CAMPAIGN.size() + city)
		var definition := DispatchLevel.read_file(DispatchLevel.CAMPAIGN[index])
		var title := "%02d   %s" % [index + 1, definition.title]
		menu.add_radio_check_item(title, index)
		menu.set_item_metadata(menu.item_count - 1, title)
	progress.load_saved()
	generation_rng.randomize()
	$Sound.set_pressed_no_signal(progress.sound_enabled)
	_update_sound_button()
	$Sound.toggled.connect(_toggle_sound)
	level = DispatchLevel.CAMPAIGN.find("res://levels/" + progress.active)
	_fit_page()
	_open_level()
	_request_portrait()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		_request_portrait()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST] and is_node_ready():
		parking.cancel_press()
		progress.flush()
		queue_redraw()


func _toggle_sound(enabled: bool) -> void:
	progress.sound_enabled = enabled
	if not enabled:
		$Departure.stop()
	_update_sound_button()
	progress.changed()
	queue_redraw()


func _update_sound_button() -> void:
	$Sound.text = "Со звуком" if progress.sound_enabled else "Без звука"
	$Sound.tooltip_text = "Выключить звук" if progress.sound_enabled else "Включить звук"


func _request_portrait() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_ORIENTATION):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)


func _fit_page() -> void:
	var width := minf(960.0, get_parent_control().size.x)
	offset_left = -width * 0.5
	offset_right = width * 0.5
	_layout()


func _layout() -> void:
	# Keep the last row tappable on short phones without shrinking the text.
	var menu: PopupMenu = $Routes.get_popup()
	var rows := menu.item_count
	var separation := clampi(floori((size.y - 150.0) / maxi(1, rows)) - 36, 2, 44)
	if menu.get_theme_constant("v_separation") != separation:
		menu.add_theme_constant_override("v_separation", separation)
	var board_center := Vector2(size.x * 0.5, 620 + (size.y - 645) * 0.5)
	# Reserve the bottom button's hit area on short phones. Neither the
	# entry nor the trial exit should ever intercept a parking cell.
	var footer_clearance := 2.0 * (size.y - 100.0 - board_center.y)
	var side := maxf(1.0, minf(minf(size.x - 84, size.y - 655), footer_clearance))
	var grid := Vector2(route.layout.grid) if route else Vector2.ONE
	parking.size = grid * (side / maxf(grid.x, grid.y))
	parking.position = board_center - parking.size * 0.5
	if $HintCard.visible:
		$HintCard.position = Vector2(34, 624)
		$HintCard.size = Vector2(size.x - 68, maxf(88, $HintCard.get_combined_minimum_size().y))
		var top: float = $HintCard.position.y + $HintCard.size.y + 12
		if parking.position.y < top:
			var available := maxf(1.0, size.y - 100 - top)
			parking.size *= minf(1.0, available / parking.size.y)
			parking.position = Vector2(board_center.x - parking.size.x * 0.5, top)
	var reviewing: bool = $Result/Review.visible
	var height := 554.0 if finale_summary else 443.0
	if reviewing:
		height = maxf(566, $Result/Review.get_combined_minimum_size().y + 48)
	result.size = Vector2(minf(size.x - 100, 610), height)
	result.position = board_center - result.size * 0.5
	if reviewing or finale_summary:
		result.position.y = maxf(24, minf(result.position.y, size.y - height - 24))
	queue_redraw()


func _fit_hint_card() -> void:
	if $HintCard.visible:
		_layout()


func _style_hint_card() -> void:
	var note := StyleBoxFlat.new()
	note.bg_color = Color("#283e42")
	note.border_color = GOLD
	note.border_width_left = 4
	note.set_corner_radius_all(10)
	note.content_margin_left = 18
	note.content_margin_right = 18
	note.content_margin_top = 9
	note.content_margin_bottom = 9
	$HintCard.add_theme_stylebox_override("panel", note)
	$HintCard/Explanation.add_theme_color_override("font_color", CREAM)


func _fit_review() -> void:
	if $Result/Review.visible:
		_layout()


func _style_result() -> void:
	var menu_font := FontVariation.new()
	menu_font.base_font = ThemeDB.fallback_font
	menu_font.fallbacks = [STARS_FONT]
	$Routes.get_popup().add_theme_font_override("font", menu_font)
	var panel := StyleBoxFlat.new()
	panel.bg_color = PAPER
	panel.set_corner_radius_all(18)
	panel.border_width_top = 6
	panel.border_color = GOLD
	result.add_theme_stylebox_override("panel", panel)
	for label: Label in [$Result/Title, $Result/Cities, $Result/Award, $Result/Record, $Result/Report, $Result/Review/Title, $Result/Review/Bus, $Result/Review/Facts, $Result/Review/Stars]:
		label.add_theme_color_override("font_color", INK)
	$Result/Title.add_theme_font_override("font", bold)
	$Result/Review/Title.add_theme_font_override("font", bold)
	$Result/Review/Bus.add_theme_font_override("font", bold)
	$Result/Award.add_theme_font_override("font", bold)
	$Result/Record.add_theme_font_override("font", bold)
	$Result/Award.add_theme_color_override("font_color", Color("#77521f"))
	for state: String in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = FOREST if state == "hover" else INK
		style.set_corner_radius_all(10)
		for button: Button in [replay, $EditorEntry, $Undo, $Hint, $Sound, $Result/Action, $Result/Schedule, $Result/Analyze, $Result/Review/Return, $Result/Review/Back]:
			button.add_theme_stylebox_override(state, style)
	var hint_style := StyleBoxFlat.new()
	hint_style.bg_color = FOREST
	hint_style.set_corner_radius_all(10)
	$Hint.add_theme_stylebox_override("normal", hint_style)
	$Hint.add_theme_font_size_override("font_size", 26)
	$Undo.add_theme_font_size_override("font_size", 25)
	$Result/Action.add_theme_font_size_override("font_size", 28)
	replay.add_theme_font_size_override("font_size", 28)
	replay.add_theme_color_override("font_color", CREAM)


func _editor_entry() -> void:
	if $Routes.disabled or preparing:
		return
	if trial_layout:
		_finish_trial()
		return
	if not editor:
		editor = Editor.new()
		editor.name = &"LevelEditor"
		editor.draft.path = editor_draft_path
		editor.closed.connect(_close_editor)
		editor.trial_requested.connect(_try_draft)
		get_parent().add_child(editor)
	hide()
	editor.show()


func _close_editor() -> void:
	editor.hide()
	show()


func _try_draft(data: Dictionary) -> void:
	if trial_layout or not editor.visible or editor.draft.trial() != data:
		return
	var definition := DispatchLevel.from_data(data)
	if not definition.error.is_empty():
		return
	suspended_progress = progress
	progress = TrialProgress.new()
	progress.sound_enabled = suspended_progress.sound_enabled
	trial_layout = definition
	$Routes.hide()
	$Sound.hide()
	$EditorEntry.text = "В редактор"
	editor.hide()
	show()
	_open_level()


func _finish_trial() -> void:
	progress = suspended_progress
	suspended_progress = null
	trial_layout = null
	$EditorEntry.text = "Редактор"
	$Result/Title.add_theme_font_size_override("font_size", 43)
	$Routes.show()
	$Sound.show()
	_update_sound_button()
	_open_level()
	hide()
	editor.show()


func _select_level(index: int) -> void:
	if trial_layout or $Routes.disabled:
		return
	if index == ENDLESS_MENU:
		_enter_endless()
		return
	if index < 0 or index >= DispatchLevel.CAMPAIGN.size() or (index == level and not progress.in_endless and not preparing and retry_number == 0):
		return
	var id: String = DispatchLevel.CAMPAIGN[index].get_file()
	if not progress.runs.has(id):
		return
	_cancel_generation()
	level = index
	progress.in_endless = false
	progress.active = id
	progress.changed()
	_open_level()


func _update_menu() -> void:
	if trial_layout:
		return
	var city: String = DispatchLevel.CITIES[DispatchLevel.city_index(level)].title
	$Routes.text = "%s / %02d ИЗ %02d" % [city.to_upper(), level + 1, DispatchLevel.CAMPAIGN.size()]
	if progress.in_endless:
		$Routes.text = "∞ / РЕЙС %02d" % int(progress.endless.number)
	var menu: PopupMenu = $Routes.get_popup()
	if progress.endless_unlocked() and menu.get_item_index(ENDLESS_MENU) == -1:
		menu.add_radio_check_item("∞   Бесконечные рейсы", ENDLESS_MENU)
	var endless_item := menu.get_item_index(ENDLESS_MENU)
	if endless_item != -1:
		menu.set_item_checked(endless_item, progress.in_endless)
	for index in range(DispatchLevel.CAMPAIGN.size()):
		var item := menu.get_item_index(index)
		var id: String = DispatchLevel.CAMPAIGN[index].get_file()
		var best := int(progress.best_stars.get(id, 0))
		var title: String = menu.get_item_metadata(item)
		menu.set_item_text(item, title + ("   " + "★".repeat(best) if best else ""))
		menu.set_item_checked(item, index == level and not progress.in_endless)
		menu.set_item_disabled(item, not progress.runs.has(id))


func _restart() -> void:
	if preparing:
		return
	if progress.in_endless:
		progress.endless.log = []
		progress.endless.counters = {}
	else:
		progress.reset_run(progress.active)
	progress.changed()
	_open_level()


func _open_level() -> void:
	_reset_review()
	_set_loss_layout(false)
	_clear_hint()
	var definition := trial_layout
	if not definition:
		definition = DispatchLevel.from_data(progress.endless.layout) if progress.in_endless else DispatchLevel.read_file(DispatchLevel.CAMPAIGN[level])
	route = Route.new(definition) if definition.error.is_empty() else null
	$Hint.visible = route != null
	$Hint.disabled = false
	if route and not route.replay(progress.current_log()):
		route = null
		definition.error = "Не удалось восстановить рейс."
	_update_menu()
	$Routes.disabled = false
	parking.industrial = _industrial()
	parking.winter = _theme() == "winter"
	parking.route = route
	parking.locked = route == null
	parking.cancel_press()
	motion = Motion.IDLE
	animated_bus = Route.EMPTY
	$Undo.hide()
	_layout_result_summary(false)
	$Result/Action.visible = route != null or level != 0
	if not route:
		push_error(definition.error)
		$Result/Award.hide()
		$Result/Title.text = "Ошибка уровня"
		$Result/Report.text = definition.error
		$Result/Action.text = "К первому рейсу"
		result.show()
	else:
		result.hide()
		_show_settled()
		if route.moves == 0:
			status = "В автобусе 2 кресла" if definition.capacities.count(2) == definition.capacities.size() else "Число на крыше — места"
	_layout()
	parking.queue_redraw()
	queue_redraw()


func _undo() -> void:
	if preparing or not route or route.history.is_empty() or (parking.locked and not result.visible):
		return
	_undo_to(route.moves - 1)


func _undo_to(moves: int) -> void:
	var removed := route.moves - moves
	_reset_review()
	_clear_hint()
	$Hint.show()
	$Hint.disabled = false
	for i in range(removed):
		route.undo()
	progress.current_log().resize(moves)
	# Save the truncated log and the matching undo count together.
	progress.count_event("undos", removed)
	result.hide()
	parking.locked = false
	parking.cancel_press()
	$Undo.visible = not route.history.is_empty()
	$Undo.disabled = false
	status = "Ход отменён" if removed == 1 else "Отменено ходов: %d" % removed
	_layout()
	parking.queue_redraw()
	queue_redraw()


func _set_loss_layout(lost: bool) -> void:
	$Result/Analyze.visible = lost
	if lost:
		$Result/Report.offset_top = 83
	$Result/Report.offset_bottom = 185 if lost else (286 if finale_summary else 237)
	$Result/Action.offset_top = 274 if lost else (462 if finale_summary else 335)
	$Result/Action.offset_bottom = $Result/Action.offset_top + 74
	replay.offset_top = 352 if lost else (298 if finale_summary else 250)
	replay.offset_bottom = replay.offset_top + 74


func _start_review() -> void:
	if not route or not route.stranded() or not result.visible:
		return
	loss_review = LossReview.new(route.layout, progress.current_log())
	for item in [$Result/Title, $Result/Report, $Result/Analyze, $Result/Action, replay]:
		item.hide()
	$Result/Review/Title.text = "Разбор поражения"
	$Result/Review/Bus.hide()
	$Result/Review/Facts.text = "Проверяем ходы…"
	$Result/Review/Stars.hide()
	$Result/Review/Return.hide()
	$Result/Review.show()
	$Result/Review/Back.grab_focus()
	_layout()
	set_process(true)


func _reset_review() -> void:
	loss_review = null
	$Result/Review.hide()
	$Result/Title.show()
	$Result/Report.show()
	$Result/Action.show()
	replay.show()


func _close_review() -> void:
	_reset_review()
	set_process(not jobs.is_empty())
	$Result/Analyze.show()
	$Result/Analyze.grab_focus()
	_layout()


func _show_review() -> void:
	if loss_review.mistake == 0:
		$Result/Review/Facts.text = "Не удалось определить ход, на котором пропало решение."
		return
	var move := loss_review.mistake
	var bus := loss_review.bus
	var rear := route.layout.rear[bus]
	var color := route.layout.colors[bus]
	$Result/Review/Title.text = "Ошибка на ходу %d" % move
	$Result/Review/Bus.text = "%s автобус · %s\nЗадняя клетка: ряд %d, столбец %d" % [COLOR_NAMES[color].capitalize(), EXIT_NAMES[route.layout.direction[bus]], rear.y + 1, rear.x + 1]
	$Result/Review/Bus.show()
	$Result/Review/Facts.text = "До выезда путь к победе был.\nПосле выезда — ни одного."
	$Result/Review/Stars.show()
	$Result/Review/Return.text = "Вернуться перед ходом %d" % move
	$Result/Review/Return.show()


func _restore_review() -> void:
	if $Result/Review.visible and loss_review and loss_review.finished and loss_review.mistake > 0:
		_undo_to(loss_review.mistake - 1)


func _clear_hint() -> void:
	search = null
	set_process(not jobs.is_empty())
	parking.hinted_bus = Route.EMPTY
	if $HintCard.visible:
		$HintCard.hide()
		$HintCard/Explanation.text = ""
		_layout()
	parking.blocked_edge.clear()
	parking.queue_redraw()


func _request_hint() -> void:
	if not route or parking.locked or result.visible:
		return
	_clear_hint()
	search = Search.new(route)
	status = "Ищем ход…"
	set_process(true)
	queue_redraw()


func _process(_delta: float) -> void:
	if not jobs.is_empty():
		_poll_generation()
	var deadline := Time.get_ticks_usec() + 1500
	if loss_review:
		while not loss_review.finished and Time.get_ticks_usec() < deadline:
			loss_review.step()
		if loss_review.finished:
			set_process(not jobs.is_empty())
			_show_review()
		return
	if not search:
		return
	while not search.finished and Time.get_ticks_usec() < deadline:
		search.step()
	if not search.finished:
		return
	progress.count_event("hints")
	if search.solution.is_empty():
		status = "Пути нет · отмените ход" if not route.history.is_empty() else "Нет пути к победе"
	else:
		var bus := search.solution[0]
		parking.hinted_bus = bus
		$HintCard/Explanation.text = HintExplanation.describe(route, search.solution)
		$HintCard.show()
		_layout()
		status = "%s · %s" % [Sign.NAMES[route.layout.colors[bus]], EXIT_NAMES[route.layout.direction[bus]]]
	search = null
	set_process(not jobs.is_empty())
	parking.queue_redraw()
	queue_redraw()


func _result_action() -> void:
	if preparing or not result.visible:
		return
	if trial_layout:
		_finish_trial()
		return
	if retry_number > 0:
		_begin_generation(retry_number)
	elif not route:
		_select_level(0)
	elif route.stranded():
		_undo()
	elif route.complete():
		if progress.in_endless:
			_begin_generation(int(progress.endless.number) + 1)
		elif level + 1 < DispatchLevel.CAMPAIGN.size():
			_select_level(level + 1)
		else:
			_enter_endless()


func _theme() -> String:
	if trial_layout:
		return "river"
	return "factory" if progress.in_endless else DispatchLevel.CITIES[DispatchLevel.city_index(level)].theme


func _industrial() -> bool:
	return _theme() == "factory"


func _enter_endless() -> void:
	if not progress.endless_unlocked() or preparing or $Routes.disabled:
		return
	if progress.endless.is_empty():
		_begin_generation(1)
	elif not progress.in_endless:
		_cancel_generation()
		progress.in_endless = true
		progress.changed()
		_open_level()


func _begin_generation(number: int) -> void:
	if preparing or jobs.size() >= 2:
		return
	_clear_hint()
	_reset_review()
	_set_loss_layout(false)
	_layout_result_summary(false)
	preparing = true
	retry_number = number
	token += 1
	var thread := Thread.new()
	var seed := generation_rng.randi_range(1, 2147483647)
	var recent: Array = progress.endless.get("recent", []).duplicate()
	var started := Time.get_ticks_msec()
	if thread.start(Endless.build.bind(seed, number, recent)) != OK:
		_generation_failed("Не удалось начать подготовку парковки.")
		return
	jobs.append({"thread": thread, "token": token, "visible_at": started + PREPARING_MS, "started": started})
	parking.locked = true
	parking.cancel_press()
	$Hint.hide()
	$Undo.hide()
	$Result/Analyze.hide()
	$Result/Award.hide()
	replay.hide()
	$Result/Title.text = "Готовим парковку…"
	$Result/Report.text = "Можно вернуться в кампанию через расписание."
	$Result/Action.hide()
	result.show()
	set_process(true)
	_layout()


func _generation_failed(message: String) -> void:
	preparing = false
	$Result/Title.text = "Парковка не готова"
	$Result/Report.text = message
	$Result/Action.text = "Попробовать снова"
	$Result/Action.show()
	$Result/Action.grab_focus()
	result.show()


func _cancel_generation() -> void:
	token += 1
	preparing = false
	retry_number = 0


func _poll_generation() -> void:
	for i in range(jobs.size() - 1, -1, -1):
		var job := jobs[i]
		var thread: Thread = job.thread
		var current: bool = job.token == token and preparing
		if thread.is_alive() or (current and Time.get_ticks_msec() < job.visible_at):
			continue
		var entry: Dictionary = thread.wait_to_finish()
		jobs.remove_at(i)
		if not current:
			continue
		preparing = false
		if entry.has("error"):
			_generation_failed(entry.error)
			continue
		entry.recent.append(entry.key)
		if entry.recent.size() > Endless.RECENT:
			entry.recent.pop_front()
		progress.endless = entry
		progress.in_endless = true
		retry_number = 0
		progress.changed()
		_open_level()
		if OS.get_cmdline_user_args().has("--endless-trace"):
			print("ENDLESS_READY ", JSON.stringify({"number": entry.number, "ms": Time.get_ticks_msec() - job.started, "attempts": entry.attempts, "build_us": entry.build_us}))
	if jobs.is_empty() and not search and not loss_review:
		set_process(false)


func _exit_tree() -> void:
	if clear_override:
		RenderingServer.set_default_clear_color(original_clear)
	for job in jobs:
		(job.thread as Thread).wait_to_finish()
	jobs.clear()


func _dispatch(bus: int) -> void:
	if parking.locked or not route.parking.has(bus):
		return
	_clear_hint()
	$Hint.disabled = true
	parking.locked = true
	$Undo.disabled = true
	$Routes.disabled = true
	$EditorEntry.disabled = true
	var gap := route.clearance(bus)
	if gap == Route.EMPTY:
		# Commit at acceptance, before yielding to the exit or boarding animation.
		progress.commit_departure(bus, route.layout)
	else:
		progress.count_event("bounces")
	status = "Выезд перекрыт" if gap != Route.EMPTY else "Автобус выезжает"
	queue_redraw()
	await parking.slide(bus, gap)
	if gap != Route.EMPTY:
		$Routes.disabled = false
		$EditorEntry.disabled = false
		parking.locked = false
		$Undo.disabled = false
		$Hint.disabled = false
		return
	route.dock(bus)
	await _animate(Motion.ARRIVE, bus, 0.25)
	var boarding_bus := route.next_boarding_bus()
	while boarding_bus != Route.EMPTY:
		status = "Идёт посадка"
		await _animate(Motion.BOARD, boarding_bus, 0.34)
		route.board(boarding_bus)
		if route.seats[boarding_bus] == route.layout.capacities[boarding_bus]:
			status = "Автобус отправляется"
			if progress.sound_enabled:
				$Departure.play()
			await _animate(Motion.DEPART, boarding_bus, 0.42)
			route.depart(boarding_bus)
		boarding_bus = route.next_boarding_bus()
	_show_settled()


func _layout_result_summary(finale: bool) -> void:
	finale_summary = finale
	$Result/Cities.visible = finale
	$Result/Record.visible = finale
	$Result/Schedule.visible = finale
	var total := DispatchLevel.CAMPAIGN.size()
	$Result/Cities.text = "Авторские рейсы: %d из %d" % [total, total]
	$Result/Title.offset_top = 13 if finale else 22
	$Result/Title.offset_bottom = 68 if finale else 81
	$Result/Award.offset_top = 110 if finale else 80
	$Result/Award.offset_bottom = 160 if finale else 140
	$Result/Award.add_theme_font_size_override("font_size", 37 if finale else 46)
	$Result/Report.offset_top = 209 if finale else 147


func _show_settled() -> void:
	var finale := not trial_layout and not progress.in_endless and level + 1 == DispatchLevel.CAMPAIGN.size()
	_layout_result_summary(route.complete() and finale)
	_set_loss_layout(route.stranded() and not trial_layout)
	$Routes.disabled = false
	$EditorEntry.disabled = false
	$Undo.visible = not route.history.is_empty()
	$Undo.disabled = false
	$Hint.disabled = false
	parking.locked = route.complete() or route.stranded()
	if parking.locked and trial_layout:
		$Hint.hide()
		$Undo.hide()
		$Result/Award.hide()
		replay.hide()
		status = "Парковка свободна" if route.complete() else "Перрон заполнен"
		$Result/Title.text = "Испытание пройдено" if route.complete() else "Испытание не пройдено"
		$Result/Title.add_theme_font_size_override("font_size", 36)
		$Result/Report.text = ("Все пассажиры уехали." if route.complete() else "Первому пассажиру некуда сесть.") + "\nЧерновик не изменён."
		$Result/Action.text = "В редактор"
		result.show()
		$Result/Action.grab_focus()
		queue_redraw()
		return
	if parking.locked:
		$Hint.hide()
		if route.complete():
			if not progress.in_endless and not finale:
				var next_id: String = DispatchLevel.CAMPAIGN[level + 1].get_file()
				if not progress.runs.has(next_id):
					progress.runs[next_id] = []
					progress.changed()
					_update_menu()
			status = "Парковка свободна"
			$Result/Title.text = "Рейс завершён"
			$Result/Action.text = "Следующий рейс · %02d" % (level + 2)
			if progress.in_endless:
				$Result/Action.text = "Следующий рейс"
			elif finale:
				$Result/Title.text = "Кампания пройдена"
				$Result/Action.text = "Бесконечные рейсы"
			elif DispatchLevel.city_index(level) != DispatchLevel.city_index(level + 1):
				var city: Dictionary = DispatchLevel.CITIES[DispatchLevel.city_index(level + 1)]
				$Result/Title.text = city.opened
				$Result/Action.text = "%s · рейс %02d" % [city.arrival, level + 2]
			_show_award()
			if finale:
				_update_menu()
				_layout()
		else:
			status = "Перрон заполнен"
			$Result/Award.hide()
			$Result/Title.text = "Мест больше нет"
			var color := route.layout.tickets[route.queue.front()]
			$Result/Report.text = "%s на билете. Нужен %s автобус." % [Sign.NAMES[color], COLOR_NAMES[color]]
			$Result/Action.text = "Отменить ход"
			$Undo.hide()
		result.show()
		$Result/Action.grab_focus()
	else:
		status = "Пассажиры ждут"
		parking.locked = false
	queue_redraw()


func _show_award() -> void:
	var counters: Dictionary = progress.current_counters()
	var undos := int(counters.get("undos", 0))
	var hints := int(counters.get("hints", 0))
	var bounces := int(counters.get("bounces", 0))
	var departures := route.moves + undos
	var perfect := departures == route.layout.colors.size() and bounces == 0
	var stars := 1
	var reason: String
	if counters.get("legacy", false):
		reason = "Победа в рейсе из старого сохранения.\nПовторите рейс для полной оценки."
	else:
		stars += int(hints == 0) + int(perfect)
		reason = "Без подсказок" if hints == 0 else "Подсказки: %d" % hints
		reason += "\nВыезды: %d из %d · отмены: %d · отскоки: %d" % [departures, route.layout.colors.size(), undos, bounces]
	var award_prefix := "Попытка · " if finale_summary else ""
	$Result/Award.text = award_prefix + "%s%s   %d из 3" % ["★".repeat(stars), "☆".repeat(3 - stars), stars]
	$Result/Award.show()
	$Result/Report.text = reason
	if stars > progress.current_record():
		progress.set_record(stars)
		_update_menu()
	if finale_summary:
		$Result/Record.text = "Рекорд рейса %d: %d из 3" % [level + 1, progress.current_record()]


func _animate(action: Motion, bus: int, seconds: float) -> void:
	motion = action
	animated_bus = bus
	_update_phase(0.0)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(_update_phase, 0.0, 1.0, seconds)
	await tween.finished
	motion = Motion.IDLE
	animated_bus = Route.EMPTY
	queue_redraw()


func _update_phase(value: float) -> void:
	phase = value
	queue_redraw()


func _count_form(count: int, one: String, few: String, many: String) -> String:
	if count % 100 in [11, 12, 13, 14]:
		return many
	match count % 10:
		1: return one
		2, 3, 4: return few
		_: return many


func _text(at: Vector2, words: String, height: int, color: Color, heavy := false, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font: Font = bold if heavy else ThemeDB.fallback_font
	draw_string(font, at, words, align, width, height, color)


func _configure_clear(color: Color) -> bool:
	# A centered page on wide screens must preserve the outer margins.
	var full_page := is_equal_approx(size.x, get_viewport_rect().size.x)
	if full_page and not clear_override:
		original_clear = RenderingServer.get_default_clear_color()
		clear_override = true
	if full_page:
		if RenderingServer.get_default_clear_color() != color:
			RenderingServer.set_default_clear_color(color)
	elif clear_override:
		RenderingServer.set_default_clear_color(original_clear)
		clear_override = false
	return full_page


func _draw() -> void:
	if not is_node_ready() or not route:
		return
	var w := size.x
	var industrial := _industrial()
	var winter := _theme() == "winter"
	var accent := Color("#83cbdc") if winter else (Color("#e9a164") if industrial else GOLD)
	# Fill the full-width parking background with the viewport clear instead
	# of a second large opaque rectangle. The upper bands cover the clear.
	var asphalt := Color("#233f54") if winter else (Color("#362f37") if industrial else ASPHALT)
	if not _configure_clear(asphalt):
		draw_rect(Rect2(0, 567, w, size.y - 567), asphalt)
	draw_rect(Rect2(0, 0, w, 100), Color("#16364c") if winter else (Color("#3d2932") if industrial else INK))
	var banner := Rect2(0, 100, w, 127)
	if winter:
		draw_texture_rect(WINTER, banner, false)
	elif industrial:
		draw_texture_rect(FACTORY, banner, false)
	else:
		var crop_height := TERMINAL.get_width() * banner.size.y / w
		draw_texture_rect_region(TERMINAL, banner, Rect2(0, (TERMINAL.get_height() - crop_height) * 0.39, TERMINAL.get_width(), crop_height))
	var title_width := w - 280
	var title_size := clampi(floori(63 * title_width / maxf(1, bold.get_string_size(route.layout.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 63).x)), 32, 63)
	_text(Vector2(28, banner.get_center().y + (bold.get_ascent(title_size) - bold.get_descent(title_size)) * 0.5), route.layout.title, title_size, INK, true, title_width)
	draw_rect(Rect2(0, 227, w, 5), accent)
	draw_rect(Rect2(0, 232, w, 191), Color("#eff8f8") if winter else (Color("#f5e8d8") if industrial else PAPER))
	_text(Vector2(34, 274), "Очередь", 34, INK, true)
	var n := route.queue.size()
	var total := "Пусто" if n == 0 else "%d %s" % [n, _count_form(n, "пассажир", "пассажира", "пассажиров")]
	_text(Vector2(w - 265, 272), total, 24, FOREST, false, 230, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(35, 285), Vector2(w - 35, 285), Color("#c9c7b5"), 2)
	_draw_queue()
	draw_rect(Rect2(0, 423, w, 141), Color("#cee4ec") if winter else (Color("#e1ccc0") if industrial else SAGE))
	_text(Vector2(34, 465), "Перрон", 34, INK, true)
	_text(Vector2(w - 335, 462), "Стоянок свободно %d/%d" % [route.bays.count(Route.EMPTY), route.bays.size()], 23, FOREST, false, 300, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in range(route.bays.size()):
		_draw_bay(i)
	draw_rect(Rect2(0, 562, w, 5), accent.darkened(0.15))
	_text(Vector2(34, 608), "Парковка", 34, CREAM, true)
	_text(Vector2(218, 605), "Сбой записи" if progress.dirty else "Ходы %02d" % route.moves, 23, accent, true)
	_text(Vector2(w - 338, 606), status, 24, GOLD if status == "Выезд перекрыт" else SAGE, false, 303, HORIZONTAL_ALIGNMENT_RIGHT)
	if motion == Motion.BOARD:
		var target := _bay_rect(route.bays.find(animated_bus)).get_center()
		var current := _queue_center(0).lerp(target, phase)
		current.y -= 35.0 * sin(phase * PI)
		var dimensions := Vector2(88, 98) * lerpf(1.0, 0.34, phase)
		_draw_passenger(route.queue.front(), current, dimensions)


func _queue_center(index: float) -> Vector2:
	return Vector2(34 + (index + 0.5) * (size.x - 68) / mini(8, route.layout.tickets.size()), 341)


func _draw_passenger(ticket: int, center: Vector2, dimensions: Vector2) -> void:
	var color := route.layout.tickets[ticket]
	var sprite := color * 2 + ticket % 2 if color < 2 else color + 2
	draw_texture_rect(PASSENGERS[sprite], Rect2(center - dimensions * 0.5, dimensions), false)
	Sign.paint(self, color, center + dimensions * Vector2(-0.25, 0.13), dimensions.x * 0.52)


func _draw_queue() -> void:
	for i in range(mini(8, route.queue.size())):
		if motion == Motion.BOARD and i == 0:
			continue
		var offset := phase if motion == Motion.BOARD else 0.0
		var center := _queue_center(i - offset)
		var dimensions := Vector2(88, 98) * minf(1.0, (size.x - 68) / mini(8, route.layout.tickets.size()) / 90.0)
		_draw_passenger(route.queue[i], center, dimensions)
	if not route.queue.is_empty():
		_text(Vector2(_queue_center(0).x - 55, 413), "Первый", 22, INK, true, 110, HORIZONTAL_ALIGNMENT_CENTER)
	if route.queue.size() > 8:
		_draw_later_tickets()


func _draw_later_tickets() -> void:
	var remaining := route.queue.size() - 8
	var available := floori((size.x - 238) / 35.0)
	var shown := mini(remaining, available)
	var x := size.x - 34.0 - 35.0 * shown
	if remaining > shown:
		x -= 30
		_text(Vector2(size.x - 60, 412), "…", 20, FOREST)
	_text(Vector2(x - 73, 412), "Далее", 20, FOREST)
	for index in range(shown):
		var color := route.layout.tickets[route.queue[index + 8]]
		Sign.paint(self, color, Vector2(x + 35 * index + 16, 402), 34)


func _bay_rect(index: int) -> Rect2:
	var span := (size.x - 68 - 12 * (route.bays.size() - 1)) / route.bays.size()
	return Rect2(34 + index * (span + 12), 477, span, 70)


func _draw_bay(index: int) -> void:
	var slot := _bay_rect(index)
	var industrial := _industrial()
	draw_rect(slot, Color("#ead7c6") if industrial else Color("#d1dbcc"))
	draw_rect(slot.grow(-2), Color("#947d78") if industrial else Color("#849987"), false, 2)
	var bus := route.bays[index]
	var number := "%02d" % (index + 1)
	if bus == Route.EMPTY:
		_text(Vector2(slot.position.x, 522), number, 28, FOREST, true, slot.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var compact := slot.size.x < 185
	var center := slot.get_center() - (Vector2(0, 14) if compact else Vector2(42, 0))
	var tint := Color.WHITE
	if bus == animated_bus and motion == Motion.ARRIVE:
		center.y += 14 * (1.0 - phase)
		tint.a = phase
	elif bus == animated_bus and motion == Motion.DEPART:
		center.x += 40 * phase
		tint.a = 1.0 - phase
	var color := route.layout.colors[bus]
	if compact:
		Sign.paint(self, color, center, 39, tint)
	else:
		var texture_size := Vector2(96, 42)
		draw_texture_rect(Parking.VEHICLES[color], Rect2(center - texture_size * 0.5, texture_size), false, tint)
		Sign.paint(self, color, center - Vector2(23, 0), 30, tint)
	var free := route.layout.capacities[bus] - route.seats[bus]
	var label := "Ещё %d" % free
	if compact:
		_text(Vector2(slot.position.x, 542), label, 22, INK, true, slot.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var left := slot.get_center().x + 6
		var width := slot.end.x - left - 3
		_text(Vector2(left, 510), label, 27, INK, true, width, HORIZONTAL_ALIGNMENT_CENTER)
		var occupancy := "%d/%d занято" % [route.seats[bus], route.layout.capacities[bus]]
		var desired := ThemeDB.fallback_font.get_string_size(occupancy, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		var font_size := clampi(floori(23 * (width - 1) / maxf(desired, 1.0)), 13, 23)
		_text(Vector2(left, 536), occupancy, font_size, FOREST, false, width, HORIZONTAL_ALIGNMENT_CENTER)
