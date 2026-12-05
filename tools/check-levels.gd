extends SceneTree


const Search := preload("res://dispatch/route_search.gd")


func _initialize() -> void:
	var paths := OS.get_cmdline_user_args()
	var solve := paths.has("--solve")
	if solve:
		paths.remove_at(paths.find("--solve"))
	if paths.is_empty():
		paths = PackedStringArray(DispatchLevel.CAMPAIGN)
	var failed := false
	for path in paths:
		var level := DispatchLevel.read_file(path)
		if level.error.is_empty():
			print("%s · %s · автобусов %d, пассажиров %d" % [path.get_file(), level.title, level.rear.size(), level.tickets.size()])
			if solve:
				var search := Search.new(DispatchRoute.new(level))
				while not search.finished:
					search.step()
				if search.solution.is_empty():
					printerr("%s — нет пути к победе" % path.get_file())
					failed = true
				else:
					var moves := PackedStringArray()
					for bus in search.solution:
						moves.append("№%d %s" % [bus + 1, DispatchLevel.COLORS[level.colors[bus]]])
					print("Решение: ", " → ".join(moves))
		else:
			printerr(level.error)
			failed = true
	quit(1 if failed else 0)
