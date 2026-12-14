extends Control

const S=preload("res://ui/skin.gd")
const Crest=preload("res://ui/crest.gd")
const Mist=preload("res://ui/mist.gd")
const PANEL=S.PANEL
const CARD=S.CARD
const GOLD=S.GOLD
const TEXT=S.TEXT
const MUTED=S.MUTED
const BLUE=S.AQUA
const TABS={"Overview":"house","Squad":"users-round","Draft":"layers","Free agents":"user-search","Academy":"graduation-cap","Training":"chart-no-axes-combined","Tactics":"route","Standings":"trophy","History":"history"}
var draft_role:int=0
var draft_style:int=0
var body:VBoxContainer
var status:Label
var page:String="Overview"
var target_slot:int=0
var confirm_delete:int=0
var slot_message:String=""
var slot_error:bool=false
var market_role:int=-1
var region_filter:String="All"
var last_message:String=""

func _ready():
	theme=S.game_theme()
	show_page("Saves" if League.data.is_empty() else "Overview")

func backdrop(full:bool):
	S.picture(self,S.CITADEL,0,0,1280,720)
	if full:
		S.fade(self,0,270,1280,450,Color("#03121c00"),Color("#030b16fa"))
		S.fade(self,360,0,920,720,Color("#030c1700"),Color("#030c17f8"),false)
		S.pos(self,Mist.new(),0,0,540,720)
		return
	S.panel_at(self,0,0,1280,720,Color("#04101ece"),Color.TRANSPARENT,0)
	S.fade(self,0,0,1280,720,Color("#09152826"),Color("#041120ee"))

func make_body(x:float,y:float,w:float,h:float):
	var scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone=10
	S.pos(self,scroll,x,y,w,h)
	body=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	scroll.add_child(body)

func show_page(next:String):
	page=next
	var active:bool=not League.data.is_empty()
	if not active and page!="Choose club": page="Saves"
	for c in get_children():
		remove_child(c)
		c.queue_free()
	backdrop(page=="Saves")
	if page=="Saves":
		save_slots()
		return
	if page=="Choose club":
		S.touch(self,"Back to saves",open_saves,28,22,188,52,"arrow-left")
		S.text_at(self,"Choose your club",249,16,620,64,32,GOLD,S.title())
		S.text_at(self,"NEW CAREER     /     SLOT 0%d" % target_slot,884,24,363,44,21,BLUE,S.NUMBER,HORIZONTAL_ALIGNMENT_RIGHT)
		make_body(28,92,1224,612)
		club_selection()
		return
	S.panel_at(self,0,0,1280,114,Color("#061320ee"),Color.TRANSPARENT,0)
	Crest.place(self,"",20,7,48,true)
	S.text_at(self,"RIFT",76,3,130,38,27,GOLD,S.title(3))
	S.text_at(self,"MANAGER",78,34,136,18,14,TEXT,S.title(2))
	S.panel_at(self,211,12,1,37,S.LINE,Color.TRANSPARENT,0)
	Crest.place(self,str(League.team().tag),231,6,48)
	S.text_at(self,str(League.team().name),291,8,336,44,22,TEXT,S.BOLD)
	S.text_at(self,"%s    /    %d    /    WEEK %02d" % [League.team().region,int(League.data.year),int(League.data.week)+1],628,9,270,42,19,MUTED,S.NUMBER)
	S.picture(self,S.icon("coins"),910,20,22,22,GOLD)
	S.text_at(self,"$"+format_number(int(League.data.cash)),941,8,150,44,22,GOLD,S.NUMBER)
	S.touch(self,"Saves  ·  %d" % League.active_slot,open_saves,1106,7,150,46,"save")
	var nav=row(self)
	nav.add_theme_constant_override("separation",0)
	nav.position=Vector2(20,62)
	nav.size=Vector2(1240,52)
	for tab in TABS:
		var b=button_for(nav,tab,show_page.bind(tab))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		S.action(b,TABS[tab])
		S.tab(b,tab==page)
	S.panel_at(self,0,114,1280,1,Color("#345365"),Color.TRANSPARENT,0)
	var warning=""
	if League.save_failed: warning="Autosave failed. Open Saves to retry or save to an empty slot."
	elif League.recovered_backup: warning="Recovered slot %d from backup. Save again to repair the main file." % League.active_slot
	if not warning.is_empty() or not last_message.is_empty():
		var tone=GOLD if not warning.is_empty() else BLUE
		status=S.text_at(self,warning if not warning.is_empty() else last_message,27,118,1223,27,18,tone)
	else:
		status=S.text_at(self,"%s    /    %s" % [str(League.data.stage).to_upper(),page.to_upper()],27,118,1223,27,17,MUTED,S.NUMBER)
	if page=="Overview":
		overview()
		return
	if page=="Tactics":
		tactics()
		return
	if page=="Draft":
		draft()
		return
	make_body(26,151,1228,554)
	match page:
		"Squad": squad()
		"Free agents": market(false)
		"Academy": market(true)
		"Training": training()
		"Standings": standings()
		"History": history()

func label_for(parent:Node,value:String,size:int=19,color:Color=TEXT)->Label:
	var l=Label.new()
	l.text=value
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l

func button_for(parent:Node,title:String,action:Callable,width:int=0)->Button:
	var b=Button.new()
	b.text=title
	b.custom_minimum_size=Vector2(width,42)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func row(parent:Node)->HBoxContainer:
	var h=HBoxContainer.new()
	h.add_theme_constant_override("separation",10)
	parent.add_child(h)
	return h

func block(parent:Node)->VBoxContainer:
	var p=PanelContainer.new()
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v=VBoxContainer.new()
	v.add_theme_constant_override("separation",6)
	p.add_child(v)
	return v

func expanding(parent:Node):
	var c=Control.new()
	c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(c)

