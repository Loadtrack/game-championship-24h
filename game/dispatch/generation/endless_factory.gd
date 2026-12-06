extends RefCounted

const Generator := preload("./level-generator.gd")
const Metrics := preload("./level-branch-metrics.gd")
const VERSION := 1
const LIMIT := 96
const RECENT := 64
# Exact ratio, same graph definition as the developer CLI.
const MIN_PERCENT := 45
const MAX_PERCENT := 90


static func build(seed: int, number: int, recent: Array) -> Dictionary:
	var clock := Time.get_ticks_usec()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for attempt in range(1, LIMIT + 1):
		var candidate_seed := rng.randi_range(1, 2147483647)
		var item := Generator.generate(candidate_seed, Vector2i(6, 6), 4, 3, 1)
		if not item.has("data"):
			continue
		var layout := DispatchLevel.from_data(item.data)
		var key := geometry_key(layout)
		if recent.has(key):
			continue
		var metrics := Metrics.new().measure(DispatchRoute.new(layout), false)
		if metrics.has("error"):
			continue
		var safe: int = metrics.winning_exits
		var total: int = metrics.legal_exits
		if safe * 100 < total * MIN_PERCENT or safe * 100 > total * MAX_PERCENT:
			continue
		item.data.title = "Бесконечный рейс %d" % number
		return {"factory_version": VERSION, "number": number, "seed": candidate_seed, "layout": item.data,
			"log": [], "counters": {}, "stars": 0, "key": key, "recent": recent,
			"safe": safe, "total": total, "attempts": attempt, "build_us": Time.get_ticks_usec() - clock}
	return {"error": "Нет подходящей парковки за %d попыток. Попробуйте ещё раз." % LIMIT}


static func geometry_key(level: DispatchLevel) -> String:
	# Enumerate the dihedral transforms; transform the rear AND the nose so
	# the arrow is preserved. Unlabelled geometry, not bus order or colours.
	var options := PackedStringArray()
	for flip in [false, true]:
		var width := level.grid.x
		var height := level.grid.y
		var pairs: Array[Vector4i] = []
		for bus in range(level.rear.size()):
			var rear := level.rear[bus]
			var nose := rear + level.direction[bus]
			pairs.append(Vector4i(width - 1 - rear.x if flip else rear.x, rear.y,
				width - 1 - nose.x if flip else nose.x, nose.y))
		for rotation in range(4):
			var cells := PackedStringArray()
			for pair in pairs:
				cells.append("%d,%d>%d,%d" % [pair.x, pair.y, pair.z, pair.w])
			cells.sort()
			options.append("%dx%d:%s" % [width, height, ";".join(cells)])
			for i in range(pairs.size()):
				var pair := pairs[i]
				pairs[i] = Vector4i(height - 1 - pair.y, pair.x, height - 1 - pair.w, pair.z)
			var swap := width
			width = height
			height = swap
	options.sort()
	return options[0].sha256_text()
