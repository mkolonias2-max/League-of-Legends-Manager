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
	await combat_checks(arena)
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
	check(state.delete_slot(4),"Free test slot")
	nickname_checks(state,manager)
	root.remove_child(manager)
	manager.free()
	print("League Manager checks: %d failures" % failures)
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
	check(state.preview_draft()==state.data.pending.result.players[0].map(func(p): return p.champion),"Draft locked during pending match")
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
	check(seen.size()==116 and combinations==184,"Full champion pool and flex positions")
	var a=state.team_lineup(0)
	var b=state.team_lineup(1)
	var sim=preload("res://match_sim.gd")
	for i in range(5): b[i].champion=a[i].champion
	var r=sim.play(a,b,0,0,8471,false)
	var picks={}
	for side in range(2):
		for p in r.players[side]: picks[p.champion]=true
	check(picks.size()==10,"Opponent picks avoid all duplicates")
	a[0].champion="Malphite"
	var front=sim.play(a,b,0,0,8310,false)
	a[0].champion="Fiora"
	var split=sim.play(a,b,0,0,8310,false)
	var front_mod=state.Champions.modifiers(front.players[0],4)
	var split_mod=state.Champions.modifiers(split.players[0],4)
	check(front_mod.fight>split_mod.fight and split_mod.split>front_mod.split,"Vanguard and duelist trade-offs")
	var rng0:int=state.rng.state
	var preview:Array=state.preview_draft()
	check(preview.size()==5 and preview==state.preview_draft() and rng0==state.rng.state,"Draft preview is stable")
	check(buttons(manager,"Watch draft").size()==1 and buttons(manager,"Instant result").size()==1,"Live draft or automatic result")
	for i in range(5): check(preview[i] in state.Champions.pools[i],"Legal auto draft role")
	check(state.load_game() and preview==state.preview_draft(),"Draft preview survives reload")
	state.data.plan=4
	check(state.Champions.style(0,state.preview_draft()[0])=="Duelist","Split push favours duelists")
	state.data.plan=5
	check(state.Champions.style(3,state.preview_draft()[3])=="Carry","Protect ADC supports a carry")
	state.data.plan=0
	var previous:Array=state.previous_picks(int(state.data.club))
	for pick in preview: check(pick not in previous,"Fresh champions after playing a fixture")
	manager.show_page("Overview")
	check(state.prepare_match(),"Prepare after draft preview")
	check(preview==state.data.pending.result.players[0].map(func(p): return p.champion),"Actual draft matches preview")
	check(state.prepare_match() and state.preview_draft()==preview,"Pending draft locked")
	state.data.pending={}
	state.pending_match={}
	state.save_game()
	print("Checked automatic drafting, tactics, 116 champions, 184 role choices and unique picks.")

