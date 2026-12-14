extends SceneTree

var failures:int=0

func check(ok:bool,message:String):
	if not ok:
		failures+=1
		printerr("FAIL: "+message)

func _initialize():
	call_deferred("run")

func run():
	var state=root.get_node("League")
	for slot in range(1, state.Careers.SLOT_COUNT+1):
		if not state.Careers.available(slot):
			printerr("FAIL: Run tests with a clean XDG_DATA_HOME to protect existing careers.")
			quit(1)
			return
	var menu=load("res://Main.tscn").instantiate()
	root.add_child(menu)
	check(menu.page=="Saves" and buttons(menu,"New career").size()==5, "Five empty slots at startup")
	root.remove_child(menu)
	menu.free()
	state.rng.seed=1234
	check(state.seed_rows.size()==60,"60 source teams")
	state.fresh(0)
	check(state.data.teams.size()==60 and state.data.players.size()>=300,"Full roster and market")
	var names:Dictionary={}
	for t in state.data.teams:
		check(t.roster.size()==5,"Five starters for "+str(t.name))
		for role in range(5):
			var p:Dictionary=state.player(int(t.roster[role]))
			check(int(p.role)==role,"Starter in correct position")
			check(not names.has(p.name),"No duplicate starting players")
			names[p.name]=true
			check(p.ratings.size()==14,"Eight common plus six specialist attributes")
	for week in state.data.schedule:
		var seen:Dictionary={}
		for pair in week:
			check(not seen.has(pair[0]) and not seen.has(pair[1]),"One regional fixture per week")
			seen[pair[0]]=true
			seen[pair[1]]=true
			check(state.data.teams[int(pair[0])].region==state.data.teams[int(pair[1])].region,"Regional opponents")
	check(state.data.youth.size()==8,"Eight academy prospects")
	check(state.reroll_youth()=="Fresh shortlist generated.","First academy reroll")
	check(state.reroll_youth()!="Fresh shortlist generated.","No second academy reroll")
	var recruit:int=int(state.data.youth[0])
	check(state.sign(recruit).contains("signed"),"Academy signing")
	check(state.team().bench.has(recruit),"Signed player in reserves")
	var old:int=int(state.team().roster[int(state.player(recruit).role)])
	check(state.promote(recruit)=="Starting lineup updated.","Promote reserve")
	check(state.team().bench.has(old),"Former starter becomes reserve")
	check(state.release(old)=="Player released.","Release reserve")
	check(state.data.market.has(old),"Released player joins free agents")
	var a:Array=state.team_lineup(0)
	var b:Array=state.team_lineup(1)
	var sim=preload("res://match_sim.gd")
	var first:Dictionary=sim.play(a,b,3,5,6543,true)
	var second:Dictionary=sim.play(a,b,3,5,6543,false)
	check(int(first.winner) in [0,1] and int(first.duration)>=25,"Match produces winner and duration")
	check(first.kills==second.kills and first.players==second.players and first.winner==second.winner,"Instant and 3D result parity")
	check(first.timeline.size()==int(first.duration)+1,"Timeline covers every game minute")
	for side in range(2):
		var kills:int=0
		var deaths:int=0
		var gold:int=0
		for p in first.players[side]:
			kills+=int(p.kills)
			deaths+=int(p.deaths)
			gold+=int(p.gold)
			check(int(p.cs)>=0 and int(p.wards)>=0,"Nonnegative player stats")
		check(kills==int(first.kills[side]),"Kill count matches scoreboard")
		check(deaths==int(first.kills[1-side]),"Deaths match opposing kills")
		check(gold==int(first.gold[side]),"Gold matches players")
	check(state.prepare_match(),"Prepare seeded career game")
	var pending:Dictionary=state.pending_match.duplicate(true)
	check(state.prepare_match() and state.pending_match==pending,"Pending match cannot reroll")
	var arena=load("res://Match.tscn").instantiate()
	root.add_child(arena)
	check(arena.champs[0].size()==5 and arena.champs[1].size()==5,"3D champions created")
	check(arena.towers[0].size()==3 and arena.towers[1].size()==3,"Three turret lanes rendered")
	arena.skip()
	check(arena.ended and not arena.finish_btn.disabled,"Instant broadcast result finishes")
	root.remove_child(arena)
	arena.free()
	state.finish_pending()
	check(int(state.data.week)==1 and state.data.pending.is_empty(),"Week advances and pending result clears")
	var game_count:int=state.data.history.size()
	state.finish_pending()
	check(state.data.history.size()==game_count,"No duplicate results")
	state.save_game()
	state.load_game()
	check(int(state.data.week)==1 and state.data.history.size()==game_count,"Persistent career")
	var manager=load("res://Main.tscn").instantiate()
	root.add_child(manager)
	check(manager.page=="Overview","Management hub loads")
	draft_checks(state,manager)
	for page in ["Squad","Free agents","Academy","Training","Tactics","Standings","History"]:
		manager.show_page(page)
		check(manager.page==page,"Management page: "+page)
	await slot_checks(state,manager)
	root.remove_child(manager)
	manager.free()
	print("Rift Manager checks: %d failures" % failures)
	quit(0 if failures==0 else 1)

