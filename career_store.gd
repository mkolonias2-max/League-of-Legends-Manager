extends RefCounted

const SeasonThree=preload("res://season_three.gd")
const Staff=preload("res://staff.gd")
const Draft=preload("res://draft.gd")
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

static func _valid_index(raw, count:int) -> bool:
	return (raw is float or raw is int) and raw >= 0 and raw < count and raw == int(raw)

static func _valid_fixtures(fixtures:Array, count:int) -> bool:
	for pair in fixtures:
		if not pair is Array or pair.size()!=2: return false
		if not _valid_index(pair[0],count) or not _valid_index(pair[1],count): return false
	return true

static func read_career(path:String) -> Dictionary:
	if not path.begins_with("content://") and not FileAccess.file_exists(path):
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
	var team_count:int=value.teams.size()
	var player_count:int=value.players.size()
	if not _valid_index(value.club,team_count) or not _valid_index(value.plan,7):
		return {}
	if value.stage not in ["Regional","World playoffs","Offseason"] or not str(value.rng).is_valid_int():
		return {}
	for key in ["cash","year","week"]:
		if not (value[key] is float or value[key] is int): return {}
	if value.week<0 or (value.stage=="Regional" and value.week>=value.schedule.size()): return {}
	for key in value.opponent_plans:
		if not _valid_index(value.opponent_plans[key],7): return {}
	for week in value.schedule:
		if not week is Array or not _valid_fixtures(week,team_count): return {}
	if not _valid_fixtures(value.playoff,team_count): return {}
	var incomplete:=false
	for team_index in range(team_count):
		var team=value.teams[team_index]
		if not team is Dictionary or not team.has_all(["name","tag","region","wins","losses","bench","roster"]):
			return {}
		if not team.roster is Array or team.roster.size() != 5 or not team.bench is Array:
			return {}
		for id in team.roster:
			if id==-1 and team_index==int(value.club) and team.get("custom",false)==true:
				incomplete=true
				continue
			if not _valid_index(id,player_count): return {}
		for id in team.bench:
			if not _valid_index(id,player_count): return {}
	if not Staff.valid(value): return {}
	if value.has("draft_manual") and not value.draft_manual is bool: return {}
	if value.has("draft") and not value.draft is Array: return {}
	if not value.get("draft",[]).is_empty():
		if incomplete or not value.pending.is_empty() or value.stage=="Offseason": return {}
		var matches:Array=value.playoff if value.stage=="World playoffs" else value.schedule[int(value.week)]
		var lead:=-1
		for couple in matches:
			if int(couple[0])==int(value.club): lead=0
			elif int(couple[1])==int(value.club): lead=1
		if value.draft.size()>Draft.COUNT: return {}
		if not value.has("champion_pool") and not SeasonThree.repair(value.draft): return {}
		if lead<0 or not Draft.new([],[],[],0,lead).replay(value.draft): return {}
	if incomplete and not value.pending.is_empty(): return {}
	for id in value.market+value.youth:
		if not _valid_index(id,player_count): return {}
	# JSON decodes numbers as floats. Array.has and erase compare IDs by type.
	var collections:Array=[value.market,value.youth,value.get("scouted",[])]
	for team in value.teams:
		collections.append_array([team.roster,team.bench])
	for ids in collections:
		for i in range(ids.size()): ids[i]=int(ids[i])
	for index in range(value.players.size()):
		var p=value.players[index]
		if not p is Dictionary or not p.has_all(["id","role","name","ratings","stats","potential","team","trainer","training","age","salary","years","champion"]):
			return {}
		if not _valid_index(p.id,player_count) or int(p.id)!=index or not p.name is String: return {}
		if not _valid_index(p.role,5) or not p.ratings is Dictionary or not p.ratings.has(p.training) or not p.stats is Dictionary:
			return {}
	if not value.pending.is_empty():
		var pending:Dictionary=value.pending
		if not _valid_index(pending.get("opponent"),team_count) or not pending.get("result") is Dictionary:
			return {}
		if not pending.result.has_all(["winner","kills","gold","duration","players","timeline","plans"]):
			return {}
		if not pending.result.timeline is Array or pending.result.timeline.is_empty(): return {}
	if not SeasonThree.migrate(value): return {}
	value.champion_pool=3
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

# Only write outside the private slots after the user picks a destination.
static func export_career(path:String, career:Dictionary) -> bool:
	if path.is_empty() or career.is_empty(): return false
	var absolute := path if path.begins_with("content://") else ProjectSettings.globalize_path(path).simplify_path()
	for slot in range(1,SLOT_COUNT+1):
		var main := ProjectSettings.globalize_path(path_for(slot))
		if absolute in [main, main+".bak", main+".tmp"]: return false
	var bytes := JSON.stringify(career).to_utf8_buffer()
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not file: return false
	file.store_buffer(bytes)
	file.flush()
	var ok := file.get_error()==OK and file.get_length()==bytes.size()
	file.close()
	return ok