func select_box(parent:Node,options:Array,initial:int,callback:Callable)->OptionButton:
	var o=OptionButton.new()
	o.custom_minimum_size=Vector2(190,42)
	for option in options: o.add_item(str(option))
	o.selected=clampi(initial,0,maxi(0,options.size()-1))
	o.item_selected.connect(callback)
	parent.add_child(o)
	return o

func format_number(n:int)->String:
	var value:String=str(absi(n))
	var result:String=""
	for i in range(value.length()):
		if i>0 and (value.length()-i)%3==0: result+=","
		result+=value[i]
	return ("-" if n<0 else "")+result

func open_saves(message:String="",error:bool=false):
	target_slot=0
	confirm_delete=0
	slot_message=message
	slot_error=error
	show_page("Saves")

func enter_club(message:String):
	last_message=message
	market_role=-1
	draft_role=0
	draft_style=0
	region_filter="All"
	target_slot=0
	confirm_delete=0
	show_page("Overview")

func start_slot(slot:int):
	target_slot=slot
	region_filter="All"
	show_page("Choose club")

func play_slot(slot:int):
	if slot==League.active_slot:
		show_page("Overview")
	elif League.load_game(slot):
		enter_club("Loaded slot %d   ·   Week %d" % [slot,int(League.data.week)+1])
	else:
		open_saves("Could not switch careers. Your current progress is still open.",true)

func save_now():
	if League.save_game():
		open_saves("Saved %s in slot %d." % [League.team().name,League.active_slot])
	else:
		open_saves("Save failed. Free some space and try again.",true)

func copy_to_slot(slot:int):
	if League.save_as(slot):
		enter_club("Now playing slot %d. The original career is unchanged." % slot)
	else:
		open_saves("Could not save this copy. Your current slot is still open.",true)

func request_delete(slot:int):
	confirm_delete=slot
	show_page("Saves")

func delete_confirmed(slot:int):
	if slot!=confirm_delete:
		return
	if League.delete_slot(slot):
		open_saves("Slot %d is now empty." % slot)
	else:
		open_saves("Could not delete slot %d." % slot,true)

func pick_backup(slot:int=0):
	var export_mode:bool=slot==0
	var dialog=FileDialog.new()
	dialog.access=FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog=true
	dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE if export_mode else FileDialog.FILE_MODE_OPEN_FILE
	dialog.title="Export career" if export_mode else "Import into slot %d" % slot
	dialog.add_filter("*.json","Rift Manager career")
	add_child(dialog)
	dialog.current_dir=OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if export_mode:
		dialog.current_file="Rift-%s-%d-W%02d-%d.json" % [League.team().tag,int(League.data.year),int(League.data.week)+1,int(Time.get_unix_time_from_system())]
	dialog.canceled.connect(dialog.queue_free)
	dialog.file_selected.connect(func(path:String):
		if export_mode:
			if League.export_career(path):
				open_saves("Exported "+path.get_file()+".")
			else:
				open_saves("Could not export. Try a different folder.",true)
		elif League.import_career(path,slot):
			enter_club("Imported career into slot %d." % slot)
		else:
			open_saves("Import failed. Choose a readable Rift Manager save.",true))
	dialog.popup_centered_ratio(.8)

