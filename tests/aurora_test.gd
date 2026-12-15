extends "res://tests/atlas_test.gd"

const Staff=preload("res://staff.gd")

func ensure(want:bool,what:String):
	check(want,what)
	if not want: quit(1)

func run():
	state=root.get_node("League")
	for n in range(1,6):
		if not state.Careers.available(n):
			quit(2)
			return
	state.rng.seed=5002
	ui=load("res://Main.tscn").instantiate()
	root.add_child(ui)
	await tick()
	await tap("New career")
	await tap("Create club")
	var entries=ui.find_children("*","LineEdit",true,false).filter(func(f):return f.placeholder_text in ["Team name","2–4"])
	ensure(entries.size()==2,"Club fields")
	entries[0].text="Comets"
	entries[1].text="T1"
	await tap("Create team")
	check(state.data.is_empty(),"Existing tag rejected")
	entries[1].text="cmt"
	await tap("Create team")
	ensure(ui.page=="Overview" and state.team().tag=="CMT","New tag")
	check(state.data.teams.size()==61 and state.contracted().is_empty() and state.data.staff.is_empty(),"No hires")
	check(not state.prepare_match() and find("Instant result")==null,"Empty lineup cannot play")
	state.settle_week()
	check(state.data.week==0 and state.data.cash==4000000,"Week stays put")
	check(state.load_game(1) and state.data.staff.is_empty() and state.starters().is_empty(),"Empty save restored")
	for tab in ["Training","Tactics","Staff","Standings","History","Squad"]: await tap(tab)
	await click(880,191)
	check(ui.market_role==0,"Squad vacancy opens filtered pool")
	await tap("Overview")
	for role in range(5):
		await click(327+205*role,500)
		check(ui.page=="Free agents" and ui.market_role==role,"Filter for "+str(role))
		await click(337,375)
		ensure(state.starters().size()==role+1 and state.team().bench.is_empty(),"Signed only one starter")
		ensure(state.load_game(1) and state.team().roster[role]>=0,"Persist signing")
		check(not state.player(state.team().roster[role]).has("manual_focus"),"Training automatically enabled")
		if ui.page!="Overview": await tap("Overview")
	check(state.roster_ready() and state.data.staff.is_empty(),"User controls staff independently")
	await training_test()
	await staff_test()
	await draft_test()
	print(checks," club and draft checks, ",failed," failures")
	quit(1 if failed>0 else 0)

func training_test():
	var id:int=state.team().roster[0]
	var p:Dictionary=state.player(id)
	var initial:Dictionary=p.duplicate(true)
	for key in p.ratings: p.ratings[key]=80
	p.potential=80
	p.ratings.Farming=55
	p.ratings.Mechanics=54
	p.training="Trading"
	check(state.focus(p)=="Farming","Role skill prioritised")
	p.ratings.Farming=80
	check(state.focus(p)=="Mechanics","Capped skill skipped")
	p.ratings.Mechanics=80
	check(state.focus(p)=="","No training past potential")
	state.data.players[id]=initial
	await tap("Training")
	var box=ui.find_children("*","OptionButton",true,false)[0]
	check(box.text.begins_with("Auto"),"Auto visible")
	box.item_selected.emit(1)
	await tick()
	check(state.player(id).has("manual_focus"),"Individual choice")
	await tap("Auto all")
	check(not state.player(id).has("manual_focus"),"Restore auto")
	state.save_game()
	check(state.load_game(1),"Reload before hiring")

func staff_test():
	await tap("Staff")
	await tap("Head coach")
	await click(1130,410)
	await tap("Cancel")
	await tick()
	check(state.data.staff.is_empty(),"Offer cancellation")
	var original=state.team_lineup(state.data.club)
	var fee_before=state.signing_fee(state.player(state.data.market[0]))
	for i in range(8):
		await tap(Staff.ROLES[i])
		var offer=Staff.candidate(state.data,i,1)
		var before=state.data.cash
		await click(1130,510)
		await tap("Hire")
		ensure(Staff.strength(state.data,i)==2 and state.data.cash==before-offer.fee,"Hired "+Staff.ROLES[i])
	check(state.load_game(1) and state.data.staff.size()==8,"Staff persistence")
	var enhanced=state.draft_board().lineups[0]
	for k in ["Teamfighting","Decision Making","Mental"]:
		check(enhanced[0].ratings[k]>original[0].ratings[k],"Active "+k)
	check(enhanced[4].ratings.Warding>original[4].ratings.Warding,"Analyst bonus")
	check(state.team_lineup(state.data.club)==original,"No permanent stat boosts")
	check(state.signing_fee(state.player(state.data.market[0]))<fee_before,"Assistant GM discount")
	check(Staff.sales(state.data,true)>Staff.sales(state.data,false) and Staff.sales(state.data,false)>13400,"Mascot and win bonus")
	await tap("Academy")
	await tap("Scout  ·  2 left")
	await tap("Scout SUP")
	check(state.data.youth.size()==9 and state.reports_left()==1 and state.contracted().size()==5,"Scouting never signs a prospect")
	var id=state.data.youth[-1]
	check(state.player(id).role==4,"Requested role scouted")
	state.reroll_youth()
	check(state.data.youth.has(id) and state.data.youth.size()==9,"Extra prospect kept")
	await tap("Staff")
	await tap("Scout")
	await tap("Dismiss")
	await tap("Confirm dismissal")
	check(state.reports_left()==0 and state.data.staff.size()==7,"Dismissal applied")
	state.hire_staff(3,1)
	check(state.reports_left()==1,"No duplicate scout reports")
	await tap("Overview")

