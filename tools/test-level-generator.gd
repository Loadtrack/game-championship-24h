extends SceneTree

var failures := 0


func check(ok: bool, context: String) -> void:
	if not ok:
		failures += 1
		printerr(context)


func _initialize() -> void:
	var path := "res://dispatch/generation/level-generator.gd"
	if not FileAccess.file_exists(path):
		printerr("RED: отсутствует генератор уровней")
		quit(1)
		return
	var generator := load(path) as GDScript
	var grid := Vector2i(6, 6)
	var result: Dictionary = generator.generate(9, grid, 4, 3)
	check(not result.has("error"), "Valid parameters generate a level")
	if not result.has("error"):
		var other: Dictionary = generator.generate(9, grid, 4, 3)
		check(result.json == other.get("json"), "Same seed is stable in the same process")
		var level: DispatchLevel = generator.read_json(result.json)
		check(level.error.is_empty() and level.grid == grid and level.bay_count == 3, "Production loader accepts the requested grid and bays")
		check(level.rear.size() == 8 and level.colors.has(0) and level.colors.has(1) and level.colors.has(2) and level.colors.has(3), "All requested colors occur")
		var route := DispatchRoute.new(level)
		check(route.replay(result.solution) and route.complete(), "Full winning replay through the production rules")
		check(result.solution.size() == level.rear.size(), "Each bus goes once")
	for config in [[Vector2i(3, 6), 4, 3], [grid, 5, 3], [grid, 4, 2], [grid, 4, 8]]:
		var bad: Dictionary = generator.generate(9, config[0], config[1], config[2])
		check(bad.has("error") and bad.get("attempts", -1) == 0 and not bad.has("json"), "Unsupported parameters rejected before building")
	for config in [[Vector2i(4, 4), 2, 7], [Vector2i(8, 5), 3, 4]]:
		var accepted: Dictionary = generator.generate(-431, config[0], config[1], config[2])
		check(not accepted.has("error"), "Supported parameter boundaries generate")
		if not accepted.has("error"):
			var level: DispatchLevel = generator.read_json(accepted.json)
			var seen := {}
			for color in level.colors:
				seen[color] = true
			check(level.grid == config[0] and seen.size() == config[1] and level.bay_count == config[2], "Parameters affect actual geometry, colors and bays")
	var metrics := load("res://dispatch/generation/level-branch-metrics.gd") as GDScript
	var first: Dictionary = metrics.new().measure(DispatchRoute.new(DispatchLevel.read_file(DispatchLevel.CAMPAIGN[0])))
	check(first.get("positions") == 2 and first.get("legal_exits") == 2 and first.get("winning_exits") == 2 and first.get("start_safe") == [2], "Two-bus hand-worked graph: blue then red, only 2 edges")
	var rush: Dictionary = metrics.new().measure(DispatchRoute.new(DispatchLevel.read_file(DispatchLevel.CAMPAIGN[1])))
	check(not rush.has("error") and rush.winning_exits < rush.legal_exits, "Rush hour trap contributes to the denominator, not to safe edges")
	var exhausted := false
	for seed in range(1, 25):
		var limited: Dictionary = generator.generate(seed, grid, 4, 3, 1)
		if limited.has("error"):
			check(limited.get("attempts") == 1 and not limited.has("json"), "Exhaustion is bounded and never emits a level")
			exhausted = true
			break
	check(exhausted, "One-attempt test exercises exhaustion")
	if failures == 0:
		print("Generator contracts passed")
	quit(1 if failures else 0)
