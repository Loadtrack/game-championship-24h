extends SceneTree

func list_wins(r: DispatchRoute, prefix: Array[int]) -> void:
	if r.complete():
		print(prefix)
		return
	for bus in r.parking:
		var branch := r.copy_position()
		if branch.replay([bus]):
			var path := prefix.duplicate()
			path.append(bus + 1)
			list_wins(branch, path)

func _initialize() -> void:
	list_wins(DispatchRoute.new(DispatchLevel.read_file(DispatchLevel.CAMPAIGN.back())), [])
	quit()
