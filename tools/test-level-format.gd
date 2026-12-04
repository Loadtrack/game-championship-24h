extends SceneTree

const Route := preload("res://dispatch/first_route.gd")
var failures := 0
var fixture := "user://99-fixture-%d.json" % OS.get_process_id()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)


func _read(text: String) -> DispatchLevel:
	var file := FileAccess.open(fixture, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return DispatchLevel.read_file(fixture)


func _invalid(text: String, reason: String) -> void:
	var error := _read(text).error
	_check(error.begins_with(fixture.get_file()) and error.contains(reason), "Диагностика: %s, ожидалось: %s" % [error, reason])


func _initialize() -> void:
	var source := FileAccess.get_file_as_string(DispatchLevel.CAMPAIGN[0])
	var data: Dictionary = JSON.parse_string(source)
	data.buses[1].rear = [1, 2]
	_invalid(JSON.stringify(data), "пересечение")
	data.buses[1].rear = [3, 0]
	_invalid(JSON.stringify(data), "за границей")
	data.buses[1].rear = [3, 2]
	data.buses[1].capacity = 1
	_invalid(JSON.stringify(data), "blue: мест 1, билетов 2")
	data.buses[1].capacity = 1.5
	_invalid(JSON.stringify(data), "вместимость")
	_invalid(source.replace('"right"', '"sideways"'), "направление")
	_invalid(source.replace('"red"', '"white"'), "цвет")
	_invalid(source.replace('"bays": 3', '"bays": 2'), "перрона")
	_invalid("{}", "title")
	_invalid("[1, 2]", "объект")
	_invalid('{\n"title": ]}', "строке 2")

	# A different grid, two buses of the same colour, unequal capacities.
	# Each move is issued through the same model the screen uses.
	var custom := {
		"title": "Проверка", "grid": [6, 4], "bays": 5,
		"buses": [
			{"color": "plum", "rear": [5, 2], "direction": "up", "capacity": 1},
			{"color": "blue", "rear": [0, 3], "direction": "right", "capacity": 1},
			{"color": "plum", "rear": [2, 0], "direction": "left", "capacity": 2},
		],
		"queue": ["blue", "plum", "plum", "plum"],
	}
	var sample := _read(JSON.stringify(custom))
	_check(sample.error.is_empty(), sample.error)
	if sample.error.is_empty():
		var route := Route.new(sample)
		_check(route.bays.size() == 5 and route.layout.grid == Vector2i(6, 4), "Размеры из файла")
		route.dock(2)
		route.dock(0)
		route.dock(1)
		for expected in [1, 2, 2, 0]:
			var bus := route.next_boarding_bus()
			_check(bus == expected, "Посадка по цвету и порядку мест")
			if bus == Route.EMPTY:
				break
			route.board(bus)
			if route.seats[bus] == sample.capacities[bus]:
				route.depart(bus)
		_check(route.complete(), "Отправление всех автобусов разной вместимости")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture))
	_check(DispatchLevel.read_file(fixture).error.contains("Файл не открылся"), "Отсутствующий файл")
	if failures == 0:
		print("Формат уровня, диагностика и посадка по цвету проверены.")
	quit(1 if failures else 0)
