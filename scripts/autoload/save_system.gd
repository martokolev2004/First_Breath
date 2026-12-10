extends Node
## Versioned local saves with safe write/replace.
## Each slot is one JSON file. A save is written to <slot>.json.tmp, verified,
## the old file is kept as <slot>.json.bak, then the temp file replaces it.
## Development and test runs use separate folders so real saves are never touched.

signal about_to_save
signal saved(slot: String)

const FORMAT := "first_breath_save"
const MANUAL_SLOTS := ["slot_1", "slot_2", "slot_3"]
const ALL_SLOTS := ["autosave", "slot_1", "slot_2", "slot_3", "checkpoint_ch1", "checkpoint_ch2", "checkpoint_ch3", "checkpoint_ch4", "checkpoint_ch5"]
const SLOT_NAMES := {
	"autosave": "Autosave",
	"slot_1": "Slot 1",
	"slot_2": "Slot 2",
	"slot_3": "Slot 3",
	"checkpoint_ch1": "Chapter 1 checkpoint",
	"checkpoint_ch2": "Chapter 2 checkpoint",
	"checkpoint_ch3": "Chapter 3 checkpoint",
	"checkpoint_ch4": "Chapter 4 checkpoint",
	"checkpoint_ch5": "Chapter 5 checkpoint",
}

var save_dir := "user://saves"
var profile := "normal"


func set_profile(p: String) -> void:
	profile = p
	save_dir = "user://saves" if p == "normal" else "user://%s_saves" % p


func slot_path(slot: String) -> String:
	return save_dir.path_join(slot + ".json")


func save(slot: String, label := "") -> Dictionary:
	if not GameState.active:
		return {"ok": false, "error": "No campaign is running."}
	if not slot in ALL_SLOTS:
		return {"ok": false, "error": "Unknown save slot."}
	about_to_save.emit()
	DirAccess.make_dir_recursive_absolute(save_dir)
	var obj: Dictionary = Mission.objective()
	var pdata: Dictionary = GameState.data["player"]
	var payload := {
		"format": FORMAT,
		"version": GameState.SAVE_VERSION,
		"slot": slot,
		"label": label,
		"saved_at": Time.get_unix_time_from_system(),
		"saved_at_text": Time.get_datetime_string_from_system(false, true),
		"summary": {
			"chapter": int(GameState.data.get("chapter", 1)),
			"objective": str(obj.get("title", "")),
			"clock_text": GameState.clock_text(),
			"location": {"interior": "Ship interior", "cave": "Cavity under the test site"}.get(str(pdata.get("scene", "")), "Ship Valley"),
			"difficulty": str(GameState.data.get("difficulty", "standard")),
		},
		"data": GameState.snapshot(),
	}
	var text := JSON.stringify(payload, "\t")
	var path := slot_path(slot)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Could not write the save file (%s)." % error_string(FileAccess.get_open_error())}
	f.store_string(text)
	f.close()
	var check := _read_file(tmp)
	if not bool(check["ok"]):
		DirAccess.remove_absolute(tmp)
		return {"ok": false, "error": "Save verification failed: %s" % check["error"]}
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	var e := DirAccess.rename_absolute(tmp, path)
	if e != OK:
		return {"ok": false, "error": "Could not replace the save file (%s)." % error_string(e)}
	saved.emit(slot)
	return {"ok": true}


func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "missing": true, "error": "Empty slot."}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "The file cannot be opened."}
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"ok": false, "error": "The file is damaged (unreadable data near line %d)." % json.get_error_line()}
	var p: Variant = json.data
	if typeof(p) != TYPE_DICTIONARY or str((p as Dictionary).get("format", "")) != FORMAT:
		return {"ok": false, "error": "This is not a First Breath save file."}
	var pd: Dictionary = p
	var v := int(pd.get("version", 0))
	if v > GameState.SAVE_VERSION:
		return {"ok": false, "error": "Saved by a newer version of the game (format %d)." % v}
	if v < 1:
		return {"ok": false, "error": "Unknown save format."}
	var err := GameState.validate(pd.get("data"))
	if err != "":
		return {"ok": false, "error": err}
	return {"ok": true, "payload": pd}


func read_slot(slot: String) -> Dictionary:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path) and FileAccess.file_exists(path + ".bak"):
		# A crash between the two renames leaves only the backup: recover it.
		DirAccess.rename_absolute(path + ".bak", path)
	return _read_file(path)


func list_slots() -> Array:
	var out := []
	for slot in ALL_SLOTS:
		var r := read_slot(slot)
		var info := {
			"slot": slot,
			"name": SLOT_NAMES[slot],
			"ok": bool(r["ok"]),
			"missing": bool(r.get("missing", false)),
			"error": str(r.get("error", "")),
		}
		if bool(r["ok"]):
			var p: Dictionary = r["payload"]
			info["label"] = str(p.get("label", ""))
			info["saved_at"] = float(p.get("saved_at", 0.0))
			info["saved_at_text"] = str(p.get("saved_at_text", ""))
			info["summary"] = p.get("summary", {})
		out.append(info)
	return out


func most_recent_valid() -> String:
	var best := ""
	var best_t := -1.0
	for info in list_slots():
		if bool(info["ok"]) and float(info["saved_at"]) > best_t:
			best_t = float(info["saved_at"])
			best = str(info["slot"])
	return best


func load_slot(slot: String) -> Dictionary:
	var r := read_slot(slot)
	if not bool(r["ok"]):
		return {"ok": false, "error": str(r.get("error", "Unreadable save."))}
	var err := GameState.load_from((r["payload"] as Dictionary)["data"])
	if err != "":
		return {"ok": false, "error": err}
	return {"ok": true}


func delete_all_in_profile() -> void:
	## Used by automated tests only (never on the "normal" profile).
	if profile == "normal":
		return
	var d := DirAccess.open(save_dir)
	if d == null:
		return
	for fn in d.get_files():
		d.remove(fn)