func save_slots():
	const CENTER=HORIZONTAL_ALIGNMENT_CENTER
	# Title and lighting sit below the focal point of the landscape.
	S.fade(self,0,350,568,370,Color("#030b1800"),Color("#030b18db"))
	S.text_at(self,"RIFT",20,419,539,126,98,Color("#ffe6b4"),S.title(12),CENTER)
	S.text_at(self,"MANAGER",20,532,539,64,39,TEXT,S.title(10),CENTER)
	S.fade(self,93,614,181,1,Color(GOLD,0),GOLD,false)
	S.fade(self,306,614,181,1,GOLD,Color(GOLD,0),false)
	Crest.place(self,"",273,597,34,true)
	S.text_at(self,"60  CLUBS      /      6  REGIONS      /      2026",25,635,530,38,19,Color("#b9d1da"),S.NUMBER,CENTER)
	S.panel_at(self,557,23,697,674,Color("#061422ee"),Color("#867653"),5)
	S.fade(self,558,24,695,128,Color("#22475472"),Color("#13263600"))
	S.panel_at(self,591,23,130,3,GOLD,Color.TRANSPARENT,0)
	S.text_at(self,"Save slots",587,40,320,58,33,GOLD,S.title())
	if League.active_slot:
		S.touch(self,"Export",pick_backup,796,44,110,48)
		S.touch(self,"Save now",save_now,915,44,142,48,"save")
		S.touch(self,"Back to club",show_page.bind("Overview"),1066,44,162,48,"arrow-left")
	else:
		S.text_at(self,"5 CAREERS",1036,45,187,45,19,MUTED,S.NUMBER,HORIZONTAL_ALIGNMENT_RIGHT)
	var note="Choose a career or start a new one. Progress saves automatically."
	var tone=MUTED
	if League.active_slot: note="Slot %d autosaves. Save as creates a copy and switches to it." % League.active_slot
	if not slot_message.is_empty():
		note=slot_message
		tone=S.RED if slot_error else BLUE
	if League.save_failed:
		note="Unsaved changes. Retry saving or use Save as in an empty slot."
		tone=S.RED
	S.text_at(self,note,588,96,643,30,17,tone,S.BODY)
	make_body(580,144,651,536)
	body.add_theme_constant_override("separation",10)
	var recent:int=League.Careers.last_played()
	for slot in range(1,League.Careers.SLOT_COUNT+1):
		var info:Dictionary=League.slot_preview(slot)
		var playing:bool=slot==League.active_slot
		var featured:bool=playing or (not League.active_slot and slot==recent and not info.is_empty())
		var card=Panel.new()
		card.custom_minimum_size.y=98
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel",S.box(Color("#112d3b") if featured else Color("#0d2031"),GOLD if featured else S.LINE,4,0,0))
		body.add_child(card)
		var accent:Color=GOLD if featured else (BLUE if not info.is_empty() else Color("#637f90"))
		S.fade(card,1,1,317,96,Color(accent,.115),Color(accent,0),false)
		S.panel_at(card,0,20,3,58,accent,Color.TRANSPARENT,0)
		S.text_at(card,"%02d" % slot,6,16,58,65,34,accent,S.NUMBER,CENTER)
		S.panel_at(card,65,19,1,60,Color("#345162"),Color.TRANSPARENT,0)
		if slot==confirm_delete:
			S.text_at(card,"Delete slot %d?" % slot,82,11,214,36,23,S.RED)
			S.text_at(card,"Also deletes its backup.",82,47,218,36,17,TEXT,S.BODY)
			var remove=S.touch(card,"Delete permanently",delete_confirmed.bind(slot),302,22,204,54)
			remove.add_theme_stylebox_override("normal",S.box(Color("#702f37"),Color("#e27974")))
			S.touch(card,"Cancel",open_saves,518,22,116,54)
			continue
		if info.is_empty():
			S.text_at(card,"Empty slot",87,23,210,50,22,Color("#a3bac7"),S.BODY)
			var restore=S.touch(card,"Import",pick_backup.bind(slot),198 if League.active_slot else 326,22,107,54)
			restore.add_theme_color_override("font_color",MUTED)
			restore.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
			if League.active_slot: S.touch(card,"Save as",copy_to_slot.bind(slot),310,22,137,54,"copy")
			var add=S.touch(card,"New career",start_slot.bind(slot),459,22,174,54,"plus",slot==1 and not League.active_slot)
			if slot!=1 or League.active_slot:
				add.add_theme_color_override("font_color",BLUE)
				add.add_theme_color_override("icon_normal_color",BLUE)
			continue
		if info.get("damaged",false):
			S.text_at(card,"Unreadable save",85,9,404,37,22,S.RED)
			S.text_at(card,"No valid backup for this slot.",85,47,406,35,18,MUTED)
		else:
			Crest.place(card,str(info.tag),76,20,57)
			var badge="PLAYING" if playing else "LAST PLAYED"
			var detail="%s   /   %d   /   %s   /   W%02d" % [info.region,int(info.year),info.stage,int(info.week)]
			S.text_at(card,str(info.name),146,6,250,33,22,TEXT)
			S.text_at(card,detail,146,37,263,25,16,MUTED,S.BODY)
			var stamp="%d W  /  %d L" % [int(info.wins),int(info.losses)]
			if info.backup: stamp+="    ·    BACKUP"
			elif info.pending: stamp+="    ·    MATCH IN PROGRESS"
			elif featured: stamp+="    ·    "+badge
			else:
				var when:int=int(info.modified)+int(Time.get_time_zone_from_system().bias)*60
				stamp+="    ·    "+Time.get_datetime_string_from_unix_time(when,true).left(16)
			S.text_at(card,stamp,146,61,270,27,16,accent,S.NUMBER)
			S.touch(card,"Continue" if featured else "Load",play_slot.bind(slot),408,22,126,54,"",featured)
		var erase=S.touch(card,"Delete",request_delete.bind(slot),540,22,101,54)
		erase.add_theme_color_override("font_color",S.RED)
		erase.add_theme_stylebox_override("normal",S.box(Color.TRANSPARENT,Color.TRANSPARENT,3,5,4))

func club_selection():
	var filter=row(body)
	label_for(filter,"Region",19,GOLD)
	var options:Array=["All"]+League.REGIONS
	select_box(filter,options,options.find(region_filter),func(index):
		region_filter=str(options[index])
		show_page("Choose club"))
	expanding(filter)
	label_for(filter,"2026 squads    /    Ratings and contract values are game estimates.",17,MUTED)
	var grid=GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",10)
	body.add_child(grid)
	for i in range(League.seed_rows.size()):
		var t:Dictionary=League.seed_rows[i]
		if region_filter!="All" and t.region!=region_filter: continue
		var b=button_for(grid,"",new_game.bind(i))
		b.custom_minimum_size=Vector2(385,94)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var color=S.team_color(t.tag)
		S.fade(b,1,1,178,92,Color(color,.17),Color(color,0),false)
		Crest.place(b,t.tag,13,11,72)
		S.text_at(b,t.name,97,11,227,40,21,TEXT)
		S.text_at(b,t.region+"   /   "+t.tag,98,48,210,30,19,color,S.NUMBER)
		S.text_at(b,str(int(t.base)),322,8,56,47,34,GOLD,S.NUMBER,HORIZONTAL_ALIGNMENT_CENTER)
		S.text_at(b,"OVR",322,52,56,25,16,MUTED,S.NUMBER,HORIZONTAL_ALIGNMENT_CENTER)
	if League.seed_rows.is_empty(): label_for(body,"Roster data could not be loaded.",23,S.RED)

func new_game(index:int):
	if League.fresh(index,target_slot):
		enter_club("Welcome to "+str(League.team().name)+".")
	else:
		open_saves("Could not start this career. Check free space and choose an empty slot.",true)

