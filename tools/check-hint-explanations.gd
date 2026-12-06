extends SceneTree

const Search := preload("res://dispatch/route_search.gd")
const Explanation := preload("res://dispatch/hint_explanation.gd")
const COLORS := ["красный", "синий", "зелёный", "сиреневый"]
const TO := ["красному", "синему", "зелёному", "сиреневому"]
var failures := 0
var counts := {"pair": 0, "exit": 0, "space": 0, "boarding": 0, "generic": 0}
var visited := {}


func _initialize() -> void:
	for file in DispatchLevel.CAMPAIGN:
		visited.clear()
		walk(DispatchRoute.new(DispatchLevel.read_file(file)))
	print("Audited all %d routes: %s; failures: %d" % [DispatchLevel.CAMPAIGN.size(), counts, failures])
	quit(1 if failures else 0)


func walk(route: DispatchRoute) -> void:
	if route.complete() or route.stranded():
		return
	var key := str(route.parking, "|", route.bays, "|", route.queue, "|", route.seats)
	if visited.has(key):
		return
	visited[key] = true
	var search := Search.new(route)
	while not search.finished:
		search.step()
	if not search.solution.is_empty():
		verify(route, search.solution)
	for bus in route.parking:
		if route.clearance(bus) == DispatchRoute.EMPTY:
			var next := route.copy_position()
			next.dock(bus, false)
			next.settle_boarding()
			walk(next)


func verify(route: DispatchRoute, plan: Array[int]) -> void:
	var sentence := Explanation.describe(route, plan)
	var bus := plan[0]
	var simulated := route.copy_position()
	simulated.dock(bus, false)
	# Trace actual recipients in order instead of inferring from capacity.
	var boarded: Array[int] = []
	var receiver := simulated.next_boarding_bus()
	while receiver != DispatchRoute.EMPTY:
		boarded.append(receiver)
		simulated.board(receiver)
		if simulated.seats[receiver] == simulated.layout.capacities[receiver]:
			simulated.depart(receiver)
		receiver = simulated.next_boarding_bus()
	var prefix := 0
	for id in boarded:
		if id != bus:
			break
		prefix += 1
	var departed := not simulated.bays.has(bus)
	var color := COLORS[route.layout.colors[bus]] as String
	var ok := false
	if sentence.begins_with("У перрона одно место."):
		counts.pair += 1
		ok = route.bays.count(-1) == 1 and prefix == 2 and departed and sentence.contains("Этот %s " % color)
	elif sentence.contains("освободит выезд"):
		counts.exit += 1
		for target in simulated.parking:
			if route.clearance(target) != -1 and simulated.clearance(target) == -1 and sentence == "%s освободит выезд %s." % [color.capitalize(), TO[route.layout.colors[target]]]:
				ok = true
	elif sentence.begins_with("После посадки"):
		counts.space += 1
		ok = simulated.bays.count(-1) > route.bays.count(-1)
	elif sentence.begins_with("Этот "):
		counts.boarding += 1
		var riders := "первого пассажира" if prefix == 1 else "первых %d пассажиров" % prefix
		ok = prefix > 0 and sentence == "Этот %s заберёт %s%s." % [color, riders, " и сразу уедет" if departed else ""]
	elif sentence == "После этого выезда рейс ещё можно выиграть.":
		counts.generic += 1
		var outcome := route.copy_position()
		ok = outcome.replay(plan) and outcome.complete()
	if not ok:
		failures += 1
		printerr(route.layout.title, ": ", sentence, " at ", route.moves)
