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
	for page in ["Squad","Free agents","Academy","Training","Tactics","Standings","History"]:
		manager.show_page(page)
		check(manager.page==page,"Management page: "+page)
	root.remove_child(manager)
	manager.free()
	print("Rift Manager checks: %d failures" % failures)
	quit(0 if failures==0 else 1)
