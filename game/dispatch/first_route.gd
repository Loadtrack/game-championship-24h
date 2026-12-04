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
	var cell: Vector2i = layout.rear[bus] + 2 * layout.direction[bus]
	var gap := 0
	while Rect2i(Vector2i.ZERO, layout.grid).has_point(cell):
		if bus_at(cell) != EMPTY:
			return gap
		cell += layout.direction[bus]
		gap += 1
	return EMPTY


func dock(bus: int) -> void:
	var bay := bays.find(EMPTY)
	assert(parking.has(bus) and clearance(bus) == EMPTY and bay >= 0)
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
