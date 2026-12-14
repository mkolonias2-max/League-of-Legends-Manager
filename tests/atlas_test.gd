extends SceneTree

# Exercise the real controls and transformations on the 1280 × 720 game canvas.
var ui
var state
var checks:=0
var failed:=0

func _initialize():
	call_deferred("run")

func tick():
	await process_frame
	await process_frame
	await process_frame

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL: ",what," / ",ui.page)

func click(x:float,y:float):
	var point=Vector2(x,y)
	var motion=InputEventMouseMotion.new()
	motion.position=point
	root.push_input(motion,true)
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=point
		event.pressed=pressed
		event.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event,true)
	await tick()

func find(title:String):
	for b in ui.find_children("*","Button",true,false):
		if b.text==title: return b
	return null

func tap(title:String):
	var b=find(title)
	check(b!=null,"find "+title)
	if b:
		var point=b.get_global_rect().get_center()
		await click(point.x,point.y)

func run():
	state=root.get_node("League")
	for n in range(1,6):
		if not state.Careers.available(n):
			printerr("Use a clean XDG_DATA_HOME for management tests.")
			quit(2)
			return
	state.rng.seed=1234
	ui=load("res://Main.tscn").instantiate()
	root.add_child(ui)
	await tick()
	print("Canvas ",ui.size," ",root.size)
	check(ui.page=="Saves","Saves on launch")
	await tap("New career")
	check(ui.page=="Choose club","Choosing a placed club")
	await click(990,191)
	check(ui.page=="Overview","Club tap")
	if ui.page!="Overview":
		quit(2)
		return
	for role in range(5):
		await click(327+205*role,500)
		check(find("Edit nickname")!=null,"Guardian "+str(role))
		await tap("Close")
	await click(1150,302)
	check(ui.page=="Standings","Eclipse")
	await click(111,121)
	check(ui.page=="Overview","Return")
	await click(527,96)
	check(ui.page=="Tactics","Active plan")
	for i in range(7):
		var rad:float=TAU*i/7-PI*.5
		var point=Vector2(532,409)+Vector2.from_angle(rad)*Vector2(235,202)
		await click(point.x,point.y)
		check(int(state.data.plan)==i,"Plan "+str(i))
	await click(109,121)
	state.data.last_training=["Rook improved Mechanics to 90","Juniper improved Communication to 93"]
	await click(351,675)
	check(ui.page=="Training","Go to training")
	var pickers=ui.find_children("*","OptionButton",true,false)
	check(pickers.size()==5,"All starting training selections")
	for picker in pickers:
		var box=picker.get_global_rect()
		check(box.end.y<=703 and box.position.y>=140,"All five starters fit with two training reports")
		for mode in ["normal","pressed","hover","disabled"]:
			check(absf(picker.get_theme_stylebox(mode).skew.x)*box.size.y<=8.0,"Training options stay within row margins")
	var targets=["Overview","Squad","Free agents","Academy","Training","Tactics","Staff","Standings","History"]
	for i in range(9):
		await click(111,121+i*60)
		check(ui.page==targets[i],"Menu "+str(i))
		if i==3:
			var visible=0
			for b in ui.find_children("*","Button",true,false):
				if b.text.begins_with("Sign "):
					var rect=b.get_global_rect()
					if rect.end.y<=710 and rect.position.y>=141: visible+=1
			check(visible==8,"Academy shows eight "+str(visible))
			await click(342,522)
			check(find("Edit nickname")!=null,"Open academy prospect")
			await tap("Close")
			await click(340,665)
			check(state.team().bench.size()==1,"Sign academy prospect")
	await tap("Squad")
	check(find("Start")!=null,"Reserve actions available")
	await tap("Saves  ·  1")
	check(ui.page=="Saves","Show saved progression")
	await tap("Save as")
	check(state.active_slot==2,"Branch career")
	await tap("Instant result")
	check(ui.page=="History" and state.data.week==1,"Instant match played")
	await tap("Box score")
	check(find("Close")!=null,"Report")
	await tap("Close")
	print(checks," actual control checks, ",failed," failures")
	quit(1 if failed>0 else 0)
