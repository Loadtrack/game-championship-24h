extends SceneTree

const Search := preload("res://dispatch/route_search.gd")
const R27 := "27-second-ticket.json"
const R28 := "28-one-seat-to-spare.json"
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


func winning_exits(r: DispatchRoute) -> Array[int]:
	var result: Array[int] = []
	for bus in r.parking:
		if r.clearance(bus) != -1:
			continue
		var branch := r.copy_position()
		if branch.replay([bus]) and (branch.complete() or not solve(branch).is_empty()):
			result.append(bus)
	return result


func snapshot(r: DispatchRoute) -> Array:
	return [r.queue.duplicate(), r.bays.duplicate(), r.seats.duplicate(), r.parking.duplicate(), r.moves]


func check_tickets(json: Dictionary) -> void:
	var normal := DispatchRoute.new(DispatchLevel.from_data(json))
	var other_json := json.duplicate(true)
	var tickets: Array = other_json.queue
	var second: Variant = tickets[3]
	tickets[3] = tickets[4]
	tickets[4] = second
	var control := DispatchRoute.new(DispatchLevel.from_data(other_json))
	check(normal.replay([0, 1]) and control.replay([0, 1]), "27: same green and plum prep")
	var common := snapshot(normal)
	check(common == snapshot(control) and normal.bays == [0, 1, -1] and normal.queue == [2, 3, 4, 5, 6, 7],
		"27: same parked buses, bay occupancy, passengers already seated and remaining ticket IDs")
	check(normal.layout.tickets[2] == control.layout.tickets[2] and normal.layout.tickets[3] == control.layout.tickets[4]
		and normal.layout.tickets[4] == control.layout.tickets[3] and normal.layout.tickets[3] != normal.layout.tickets[4],
		"27: first ticket stays red, only positions two and three of the visible queue are swapped")
	check(normal.clearance(2) == -1 and normal.clearance(3) == -1, "27: both red arrows free")
	var short := normal.copy_position()
	var long := normal.copy_position()
	check(short.replay([2]) and short.seats[2] == 1 and short.queue.front() == 3 and solve(short).is_empty() and not short.stranded(),
		"27 normal: first red boards short; second red remains and the two-seat replacement will trap blue")
	check(long.replay([3]) and long.seats[3] == 2 and long.queue.front() == 4 and solve(long) == [4, 2],
		"27 normal: long takes both reds, blue follows")
	short = control.copy_position()
	long = control.copy_position()
	check(short.replay([2]) and short.seats[2] == 1 and short.queue.front() == 3 and solve(short) == [4, 3],
		"27 swapped: short takes first red and frees bay for the immediately following blue")
	check(long.replay([3]) and long.seats[3] == 1 and long.queue.front() == 3 and long.stranded() and solve(long).is_empty(),
		"27 swapped: first red boards long too, but blue is next and no bay remains")
	check(winning_exits(normal) == [3] and winning_exits(control) == [2] and snapshot(normal) == common and snapshot(control) == common,
		"27: exhaustive immediate choices flip without mutating either shared position")


func check_recovery(r: DispatchRoute) -> void:
	check(r.replay([0, 1]) and r.queue == [2, 3, 4, 5, 6, 7, 8] and r.bays == [0, 1, -1] and r.seats == [1, 1, 0, 0, 0, 0],
		"28: risky long blue has taken the leading circle; red has one seat already occupied")
	check(r.clearance(2) == -1 and r.clearance(3) == -1 and r.clearance(4) == -1 and r.clearance(5) == 1 and winning_exits(r) == [2],
		"28: only short green rescues this fork; late plum is still blocked by short blue")
	var common := snapshot(r)
	var rescue := r.copy_position()
	var error := r.copy_position()
	check(rescue.replay([2]) and rescue.bays == [-1, 1, -1] and rescue.seats == [2, 1, 1, 0, 0, 0]
		and rescue.queue.front() == 4 and solve(rescue) == [4, 5, 3] and winning_exits(rescue) == [4],
		"28: short green departs, and red's last seat frees a second bay for the short blue blocker and plum")
	check(error.replay([3]) and error.bays == [-1, 1, 3] and error.seats == [2, 1, 0, 1, 0, 0]
		and error.queue.front() == 4 and solve(error).is_empty() and not error.stranded(),
		"28: no solution from move 3, but one bay remains and the loss panel must not yet show")
	for move in [2, 4]:
		var lost := error.copy_position()
		check(lost.replay([move]) and lost.stranded() and lost.moves == 4, "28: either remaining legal move fills last bay and makes loss visible on move 4")
	check(rescue.replay([4, 5, 3]) and rescue.complete(), "28: verified rescue victory")
	var empty_red := r.copy_position()
	empty_red.seats[0] = 0
	empty_red.queue.append(0) # Counterfactual: the already-boarded red ticket goes to the tail, not removed from the game.
	check(empty_red.replay([2]) and empty_red.seats[0] == 1 and empty_red.bays.count(-1) == 1 and solve(empty_red).is_empty(),
		"28: same rescue would fail without the already seated red passenger")
	check(snapshot(r) == common, "28: all branches leave original untouched")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		check(DispatchLevel.CAMPAIGN.size() == 28 and DispatchLevel.CAMPAIGN.back().ends_with(R28), "Expected 28 authored routes ending at #28")
		args = PackedStringArray(["res://levels/" + R27, "res://levels/" + R28])
	var queue_json: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var rescue := DispatchLevel.read_file(args[1])
	check(queue_json is Dictionary and rescue.error.is_empty(), "27 and 28 must pass the loader")
	if queue_json is Dictionary and rescue.error.is_empty():
		check_tickets(queue_json)
		check_recovery(DispatchRoute.new(rescue))
	if failures == 0:
		print("27: queue swap flips the only winning exit; 28: unique rescue, move 3 dead / move 4 loss, red occupancy counterfactual passed")
	quit(1 if failures else 0)
