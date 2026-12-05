class_name DispatchRoute
extends RefCounted

# Cells run from the rear towards the nose. Passenger numbers preserve their
# identity in the queue, even when two consecutive tickets have the same route.
const EMPTY := -1

var layout: DispatchLevel
var parking: Array[int] = []
var bays: Array[int] = []
var queue: Array[int] = []
var seats: Array[int] = []
var moves := 0
var history: Array[Dictionary] = []


func _init(definition: DispatchLevel) -> void:
	layout = definition
	parking.assign(range(layout.rear.size()))
	bays.resize(layout.bay_count)
	bays.fill(EMPTY)
	seats.resize(layout.rear.size())
	seats.fill(0)
	queue.assign(range(layout.tickets.size()))


func bus_at(cell: Vector2i) -> int:
	for bus in parking:
		if cell == layout.rear[bus] or cell == layout.rear[bus] + layout.direction[bus]:
			return bus
	return EMPTY


# Returns the number of unobstructed cells, or EMPTY for a clear exit.
func clearance(bus: int) -> int:
	var step := layout.direction[bus]
	var nose := layout.rear[bus] + step
	var nearest := EMPTY
	for other in parking:
		if other == bus:
			continue
		for cell: Vector2i in [layout.rear[other], layout.rear[other] + layout.direction[other]]:
			var offset := cell - nose
			var distance := offset.x * step.x + offset.y * step.y
			if distance > 0 and offset == step * distance:
				if nearest == EMPTY or distance - 1 < nearest:
					nearest = distance - 1
	return nearest


func copy_position() -> DispatchRoute:
	var copy := DispatchRoute.new(layout)
	copy.parking.assign(parking)
	copy.bays.assign(bays)
	copy.queue.assign(queue)
	copy.seats.assign(seats)
	copy.moves = moves
	return copy


func dock(bus: int, remember := true) -> void:
	var bay := bays.find(EMPTY)
	assert(parking.has(bus) and clearance(bus) == EMPTY and bay >= 0)
	if remember:
		history.append({
			"parking": parking.duplicate(), "bays": bays.duplicate(),
			"queue": queue.duplicate(), "seats": seats.duplicate(),
		})
	parking.erase(bus)
	bays[bay] = bus
	moves += 1


func next_boarding_bus() -> int:
	if queue.is_empty():
		return EMPTY
	var ticket_color := layout.tickets[queue.front()]
	for bus in bays:
		if bus != EMPTY and layout.colors[bus] == ticket_color and seats[bus] < layout.capacities[bus]:
			return bus
	return EMPTY


func board(bus: int) -> void:
	assert(next_boarding_bus() == bus and seats[bus] < layout.capacities[bus])
	queue.pop_front()
	seats[bus] += 1


func depart(bus: int) -> void:
	assert(seats[bus] == layout.capacities[bus] and bays.has(bus))
	bays[bays.find(bus)] = EMPTY


func complete() -> bool:
	return queue.is_empty() and parking.is_empty() and bays.count(EMPTY) == bays.size()


func stranded() -> bool:
	return not queue.is_empty() and not bays.has(EMPTY) and next_boarding_bus() == EMPTY


func undo() -> void:
	if history.is_empty():
		return
	var before: Dictionary = history.pop_back()
	parking.assign(before.parking)
	bays.assign(before.bays)
	queue.assign(before.queue)
	seats.assign(before.seats)
	moves -= 1
