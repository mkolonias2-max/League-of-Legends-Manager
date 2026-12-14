extends RefCounted

const SLOT_COUNT := 5
const LAST_PLAYED := "user://last_career.txt"
# Keep the original autosave and backup in place as slot 1.
static func path_for(slot:int) -> String:
	if slot < 1 or slot > SLOT_COUNT:
		return ""
	return "user://rift_manager.json" if slot == 1 else "user://rift_manager_%d.json" % slot

static func available(slot:int) -> bool:
	var path := path_for(slot)
	return not path.is_empty() and not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak")

static func last_played() -> int:
	if not FileAccess.file_exists(LAST_PLAYED):
		return 0
	var slot := int(FileAccess.get_file_as_string(LAST_PLAYED))
	return slot if slot >= 1 and slot <= SLOT_COUNT else 0

static func remember(slot:int):
	var file := FileAccess.open(LAST_PLAYED, FileAccess.WRITE)
	if file:
		file.store_string(str(slot))
		file.close()

static func read_career(path:String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	var value = json.data
	if not value is Dictionary or not value.has_all(["year","week","stage","club","cash","plan","rerolled","rng"]):
		return {}
	for key in ["teams","players","schedule","history","playoff","last_training","champions","market","youth"]:
		if not value.get(key) is Array:
			return {}
	if not value.get("pending") is Dictionary or not value.get("opponent_plans") is Dictionary:
		return {}
	if not (value.club is float or value.club is int) or int(value.club) < 0 or int(value.club) >= value.teams.size():
		return {}
	for team in value.teams:
		if not team is Dictionary or not team.has_all(["name","tag","region","wins","losses","bench","roster"]):
			return {}
		if not team.roster is Array or team.roster.size() != 5 or not team.bench is Array:
			return {}
		for id in team.roster + team.bench:
			if not (id is float or id is int) or int(id) < 0 or int(id) >= value.players.size():
				return {}
			var p = value.players[int(id)]
			if not p is Dictionary or not p.has_all(["role","name","ratings","stats","potential"]):
				return {}
	if not value.pending.is_empty() and not value.pending.has_all(["opponent","result"]):
		return {}
	return value

# Resolve the backup independently for each slot. Never replace a good backup
# with the bad primary file on the first write after recovery.
static func read_slot(slot:int) -> Dictionary:
	var path := path_for(slot)
	if path.is_empty():
		return {}
	var career := read_career(path)
	if career.is_empty():
		path += ".bak"
		career = read_career(path)
	if career.is_empty():
		return {}
	return {"career":career, "recovered":path.ends_with(".bak"), "modified":FileAccess.get_modified_time(path)}

static func write_slot(slot:int, career:Dictionary, recovered:bool=false) -> bool:
	var path := path_for(slot)
	if path.is_empty() or career.is_empty():
		return false
	var dest := ProjectSettings.globalize_path(path)
	var temp := dest + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	var bytes := JSON.stringify(career).to_utf8_buffer()
	file.store_buffer(bytes)
	file.flush()
	var ok := file.get_error() == OK and file.get_length() == bytes.size()
	file.close()
	if not ok:
		DirAccess.remove_absolute(temp)
		return false
	var rotate := not recovered and FileAccess.file_exists(dest)
	if rotate and DirAccess.rename_absolute(dest, dest + ".bak") != OK:
		DirAccess.remove_absolute(temp)
		return false
	if DirAccess.rename_absolute(temp, dest) != OK:
		if rotate:
			DirAccess.rename_absolute(dest + ".bak", dest)
		DirAccess.remove_absolute(temp)
		return false
	return true

static func erase(slot:int) -> bool:
	var path := path_for(slot)
	if path.is_empty():
		return false
	for suffix in [".tmp", ".bak", ""]:
		var file := ProjectSettings.globalize_path(path + suffix)
		if FileAccess.file_exists(file) and DirAccess.remove_absolute(file) != OK:
			return false
	if last_played() == slot:
		remember(0)
	return true
