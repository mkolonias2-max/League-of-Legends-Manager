extends SceneTree

var bridge
var passed := 0

func _initialize():
	call_deferred("run")

func run():
	var state = root.get_node("League")
	var folder := OS.get_environment("MATCH_TEST_DIR")
	if folder.is_empty() or not folder.is_absolute_path() or not DirAccess.dir_exists_absolute(folder) or not OS.get_environment("XDG_DATA_HOME").begins_with(folder+"/"):
		printerr("Use the test launcher with an isolated user directory.")
		quit(1)
		return
	bridge=load("res://broadcast/match_packet.gd")
	if not state.Careers.available(1) or not bridge:
		quit(1)
		return
	for club in range(state.seed_rows.size()):
		state.rng.seed=12162+club
		if not state.fresh(club) or not check_club(state,club,folder):
			printerr("Failure for club ",club)
			quit(1)
			return
		if not state.delete_slot(1):
			quit(1)
			return
		passed+=1
	print("Passed ",passed," simulated fixtures")
	quit(0 if passed==60 else 1)

func check_club(state,club:int,folder:String) -> bool:
	if not bridge.encode(state).is_empty(): return false
	if state.next_opponent()<0: state.settle_week(false)
	if not state.prepare_match() or state.save_failed: return false
	var original: Dictionary=state.data.duplicate(true)
	var rng_state: int=state.rng.state
	var encoded: String=bridge.encode(state)
	if encoded.is_empty() or encoded!=bridge.encode(state): return false
	if state.data!=original or rng_state!=state.rng.state: return false
	var f := FileAccess.open(folder.path_join("%02d.json"%club),FileAccess.WRITE)
	if not f: return false
	f.store_string(encoded)
	f.close()
	# Mimic the OS reclaiming the management activity while a replay is open.
	if not state.load_game(1) or state.rng.state!=rng_state: return false
	var replay:Dictionary=JSON.parse_string(encoded)
	var resumed:Dictionary=JSON.parse_string(bridge.encode(state))
	if replay!=resumed: return false
	var pending:Dictionary=state.data.pending
	var winner:int=state.data.club if int(pending.result.winner)==0 else int(pending.opponent)
	var count:int=state.data.history.size()
	var week:int=int(state.data.week)
	state.finish_pending()
	var final:Dictionary=state.data.duplicate(true)
	state.finish_pending()
	if state.data!=final or int(state.data.week)!=week+1: return false
	var matches:=0
	for i in range(state.data.history.size()-count):
		var g:Dictionary=state.data.history[i]
		if int(g.a)!=int(state.data.club) and int(g.b)!=int(state.data.club): continue
		matches+=1
		if int(g.winner)!=winner or int(replay.winner)!=int(pending.result.winner): return false
		if replay.frames.back().kills!=g.kills or replay.frames.back().gold!=g.gold: return false
		if replay.frames.back().players!=g.players[0]+g.players[1]: return false
	return matches==1 and state.data.pending.is_empty()
