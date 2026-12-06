extends SceneTree

const Review := preload("res://dispatch/loss_review.gd")
const Search := preload("res://dispatch/route_search.gd")
var checked := 0
var failures := 0
var loss_levels := 0

func _initialize() -> void:
	for path in DispatchLevel.CAMPAIGN:
		var level := DispatchLevel.read_file(path)
		var prior := checked
		_walk(DispatchRoute.new(level), [])
		print("%s: %d законных историй до поражения" % [level.title, checked - prior])
		loss_levels += int(checked > prior)
	print("Итого: %d историй поражения на %d из %d рейсов; ошибок %d" % [checked, loss_levels, DispatchLevel.CAMPAIGN.size(), failures])
	quit(1 if failures else 0)

func _walk(route: DispatchRoute, log: Array) -> void:
	if route.stranded():
		_check_loss(route.layout, log)
		return
	for bus in route.parking:
		if route.clearance(bus) == DispatchRoute.EMPTY and route.bays.has(DispatchRoute.EMPTY):
			var child := route.copy_position()
			child.dock(bus, false)
			child.settle_boarding()
			_walk(child, log + [bus])

func _check_loss(level: DispatchLevel, log: Array) -> void:
	var review := Review.new(level, log)
	while not review.finished:
		review.step()
	var direct := DispatchRoute.new(level)
	var expected := -1
	for i in range(log.size()):
		direct.dock(log[i], false)
		direct.settle_boarding()
		var solver := Search.new(direct)
		while not solver.finished:
			solver.step()
		if solver.solution.is_empty():
			expected = i + 1
			break
	checked += 1
	if expected == -1 or review.mistake != expected or review.bus != log[expected - 1]:
		failures += 1
		printerr(level.title, " ", log, " ", expected, " != ", review.mistake)
