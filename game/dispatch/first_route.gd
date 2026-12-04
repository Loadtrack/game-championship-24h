extends RefCounted

# Cells run from the rear towards the nose. Passenger numbers preserve their
# identity in the queue, even when two consecutive tickets have the same route.
const GRID_SIZE := 5
const REAR := [Vector2i(0, 2), Vector2i(3, 2)]
const DIRECTION := [Vector2i.RIGHT, Vector2i.UP]
const TICKETS := [0, 0, 1, 1]
const CAPACITY := 2
const EMPTY := -1

var parking: Array[int] = [0, 1]
var bays: Array[int] = [EMPTY, EMPTY, EMPTY]
var queue: Array[int] = [0, 1, 2, 3]
var seats: Array[int] = [0, 0]
var moves := 0


func bus_at(cell: Vector2i) -> int:
	for bus in parking:
		if cell == REAR[bus] or cell == REAR[bus] + DIRECTION[bus]:
			return bus
	return EMPTY


# Returns the number of unobstructed cells, or EMPTY for a clear exit.
func clearance(bus: int) -> int:
	var cell: Vector2i = REAR[bus] + 2 * DIRECTION[bus]
	var gap := 0
	while Rect2i(0, 0, GRID_SIZE, GRID_SIZE).has_point(cell):
		if bus_at(cell) != EMPTY:
			return gap
		cell += DIRECTION[bus]
		gap += 1
	return EMPTY


func dock(bus: int) -> void:
	var bay := bays.find(EMPTY)
	assert(parking.has(bus) and clearance(bus) == EMPTY and bay >= 0)
	parking.erase(bus)
	bays[bay] = bus
	moves += 1


func next_boarding_bus() -> int:
	if queue.is_empty():
		return EMPTY
	var bus: int = TICKETS[queue.front()]
	return bus if bays.has(bus) else EMPTY


func board(bus: int) -> void:
	assert(next_boarding_bus() == bus and seats[bus] < CAPACITY)
	queue.pop_front()
	seats[bus] += 1


func depart(bus: int) -> void:
	assert(seats[bus] == CAPACITY and bays.has(bus))
	bays[bays.find(bus)] = EMPTY


func complete() -> bool:
	return queue.is_empty() and parking.is_empty() and not bays.has(0) and not bays.has(1)
