extends RefCounted

const Search := preload("res://dispatch/route_search.gd")

var finished := false
var mistake := 0 # 1-based. Zero means no transition could be confirmed.
var bus := DispatchRoute.EMPTY
var _layout: DispatchLevel
var _log: Array
var _possible := -1
var _impossible: int
var _prefix: int
var _search: Search


func _init(layout: DispatchLevel, accepted: Array) -> void:
	_layout = layout
	_log = accepted.duplicate()
	var final := DispatchRoute.new(_layout)
	if not final.replay(_log) or not final.stranded():
		finished = true
		return
	# The final position is stranded. A legal move out of a position without
	# a solution cannot lead to one with a solution: its winning continuation
	# would also win from the earlier position. Bisect this monotone boundary.
	_impossible = _log.size()


func step() -> void:
	if finished:
		return
	if not _search:
		if _impossible - _possible == 1:
			finished = true
			if _possible >= 0:
				mistake = _impossible
				bus = int(_log[mistake - 1])
			return
		_prefix = (_possible + _impossible) >> 1
		var position := DispatchRoute.new(_layout)
		if not position.replay(_log.slice(0, _prefix)):
			finished = true
			return
		_search = Search.new(position)
	_search.step()
	if _search.finished:
		if _search.solution.is_empty():
			_impossible = _prefix
		else:
			_possible = _prefix
		_search = null