func overview():
	var t:Dictionary=League.team()
	var opp:int=League.next_opponent()
	var top=S.panel_at(self,26,151,798,233,Color("#081c2c"),Color("#73664d"))
	# Distant sky, tinted ends and centred team marks.
	var vista=AtlasTexture.new()
	vista.atlas=S.CITADEL
	vista.region=Rect2(583,304,1085,317)
	S.picture(top,vista,1,1,796,231)
	S.panel_at(top,1,1,796,231,Color("#071423b6"),Color.TRANSPARENT,0)
	S.fade(top,0,0,798,233,Color("#05142419"),Color("#05121ffa"))
	S.text_at(top,"NEXT MATCH    /    "+str(League.data.stage).to_upper(),24,9,364,27,17,GOLD,S.NUMBER)
	if League.data.stage=="Offseason" or opp<0:
		S.text_at(top,"Season complete" if League.data.stage=="Offseason" else "No fixture this week",24,54,738,69,34,TEXT,S.title())
		if League.data.stage=="Offseason":
			S.touch(top,"Start next season",func():
				League.new_season()
				last_message="New season and academy intake."
				show_page("Overview"),24,158,246,54,"calendar-days",true)
		else:
			S.touch(top,"Advance week",func():
				League.settle_week()
				last_message="Week completed."
				show_page("Overview"),24,158,246,54,"chevron-right",true)
	else:
		var rival:Dictionary=League.data.teams[opp]
		S.text_at(top,League.PLANS[League.active_plan()],443,9,328,27,18,BLUE,S.BOLD,HORIZONTAL_ALIGNMENT_RIGHT)
		Crest.place(top,t.tag,26,48,92)
		Crest.place(top,rival.tag,679,48,92)
		S.text_at(top,t.name,134,48,226,49,26,TEXT,S.BOLD)
		S.text_at(top,rival.name,435,48,229,49,26,TEXT,S.BOLD,HORIZONTAL_ALIGNMENT_RIGHT)
		S.text_at(top,"%dW   %dL    •    %s" % [int(t.wins),int(t.losses),t.region],135,97,223,32,20,S.team_color(t.tag),S.NUMBER)
		S.text_at(top,"%s    •    %dW   %dL" % [rival.region,int(rival.wins),int(rival.losses)],424,97,240,32,20,S.team_color(rival.tag),S.NUMBER,HORIZONTAL_ALIGNMENT_RIGHT)
		S.text_at(top,"VS",350,52,98,68,33,GOLD,S.title(),HORIZONTAL_ALIGNMENT_CENTER)
		S.touch(top,"Resume match" if not League.data.pending.is_empty() else "Watch 3D match",watch,24,157,301,55,"play",true)
		S.touch(top,"Instant result",instant,337,157,232,55,"zap")
		S.touch(top,"Draft",show_page.bind("Draft"),581,157,193,55,"layers")
	var season=S.panel_at(self,838,151,416,233)
	S.fade(season,1,1,414,109,Color("#17445488"),Color("#17445400"))
	S.picture(season,S.icon("trophy"),21,20,24,24,GOLD)
	S.text_at(season,"SEASON RECORD",58,12,240,38,20,GOLD,S.NUMBER)
	var rank=League.standings(str(t.region)).find(int(League.data.club))+1
	for i in range(3):
		var x:int=14+131*i
		if i>0: S.panel_at(season,x-3,72,1,82,S.LINE,Color.TRANSPARENT,0)
		var value=["#%d"%rank,str(int(t.wins)),str(int(t.losses))][i]
		S.text_at(season,value,x,51,121,74,55,[GOLD,BLUE,TEXT][i],S.NUMBER,HORIZONTAL_ALIGNMENT_CENTER)
		S.text_at(season,["RANK","WINS","LOSSES"][i],x,124,121,28,17,MUTED,S.NUMBER,HORIZONTAL_ALIGNMENT_CENTER)
	var played:int=int(t.wins)+int(t.losses)
	var pct:float=float(t.wins)/maxi(played,1)
	S.panel_at(season,25,168,366,5,S.LINE,Color.TRANSPARENT,2)
	if pct>0: S.panel_at(season,25,168,366*pct,5,BLUE,Color.TRANSPARENT,2)
	var detail="Win rate   %.1f%%" % (pct*100.0)
	if not League.data.champions.is_empty():
		var champ:Dictionary=League.data.champions.back()
		detail+="     /     Champions   "+str(League.data.teams[int(champ.team)].tag)
	S.text_at(season,detail,25,182,368,34,18,MUTED,S.BODY)
	S.text_at(self,"Starting five",27,392,482,46,26,GOLD,S.title())
	S.text_at(self,"TAP A PLAYER FOR PROFILE",815,395,437,39,16,MUTED,S.NUMBER,HORIZONTAL_ALIGNMENT_RIGHT)
	for role in range(5):
		var player_id:int=int(t.roster[role])
		var p:Dictionary=League.player(player_id)
		var b=S.touch(self,"",profile.bind(player_id),26+248*role,444,236,190)
		var role_tone:Color=S.ROLES[role]
		S.role_art(b,role,1,1,234,126)
		S.fade(b,1,1,234,126,Color("#040e1800"),Color("#040e18c4"))
		S.panel_at(b,1,1,62,29,Color("#04121ded"),Color.TRANSPARENT,0)
		S.text_at(b,League.ROLES[role],3,1,57,28,18,role_tone,S.NUMBER,HORIZONTAL_ALIGNMENT_CENTER)
		S.panel_at(b,1,125,234,2,role_tone,Color.TRANSPARENT,0)
		S.text_at(b,p.name,12,83,195,40,27,TEXT)
		S.text_at(b,p.champion,12,134,116,24,18,TEXT)
		S.text_at(b,League.Champions.style(role,p.champion),12,157,120,23,16,role_tone,S.BODY)
		S.text_at(b,"%d OVR" % League.overall(p),137,130,85,29,21,GOLD,S.NUMBER,HORIZONTAL_ALIGNMENT_RIGHT)
		S.text_at(b,"%d POT" % int(p.potential),137,155,85,25,17,MUTED,S.NUMBER,HORIZONTAL_ALIGNMENT_RIGHT)
	var report=button_for(self,"",training_report)
	report.position=Vector2(26,650)
	report.size=Vector2(1228,54)
	S.picture(report,S.icon("chart-no-axes-combined"),16,15,24,24,BLUE)
	S.text_at(report,"TRAINING REPORT",52,7,164,40,18,BLUE,S.NUMBER)
	var training_notes:Array=League.data.last_training
	var line="No new improvements this week." if training_notes.is_empty() else "     •     ".join(training_notes)
	S.text_at(report,line,222,6,950,42,18,TEXT,S.BODY)
	S.picture(report,S.icon("chevron-right"),1188,14,24,24,MUTED)

