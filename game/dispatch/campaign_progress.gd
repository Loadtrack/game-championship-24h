class_name CampaignProgress
extends RefCounted

const VERSION := 4
# Only legacy files infer an earned achievement from the OLD boundary.
const LEGACY_FINALE := "res://levels/20-last-shift.json"
var prefix: String
var active: String
# Each accepted departure determines the following boarding sequence. Replaying
# this short log reconstructs both the settled position and every undo point.
var runs: Dictionary = {}
var attempts: Dictionary = {}
var best_stars: Dictionary = {}
var sound_enabled := true
var endless: Dictionary = {}
var in_endless := false
var earned_endless := false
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
		if latest.version >= 3:
			endless = latest.endless
		earned_endless = latest.earned_endless if latest.version == VERSION else (not endless.is_empty() or _won(LEGACY_FINALE))
		# A complete journal is proof even if power was lost before stars.
		var recover_award := not earned_endless and _won(DispatchLevel.CAMPAIGN.back())
		earned_endless = earned_endless or recover_award
		in_endless = latest.get("in_endless", false) and earned_endless
		var setting: Variant = latest.get("sound_enabled", true)
		sound_enabled = setting if setting is bool else true

		var opened := _restore_missing_unlock()
		if latest.version != VERSION or recover_award or opened:
			changed()


func _restore_missing_unlock() -> bool:
	# The last unlocked route can have a record (even after replay/undo),
	# or a winning log saved before the victory animation and record.
	var next := runs.size()
	if next >= DispatchLevel.CAMPAIGN.size():
		return false
	if _won(DispatchLevel.CAMPAIGN[next - 1]):
		var unlocked: String = DispatchLevel.CAMPAIGN[next].get_file()
		runs[unlocked] = []
		return true
	return false


func _valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	# JSON numbers are floats; Array.has would compare their type as well.
	if not _count_valid(value.get("version")) or value.version < 1 or value.version > VERSION:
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
	if value.version >= 2:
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
	if value.version == VERSION:
		if not value.get("earned_endless") is bool:
			return false
	if value.version >= 3:
		if not value.get("in_endless") is bool or not value.get("endless") is Dictionary:
			return false
		if value.endless.is_empty():
			return not value.in_endless
		return (value.version < VERSION or value.earned_endless) and _valid_endless(value.endless)
	return true


func endless_unlocked() -> bool:
	return earned_endless


func commit_departure(bus: int, definition: DispatchLevel) -> void:
	var log := current_log()
	log.append(bus)
	if not in_endless and not earned_endless and active == DispatchLevel.CAMPAIGN.back().get_file() and log.size() == definition.rear.size():
		var proof := DispatchRoute.new(definition)
		earned_endless = proof.replay(log) and proof.complete()
	changed()


func _won(path: String) -> bool:
	var id: String = path.get_file()
	if best_stars.get(id, 0) > 0:
		return true
	var log: Array = runs.get(id, [])
	if log.is_empty():
		return false
	var definition := DispatchLevel.read_file(path)
	if not definition.error.is_empty() or log.size() != definition.rear.size():
		return false
	var route := DispatchRoute.new(definition)
	return route.replay(log) and route.complete()


func _valid_endless(record: Dictionary) -> bool:
	for key in ["number", "seed", "factory_version", "stars"]:
		if not _count_valid(record.get(key)):
			return false
	if record.number < 1 or record.seed < 1 or record.factory_version < 1 or record.stars > 3:
		return false
	if not record.get("log") is Array or not record.get("counters") is Dictionary or not record.get("recent") is Array:
		return false
	if record.recent.is_empty() or record.recent.size() > 64 or record.recent.back() != record.get("key"):
		return false
	for key in record.recent:
		if not key is String or key.length() != 64 or not key.is_valid_hex_number():
			return false
	for event in ["undos", "hints", "bounces"]:
		if not _count_valid(record.counters.get(event, 0)):
			return false
	var definition := DispatchLevel.from_data(record.get("layout"))
	return definition.error.is_empty() and DispatchRoute.new(definition).replay(record.log)


func current_log() -> Array:
	return endless.log if in_endless else runs[active]


func current_counters() -> Dictionary:
	return endless.counters if in_endless else attempts.get(active, {})


func current_record() -> int:
	return int(endless.stars if in_endless else best_stars.get(active, 0))


func set_record(stars: int) -> void:
	if in_endless:
		endless.stars = stars
	else:
		best_stars[active] = stars
	changed()


func _count_valid(value: Variant) -> bool:
	return (value is float or value is int) and value >= 0 and value == floor(value) and value <= 9007199254740991


func count_event(key: String, amount := 1) -> void:
	var counters := current_counters()
	counters[key] = int(counters.get(key, 0)) + amount
	if not in_endless:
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
	var bytes := JSON.stringify({"version": VERSION, "revision": next, "active": active, "runs": runs, "attempts": attempts, "best_stars": best_stars, "sound_enabled": sound_enabled, "endless": endless, "in_endless": in_endless, "earned_endless": earned_endless}).to_utf8_buffer()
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
