class_name SaveSystem
extends RefCounted
## Lightweight JSON persistence for Shadows of Novara (cash, mission index, escapes, time of day).

const SAVE_PATH: String = "user://novara_save.json"

var cash: int = 250
var mission_index: int = 0
var missions_completed: int = 0
var police_escapes: int = 0
var time_hour: float = 15.5

func load_save() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed as Dictionary
	cash = maxi(int(d.get("cash", 250)), 0)
	mission_index = maxi(int(d.get("mission_index", 0)), 0)
	missions_completed = maxi(int(d.get("missions_completed", 0)), 0)
	police_escapes = maxi(int(d.get("police_escapes", 0)), 0)
	time_hour = fposmod(float(d.get("time_hour", 15.5)), 24.0)
	return true

func save_now() -> bool:
	var payload: Dictionary = {
		"version": "0.10.0",
		"cash": cash,
		"mission_index": mission_index,
		"missions_completed": missions_completed,
		"police_escapes": police_escapes,
		"time_hour": snappedf(time_hour, 0.01),
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true

func add_cash(delta: int) -> int:
	cash = maxi(cash + delta, 0)
	save_now()
	return cash
