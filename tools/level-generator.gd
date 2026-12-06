extends RefCounted

const Search := preload("res://dispatch/route_search.gd")
const DIRECTIONS := ["up", "right", "down", "left"]
const ATTEMPTS := 48
const MAX_BUSES := 8


static func generate(seed: int, grid: Vector2i, colors: int, bays: int, limit := ATTEMPTS) -> Dictionary:
	if absi(seed) > 2147483647 or seed < -2147483647:
		return _error(0, "seed: нужно целое от −2147483647 до 2147483647")
	if grid.x < 4 or grid.x > 8 or grid.y < 4 or grid.y > 8:
		return _error(0, "Парковка: ширина и высота должны быть от 4 до 8 клеток")
	if colors < 2 or colors > DispatchLevel.COLORS.size():
		return _error(0, "Поддерживается от 2 до 4 цветов")
	if bays < 3 or bays > 7:
		return _error(0, "У перрона должно быть от 3 до 7 мест")
	if limit < 1 or limit > ATTEMPTS:
		return _error(0, "Лимит попыток должен быть от 1 до %d" % ATTEMPTS)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	@warning_ignore("integer_division")
	var count := mini(MAX_BUSES, grid.x * grid.y / 4)
	var placements := _placements(grid)
	var rejected := {"geometry": 0, "unsolvable": 0}
	for attempt in range(1, limit + 1):
		var buses := _park(placements, count, rng)
		if buses.size() != count:
			rejected.geometry += 1
			continue
		var queue := _tickets(buses, colors, rng)
		var json := JSON.stringify({"title": "Пробный рейс · %d" % seed, "grid": [grid.x, grid.y],
			"bays": bays, "buses": buses, "queue": queue}, "  ") + "\n"
		var level := read_json(json)
		if not level.error.is_empty():
			return _error(attempt, "Кандидат не прошёл загрузчик: %s" % level.error)
		var search := solve(DispatchRoute.new(level))
		if search.solution.is_empty():
			rejected.unsolvable += 1
			continue
		var replay := DispatchRoute.new(level)
		if not replay.replay(search.solution) or not replay.complete() or replay.moves != count:
			return _error(attempt, "Путь решателя не привёл к победе при повторе")
		return {"json": json, "solution": search.solution, "attempts": attempt, "rejected": rejected}
	var result := _error(limit, "Лимит попыток исчерпан (%d): не размещены %d, без решения %d" % [limit, rejected.geometry, rejected.unsolvable])
	result.rejected = rejected
	return result


static func read_json(text: String) -> DispatchLevel:
	var file := FileAccess.create_temp(FileAccess.WRITE, "avtovokzal-level", "json")
	if not file:
		var level := DispatchLevel.new()
		level.error = "Не удалось открыть временный JSON: %s" % error_string(FileAccess.get_open_error())
		return level
	file.store_string(text)
	file.flush()
	# The temporary file remains available until this FileAccess is released.
	return DispatchLevel.read_file(file.get_path_absolute())


static func solve(route: DispatchRoute) -> Search:
	var search := Search.new(route)
	while not search.finished:
		search.step()
	return search


static func _error(attempts: int, reason: String) -> Dictionary:
	return {"error": reason, "attempts": attempts}


static func _placements(grid: Vector2i) -> Array:
	var result := []
	var bounds := Rect2i(Vector2i.ZERO, grid)
	for y in range(grid.y):
		for x in range(grid.x):
			var tail := Vector2i(x, y)
			for direction: String in DIRECTIONS:
				var nose: Vector2i = tail + DispatchLevel.DIRECTIONS[direction]
				if bounds.has_point(nose):
					result.append([tail, nose, direction])
	return result


static func _park(placements: Array, count: int, rng: RandomNumberGenerator) -> Array:
	var choices := placements.duplicate()
	_shuffle(choices, rng)
	var occupied := {}
	var buses := []
	for choice: Array in choices:
		if occupied.has(choice[0]) or occupied.has(choice[1]):
			continue
		occupied[choice[0]] = true
		occupied[choice[1]] = true
		buses.append({"rear": [choice[0].x, choice[0].y], "direction": choice[2]})
		if buses.size() == count:
			break
	return buses


static func _tickets(buses: Array, colors: int, rng: RandomNumberGenerator) -> Array:
	var palette := DispatchLevel.COLORS.slice(0, colors)
	_shuffle(palette, rng)
	var queue := []
	for i in range(buses.size()):
		var color: String = palette[i] if i < colors else palette[rng.randi_range(0, colors - 1)]
		var seats := rng.randi_range(1, 3)
		buses[i].color = color
		buses[i].capacity = seats
		for seat in range(seats):
			queue.append(color)
	_shuffle(queue, rng)
	return queue


static func _shuffle(values: Array, rng: RandomNumberGenerator) -> void:
	for i in range(values.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var value: Variant = values[i]
		values[i] = values[j]
		values[j] = value
