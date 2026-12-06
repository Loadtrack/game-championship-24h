extends RefCounted

const SEARCH := preload("res://dispatch/route_search.gd")
const MAX_BUSES := 8
const MAX_TICKETS := 24
const DEFAULT_PATH := "user://editor-draft.json"
const COLOR_NAMES := ["Красный", "Синий", "Зелёный", "Сиреневый"]
enum State { EDITED, INVALID, SEARCHING, IMPOSSIBLE, READY }

var data := {"title": "Мой рейс", "grid": [4, 4], "bays": 3, "buses": [], "queue": []}
var path: String
var revision := 0
var state := State.EDITED
var detail := "Соберите парковку и очередь, затем проверьте рейс."
var search: SEARCH
var checked: Dictionary = {}


func _init(file_path := DEFAULT_PATH) -> void:
	path = file_path


func edit() -> void:
	revision += 1
	search = null
	checked.clear()
	state = State.EDITED
	detail = "Черновик изменён. Проверьте рейс заново."


func begin() -> bool:
	search = null
	checked.clear()
	var layout := DispatchLevel.from_data(data)
	if not layout.error.is_empty():
		state = State.INVALID
		detail = layout.error
		for i in range(DispatchLevel.COLORS.size()):
			var tag: String = DispatchLevel.COLORS[i] + ":"
			if detail.begins_with(tag):
				detail = COLOR_NAMES[i] + ":" + detail.substr(tag.length())
		return false
	search = SEARCH.new(DispatchRoute.new(layout))
	state = State.SEARCHING
	detail = "Ищем путь… Черновик можно редактировать."
	return true


func advance(budget_us := 1500) -> void:
	if state != State.SEARCHING or not search or search.finished:
		return
	var until := Time.get_ticks_usec() + budget_us
	while not search.finished and Time.get_ticks_usec() < until:
		search.step()


func finish(serial: int, snapshot: Dictionary, solution: Array[int]) -> bool:
	# This callback may be deferred across a tap. Never unlock a different version.
	if serial != revision or state != State.SEARCHING or snapshot != data:
		return false
	search = null
	if solution.is_empty():
		state = State.IMPOSSIBLE
		detail = "Нет пути к победе"
	else:
		state = State.READY
		checked = snapshot.duplicate(true)
		detail = "Решение есть · выездов: %d" % solution.size()
	return true


func trial() -> Dictionary:
	return checked.duplicate(true) if state == State.READY and checked == data else {}


func save() -> bool:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return false
	var bytes := (JSON.stringify(data, "  ") + "\n").to_utf8_buffer()
	file.store_buffer(bytes)
	file.flush()
	var ok := file.get_error() == OK and file.get_position() == bytes.size()
	file.close()
	if ok:
		ok = DirAccess.rename_absolute(path + ".tmp", path) == OK
	if not ok:
		DirAccess.remove_absolute(path + ".tmp")
	return ok


func restore() -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > 16384:
		return false
	var value: Variant = JSON.parse_string(file.get_as_text())
	if not _editable(value):
		return false
	data = value
	edit()
	detail = "Черновик загружен. Проверьте перед испытанием."
	return true


static func _num(value: Variant, lo: int, hi: int) -> bool:
	return (value is int or value is float) and value >= lo and value <= hi and value == floor(value)


static func _editable(value: Variant) -> bool:
	# A draft can have a collision, a nose outside the field, or unmatched tickets.
	if not value is Dictionary or value.get("title") != "Мой рейс":
		return false
	if not value.get("grid") is Array or value.grid.size() != 2 or not _num(value.grid[0], 4, 7) or not _num(value.grid[1], 4, 7) or not _num(value.get("bays"), 3, 7):
		return false
	if not value.get("buses") is Array or value.buses.size() > MAX_BUSES or not value.get("queue") is Array or value.queue.size() > MAX_TICKETS:
		return false
	for bus in value.buses:
		if not bus is Dictionary or not DispatchLevel.COLORS.has(bus.get("color")) or not DispatchLevel.DIRECTIONS.has(bus.get("direction")) or not _num(bus.get("capacity"), 1, 3):
			return false
		if not bus.get("rear") is Array or bus.rear.size() != 2 or not _num(bus.rear[0], 0, int(value.grid[0]) - 1) or not _num(bus.rear[1], 0, int(value.grid[1]) - 1):
			return false
	for ticket in value.queue:
		if not DispatchLevel.COLORS.has(ticket):
			return false
	return true
