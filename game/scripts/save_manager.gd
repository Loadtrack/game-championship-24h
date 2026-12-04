extends RefCounted
class_name SaveManager

const SAVE_PATH := "user://avtovokzal55_save.json"

static func save_progress(data: Dictionary) -> bool:
	var payload := {"version": 1, "data": data}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(payload))
	file.close()
	return true

static func load_progress() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH): return {"ok": true, "data": {"unlocked": 1, "completed": {}, "settings": {"sound": true}}}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null: return {"ok": false, "error": "Не удалось открыть сохранение"}
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary or int(parsed.get("version", 0)) != 1 or not parsed.get("data", null) is Dictionary:
		return {"ok": false, "error": "Файл сохранения повреждён; создан новый прогресс"}
	return {"ok": true, "data": parsed.data}