func draft_test():
	var rng_before=state.rng.state
	await tap("Watch draft")
	var live=ui.get_child(-1)
	ensure(ui.page=="Draft" and state.pending_match.is_empty(),"Live before simulation")
	live.set_process(false)
	await tap("Pause")
	for i in range(20): live._process(.25)
	check(live.board.moves.size()==0,"Clock paused")
	await tap("Resume")
	await tap("1×")
	for i in range(6): live._process(.25)
	check(live.board.moves.size()==1,"Timed selection at double speed")
	await tap("Take control")
	if live.board.side()==1: await tap("Step")
	var n=live.board.moves.size()
	for i in range(25): live._process(.2)
	check(live.waiting() and live.board.moves.size()==n,"Clock waits for manager")
	await tap("MID")
	await tap("Next")
	check(live.offset>0,"Paged champion selection")
	await tap("Prev")
	var choice:String=live.choices()[1]
	await tap(choice)
	await tap("Lock ban")
	check(live.board.used.has(choice) and not live.board.legal(2,choice),"Ban applied")
	await tap("Return to auto")
	while live.board.moves.size()<6: live.step()
	await tap("Take control")
	for i in range(2):
		if not live.waiting(): live.step()
	await tap("MID")
	var chosen:String=live.choices()[1]
	await tap(chosen)
	await tap("Lock pick")
	check(live.board.picks[0][2]==chosen,"Manual role and pick locked")
	await tap("Undo my turn")
	check(live.board.picks[0][2]=="" and live.waiting(),"Undo returns to pick")
	await tap("MID")
	await tap(chosen)
	await tap("Lock pick")
	var turns=live.board.moves.duplicate(true)
	await tap("Back to club")
	check(state.data.pending.is_empty() and state.rng.state==rng_before,"No result created by watching")
	check(state.export_career("user://fixture.json") and state.import_career("user://fixture.json",2),"Draft import")
	await tap("Resume draft")
	live=ui.get_child(-1)
	live.set_process(false)
	check(live.board.moves==turns and live.manual,"Resume on the same turn")
	await tap("Return to auto")
	for i in range(20): live.step()
	check(live.board.complete() and live.board.used.size()==20,"Unique picks and bans")
	check(live.board.picks[0][2]==chosen and live.board.bans[0].has(choice),"Choices preserved")
	await tap("Hold draft")
	await tap("Back to club")
	var expected=state.preview_draft()
	ensure(state.prepare_match() and state.pending_match.result.players[0][2].champion==chosen,"Match uses actual manual selection")
	check(state.pending_match.result.players[0].map(func(p):return p.champion)==expected,"Complete forecast")
	var outcome=state.pending_match.result
	check(state.load_game(2) and state.pending_match.result==JSON.parse_string(JSON.stringify(outcome)),"No reroll")
	var wages:int=0
	for p in state.contracted(): wages+=int(state.player(p).salary)
	var won:bool=outcome.winner==0
	var net:int=Staff.sales(state.data,won)+Staff.effect(state.data,Staff.PR)-Staff.pay(state.data)
	var cash:int=int(state.data.cash)+net+55000-wages/52+(85000 if won else 35000)
	state.finish_pending()
	check(state.data.cash==cash and state.data.staff_net==net,"Payroll and income settled once")
	check(state.load_game(1) and state.data.week==0 and state.data.draft.size()==turns.size(),"Original still in progress")
	ui.show_page("Overview")
	await tick()
	await tap("Resume draft")
	await tap("Reset")
	await tap("Reset draft")
	check(not state.busy(),"Unlocked after reset")
	await tap("Instant result")
	check(ui.page=="History" and state.data.week==1 and state.data.staff.size()==8,"Automatic route with staff")