func training_report():
	show_page("Training")

func select_draft_role(role:int):
	draft_role=role
	draft_style=0
	show_page("Draft")

func draft_pick(id:int,pick:String):
	if League.choose_champion(id,pick):
		last_message="%s    /    %s    ·    %s" % [League.player(id).name,pick,League.Champions.style(draft_role,pick)]
	else:
		last_message="This pick is unavailable."
	show_page("Draft")

func draft():
	var lock:bool=not League.data.pending.is_empty()
	var ids:Array=League.team().roster
	S.text_at(self,"Champion draft",27,146,416,51,29,GOLD,S.title())
	for role in range(5):
		var player:Dictionary=League.player(int(ids[role]))
		var b=S.touch(self,"",select_draft_role.bind(role),26,209+101*role,375,91)
		if role==draft_role: b.add_theme_stylebox_override("normal",S.box(Color("#1a3b4e"),GOLD,4))
		S.role_art(b,role,2,2,87,87)
		S.text_at(b,League.ROLES[role]+"   /   "+str(player.name),105,8,246,30,18,S.ROLES[role])
		S.text_at(b,str(player.champion),104,36,236,39,26,TEXT)
		if role==draft_role: S.picture(b,S.icon("chevron-right"),336,33,23,23,GOLD)
	var id:int=int(ids[draft_role])
	var p:Dictionary=League.player(id)
	var style:int=League.Champions.style_id(draft_role,p.champion)
	S.panel_at(self,420,153,834,94)
	S.text_at(self,p.champion+"   /   "+League.Champions.STYLES[style],440,162,528,36,23,BLUE)
	S.text_at(self,"Finish the current match to change picks." if lock else League.Champions.HINTS[style],440,197,557,35,18,MUTED,S.BODY)
	var filters:Array=["All playstyles"]+League.Champions.STYLES
	var filter=select_box(self,filters,draft_style,func(i):
		draft_style=i
		show_page("Draft"))
	filter.position=Vector2(1012,175)
	filter.size=Vector2(221,49)
	make_body(420,261,834,444)
	var grid=GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	body.add_child(grid)
	for pick in League.Champions.pools[draft_role]:
		var archetype=League.Champions.style_id(draft_role,pick)
		if draft_style and draft_style-1!=archetype: continue
		var taken:bool=League.champion_taken(draft_role,pick)
		var selected:bool=pick==p.champion
		var item=button_for(grid,"",draft_pick.bind(id,pick))
		item.custom_minimum_size=Vector2(263,78)
		item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		item.disabled=lock or taken
		if selected: item.add_theme_stylebox_override("normal",S.box(Color("#154149"),BLUE))
		var color:Color=[GOLD,Color("#fa9a7f"),Color("#cbaaf3"),S.RED,Color("#9db2ff"),Color("#80d0ff"),BLUE,Color("#7ee1b3")][archetype]
		var glyph=["shield","zap","focus","compass","layers","arrow-up-right","crown","sparkles"][archetype]
		S.picture(item,S.icon(glyph),15,26,26,26,color)
		S.text_at(item,pick,54,8,200,31,20,MUTED if taken else TEXT)
		S.text_at(item,"Already picked" if taken else League.Champions.STYLES[archetype],54,39,162,27,17,MUTED if taken else color,S.BODY)
		if selected: S.picture(item,S.icon("check"),219,41,23,23,BLUE)
	if not grid.get_child_count(): label_for(body,"No picks in this role match the filter.",20,MUTED)

func watch():
	if League.prepare_match(): get_tree().change_scene_to_file("res://Match.tscn")

func instant():
	if not League.prepare_match(): return
	var pending:Dictionary=League.pending_match
	var result:Dictionary=pending.result
	var other:String=str(League.data.teams[int(pending.opponent)].tag)
	last_message="%s %s  %d–%d  vs %s  ·  %d min" % ["VICTORY" if int(result.winner)==0 else "DEFEAT",League.team().tag,int(result.kills[0]),int(result.kills[1]),other,int(result.duration)]
	League.finish_pending()
	show_page("History")

func table_row(h:int,edge:Color=S.LINE)->Panel:
	var panel=Panel.new()
	panel.custom_minimum_size=Vector2(1190,h)
	panel.add_theme_stylebox_override("panel",S.box(PANEL,edge,4,0,0))
	body.add_child(panel)
	return panel