func combat_checks(arena):
	var sequence=preload("res://combat/sequence.gd")
	arena.set_process(false)
	check(arena.speed==1.0 and arena.SECONDS_PER_MINUTE>3.0,"Slower default 1x")
	arena.set_speed(.5)
	for i in range(30): arena._process(.20)
	check(arena.at==0,"Half-speed clock")
	for i in range(6): arena._process(.20)
	check(arena.at==1,"Minute ticks at reduced rate")
	arena.set_speed(1)
	var visited:Dictionary={}
	for i in range(1,arena.timeline.size()):
		var f:Dictionary=arena.timeline[i]
		var prev:Dictionary=arena.timeline[i-1]
		var entry:Dictionary=sequence.build(f,prev)
		if entry.is_empty(): continue
		visited[entry.kind]=true
		var ledger:Array=[0,0]
		var down={}
		for c in entry.casts:
			check(not down.has(c.src) and not down.has(c.dst),"No action after elimination")
			if c.ko:
				down[c.dst]=true
				if c.dst!=10: ledger[int(c.src/5)]+=1
			check(c.after>=0 and c.after<=entry.hp[c.dst],"HP limits")
		for side in range(2):
			check(ledger[side]==int(f.kills[side])-int(prev.kills[side]),"Every takedown shown")
		if entry.kind!="fight":
			check(entry.casts.back().src==entry.side*5+1 and entry.casts.back().dst==10 and entry.casts.back().after==0,"Correct team secures objective")
		arena.apply_frame(i-1,true)
		arena.next_frame()
		check(arena.study.active and not arena.hud.visible and arena.study.fighters.size()==10,"Pop-up opens with ten combatants")
		arena._process(.14)
		arena.toggle_play()
		arena._process(.15)
		check(is_equal_approx(arena.study.cursor,.14) and arena.at==i-1,"Pause holds both clocks")
		arena.replay_scene()
		check(arena.playing and arena.study.cursor==0,"Restart scene")
		for step in range(12):
			arena.study.seek(step*.72)
		arena.view_log()
		check(not arena.playing and arena.study.log_panel!=null,"Fight log pauses the scene")
		tap(arena,"Back to fight")
		check(arena.playing and arena.study.log_panel==null,"Closing fight log restores playback")
		arena.toggle_play()
		arena.view_log()
		var items=arena.study.log_panel.find_children("*","Button",true,false)
		check(items.size()>3,"Fight log includes individual casts")
		items[-1].pressed.emit()
		check(arena.study.cursor<1 and arena.playing and arena.study.log_panel==null,"Jump to cast replays from windup")
		arena.study.seek(entry.duration-.02)
		arena._process(.07)
		check(not arena.study.active and arena.at==i and arena.hud.visible,"Return to map at matching frame")
		arena.replay_scene()
		check(arena.study.active,"Replay last scene")
		arena.finish_scene()
		check(arena.at==i,"Replay never settles an extra minute")
		await process_frame
	check(visited.has("fight") and visited.has("dragon"),"Teamfight and objective scenes")
	arena.open_scene(5,true)
	arena.skip()
	check(not arena.study.active and arena.ended and arena.finish_btn.visible,"Instant result during a scene")
	print("Checked 3D encounter controls, kill records and objectives ",visited.keys())

func nickname_checks(state,manager):
	check(state.fresh(2,3),"New nickname test career")
	var ids=[int(state.data.youth[0]),int(state.data.market[-1]),int(state.data.market[-2])]
	var old=["Academy #231","Trialist #317","Trialist 321"]
	for i in range(3):
		check(state.sign(ids[i]).contains("signed"),"Signing before migration")
		state.player(ids[i]).name=old[i]
	check(state.promote(ids[0])=="Starting lineup updated.","Signed starter")
	state.prepare_match()
	state.finish_pending()
	state.prepare_match()
	var totals=state.data.pending.result.kills.duplicate()
	var stats=JSON.parse_string(JSON.stringify(state.player(ids[0]).stats))
	var save_path="user://legacy_test.json"
	check(state.export_career(save_path) and state.import_career(save_path,4),"Restore numbered signings from exported file")
	var seen:Dictionary={}
	for p in state.data.players:
		check(not state.Handles.placeholder(p.name),"No placeholder names after migration")
		if p.id>=310: check(not seen.has(p.name.to_lower()),"New nicknames are unique")
		seen[p.name.to_lower()]=true
	for i in range(3):
		check(state.player(ids[i]).name!=old[i],"Replaced old nickname")
		manager.show_page("Squad")
		manager.profile(ids[i])
		tap(manager,"Edit nickname")
		var field=manager.find_children("*","LineEdit",true,false)[0]
		field.text=["Night Sky","Silver Fox","Ocean Moon"][i]
		tap(manager,"Save nickname")
	check(state.load_game(4) and state.player(ids[1]).name=="Silver Fox" and state.player(ids[2]).name=="Ocean Moon","Nickname changes survive reload")
	check(state.player(ids[0]).stats==stats and state.pending_match.result.players[0][0].name=="Night Sky","Existing stats and pending name survive")
	check(state.pending_match.result.timeline[0].players[0][0].name=="Night Sky","Pending timeline names updated")
	check(int(state.pending_match.result.kills[0])==int(totals[0]) and int(state.pending_match.result.kills[1])==int(totals[1]),"No pending reroll after rename")
	check(state.rename_player(ids[1]," night sky ")!="" and state.rename_player(ids[2],"  ")!="","Reject duplicate or blank")
	state.finish_pending()
	check(state.promote(ids[1])=="Starting lineup updated.","Loaded reserve promotion works")
	var free_id=int(state.data.market.back())
	check(state.sign(free_id).contains("signed"),"Loaded free agent can be signed")
	print("Checked old starter, two bench players, manual rename and imported career")
