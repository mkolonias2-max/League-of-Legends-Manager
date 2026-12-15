extends SceneTree

# Use an isolated user directory. Captures contain generated test careers only.
func _initialize():
	call_deferred("run")

func capture(title:String):
	await process_frame
	await process_frame
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	var file=OS.get_environment("GALLERY_DIR").path_join(title+".png")
	if image.save_png(file)!=OK:
		printerr("Capture failed for ",title)
	else: print("Captured ",title)

func run():
	var state=root.get_node("League")
	if OS.get_environment("GALLERY_DIR").is_empty():
		quit(1)
		return
	for slot in range(1,6):
		if not state.Careers.available(slot):
			quit(1)
			return
	state.rng.seed=1234
	var manager=load("res://Main.tscn").instantiate()
	root.add_child(manager)
	await capture("01-Saves")
	manager.start_slot(1)
	await capture("02-Clubs")
	manager.create_club()
	var fields=manager.find_children("*","LineEdit",true,false).filter(func(f):return f.placeholder_text in ["Team name","2–4"])
	fields[0].text="Limassol Comets"
	fields[1].text="LCM"
	fields[1].text_changed.emit("LCM")
	manager.find_children("*","OptionButton",true,false)[-1].selected=2
	await capture("Found-club")
	manager.show_page("Choose club")
	manager.new_game(2)
	for i in range(3):
		if state.prepare_match(): state.finish_pending()
		else: state.settle_week()
	manager.last_message=""
	manager.show_page("Overview")
	await capture("03-Overview")
	manager.profile(int(state.team().roster[2]))
	await capture("04-Profile")
	manager.edit_name(int(state.team().roster[2]))
	await capture("05-Nickname")
	for page in ["Squad","Free agents","Academy","Training","Tactics","Standings","History"]:
		manager.show_page(page)
		await capture(page.replace(" ","-"))
	for entry in state.data.history:
		if int(entry.a)==int(state.data.club) or int(entry.b)==int(state.data.club):
			manager.box_score(entry)
			await capture("Report")
			break
	manager.show_page("Staff")
	await capture("Staff")
	manager.show_page("Draft")
	var live=manager.get_child(-1)
	live.set_process(false)
	for i in range(9): live.step()
	await capture("Auto-draft")
	live.take_over()
	if not live.waiting(): live.step()
	if not live.waiting(): live.step()
	await capture("Manual-draft")
	state.reset_draft()
	state.fresh(1,2)
	state.load_game(1)
	manager.open_saves()
	await capture("Careers")
	state.found_club("Limassol Comets","LCM","LEC",3)
	manager.show_page("Overview")
	await capture("New-team")
	manager.recruit("Free agents",2)
	await capture("Recruit")
	for i in [0,1,2,6,7]: state.hire_staff(i,i%3)
	manager.staff_index=7
	manager.show_page("Staff")
	await capture("Hired-staff")
	state.load_game(1)
	root.remove_child(manager)
	manager.free()
	if state.prepare_match():
		var arena=load("res://Match.tscn").instantiate()
		root.add_child(arena)
		arena.toggle_play()
		arena.apply_frame(18,true)
		await capture("06-Match")
		await capture_fights(arena,false)
		arena.skip()
		await capture("Final")
		root.remove_child(arena)
		arena.free()
	# A second, fixed effects test lineup exercises every primary magic type.
	effects_fixture(state)
	var effects_arena=load("res://Match.tscn").instantiate()
	root.add_child(effects_arena)
	effects_arena.set_process(false)
	await capture_fights(effects_arena,true)
	root.remove_child(effects_arena)
	effects_arena.free()
	quit()

func capture_fights(arena,effects:bool):
	var seen={}
	arena.set_process(false)
	for i in range(1,arena.timeline.size()):
		var f=arena.timeline[i]
		if not f.has("encounter"): continue
		var kind=f.encounter.kind
		if seen.has(kind): continue
		seen[kind]=true
		arena.apply_frame(i-1,true)
		arena.open_scene(i,false)
		if not effects:
			arena.study.seek(4.09 if kind=="dragon" else 5.38)
			await capture("07-"+kind.capitalize())
			if kind=="fight":
				arena.study.seek(arena.study.log_data.duration-.68)
				arena.view_log()
				await capture("10-Fight-log")
				arena.close_log()
		elif kind=="fight":
			for c in arena.study.log_data.casts:
				if c.fx in ["ice","fire","beam","storm"] and not seen.has(c.fx):
					seen[c.fx]=true
					arena.study.seek(c.hit+(.36 if c.fx=="ice" else -.089))
					await capture("08-"+c.fx.capitalize())
		elif kind=="baron":
			arena.study.seek(arena.study.log_data.duration-2.02)
			await capture("09-Smite")
		arena.finish_scene()

static func effects_fixture(state):
	var blue=state.team_lineup(2)
	var red=state.team_lineup(1)
	for i in range(5):
		blue[i].champion=["Malphite","Volibear","Lux","Ashe","Nami"][i]
		red[i].champion=["Riven","Brand","Anivia","Jinx","Leona"][i]
	var battle
	for seed_id in range(20):
		battle=state.MatchSim.play(blue,red,3,5,seed_id,true)
		if int(battle.duration)>=30: break
	state.pending_match={"opponent":1,"result":battle}
