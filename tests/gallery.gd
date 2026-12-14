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
	manager.new_game(2)
	for i in range(3):
		if state.prepare_match(): state.finish_pending()
		else: state.settle_week()
	manager.last_message=""
	manager.show_page("Overview")
	await capture("03-Overview")
	manager.profile(int(state.team().roster[2]))
	await capture("04-Profile")
	manager.select_draft_role(2)
	await capture("05-Draft")
	for page in ["Squad","Free agents","Academy","Training","Tactics","Standings","History"]:
		manager.show_page(page)
		await capture(page.replace(" ","-"))
	for entry in state.data.history:
		if int(entry.a)==int(state.data.club) or int(entry.b)==int(state.data.club):
			manager.box_score(entry)
			await capture("Report")
			break
	state.fresh(1,2)
	state.load_game(1)
	manager.open_saves()
	await capture("Careers")
	root.remove_child(manager)
	manager.free()
	if state.prepare_match():
		var arena=load("res://Match.tscn").instantiate()
		root.add_child(arena)
		arena.playing=false
		arena.apply_frame(18,true)
		await capture("06-Match")
		arena.skip()
		await capture("Final")
		root.remove_child(arena)
		arena.free()
	quit()