func player_row(id:int,mode:String):
	var p:Dictionary=League.player(id)
	var role=int(p.role)
	var color:Color=S.ROLES[role]
	var lock=not League.data.pending.is_empty()
	var line=table_row(78)
	S.fade(line,1,1,316,76,Color(color,.12),Color(color,0),false)
	var open=S.touch(line,"",profile.bind(id),1,1,316,76)
	open.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	S.role_art(open,role,0,0,70,76)
	S.text_at(open,p.name,87,5,205,36,22,TEXT)
	S.text_at(open,League.ROLES[role]+"   /   "+p.champion,87,41,207,27,17,color,S.BODY)
	S.picture(open,S.icon("chevron-right"),287,28,21,21,MUTED)
	for n in range(2):
		var x=328+78*n
		var amount=League.overall(p) if n==0 else int(p.potential)
		S.text_at(line,str(amount),x,6,66,38,28,GOLD if n==0 else BLUE,S.NUMBER,HORIZONTAL_ALIGNMENT_CENTER)
		S.text_at(line,"OVR" if n==0 else "POT",x,41,66,26,15,MUTED,S.NUMBER,HORIZONTAL_ALIGNMENT_CENTER)
	S.panel_at(line,496,14,1,50,S.LINE,Color.TRANSPARENT,0)
	if mode=="Training":
		S.text_at(line,p.trainer,521,8,232,31,18,TEXT)
		S.text_at(line,"Age %d" % int(p.age),521,38,234,28,17,MUTED,S.BODY)
		var skills:Array=League.COMMON+League.SPECIAL[role]
		var select=select_box(line,skills,skills.find(p.training),func(i):
			p.training=skills[i]
			League.save_game()
			show_page("Training"))
		select.position=Vector2(772,14)
		select.size=Vector2(285,50)
		select.disabled=lock
		S.text_at(line,"%d" % int(p.ratings[p.training]),1092,9,92,55,31,color,S.NUMBER,HORIZONTAL_ALIGNMENT_CENTER)
		return
	S.text_at(line,"$%s / yr" % format_number(int(p.salary)),519,8,238,30,19,TEXT)
	var years="%d yr%s left" % [int(p.years),"" if int(p.years)==1 else "s"]
	var terms="2-year deal" if mode=="Market" else years
	S.text_at(line,"Age %d    /    %s" % [int(p.age),terms],519,39,227,26,17,MUTED,S.BODY)
	if mode=="Market":
		S.text_at(line,p.trainer,754,14,194,50,18,color)
		S.touch(line,"Sign   $%s" % format_number(int(p.salary)*2/10),action.bind("sign",id),957,13,228,52,"plus").disabled=lock
	else:
		if mode=="Bench":
			S.touch(line,"Start",action.bind("promote",id),764,13,112,52,"arrow-up-right").disabled=lock
			S.touch(line,"Release",action.bind("release",id),887,13,138,52).disabled=lock
		else:
			S.text_at(line,p.trainer,764,13,230,51,18,color)
		S.touch(line,"Extend",action.bind("renew",id),1039,13,147,52,"calendar-days").disabled=lock

func squad():
	var h=row(body)
	label_for(h,"Starting lineup",28,GOLD).add_theme_font_override("font",S.title())
	expanding(h)
	label_for(h,"%d / 5 reserves" % League.team().bench.size(),18,MUTED)
	S.action(button_for(h,"Edit draft",show_page.bind("Draft"),164),"layers")
	for raw in League.team().roster: player_row(int(raw),"Starter")
	if not League.team().bench.is_empty():
		label_for(body,"Reserves",22,GOLD)
		for raw in League.team().bench: player_row(int(raw),"Bench")

func action(kind:String,id:int):
	if not League.data.pending.is_empty():
		last_message="Finish the current match first."
		show_page(page)
		return
	match kind:
		"sign": last_message=League.sign(id)
		"promote": last_message=League.promote(id)
		"release": last_message=League.release(id)
		"renew": last_message=League.renew(id)
	show_page(page)

func modal()->Panel:
	var shade=ColorRect.new()
	shade.color=Color("#010710da")
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	S.pos(self,shade,0,0,1280,720)
	var sheet=S.panel_at(shade,72,57,1136,606,Color("#091a29"),Color("#907646"),5)
	sheet.mouse_filter=Control.MOUSE_FILTER_STOP
	S.touch(sheet,"Close",shade.queue_free,975,20,136,47,"x")
	return sheet