func buttons(manager, title:String) -> Array:
	var result := []
	for child in manager.find_children("*","Button",true,false):
		if child.text == title:
			result.append(child)
	return result

func tap(manager, title:String, index:int=0):
	var list := buttons(manager,title)
	check(list.size()>index, "Button available: "+title)
	if list.size()>index:
		list[index].pressed.emit()

func slot_checks(state,manager):
	check(state.active_slot==1 and state.Careers.path_for(1)=="user://rift_manager.json","Legacy autosave stays in slot 1")
	tap(manager,"Saves  ·  1")
	await process_frame
	await process_frame
	check(manager.page=="Saves" and buttons(manager,"New career").size()==4,"Open slots from management")
	check(manager.body.size.y <= manager.body.get_parent().size.y,"Five slots fit in landscape")
	tap(manager,"New career")
	check(manager.page=="Choose club" and manager.target_slot==2,"Selected slot is retained during club selection")
	tap(manager,"Back to saves")
	check(state.active_slot==1 and state.Careers.available(2),"Cancelling creation does not change saves")
	tap(manager,"New career")
	var picker = manager.find_children("*","OptionButton",true,false)[0]
	picker.item_selected.emit(1)
	check(manager.page=="Choose club" and manager.target_slot==2,"Region filtering keeps target slot")
	manager.new_game(2)
	check(state.active_slot==2 and int(state.data.club)==2 and state.data.history.is_empty(),"Start second career")
	state.data.plan=4
	state.save_game()
	check(state.prepare_match(),"Prepare match before switching")
	check(not state.choose_champion(int(state.team().roster[2]),"Azir"),"Draft locked during pending match")
	var pending_seed:int=state.rng.state
	var result=JSON.parse_string(JSON.stringify(state.data.pending.result))
	tap(manager,"Saves  ·  2")
	tap(manager,"Load")
	check(state.active_slot==1 and int(state.data.club)==0 and int(state.data.week)==1,"Reload first career")
	check(state.pending_match.is_empty() and state.data.pending.is_empty() and int(state.data.plan)==0,"Pending match and tactics remain isolated")
	check(not state.fresh(5,2) and not state.save_as(2),"Occupied slots are protected")
	check(not state.load_game(5) and not state.save_as(6) and not state.fresh(2,0) and not state.delete_slot(-1),"Invalid slot operations rejected")
	check(state.active_slot==1 and int(state.data.club)==0,"Failed operations keep active career")
	tap(manager,"Saves  ·  1")
	tap(manager,"Load")
	check(state.active_slot==2 and state.rng.state==pending_seed and int(state.data.plan)==4,"RNG and tactics restored")
	check(state.prepare_match() and state.pending_match.result==result,"Pending outcome survives slot switch")
	tap(manager,"Saves  ·  2")
	tap(manager,"Save as")
	check(state.active_slot==3 and int(state.data.club)==2 and state.Careers.last_played()==3,"Save as activates the copy")
	state.finish_pending()
	check(int(state.data.week)==1 and state.pending_match.is_empty(),"Match settled in copy")
	check(state.load_game(2) and not state.pending_match.is_empty() and int(state.data.week)==0,"Original remains untouched")
	check(state.fresh(3,4) and state.fresh(4,5),"Fill all five slots")
	manager.open_saves()
	await process_frame
	await process_frame
	check(buttons(manager,"New career").is_empty() and buttons(manager,"Load").size()==4,"All slots occupied")
	check(manager.body.size.y <= manager.body.get_parent().size.y,"All occupied slots fit in landscape")
	tap(manager,"Delete",2)
	tap(manager,"Cancel")
	check(not state.Careers.available(3) and state.active_slot==5,"Cancel keeps the career")
	tap(manager,"Delete",2)
	tap(manager,"Delete permanently")
	check(state.Careers.available(3) and state.active_slot==5,"Delete clears primary and backup only for selected slot")
	tap(manager,"Save now")
	check(state.save_game(),"Rotate an existing backup")
	var path:String=state.Careers.path_for(5)
	var before:String=FileAccess.get_sha256(path+".bak")
	var f=FileAccess.open(path,FileAccess.WRITE)
	f.store_string("{")
	f.close()
	check(state.load_game(5) and state.recovered_backup and int(state.data.club)==4,"Recover this slot's own backup")
	check(state.save_game() and not state.recovered_backup and FileAccess.get_sha256(path+".bak")==before,"Recovery keeps last good backup")
	# Simulate a blocked temp path and ensure a failed autosave cannot lose the in-memory career.
	var tmp:String=ProjectSettings.globalize_path(path+".tmp")
	check(DirAccess.make_dir_absolute(tmp)==OK,"Set up failed save")
	check(not state.save_game() and state.save_failed and not state.load_game(1) and state.active_slot==5,"Failed write blocks switching")
	DirAccess.remove_absolute(tmp)
	check(state.save_game() and not state.save_failed,"Save retry")
	manager.open_saves()
	tap(manager,"Delete",3)
	tap(manager,"Delete permanently")
	check(state.active_slot==0 and state.data.is_empty() and state.pending_match.is_empty(),"Deleting current slot returns to picker")
	check(state.load_game(2) and not state.pending_match.is_empty(),"Other careers remain playable after deletion")
	var backup="user://career-export-test.json"
	check(not state.export_career(state.Careers.path_for(1)),"Private slot overwrite rejected")
	check(state.export_career(backup),"Export a portable career")
	check(not state.import_career(backup,1),"Import never overwrites an occupied slot")
	check(state.import_career(backup,5) and state.active_slot==5 and int(state.data.club)==2 and not state.pending_match.is_empty(),"Import into an empty slot")
	var broken=FileAccess.open(backup,FileAccess.WRITE)
	broken.store_string("[]")
	broken.close()
	check(not state.import_career(backup,3) and state.active_slot==5 and state.Careers.available(3),"Reject bad imports safely")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(backup))
	print("Portable career export and import passed.")
	print("Checked five save slots, pending matches, backup recovery, deletion, and failed writes.")

