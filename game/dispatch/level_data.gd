class_name DispatchLevel
extends RefCounted

const CAMPAIGN := [
	"res://levels/01-first-dispatch.json",
	"res://levels/02-rush-hour.json",
	"res://levels/03-bridge-stop.json",
	"res://levels/04-market.json",
	"res://levels/05-short-run.json",
	"res://levels/06-two-banks.json",
	"res://levels/07-bridge-exit.json",
	"res://levels/08-siding.json",
	"res://levels/09-junction.json",
	"res://levels/10-sunset.json",
	"res://levels/11-factory-gate.json",
	"res://levels/12-shift-change.json",
	"res://levels/13-ticket-relay.json",
	"res://levels/14-paired-tickets.json",
	"res://levels/15-early-dispatch.json",
	"res://levels/16-two-exits.json",
	"res://levels/17-boarding-chain.json",
	"res://levels/18-reserve-exit.json",
	"res://levels/19-row-by-row.json",
	"res://levels/20-last-shift.json",
	"res://levels/21-circle-in-snow.json",
	"res://levels/22-deceptive-circle.json",
	"res://levels/23-crossing-tracks.json",
	"res://levels/24-one-bay-two-shuttles.json",
	"res://levels/25-two-red-tracks.json",
	"res://levels/26-space-to-clear.json",
	"res://levels/27-second-ticket.json",
	"res://levels/28-one-seat-to-spare.json",
	"res://levels/29-early-berth.json",
	"res://levels/30-three-cities.json",
]
const CITIES := [
	{"title": "Приречный", "first": 0, "theme": "river"},
	{"title": "Заводской", "first": 10, "theme": "factory", "opened": "Заводской открыт", "arrival": "В Заводской"},
	{"title": "Северный", "first": 20, "theme": "winter", "opened": "Северный открыт", "arrival": "В Северный"},
]
const COLORS := ["red", "blue", "green", "plum"]
const DIRECTIONS := {
	"up": Vector2i.UP, "right": Vector2i.RIGHT, "down": Vector2i.DOWN, "left": Vector2i.LEFT
}

var title: String
var grid: Vector2i
var bay_count: int
var rear: Array[Vector2i] = []
var direction: Array[Vector2i] = []
var capacities: Array[int] = []
var colors: Array[int] = []
var tickets: Array[int] = []
var error: String


static func city_index(route_index: int) -> int:
	for index in range(CITIES.size() - 1, -1, -1):
		if route_index >= CITIES[index].first:
			return index
	return 0


static func from_data(data: Variant) -> DispatchLevel:
	var level := DispatchLevel.new()
	level.error = level._decode(data)
	return level


static func read_file(path: String) -> DispatchLevel:
	var result := DispatchLevel.new()
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		result.error = "Файл не открылся (%s)" % error_string(FileAccess.get_open_error())
	else:
		var json := JSON.new()
		if json.parse(file.get_as_text()) == OK:
			result.error = result._decode(json.data)
		else:
			result.error = "Ошибка JSON в строке %d: %s" % [json.get_error_line() + 1, json.get_error_message()]
	if not result.error.is_empty():
		result.error = "%s — %s" % [path.get_file(), result.error]
	return result


static func _integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value == floor(value) and abs(value) <= 2147483647


static func _pair(value: Variant) -> bool:
	return value is Array and value.size() == 2 and _integer(value[0]) and _integer(value[1])


func _decode(data: Variant) -> String:
	if not data is Dictionary:
		return "Ожидается объект уровня"
	if not data.get("title") is String or data.title.strip_edges().is_empty():
		return "Заполните название title"
	title = data.title.strip_edges()
	if not _pair(data.get("grid")) or data.grid[0] < 1 or data.grid[1] < 1:
		return "Размеры поля grid должны быть двумя положительными целыми числами"
	grid = Vector2i(int(data.grid[0]), int(data.grid[1]))
	if not _integer(data.get("bays")) or data.bays < 3 or data.bays > 7:
		return "У перрона должно быть от 3 до 7 мест (bays)"
	bay_count = int(data.bays)
	if not data.get("buses") is Array or data.buses.is_empty():
		return "Список buses должен содержать автобусы"
	var occupied := {}
	var places := [0, 0, 0, 0]
	for bus in data.buses:
		var issue := _add_bus(bus, occupied)
		if not issue.is_empty():
			return "Автобус %d: %s" % [rear.size() + 1, issue]
		places[colors.back()] += capacities.back()
	if not data.get("queue") is Array:
		return "Очередь queue должна быть списком цветов"
	var counts := [0, 0, 0, 0]
	for ticket in data.queue:
		var color := COLORS.find(ticket)
		if color < 0:
			return "Билет %d: неизвестный цвет" % (tickets.size() + 1)
		tickets.append(color)
		counts[color] += 1
	for color in range(COLORS.size()):
		if counts[color] != places[color]:
			return "%s: мест %d, билетов %d" % [COLORS[color], places[color], counts[color]]
	return ""


func _add_bus(bus: Variant, occupied: Dictionary) -> String:
	if not bus is Dictionary or not COLORS.has(bus.get("color")):
		return "неизвестный цвет"
	if not _pair(bus.get("rear")):
		return "rear должен содержать две целые координаты"
	if not DIRECTIONS.has(bus.get("direction")):
		return "неизвестное направление"
	if not _integer(bus.get("capacity")) or bus.capacity < 1:
		return "вместимость capacity должна быть положительным целым числом"
	var tail := Vector2i(int(bus.rear[0]), int(bus.rear[1]))
	var step: Vector2i = DIRECTIONS[bus.direction]
	for cell: Vector2i in [tail, tail + step]:
		if not Rect2i(Vector2i.ZERO, grid).has_point(cell):
			return "клетка %s за границей поля" % cell
		if occupied.has(cell):
			return "пересечение с автобусом %d в клетке %s" % [occupied[cell], cell]
		occupied[cell] = rear.size() + 1
	rear.append(tail)
	direction.append(step)
	colors.append(COLORS.find(bus.color))
	capacities.append(int(bus.capacity))
	return ""
