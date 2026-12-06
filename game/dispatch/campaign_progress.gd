class_name CampaignProgress
extends RefCounted

const VERSION := 2
var prefix: String
var active: String
# Each accepted departure determines the following boarding sequence. Replaying
# this short log reconstructs both the settled position and every undo point.
var runs: Dictionary = {}
var attempts: Dictionary = {}
var best_stars: Dictionary = {}
var sound_enabled := true
var revision := 0
var dirty := false


func _init(path := "user://campaign") -> void:
	prefix = path
	active = DispatchLevel.CAMPAIGN[0].get_file()
	runs[active] = []


func load_saved() -> void:
	var latest: Dictionary = {}
	for slot in range(2):
		var path := "%s-%d.json" % [prefix, slot]
		if not FileAccess.file_exists(path):
			continue
		var parser := JSON.new()
		if parser.parse(FileAccess.get_file_as_string(path)) != OK or not _valid(parser.data):
			push_warning("Пропущена повреждённая копия прогресса: %s" % path)
			continue
		if latest.is_empty() or parser.data.revision > latest.revision:
			latest = parser.data
	if not latest.is_empty():
		revision = int(latest.revision)
		active = latest.active
		runs = latest.runs
		if latest.version == 1:
			for id in runs:
				if runs[id].is_empty():
					continue
				attempts[id] = {"legacy": true}
		else:
			attempts = latest.attempts
			best_stars = latest.best_stars
		var setting: Variant = latest.get("sound_enabled", true)
		sound_enabled = setting if setting is bool else true

		_restore_city_unlock()


func _restore_city_unlock() -> void:
	# 0.8.0 ended at Sunset. Presence in runs means unlocked, not won.
	# The record survives replay/undo; a completed log covers a close during boarding.
	var gate: int = DispatchLevel.CITIES[1].first
	var sunset_path: String = DispatchLevel.CAMPAIGN[gate - 1]
	var sunset := sunset_path.get_file()
	var factory: String = DispatchLevel.CAMPAIGN[gate].get_file()
	if not runs.has(sunset) or runs.has(factory):
		return
	var route := DispatchRoute.new(DispatchLevel.read_file(sunset_path))
	if best_stars.has(sunset) or (route.replay(runs[sunset]) and route.complete()):
		runs[factory] = []
		changed()


func _valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	# JSON numbers are floats; Array.has would compare their type as well.
	if value.get("version") != 1 and value.get("version") != VERSION:
		return false
	var seq: Variant = value.get("revision")
	if not (seq is float or seq is int) or seq < 1 or seq != floor(seq) or seq > 9007199254740991:
		return false
	var logs: Variant = value.get("runs")
	if not logs is Dictionary or not value.get("active") is String or not logs.has(value.active):
		return false
	if logs.is_empty() or logs.size() > DispatchLevel.CAMPAIGN.size():
		return false
	for i in range(logs.size()):
		var path: String = DispatchLevel.CAMPAIGN[i]
		var log: Variant = logs.get(path.get_file())
		if not log is Array:
			return false
		var definition := DispatchLevel.read_file(path)
		if not definition.error.is_empty() or not DispatchRoute.new(definition).replay(log):
			return false
	if value.version == VERSION:
		if not value.get("attempts") is Dictionary or not value.get("best_stars") is Dictionary:
			return false
		for id in value.attempts:
			var counters: Variant = value.attempts[id]
			if not logs.has(id) or not counters is Dictionary or not counters.get("legacy", false) is bool:
				return false
			for key in ["undos", "hints", "bounces"]:
				if not _count_valid(counters.get(key, 0)):
					return false
		for id in value.best_stars:
			var best: Variant = value.best_stars[id]
			if not logs.has(id) or not _count_valid(best) or best < 1 or best > 3:
				return false
	return true


func _count_valid(value: Variant) -> bool:
	return (value is float or value is int) and value >= 0 and value == floor(value) and value <= 9007199254740991


func count_event(key: String) -> void:
	var counters: Dictionary = attempts.get(active, {})
	counters[key] = int(counters.get(key, 0)) + 1
	attempts[active] = counters
	changed()


func reset_run(id: String) -> void:
	runs[id] = []
	attempts.erase(id)


func changed() -> void:
	dirty = true
	flush()


func flush() -> void:
	if not dirty:
		return
	var next := revision + 1
	var target := "%s-%d.json" % [prefix, next % 2]
	var temp := "%s.%d.tmp" % [target, OS.get_process_id()]
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		push_warning("Не удалось записать прогресс: %s" % error_string(FileAccess.get_open_error()))
		return
	var bytes := JSON.stringify({"version": VERSION, "revision": next, "active": active, "runs": runs, "attempts": attempts, "best_stars": best_stars, "sound_enabled": sound_enabled}).to_utf8_buffer()
	file.store_buffer(bytes)
	file.flush()
	var ok := file.get_error() == OK and file.get_position() == bytes.size()
	file.close()
	if not ok or DirAccess.rename_absolute(temp, target) != OK:
		DirAccess.remove_absolute(temp)
		push_warning("Не удалось заменить копию прогресса: %s" % target)
		return
	revision = next
	dirty = false
