extends SceneTree

const Generator := preload("res://dispatch/generation/level-generator.gd")
const Metrics := preload("res://dispatch/generation/level-branch-metrics.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 6 or args.size() > 7:
		fail("Использование: -- SEED WIDTH HEIGHT COLORS BAYS /путь/level.json [ATTEMPTS]", 2)
		return
	for i in [0, 1, 2, 3, 4] + ([6] if args.size() == 7 else []):
		var token: String = args[i]
		if not token.is_valid_int() or token.length() > 11 or int(token) < -2147483647 or int(token) > 2147483647:
			fail("Аргумент %d должен быть целым числом в диапазоне ±2147483647: %s" % [i + 1, token], 2)
			return
	var output := args[5].simplify_path()
	if not output.begins_with("/") or output.get_extension() != "json":
		fail("Для результата нужен абсолютный путь к новому .json (Linux)", 2)
		return
	if FileAccess.file_exists(output):
		fail("Файл уже существует, не перезаписываю: %s" % output, 2)
		return
	var seed := int(args[0])
	var grid := Vector2i(int(args[1]), int(args[2]))
	var limit := int(args[6]) if args.size() == 7 else Generator.ATTEMPTS
	var result := Generator.generate(seed, grid, int(args[3]), int(args[4]), limit)
	if result.has("error"):
		fail(result.error, 2 if result.attempts == 0 else 1, result)
		return
	var level := Generator.read_json(result.json)
	if not level.error.is_empty():
		fail(level.error, 1)
		return
	var stats := Metrics.new().measure(DispatchRoute.new(level))
	if stats.has("error"):
		fail(stats.error, 1)
		return
	var file := FileAccess.open(output, FileAccess.WRITE)
	if not file:
		fail("Не удалось записать %s: %s" % [output, error_string(FileAccess.get_open_error())], 1)
		return
	var written := file.store_string(result.json)
	file.close()
	if not written:
		DirAccess.remove_absolute(output)
		fail("Не удалось записать JSON целиком: %s" % output, 1)
		return
	var order: Array[int] = []
	for bus in result.solution:
		order.append(bus + 1)
	stats.merge({"seed": seed, "attempts": result.attempts, "rejected": result.rejected, "solution": order,
		"solution_length": order.size(), "winning_fraction": float(stats.winning_exits) / stats.legal_exits})
	print(JSON.stringify(stats))
	quit()


func fail(reason: String, status: int, details := {}) -> void:
	printerr(reason)
	print(JSON.stringify(details if details.has("error") else {"error": reason}))
	quit(status)
