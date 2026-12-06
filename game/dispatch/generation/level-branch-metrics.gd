extends RefCounted

const Generator := preload("./level-generator.gd")
var _can_win := {}
var _winning_positions := 0
var _winning_edges := 0
var _legal_edges := 0


func measure(start: DispatchRoute, audit_openings := true) -> Dictionary:
	var geometry_open: Array[int] = []
	var winning: Array[int] = []
	var losing: Array[int] = []
	var witnesses := {}
	if not _visit(start):
		return {"error": "Граф позиции противоречит найденному решению"}
	if not audit_openings:
		return {"positions": _winning_positions, "legal_exits": _legal_edges, "winning_exits": _winning_edges}
	for bus in _legal_exits(start):
		geometry_open.append(bus + 1)
		var next := _advance(start, bus)
		# Independently confirm each opening with the same solver used for hints.
		var suffix := Generator.solve(next).solution
		var safe: bool = _can_win[_key(next)]
		if safe != (next.complete() or not suffix.is_empty()):
			return {"error": "Граф расходится с решателем после выезда №%d" % (bus + 1)}
		if safe:
			winning.append(bus + 1)
			var path: Array[int] = [bus + 1]
			for step in suffix:
				path.append(step + 1)
			witnesses[str(bus + 1)] = path
		else:
			losing.append(bus + 1)
	return {"positions": _winning_positions, "legal_exits": _legal_edges, "winning_exits": _winning_edges,
		"start_legal": geometry_open, "start_safe": winning, "start_unsafe": losing, "start_paths": witnesses}


func _visit(position: DispatchRoute) -> bool:
	var key := _key(position)
	if _can_win.has(key):
		return _can_win[key]
	var edges := _legal_exits(position)
	var safe := 0
	for bus in edges:
		# DAG: every edge removes a bus; no cycles and no partial animations.
		if _visit(_advance(position, bus)):
			safe += 1
	if safe > 0:
		_winning_positions += 1
		_winning_edges += safe
		_legal_edges += edges.size()
	var wins := safe > 0 or position.complete()
	_can_win[key] = wins
	return wins


static func _key(r: DispatchRoute) -> String:
	# Same state identity as RouteSearch; the queue is a suffix of a fixed list.
	return str(r.parking, "|", r.bays, "|", r.seats, "|", r.queue.size())


static func _legal_exits(r: DispatchRoute) -> Array[int]:
	var exits: Array[int] = []
	if r.bays.has(DispatchRoute.EMPTY):
		for bus in r.parking:
			if r.clearance(bus) == DispatchRoute.EMPTY:
				exits.append(bus)
	return exits


static func _advance(r: DispatchRoute, bus: int) -> DispatchRoute:
	var child := r.copy_position()
	child.dock(bus, false)
	child.settle_boarding()
	return child
