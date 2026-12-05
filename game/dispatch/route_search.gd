extends RefCounted

# A stack frame represents a settled position after all boarding and departures.
class Frame:
	var route: DispatchRoute
	var incoming: int
	var next_index := 0

	func _init(position: DispatchRoute, move: int) -> void:
		route = position
		incoming = move


var finished := false
var solution: Array[int] = []
var _stack: Array[Frame] = []
var _visited := {}


func _init(start: DispatchRoute) -> void:
	_push(start.copy_position(), DispatchRoute.EMPTY)


func _push(route: DispatchRoute, bus: int) -> void:
	# The remaining queue is a suffix of the fixed level queue. Its length
	# identifies that suffix. Bay order matters for buses of the same colour.
	var key := str(route.parking, "|", route.bays, "|", route.seats, "|", route.queue.size())
	if _visited.has(key):
		return
	_visited[key] = true
	_stack.append(Frame.new(route, bus))


func step() -> void:
	if finished:
		return
	var frame := _stack.back() as Frame
	var route := frame.route
	if route.complete():
		for i in range(1, _stack.size()):
			solution.append(_stack[i].incoming)
		finished = true
		return
	if frame.next_index == route.parking.size() or not route.bays.has(DispatchRoute.EMPTY):
		_stack.pop_back()
		finished = _stack.is_empty()
		return
	var bus := route.parking[frame.next_index]
	frame.next_index += 1
	if route.clearance(bus) != DispatchRoute.EMPTY:
		return
	var next := route.copy_position()
	next.dock(bus, false)
	var waiting := next.next_boarding_bus()
	while waiting != DispatchRoute.EMPTY:
		next.board(waiting)
		if next.seats[waiting] == next.layout.capacities[waiting]:
			next.depart(waiting)
		waiting = next.next_boarding_bus()
	_push(next, bus)