func profile(id:int):
	var p:Dictionary=League.player(id)
	var role=int(p.role)
	var color:Color=S.ROLES[role]
	var sheet=modal()
	S.role_art(sheet,role,2,2,274,602)
	S.fade(sheet,2,203,274,401,Color("#030a1700"),Color("#030a17fc"))
	S.text_at(sheet,League.ROLES[role]+"   /   AGE %d" % int(p.age),20,396,239,34,21,color,S.NUMBER)
	S.text_at(sheet,p.name,20,433,241,51,32,TEXT)
	S.text_at(sheet,"%d OVR     /     %d POT" % [League.overall(p),int(p.potential)],20,489,242,43,26,GOLD,S.NUMBER)
	S.text_at(sheet,p.trainer,20,543,242,37,19,TEXT)
	S.text_at(sheet,"Player profile",306,13,485,53,28,GOLD,S.title())
	var terms="2-year deal" if int(p.team)<0 else "%d year%s left" % [int(p.years),"" if int(p.years)==1 else "s"]
	S.text_at(sheet,"$%s per year    /    %s" % [format_number(int(p.salary)),terms],307,66,756,33,19,MUTED,S.BODY)
	var stat:Dictionary=p.stats
	S.panel_at(sheet,307,115,801,61,S.CARD)
	for i in range(2):
		var keys:Array=League.COMMON if not i else League.SPECIAL[role]
		var x:int=306+i*411
		S.text_at(sheet,"CORE ATTRIBUTES" if not i else "ROLE ATTRIBUTES",x,189,380,36,20,color if i else GOLD,S.NUMBER)
		for j in range(keys.size()):
			var k:String=keys[j]
			var score=int(p.ratings[k])
			var y:int=234+j*33
			S.text_at(sheet,k,x,y,191,28,17,TEXT,S.BODY)
			S.panel_at(sheet,x+194,y+11,137,6,S.LINE,Color.TRANSPARENT,2)
			S.panel_at(sheet,x+194,y+11,137*score/100.0,6,color if i else GOLD,Color.TRANSPARENT,2)
			S.text_at(sheet,str(score),x+342,y-2,40,31,20,TEXT,S.NUMBER,HORIZONTAL_ALIGNMENT_RIGHT)
	S.text_at(sheet,"%d games    /    %d kills    /    %d deaths    /    %d assists    /    %d CS    /    %d wards" % [int(stat.games),int(stat.kills),int(stat.deaths),int(stat.assists),int(stat.cs),int(stat.wards)],318,124,778,42,19,TEXT,S.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
	if int(p.team)==int(League.data.club) and League.data.pending.is_empty():
		S.text_at(sheet,"TRAINING",307,505,229,28,16,MUTED,S.NUMBER)
		S.text_at(sheet,"PREFERRED CHAMPION",714,505,357,28,16,MUTED,S.NUMBER)
		var skills:Array=League.COMMON+League.SPECIAL[role]
		var train=select_box(sheet,skills,skills.find(p.training),func(i):
			p.training=skills[i]
			League.save_game())
		train.position=Vector2(307,535)
		train.size=Vector2(379,50)
		if int(League.team().roster[role])==id:
			S.touch(sheet,p.champion+"    /    Edit draft",select_draft_role.bind(role),714,535,383,50,"layers")
		else:
			var champs:Array=League.Champions.pools[role].filter(func(pick): return not League.champion_taken(role,pick) or p.champion==pick)
			var select=select_box(sheet,champs,champs.find(p.champion),func(i):
				League.choose_champion(id,champs[i]))
			select.position=Vector2(714,535)
			select.size=Vector2(383,50)
	else:
		S.text_at(sheet,"Preferred pick    /    "+str(p.champion)+"    /    "+League.Champions.style(role,p.champion),307,519,795,49,21,color)

func market(academy:bool):
	var filters=row(body)
	label_for(filters,"Academy intake" if academy else "Free agents",27,GOLD).add_theme_font_override("font",S.title())
	expanding(filters)
	var options:Array=["All roles"]+League.ROLES
	select_box(filters,options,market_role+1,func(index):
		market_role=index-1
		show_page(page))
	if academy:
		var b=button_for(filters,"Reroll intake",func():
			last_message=League.reroll_youth()
			show_page(page))
		S.action(b,"refresh-cw")
		b.disabled=bool(League.data.rerolled) or not League.data.pending.is_empty() or League.data.youth.size()<8
	var ids:Array=League.data.youth if academy else League.data.market
	var sorted:Array=ids.duplicate()
	sorted.sort_custom(func(a,b): return League.overall(League.player(int(a)))>League.overall(League.player(int(b))))
	var displayed=0
	for raw in sorted:
		var id:int=int(raw)
		if market_role>=0 and int(League.player(id).role)!=market_role: continue
		player_row(id,"Market")
		displayed+=1
	if not displayed: label_for(body,"No players available in this role.",20,MUTED)

func training():
	var h=row(body)
	label_for(h,"Development",28,GOLD).add_theme_font_override("font",S.title())
	expanding(h)
	label_for(h,"Training target    /    Current rating",18,MUTED)
	if not League.data.last_training.is_empty():
		var changes=block(body)
		for line in League.data.last_training: label_for(changes,line,18,BLUE)
	for raw in League.team().roster+League.team().bench:
		player_row(int(raw),"Training")

func tactics():
	var descriptions=["Adapt to each lane without trading away the late game.","Pressure lanes and invade before minute 15.","Trade early pressure for stronger late fights.","Secure vision and fight around dragons and Baron.","Send a strong duelist to pressure the side lanes.","Keep the carry safe and group for teamfights.","Give the mid laner priority to roam."]
	var icons=["compass","zap","chart-no-axes-combined","focus","route","shield","layers"]
	var locked=not League.data.pending.is_empty()
	var left=S.panel_at(self,26,151,783,552)
	S.text_at(left,"Match strategy",22,7,533,54,28,GOLD,S.title())
	for i in range(League.PLANS.size()):
		var on:bool=int(League.data.plan)==i
		var b=S.touch(left,"",func():
			if League.data.pending.is_empty():
				League.data.plan=i
				League.save_game()
				show_page("Tactics"),16,66+i*68,751,62)
		if on: b.add_theme_stylebox_override("normal",S.box(Color("#163c47"),BLUE))
		b.disabled=locked
		S.picture(b,S.icon(icons[i]),19,17,28,28,BLUE if on else GOLD)
		S.text_at(b,League.PLANS[i],65,3,565,28,20,BLUE if on else TEXT)
		S.text_at(b,descriptions[i],65,30,627,26,17,MUTED,S.BODY)
		if on: S.picture(b,S.icon("check"),702,17,26,26,BLUE)
	var right=S.panel_at(self,824,151,430,552)
	var bg=AtlasTexture.new()
	bg.atlas=S.CITADEL
	bg.region=Rect2(0,0,842,720)
	S.picture(right,bg,1,1,428,300)
	S.fade(right,1,49,428,255,Color("#08192a00"),Color("#0c1c2bff"))
	var opp:=League.next_opponent()
	if opp>=0:
		var team:Dictionary=League.data.teams[opp]
		Crest.place(right,team.tag,22,248,81)
		S.text_at(right,"OPPONENT PLAN",117,254,286,30,17,BLUE,S.NUMBER)
		S.text_at(right,team.name,117,283,288,40,23,TEXT)
		var choices:Array=["Use default"]+League.PLANS
		var choice=select_box(right,choices,int(League.data.opponent_plans.get(str(opp),-1))+1,func(i):
			if i==0: League.data.opponent_plans.erase(str(opp))
			else: League.data.opponent_plans[str(opp)]=i-1
			League.save_game()
			show_page("Tactics"))
		choice.position=Vector2(23,348)
		choice.size=Vector2(384,54)
		choice.disabled=locked
		S.text_at(right,"ACTIVE PLAN",24,415,356,28,17,MUTED,S.NUMBER)
		S.text_at(right,League.PLANS[League.active_plan()],24,442,382,36,23,GOLD)
	else: S.text_at(right,"No fixture this week",24,341,384,52,25,TEXT)
	S.touch(right,"Champion draft",show_page.bind("Draft"),23,486,384,49,"layers")

func standings():
	var h=row(body)
	label_for(h,"Regional standings",28,GOLD).add_theme_font_override("font",S.title())
	expanding(h)
	var options:Array=["All"]+League.REGIONS
	select_box(h,options,options.find(region_filter),func(i):
		region_filter=str(options[i])
		show_page("Standings"))
	if League.data.stage=="World playoffs":
		label_for(body,"WORLD PLAYOFFS",20,GOLD)
		for pair in League.data.playoff:
			label_for(body,"%s  vs  %s" % [League.data.teams[int(pair[0])].name,League.data.teams[int(pair[1])].name],19)
	var head=table_row(40)
	var columns=[23,156,498,671,790,942]
	for n in range(6):
		S.text_at(head,["RANK","CLUB","LEAGUE","WINS","LOSSES","WIN RATE"][n],columns[n],2,128,35,17,GOLD,S.NUMBER)
	var order=League.standings(region_filter)
	for i in range(order.size()):
		var id:int=int(order[i])
		var t:Dictionary=League.data.teams[id]
		var current:bool=id==int(League.data.club)
		var line=table_row(59,GOLD if current else S.LINE)
		var pct=float(t.wins)/maxi(1,int(t.wins)+int(t.losses))
		var values:Array=[str(i+1),t.name,t.region,str(int(t.wins)),str(int(t.losses)),"%.1f%%" % (100*pct)]
		Crest.place(line,t.tag,88,4,50)
		for j in range(values.size()):
			S.text_at(line,values[j],columns[j],7,328 if j==1 else 98,44,21 if j!=2 else 18,GOLD if current else (S.team_color(t.tag) if j==2 else TEXT),S.BOLD if j==1 else S.NUMBER)
		S.panel_at(line,1025,26,149,7,S.LINE,Color.TRANSPARENT,2)
		if pct>0: S.panel_at(line,1025,26,149*pct,7,BLUE if not current else GOLD,Color.TRANSPARENT,2)
	label_for(body,"The top two from each region and the four best third-place teams qualify for the world playoffs.",17,MUTED)

func history():
	label_for(body,"Match history",28,GOLD).add_theme_font_override("font",S.title())
	var shown:int=0
	for r in League.data.history:
		if int(r.a)!=int(League.data.club) and int(r.b)!=int(League.data.club): continue
		var a:Dictionary=League.data.teams[int(r.a)]
		var b:Dictionary=League.data.teams[int(r.b)]
		var win:bool=int(r.winner)==int(League.data.club)
		var line=table_row(82)
		var tint=BLUE if win else S.RED
		S.fade(line,1,1,240,80,Color(tint,.16),Color(tint,0),false)
		S.text_at(line,"VICTORY" if win else "DEFEAT",19,6,137,40,24,tint,S.NUMBER)
		S.text_at(line,"%d MIN" % int(r.duration),20,43,117,27,17,MUTED,S.NUMBER)
		S.text_at(line,"%d  /  %s" % [int(r.year),r.stage],161,12,271,31,18,TEXT)
		S.text_at(line,"WEEK %02d" % (int(r.week)+1),161,44,257,25,17,MUTED,S.NUMBER)
		Crest.place(line,a.tag,427,9,65)
		Crest.place(line,b.tag,867,9,65)
		S.text_at(line,a.tag,500,18,104,46,26,S.team_color(a.tag),S.NUMBER,HORIZONTAL_ALIGNMENT_CENTER)
		S.text_at(line,"%d   –   %d" % [int(r.kills[0]),int(r.kills[1])],606,10,145,62,34,TEXT,S.NUMBER,HORIZONTAL_ALIGNMENT_CENTER)
		S.text_at(line,b.tag,756,18,104,46,26,S.team_color(b.tag),S.NUMBER,HORIZONTAL_ALIGNMENT_CENTER)
		S.touch(line,"Box score",box_score.bind(r),1005,15,175,52,"chart-column")
		shown+=1
		if shown>=40: break
	if shown==0:
		var empty=table_row(270)
		S.picture(empty,S.icon("history"),570,46,62,62,GOLD)
		S.text_at(empty,"No matches played yet",18,125,1164,43,24,TEXT,S.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
		S.text_at(empty,"Your results and individual player stats will appear here.",18,171,1164,36,19,MUTED,S.BODY,HORIZONTAL_ALIGNMENT_CENTER)

func box_score(r:Dictionary):
	var sheet=modal()
	S.text_at(sheet,"Match report",26,12,546,60,30,GOLD,S.title())
	S.text_at(sheet,"%d   /   Week %d   /   %d min" % [int(r.year),int(r.week)+1,int(r.duration)],556,17,390,48,20,MUTED,S.BOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	for side in range(2):
		var x:int=25+side*552
		var team_id:int=int(r.a) if side==0 else int(r.b)
		var t:Dictionary=League.data.teams[team_id]
		var tone=BLUE if side==0 else S.RED
		Crest.place(sheet,t.tag,x,89,61)
		S.text_at(sheet,t.name,x+76,86,301,37,23,TEXT)
		S.text_at(sheet,"VICTORY" if int(r.winner)==team_id else "DEFEAT",x+76,121,217,27,17,tone,S.NUMBER)
		S.text_at(sheet,"%d KILLS" % int(r.kills[side]),x+374,91,137,47,24,GOLD,S.NUMBER,HORIZONTAL_ALIGNMENT_RIGHT)
		for role in range(5):
			var p:Dictionary=r.players[side][role]
			var y:int=166+role*83
			S.panel_at(sheet,x,y,530,74,S.CARD)
			S.role_art(sheet,role,x+1,y+1,60,72)
			S.text_at(sheet,p.name,x+74,y+7,168,31,20,TEXT)
			S.text_at(sheet,p.champion,x+74,y+37,180,29,17,S.ROLES[role])
			S.text_at(sheet,"%d / %d / %d    ·    %d CS" % [int(p.kills),int(p.deaths),int(p.assists),int(p.cs)],x+236,y+6,274,31,19,TEXT,S.BOLD,HORIZONTAL_ALIGNMENT_RIGHT)
			S.text_at(sheet,"%d wards    ·    $%s" % [int(p.wards),format_number(int(p.gold))],x+236,y+36,274,29,17,MUTED,S.BODY,HORIZONTAL_ALIGNMENT_RIGHT)
