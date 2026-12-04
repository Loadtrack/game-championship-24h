extends SceneTree


func _initialize() -> void:
	var paths := OS.get_cmdline_user_args()
	if paths.is_empty():
		paths = PackedStringArray(DispatchLevel.CAMPAIGN)
	var failed := false
	for path in paths:
		var level := DispatchLevel.read_file(path)
		if level.error.is_empty():
			print("%s · %s · автобусов %d, пассажиров %d" % [path.get_file(), level.title, level.rear.size(), level.tickets.size()])
		else:
			printerr(level.error)
			failed = true
	quit(1 if failed else 0)
