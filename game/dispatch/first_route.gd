extends RefCounted

# Cells run from the rear towards the nose. Passenger numbers preserve their
# identity in the queue, even when two consecutive tickets have the same route.
const GRID_SIZE := 5
const CAPACITY := 2
const EMPTY := -1

var rear: Array[Vector2i] = [Vector2i(0, 2), Vector2i(3, 2)]
var direction: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.UP]
var tickets: Array[int] = [0, 0, 1, 1]
var parking: Array[int] = []
var bays: Array[int] = [EMPTY, EMPTY, EMPTY]
var queue: Array[int] = []
var seats: Array[int] = []
var moves := 0
var history: Array[Dictionary] = []


func _init(level := 0) -> void:
	if level == 1:
		rear.append_array([Vector2i(1, 0), Vector2i(4, 3)])
		direction.append_array([Vector2i.LEFT, Vector2i.DOWN])
		tickets.assign([0, 1, 0, 2, 1, 3, 2, 3])
	parking.assign(range(rear.size()))
	seats.resize(rear.size())
	seats.fill(0)
	queue.assign(range(tickets.size()))


func bus_at(cell: Vector2i) -> int:
	for bus in parking:
		if cell == rear[bus] or cell == rear[bus] + direction[bus]:
			return bus
	return EMPTY


# Returns the number of unobstructed cells, or EMPTY for a clear exit.
func clearance(bus: int) -> int:
	var cell: Vector2i = rear[bus] + 2 * direction[bus]
	var gap := 0
	while Rect2i(0, 0, GRID_SIZE, GRID_SIZE).has_point(cell):
		if bus_at(cell) != EMPTY:
			return gap
		cell += direction[bus]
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
	var bus: int = tickets[queue.front()]
	return bus if bays.has(bus) else EMPTY


func board(bus: int) -> void:
	assert(next_boarding_bus() == bus and seats[bus] < CAPACITY)
	queue.pop_front()
	seats[bus] += 1


func depart(bus: int) -> void:
	assert(seats[bus] == CAPACITY and bays.has(bus))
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
