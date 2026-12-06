extends SceneTree

const Search := preload("res://dispatch/route_search.gd")
const R23 := "23-crossing-tracks.json"
const R24 := "24-one-bay-two-shuttles.json"
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func win_path(route: DispatchRoute) -> Array[int]:
	var search := Search.new(route)
	while not search.finished:
		search.step()
	return search.solution


func snapshot(route: DispatchRoute) -> Array:
	return [route.queue.duplicate(), route.bays.duplicate(), route.seats.duplicate(), route.parking.duplicate(), route.moves]


func check_23(route: DispatchRoute) -> void:
	check(route.replay([0]), "23: red prepares the fork")
	check(route.clearance(1) == -1 and route.clearance(2) == 1 and route.clearance(3) == 0,
		"23: green crosses blue with a one-cell gap and touches plum's nose")
	check(route.replay([1]), "23: the common green move")
	check(route.clearance(2) == -1 and route.clearance(3) == -1 and route.queue == [2, 3, 4, 5] and route.bays == [0, 1, -1],
		"23: two simultaneous openings, blue at the head and one bay")
	var original := snapshot(route)
	var blue := route.copy_position()
	var plum := route.copy_position()
	check(blue.replay([2]) and blue.queue == [5] and blue.bays == [-1, -1, -1] and blue.seats == [2, 2, 1, 0] and win_path(blue) == [3],
		"23: blue boards first, then waiting green and red, leaving three free bays")
	check(plum.replay([3]) and plum.queue == route.queue and plum.bays == [0, 1, 3] and plum.seats == [1, 1, 0, 0] and win_path(plum).is_empty(),
		"23: plum boards nobody, all bays occupied, no continuation")
	check(snapshot(route) == original, "23: independent copies leave original unchanged")


func check_24(route: DispatchRoute) -> void:
	check(route.replay([0, 1]) and route.queue == [2, 3, 4, 5, 6, 7] and route.bays == [0, 1, -1] and route.seats == [1, 1, 0, 0, 0],
		"24: two occupied buses with one rider apiece, exactly one free bay")
	check(route.clearance(2) == -1 and route.clearance(3) == -1 and route.clearance(4) == -1,
		"24: both green buses are selectable, as is the later plum shuttle")
	var original := snapshot(route)
	var short := route.copy_position()
	var long := route.copy_position()
	check(long.replay([4]) and long.queue == [3, 4, 5, 6, 7] and long.bays == [0, 1, 4] and long.seats == [1, 1, 0, 0, 1] and win_path(long).is_empty(),
		"24: same green ticket boards the long bus, but blocks the last bay")
	check(short.replay([2]) and short.queue == [3, 4, 5, 6, 7] and short.bays == [0, 1, -1] and short.seats == [1, 1, 1, 0, 0],
		"24: first shuttle leaves the waiting buses untouched; plum in front, one bay")
	# Check the actual events of the second move, not only its settled result.
	short.dock(3)
	for expected: Array in [[3, 4, 1, [1, 1, 1, 1, 0]], [1, 5, 2, [1, 2, 1, 1, 0]], [0, 6, 3, [2, 2, 1, 1, 0]]]:
		var bus: int = expected[0]
		if short.next_boarding_bus() != bus:
			check(false, "24: plum, then waiting blue, then waiting red")
			return
		short.board(bus)
		short.depart(bus)
		check(short.queue.front() == expected[1] and short.bays.count(-1) == expected[2] and short.seats == expected[3],
			"24: queue, seats and free bays after each departure")
	check(win_path(short) == [4] and snapshot(route) == original, "24: green pair finishes; original is unchanged")


func _run() -> void:
	check(DispatchLevel.CAMPAIGN.size() == 24 and DispatchLevel.CAMPAIGN.back().ends_with(R24), "Expected 24 authored routes ending at 24")
	for path in [R23, R24]:
		var data := DispatchLevel.read_file("res://levels/" + path)
		check(data.error.is_empty(), data.error)
		if not data.error.is_empty():
			continue
		var route := DispatchRoute.new(data)
		if path == R23:
			check_23(route)
		else:
			check_24(route)
	if failures == 0:
		print("23 / 24: both forks and boarding traces passed")
	quit(1 if failures else 0)