func draft_checks(state,manager):
	var seen={}
	var combinations=0
	for role in range(5):
		for pick in state.Champions.pools[role]:
			seen[pick]=true
			combinations+=1
			check(not state.Champions.style(role,pick).is_empty(),"Archetype for "+pick)
	check(seen.size()==173 and combinations==244,"Full champion pool and flex positions")
	var a=state.team_lineup(0)
	var b=state.team_lineup(1)
	var sim=preload("res://match_sim.gd")
	for i in range(5): b[i].champion=a[i].champion
	var r=sim.play(a,b,0,0,8471,false)
	var picks={}
	for side in range(2):
		for p in r.players[side]: picks[p.champion]=true
	check(picks.size()==10,"Opponent picks avoid all duplicates")
	a[0].champion="Ornn"
	var front=sim.play(a,b,0,0,8310,false)
	a[0].champion="Fiora"
	var split=sim.play(a,b,0,0,8310,false)
	var front_mod=state.Champions.modifiers(front.players[0],4)
	var split_mod=state.Champions.modifiers(split.players[0],4)
	check(front_mod.fight>split_mod.fight and split_mod.split>front_mod.split,"Vanguard and duelist trade-offs")
	manager.select_draft_role(2)
	var mid_id=int(state.team().roster[2])
	manager.draft_pick(mid_id,"Ahri")
	check(state.load_game() and state.player(mid_id).champion=="Ahri","Saved draft persists")
	check(not state.choose_champion(mid_id,"Not a champion"),"Invalid pick rejected")
	var top_id=int(state.team().roster[0])
	check(state.choose_champion(top_id,"Akali") and not state.choose_champion(mid_id,"Akali"),"No duplicate flex picks")
	manager.show_page("Overview")
	print("Checked 173 champions, 244 role choices and unique picks.")
