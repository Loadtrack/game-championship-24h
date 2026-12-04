extends RefCounted
class_name GameModel

const DIRECTIONS := ["up", "down", "left", "right"]

static func initial_state(level: Dictionary) -> Dictionary:
	var buses: Array = []
	for source in level.get("buses", []):
		var bus: Dictionary = source.duplicate(true)
		bus["on_board"] = true
		bus["on_platform"] = false
		bus["load"] = 0
		buses.append(bus)
	return {"buses": buses, "queue_index": 0, "moves": 0, "blocked": 0, "hints": 0, "undos": 0}

static func validate_level(level: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	if not level.has("id") or str(level.id).is_empty(): errors.append("Отсутствует id уровня")
	var board: Dictionary = level.get("board", {})
	var w := int(board.get("width", 0)); var h := int(board.get("height", 0))
	if w < 4 or h < 4: errors.append("Размер поля должен быть не меньше 4×4")
	var slots := int(level.get("platform_slots", 0))
	if slots < 3 or slots > 7: errors.append("Количество мест перрона должно быть от 3 до 7")
	var ids := {}
	var occupied := {}
	var capacities := {}
	for bus in level.get("buses", []):
		var bid := str(bus.get("id", ""))
		if bid.is_empty() or ids.has(bid): errors.append("Пустой или повторяющийся ID автобуса: " + bid)
		ids[bid] = true
		var x := int(bus.get("x", -1)); var y := int(bus.get("y", -1)); var length := int(bus.get("length", 0))
		var orientation := str(bus.get("orientation", "")); var direction := str(bus.get("direction", ""))
		if length < 2 or length > 4: errors.append("Недопустимая длина автобуса " + bid)
		if orientation not in ["horizontal", "vertical"]: errors.append("Недопустимая ориентация " + bid)
		if direction not in DIRECTIONS: errors.append("Недопустимое направление " + bid)
		if orientation == "horizontal" and direction not in ["left", "right"]: errors.append("Направление не совпадает с ориентацией " + bid)
		if orientation == "vertical" and direction not in ["up", "down"]: errors.append("Направление не совпадает с ориентацией " + bid)
		var capacity := int(bus.get("capacity", 0)); capacities[str(bus.get("color", ""))] = int(capacities.get(str(bus.get("color", "")), 0)) + capacity
		if capacity < 1: errors.append("Вместимость должна быть положительной: " + bid)
		for i in range(maxi(0, length)):
			var cx := x + (i if orientation == "horizontal" else 0)
			var cy := y + (i if orientation == "vertical" else 0)
			if cx < 0 or cy < 0 or cx >= w or cy >= h: errors.append("Автобус за границей поля: " + bid)
			var cell := "%d:%d" % [cx, cy]
			if occupied.has(cell): errors.append("Пересечение автобусов: " + bid + " и " + str(occupied[cell]))
			occupied[cell] = bid
	var passenger_ids := {}
	var demand := {}
	for p in level.get("passengers", []):
		var pid := str(p.get("id", "")); var color := str(p.get("color", ""))
		if pid.is_empty() or passenger_ids.has(pid): errors.append("Пустой или повторяющийся ID пассажира: " + pid)
		passenger_ids[pid] = true
		demand[color] = int(demand.get(color, 0)) + 1
	for color in demand:
		if int(capacities.get(color, 0)) < int(demand[color]): errors.append("Недостаточно мест в автобусах цвета " + color)
	if level.get("buses", []).is_empty(): errors.append("На уровне нет автобусов")
	return errors

static func bus_cells(bus: Dictionary) -> Array:
	var cells := []
	for i in range(int(bus.length)):
		cells.append(Vector2i(int(bus.x) + (i if bus.orientation == "horizontal" else 0), int(bus.y) + (i if bus.orientation == "vertical" else 0)))
	return cells

static func can_exit(state: Dictionary, bus_index: int, level: Dictionary) -> bool:
	var buses: Array = state.buses
	var bus: Dictionary = buses[bus_index]
	var w := int(level.board.width); var h := int(level.board.height)
	var cells := {}
	for i in range(buses.size()):
		if i == bus_index or not buses[i].on_board: continue
		for cell in bus_cells(buses[i]): cells[cell] = true
	var x := int(bus.x); var y := int(bus.y); var length := int(bus.length)
	match str(bus.direction):
		"right":
			for cx in range(x + length, w):
				if cells.has(Vector2i(cx, y)): return false
		"left":
			for cx in range(x - 1, -1, -1):
				if cells.has(Vector2i(cx, y)): return false
		"down":
			for cy in range(y + length, h):
				if cells.has(Vector2i(x, cy)): return false
		"up":
			for cy in range(y - 1, -1, -1):
				if cells.has(Vector2i(x, cy)): return false
	return true

static func platform_count(state: Dictionary) -> int:
	var count := 0
	for bus in state.buses:
		if bus.on_platform: count += 1
	return count

static func process_boarding(state: Dictionary, level: Dictionary) -> void:
	var passengers: Array = level.passengers
	while int(state.queue_index) < passengers.size():
		var wanted := str(passengers[int(state.queue_index)].color)
		var found := -1
		for i in range(state.buses.size()):
			var bus: Dictionary = state.buses[i]
			if bus.on_platform and str(bus.color) == wanted and int(bus.load) < int(bus.capacity):
				found = i; break
		if found < 0: break
		state.buses[found].load = int(state.buses[found].load) + 1
		state.queue_index = int(state.queue_index) + 1
		if int(state.buses[found].load) >= int(state.buses[found].capacity):
			state.buses[found].on_platform = false

static func apply_move(state: Dictionary, bus_index: int, level: Dictionary) -> Dictionary:
	var next: Dictionary = state.duplicate(true)
	if bus_index < 0 or bus_index >= next.buses.size(): return {"ok": false, "reason": "Автобус не найден"}
	if not next.buses[bus_index].on_board: return {"ok": false, "reason": "Автобус уже покинул парковку"}
	if not can_exit(next, bus_index, level):
		next.blocked = int(next.blocked) + 1
		return {"ok": false, "blocked": true, "reason": "Выезд перекрыт другим автобусом", "state": next}
	if platform_count(next) >= int(level.platform_slots): return {"ok": false, "reason": "Все места у перрона заняты"}
	next.buses[bus_index].on_board = false
	next.buses[bus_index].on_platform = true
	next.moves = int(next.moves) + 1
	process_boarding(next, level)
	return {"ok": true, "state": next}

static func is_won(state: Dictionary, level: Dictionary) -> bool:
	if int(state.queue_index) < level.passengers.size(): return false
	for bus in state.buses:
		if bus.on_board or bus.on_platform: return false
	return true

static func is_lost(state: Dictionary, level: Dictionary) -> bool:
	if is_won(state, level): return false
	if platform_count(state) < int(level.platform_slots): return false
	if int(state.queue_index) >= level.passengers.size(): return false
	var wanted := str(level.passengers[int(state.queue_index)].color)
	for bus in state.buses:
		if bus.on_platform and str(bus.color) == wanted and int(bus.load) < int(bus.capacity): return false
	return true

static func canonical(state: Dictionary) -> String:
	var parts := [str(state.queue_index)]
	for bus in state.buses:
		parts.append("%s,%s,%s" % [int(bus.on_board), int(bus.on_platform), int(bus.load)])
	return ";".join(parts)
