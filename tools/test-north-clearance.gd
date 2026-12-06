extends SceneTree

const Search := preload("res://dispatch/route_search.gd")
const R25 := "25-two-red-tracks.json"
const R26 := "26-space-to-clear.json"
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func solve(r: DispatchRoute) -> Array[int]:
	var search := Search.new(r)
	while not search.finished:
		search.step()
	return search.solution


func state(r: DispatchRoute) -> Array:
	return [r.queue.duplicate(), r.bays.duplicate(), r.seats.duplicate(), r.parking.duplicate(), r.moves]


func check_twins(r: DispatchRoute) -> void:
	check(r.replay([0]) and r.queue == [1, 2, 3, 4, 5, 6, 7] and r.bays == [0, -1, -1], "25: one green rider seated, first two tickets red, two bays")
	check(r.layout.colors[1] == r.layout.colors[2] and r.layout.capacities[1] == 2 and r.layout.capacities[2] == 2
		and r.clearance(1) == -1 and r.clearance(2) == -1 and r.clearance(3) == 1,
		"25: equivalent twins have free exits, blue arrow points into the central twin's rear cell")
	var before := state(r)
	var middle := r.copy_position()
	var edge := r.copy_position()
	check(middle.replay([1]) and edge.replay([2]), "25: either twin is accepted")
	check(middle.queue == [3, 4, 5, 6, 7] and middle.queue == edge.queue and middle.bays == edge.bays and middle.bays == [0, -1, -1]
		and middle.seats == [1, 2, 0, 0, 0] and edge.seats == [1, 0, 2, 0, 0],
		"25: same ticket IDs consumed, same two free bays, both twins departed full")
	check(middle.clearance(3) == -1 and edge.clearance(3) == 1, "25: only the central twin opens the blue exit")
	var direct := middle.copy_position()
	check(not solve(middle).is_empty() and direct.replay([3, 4, 2]) and direct.complete() and solve(edge) == [1, 3, 4],
		"25: both branches win; central can serve blue immediately, edge needs an empty dispatch first")
	check(edge.replay([1]) and edge.clearance(3) == -1 and edge.bays == [0, 1, -1] and edge.seats[1] == 0 and edge.queue == middle.queue,
		"25: releasing the second twin on the edge branch costs a bay without advancing the queue")
	check(state(r) == before, "25: both branches leave the common position untouched")


func check_clearance(r: DispatchRoute) -> void:
	check(r.replay([0, 1]) and r.queue == [2, 3, 4, 5, 6, 7, 8] and r.bays == [0, 1, -1] and r.seats == [1, 1, 0, 0, 0, 0],
		"26: red at head and two waiting buses with one free bay")
	check(r.clearance(2) == -1 and r.clearance(3) == -1 and r.clearance(4) == -1 and r.clearance(5) == 0,
		"26: three free arrows and large red blocked directly ahead")
	var before := state(r)
	var rush := r.copy_position()
	var room := r.copy_position()
	check(rush.replay([3]) and rush.queue == r.queue and rush.bays == [0, 1, 3] and rush.seats[3] == 0
		and rush.clearance(4) == -1 and rush.clearance(5) == 0 and rush.stranded() and solve(rush).is_empty(),
		"26: first blocker stays empty, second can move geometrically but has no bay")
	check(room.replay([2]) and room.queue == [5, 6, 7, 8] and room.bays == [-1, -1, -1] and room.seats == [2, 2, 1, 0, 0, 0],
		"26: feeder fills both waiting buses and frees all three bays")
	check(room.replay([3]) and room.bays == [3, -1, -1] and room.clearance(4) == -1 and room.clearance(5) == 0,
		"26: restart point: one occupied bay, remaining blocker free, large red still blocked")
	check(room.replay([4]) and room.bays == [3, 4, -1] and room.clearance(5) == -1 and room.queue == [5, 6, 7, 8] and solve(room) == [5],
		"26: both blockers waiting, one bay left for newly freed two-seat red")
	var near_first := r.copy_position()
	check(near_first.replay([2, 4]) and near_first.clearance(5) == 2 and near_first.replay([3, 5]) and near_first.complete(),
		"26: removing the nearer blocker alone reveals the second, not an exit; blocked rays before either order")
	check(state(r) == before, "26: independent branches leave common state unchanged")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		check(DispatchLevel.CAMPAIGN.size() == 26 and DispatchLevel.CAMPAIGN.back().ends_with(R26), "Expected 26 authored routes ending at #26")
		args = PackedStringArray(["res://levels/" + R25, "res://levels/" + R26])
	for i in range(args.size()):
		var data := DispatchLevel.read_file(args[i])
		check(data.error.is_empty(), data.error)
		if not data.error.is_empty():
			continue
		if i == 0:
			check_twins(DispatchRoute.new(data))
		else:
			check_clearance(DispatchRoute.new(data))
	if failures == 0:
		print("25 / 26: twins, identical boarding, both continuations, two blockers and bay accounting passed")
	quit(1 if failures else 0)
