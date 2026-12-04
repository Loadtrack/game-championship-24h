extends RefCounted
class_name LevelSolver

static func solve(level: Dictionary, start_state: Dictionary = {}, max_states: int = 100000) -> Dictionary:
	var initial: Dictionary = start_state.duplicate(true) if not start_state.is_empty() else GameModel.initial_state(level)
	var initial_key := GameModel.canonical(initial)
	var queue: Array = [initial]
	var head := 0
	var parents := {initial_key: ""}
	var states := {initial_key: initial}
	var actions := {}
	var goal_key := ""
	while head < queue.size():
		if parents.size() >= max_states:
			return {"status": "limit", "visited": parents.size(), "path": [], "elapsed_ms": 0}
		var current: Dictionary = queue[head]; head += 1
		var key := GameModel.canonical(current)
		if GameModel.is_won(current, level): goal_key = key; break
		if GameModel.is_lost(current, level): continue
		for i in range(current.buses.size()):
			if not current.buses[i].on_board: continue
			var result := GameModel.apply_move(current, i, level)
			if not result.ok: continue
			var next: Dictionary = result.state
			var next_key := GameModel.canonical(next)
			if parents.has(next_key): continue
			parents[next_key] = key
			states[next_key] = next
			actions[next_key] = i
			queue.append(next)
	if goal_key.is_empty(): return {"status": "unsolvable", "visited": parents.size(), "path": []}
	var path := []
	var cursor := goal_key
	while cursor != initial_key:
		path.push_front(int(actions[cursor]))
		cursor = str(parents[cursor])
	return {"status": "solved", "visited": parents.size(), "path": path, "moves": path.size()}

static func solve_async(level: Dictionary, start_state: Dictionary, owner: Node, max_states: int = 100000) -> Dictionary:
	var started := Time.get_ticks_msec()
	var initial: Dictionary = start_state.duplicate(true) if not start_state.is_empty() else GameModel.initial_state(level)
	var initial_key := GameModel.canonical(initial)
	var queue: Array = [initial]
	var head := 0
	var parents := {initial_key: ""}
	var actions := {}
	var goal_key := ""
	while head < queue.size():
		if parents.size() >= max_states:
			return {"status": "limit", "visited": parents.size(), "path": [], "elapsed_ms": Time.get_ticks_msec()-started}
		var current: Dictionary = queue[head]; head += 1
		var key := GameModel.canonical(current)
		if GameModel.is_won(current, level): goal_key = key; break
		if not GameModel.is_lost(current, level):
			for i in range(current.buses.size()):
				if not current.buses[i].on_board: continue
				var result := GameModel.apply_move(current, i, level)
				if not result.ok: continue
				var next: Dictionary = result.state
				var next_key := GameModel.canonical(next)
				if parents.has(next_key): continue
				parents[next_key] = key
				actions[next_key] = i
				queue.append(next)
		if head % 128 == 0:
			await owner.get_tree().process_frame
	if goal_key.is_empty(): return {"status": "unsolvable", "visited": parents.size(), "path": [], "elapsed_ms": Time.get_ticks_msec()-started}
	var path := []
	var cursor := goal_key
	while cursor != initial_key:
		path.push_front(int(actions[cursor]))
		cursor = str(parents[cursor])
	return {"status": "solved", "visited": parents.size(), "path": path, "moves": path.size(), "elapsed_ms": Time.get_ticks_msec()-started}
