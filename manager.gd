extends Control
# The moving parts are ornamental. Every management action has a fixed tap target.
const S=preload("res://ui/skin.gd")
const A=preload("res://atlas/ink.gd")
const GOLD=A.GOLD
const BLUE=A.BLUE
const TEXT=A.TEXT
const MUTED=A.MUTED
const INK=A.INK
const LIGHT=A.LIGHT
const RED=A.RED
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
const TABS={"Overview":"house","Squad":"users-round","Free agents":"user-search","Academy":"graduation-cap","Training":"chart-no-axes-combined","Tactics":"route","Staff":"sparkles","Standings":"trophy","History":"history"}
var body:VBoxContainer
var page:String="Overview"
var target_slot:int=0
var confirm_delete:int=0
var slot_message:String=""
var slot_error:bool=false
var market_role:int=-1
var region_filter:String="All"
var last_message:String=""
var scroll_y:int=0
var picks:Array=[]
const Staff=preload("res://staff.gd")
const DraftView=preload("res://atlas/draft_view.gd")
var staff_index:=0
var broadcast=preload("res://broadcast/session.gd").new()

func _ready():
	theme=A.make_theme()
	show_page("Saves" if League.data.is_empty() else "Overview")

func make_body(x:float,y:float,w:float,h:float,spacing:int=7):
	var scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone=9
	S.pos(self,scroll,x,y,w,h)
	body=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",spacing)
	scroll.add_child(body)
	if scroll_y>0: scroll.set_deferred("scroll_vertical",scroll_y)
	scroll_y=0

func remember_scroll():
	if is_instance_valid(body) and body.is_inside_tree() and body.get_parent() is ScrollContainer:
		scroll_y=body.get_parent().scroll_vertical

func sheet_row(h:float)->Control:
	var line=Control.new()
	line.custom_minimum_size.y=h
	line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.mouse_filter=Control.MOUSE_FILTER_PASS
	body.add_child(line)
	return line

func show_page(next:String):
	if next!=page: scroll_y=0
	page=next
	if League.data.is_empty() and page!="Choose club": page="Saves"
	for c in get_children():
		remove_child(c)
		c.queue_free()
	body=null
	A.sky(self,page)
	if page=="Saves":
		save_slots()
		return
	if page=="Choose club":
		club_selection()
		return
	if page=="Draft":
		var live=DraftView.new()
		live.club=self
		S.pos(self,live,0,0,1280,720)
		return
	# Only show actual locks. An automatic projection would spoil the live draft.
	picks=[]
	if not League.data.pending.is_empty(): picks=League.preview_draft()
	elif League.busy(): picks=League.draft_board().picks[0]
	navigation()
	match page:
		"Overview": overview()
		"Squad": squad()
		"Free agents": market(false)
		"Academy": market(true)
		"Training": training()
		"Tactics": tactics()
		"Staff": staff_page()
		"Standings": standings()
		"History": history()
	notice()

func notice():
	var message:=last_message
	last_message=""
	var warning:=false
	if League.save_failed:
		message="Autosave failed. Open Saves to retry or save to an empty slot."
		warning=true
	elif League.recovered_backup:
		message="Recovered slot %d from backup. Save again to repair the main file." % League.active_slot
		warning=true
	if message.is_empty(): return
	# Cover the informational strip briefly, leaving the navigation usable.
	var banner=A.mark(self,"flag",226,12,1023,49,Color("#32181f") if warning else Color("#182020"))
	A.words(banner,message,20,1,983,46,19,RED if warning else BLUE,S.BOLD,CENTER)
	if not warning:
		var reveal=banner.create_tween()
		reveal.tween_interval(2.1)
		reveal.tween_property(banner,"modulate:a",0.0,.38)
		reveal.tween_callback(banner.queue_free)

func navigation():
	A.strip(self,0,0,195,720,Color("#0a0a0d8a"))
	var home=A.blank(self,show_page.bind("Overview"),12,9,175,70)
	A.mark(home,"compass",0,6,56,56)
	A.words(home,"LEAGUE",60,6,117,37,23,LIGHT,S.title(1))
	A.words(home,"MANAGER",62,39,115,21,14,MUTED,S.title(2))
	var current:=TABS.keys().find(page)
	A.mark(self,"route",0,0,205,720,GOLD,current)
	for i in range(TABS.size()):
		var tab:String=TABS.keys()[i]
		var at:Vector2=A.Mark.STOPS[i]
		var b=A.blank(self,show_page.bind(tab),9,at.y-28,186,56,tab)
		var hue=LIGHT if current==i else Color("#bcb8b2")
		S.picture(b,S.icon(TABS[tab]),at.x-19,18,20,20,LIGHT if i==current else A.Mark.RAYS[i])
		var label=A.words(b,tab,at.x+20,2,173-at.x,52,21 if i==current else 20,hue,S.BOLD if i==current else S.BODY)
		label.add_theme_color_override("font_shadow_color",Color(A.Mark.RAYS[i],.21 if i==current else .085))
		label.add_theme_constant_override("shadow_outline_size",4 if i==current else 2)
		label.add_theme_constant_override("shadow_offset_x",0)
		label.add_theme_constant_override("shadow_offset_y",0)
	A.button(self,"Saves  ·  %d"%League.active_slot,open_saves,17,650,163,51,"save")
	var club:=League.team()
	A.crest(self,club.tag,224,6,57)
	A.words(self,club.name,292,5,329,37,24,TEXT)
	A.cap(self,"%s    /    %s"%[club.region,League.data.stage],293,39,320,22,GOLD)
	var week:=int(League.data.week)+1
	A.mark(self,"rule",627,30,51,5,GOLD)
	A.cap(self,"Season %d"%int(League.data.year),686,11,123,42,BLUE,CENTER,21)
	A.mark(self,"moon",821,12,39,39,GOLD,((week-1)%5))
	A.cap(self,"Week %02d"%week,873,10,106,43,TEXT,HORIZONTAL_ALIGNMENT_LEFT,21)
	A.mark(self,"rule",973,30,60,5,GOLD)
	S.picture(self,S.icon("coins"),1069,22,22,22,GOLD)
	A.words(self,"$"+format_number(int(League.data.cash)),1098,8,152,47,24,LIGHT,S.NUMBER,RIGHT)
	A.mark(self,"rule",224,65,1024,5)

func heading(title:String,note:String=""):
	A.words(self,title,226,76,613,59,32,LIGHT,S.title(2))
	if note!="": A.words(self,note,763,82,477,47,18,MUTED,S.BODY,RIGHT)

func label_bar(message:String):
	var header=sheet_row(31)
	A.cap(header,message,3,0,670,30,GOLD,HORIZONTAL_ALIGNMENT_LEFT,19)
	A.mark(header,"rule",673,13,340,5,GOLD)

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
	dialog.add_filter("*.json","League Manager career")
	add_child(dialog)
	dialog.current_dir=OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if export_mode:
		dialog.current_file="League-Manager-%s-%d-W%02d-%d.json" % [League.team().tag,int(League.data.year),int(League.data.week)+1,int(Time.get_unix_time_from_system())]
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
			open_saves("Import failed. Choose a readable League Manager save.",true))
	dialog.popup_centered_ratio(.8)

func save_slots():
	A.mark(self,"rule",49,45,144,5)
	A.mark(self,"rule",401,45,144,5)
	A.cap(self,"116 champions   /   S3",192,25,209,42,GOLD,CENTER,18)
	A.words(self,"League Manager",6,57,592,76,49,LIGHT,S.title(2),CENTER)
	A.mark(self,"compass",259,495,76,76)
	A.mark(self,"rule",72,532,167,4)
	A.mark(self,"rule",355,532,167,4)
	A.cap(self,"60 CLUBS       /       6 REGIONS       /       2026",56,576,481,34,TEXT,CENTER,20)
	A.mark(self,"corners",602,28,652,664,GOLD)
	A.words(self,"Save slots",624,38,243,57,31,LIGHT,S.title())
	if League.active_slot:
		A.button(self,"Export",pick_backup,830,43,99,48)
		A.button(self,"Save now",save_now,938,43,126,48,"save")
		A.button(self,"Back to club",show_page.bind("Overview"),1072,43,159,48,"arrow-left")
	else:
		A.cap(self,"05     /     Careers",1001,45,226,39,BLUE,RIGHT,19)
	var note="Choose a career or start a new one. Progress saves automatically."
	var ink=MUTED
	if League.active_slot: note="Slot %d autosaves. Save as creates a copy and switches to it."%League.active_slot
	if not slot_message.is_empty():
		note=slot_message
		ink=RED if slot_error else BLUE
	if League.save_failed:
		note="Unsaved changes. Retry saving or use Save as in an empty slot."
		ink=RED
	A.words(self,note,624,94,608,32,18,ink,S.BODY)
	A.mark(self,"rule",625,129,602,5)
	A.strip(self,649,171,1,466,Color(GOLD,.47))
	make_body(615,142,628,539,3)
	var recent:int=League.Careers.last_played()
	for slot in range(1,League.Careers.SLOT_COUNT+1):
		var info:Dictionary=League.slot_preview(slot)
		var playing:bool=slot==League.active_slot
		var featured:bool=playing or (not League.active_slot and slot==recent and not info.is_empty())
		var card=sheet_row(104)
		if not info.is_empty() or slot==confirm_delete:
			A.mark(card,"ledger",5,3,620,97,GOLD if featured else BLUE,0,featured)
		else:
			S.fade(card,64,3,553,97,Color("#1b191aa9"),Color("#131316b3"),false)
			A.mark(card,"rule",75,98,532,3,Color("#6b5744"))
		A.mark(card,"moon",8,25,52,52,GOLD if featured else Color("#94846b"),slot-1)
		if slot==confirm_delete:
			A.words(card,"Delete slot %d?"%slot,76,11,217,38,23,RED)
			A.words(card,"Also deletes its backup.",76,51,214,35,17,TEXT,S.BODY)
			A.button(card,"Delete permanently",delete_confirmed.bind(slot),281,25,214,54)
			A.button(card,"Cancel",open_saves,501,25,106,54)
			continue
		if info.is_empty():
			A.cap(card,"Slot 0%d"%slot,76,13,100,34,BLUE)
			A.words(card,"Empty",75,42,132,43,24,TEXT,S.title())
			A.button(card,"Import",pick_backup.bind(slot),193 if League.active_slot else 326,26,102,52,"",false,true)
			if League.active_slot: A.button(card,"Save as",copy_to_slot.bind(slot),298,26,127,52,"copy")
			A.button(card,"New career",start_slot.bind(slot),433,26,173,52,"plus",slot==1 and not League.active_slot)
			continue
		if info.get("damaged",false):
			A.words(card,"Unreadable save",80,9,377,38,22,RED)
			A.words(card,"No valid backup for this slot.",80,48,355,35,17,MUTED,S.BODY)
		else:
			A.crest(card,str(info.tag),69,21,55)
			A.words(card,info.name,134,5,247,34,22,TEXT)
			A.words(card,"%s   /   %d   /   %s   /   W%02d"%[info.region,int(info.year),info.stage,int(info.week)],135,38,254,25,16,MUTED,S.BODY)
			var stamp="%d W  /  %d L"%[int(info.wins),int(info.losses)]
			if info.backup: stamp+="    ·    BACKUP"
			elif info.pending: stamp+="    ·    MATCH IN PROGRESS"
			elif info.drafting: stamp+="    ·    DRAFT IN PROGRESS"
			elif featured: stamp+="    ·    "+("PLAYING" if playing else "LAST PLAYED")
			else:
				var when:int=int(info.modified)+int(Time.get_time_zone_from_system().bias)*60
				stamp+="    ·    "+Time.get_datetime_string_from_unix_time(when,true).left(16)
			A.words(card,stamp,135,62,251,26,17,GOLD if featured else BLUE,S.NUMBER)
			A.button(card,"Continue" if featured else "Load",play_slot.bind(slot),392,26,126,52,"",featured)
		var erase=A.button(card,"Delete",request_delete.bind(slot),520,26,95,52,"",false,true)
		erase.get_node("Caption").add_theme_color_override("font_color",RED)

func club_selection():
	A.button(self,"Back to saves",open_saves,29,25,190,50,"arrow-left")
	A.words(self,"Choose your club",236,11,531,72,36,LIGHT,S.title(2),CENTER)
	A.button(self,"Create club",create_club,794,24,201,53,"plus",true)
	A.select(self,["All"]+League.REGIONS,(["All"]+League.REGIONS).find(region_filter),func(index):
		region_filter=str((["All"]+League.REGIONS)[index])
		show_page("Choose club"),1028,26,218,49)
	A.cap(self,"New career    /    Slot 0%d"%target_slot,36,90,388,36,BLUE)
	A.words(self,"2026 squads    /    Ratings and contract values are game estimates.",560,88,681,37,18,MUTED,S.BODY,RIGHT)
	A.mark(self,"rule",34,130,1211,5)
	make_body(30,145,1224,558,7)
	var count:=0
	var line:Control=null
	for i in range(League.seed_rows.size()):
		var t:Dictionary=League.seed_rows[i]
		if region_filter!="All" and t.region!=region_filter: continue
		if count%3==0: line=sheet_row(104)
		var colour=A.club_color(t.tag)
		var club=A.blank(line,new_game.bind(i),406*(count%3),2,398,99)
		A.mark(club,"ledger",0,0,398,98,colour)
		A.mark(club,"seal",2,12,75,75,GOLD)
		A.crest(club,t.tag,9,18,61)
		A.words(club,t.name,89,13,228,41,21,TEXT)
		A.cap(club,t.region+"   /   "+t.tag,90,54,213,30,colour,HORIZONTAL_ALIGNMENT_LEFT,18)
		A.words(club,str(int(t.base)),322,11,54,49,35,LIGHT,S.NUMBER,CENTER)
		A.cap(club,"OVR",323,54,52,24,GOLD,CENTER,16)
		count+=1
	if count==0: label_bar("Roster data could not be loaded.")

func club_field(parent:Control,placeholder:String,x:int,w:int,limit:int)->LineEdit:
	var field=LineEdit.new()
	field.placeholder_text=placeholder
	field.max_length=limit
	field.clear_button_enabled=true
	field.add_theme_font_size_override("font_size",24)
	field.add_theme_color_override("font_color",TEXT)
	field.add_theme_color_override("caret_color",BLUE)
	field.add_theme_stylebox_override("normal",S.box(A.CARD,A.LINE))
	field.add_theme_stylebox_override("focus",S.box(A.CARD,BLUE))
	S.pos(parent,field,x,130,w,57)
	return field

func create_club():
	var shade=ColorRect.new()
	shade.color=Color("#040407ee")
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	S.pos(self,shade,0,0,1280,720)
	var sheet=A.strip(shade,103,34,1074,646,Color("#111116"))
	sheet.mouse_filter=Control.MOUSE_FILTER_STOP
	A.mark(sheet,"corners",0,0,1074,646,GOLD)
	A.words(sheet,"Found a club",39,15,559,61,34,LIGHT,S.title(3))
	A.cap(sheet,"New career   /   Slot 0%d"%target_slot,631,27,227,35,BLUE,RIGHT,18)
	A.button(sheet,"Cancel",shade.queue_free,890,23,144,50,"x")
	A.mark(sheet,"rule",42,81,992,4)
	A.cap(sheet,"Club name",42,95,420,32,MUTED)
	A.cap(sheet,"Tag",528,95,128,32,MUTED)
	A.cap(sheet,"Region",729,95,245,32,MUTED)
	var title:=club_field(sheet,"Team name",42,468,28)
	var tag:=club_field(sheet,"2–4",528,183,4)
	var region=A.select(sheet,League.REGIONS,maxi(0,League.REGIONS.find(region_filter)),func(_i): pass,728,130,306,57)
	var tip=A.words(sheet,"Your tag determines the colours and shape of your crest.",43,198,978,34,18,MUTED,S.BODY)
	S.picture(sheet,A.SEA,18,241,544,306)
	S.fade(sheet,388,241,185,308,Color(INK,0),Color("#111116"),false)
	S.fade(sheet,14,424,550,127,Color(INK,0),Color("#111116"))
	A.mark(sheet,"bloom",490,241,305,207,Color(BLUE,.26))
	A.mark(sheet,"halo",577,276,127,127,BLUE,1,true)
	var badge=A.crest(sheet,"?",599,295,84)
	var update=func(input:String):
		var letters:=input.strip_edges().to_upper()
		badge.tag="?" if letters.is_empty() else letters
		badge.tone=A.club_color(badge.tag)
		badge.pattern=absi(badge.tag.hash())%6
		badge.queue_redraw()
	tag.text_changed.connect(update)
	A.cap(sheet,"Starting budget",747,280,280,34,BLUE,HORIZONTAL_ALIGNMENT_LEFT,20)
	A.words(sheet,"$4,000,000",745,317,284,64,43,LIGHT,S.NUMBER)
	A.words(sheet,"0 players     /     0 staff",578,421,454,46,26,TEXT)
	A.words(sheet,"You choose every signing and hire.",578,471,458,36,21,MUTED,S.BODY)
	A.mark(sheet,"rule",41,533,990,4)
	A.words(sheet,"Join the region alongside its existing clubs.",44,552,644,61,20,TEXT,S.BODY)
	var apply=func():
		var err:=League.found_club(title.text,tag.text,League.REGIONS[region.selected],target_slot)
		if not err.is_empty():
			tip.text=err
			tip.add_theme_color_override("font_color",RED)
			return
		title.release_focus()
		tag.release_focus()
		enter_club("Your club is ready. Sign one player in each position.")
	title.text_submitted.connect(func(_value): tag.grab_focus())
	tag.text_submitted.connect(func(_value): tag.release_focus())
	A.button(sheet,"Create team",apply,773,554,261,59,"plus",true)

func recruit(pool:String,role:int=-1):
	market_role=role
	scroll_y=0
	show_page(pool)

func vacant_charm(role:int,at:Vector2):
	var b=A.blank(self,recruit.bind("Free agents",role),at.x-99,at.y+14,198,219,"Recruit "+League.ROLES[role])
	var tint:Color=A.ROLE[role]
	A.mark(b,"charm",0,0,198,219,tint,role).modulate=Color(.78,.79,.80,.78)
	A.mark(b,"flag",66,97,66,23,INK)
	A.cap(b,League.ROLES[role],66,96,66,25,tint,CENTER,16)
	A.words(b,"Vacant",15,121,168,34,23,TEXT,S.BOLD,CENTER)
	S.picture(b,S.icon("plus"),47,164,20,20,tint)
	A.words(b,"Recruit",71,155,98,36,19,tint)

func vacant_row(role:int):
	var color:Color=A.ROLE[role]
	var line=sheet_row(96)
	A.mark(line,"ledger",0,2,1016,91,color)
	A.mark(line,"mask",4,7,78,78,color,role).modulate=Color(.8,.82,.86,.8)
	A.words(line,League.ROLES[role],101,11,220,40,25,color)
	A.words(line,"Position open",101,48,355,29,18,MUTED,S.BODY)
	A.button(line,"Free agents",recruit.bind("Free agents",role),565,20,213,53,"user-search")
	A.button(line,"Academy",recruit.bind("Academy",role),798,20,192,53,"graduation-cap")

func training_picker(parent:Control,id:int,x:int,y:int,w:int,from_sheet:bool=false):
	var p:=League.player(id)
	var target:=League.focus(p)
	if target.is_empty():
		A.words(parent,"At potential",x,y,w,52,19,BLUE)
		return
	var skills:Array=[""]
	for key in League.SPECIAL[int(p.role)]+League.COMMON:
		if int(p.ratings[key])<int(p.potential): skills.append(key)
	var titles:=skills.duplicate()
	var selected:=maxi(0,skills.find(p.get("manual_focus","")))
	titles[0]="Auto  ·  "+target if selected==0 else "Auto"
	var picker=A.select(parent,titles,selected,func(i):
		League.assign_focus(id,skills[i])
		remember_scroll()
		show_page(page)
		if from_sheet: profile(id),x,y,w,52)
	picker.add_theme_font_size_override("font_size",17 if w<300 else 19)
	picker.disabled=not League.data.pending.is_empty()

func new_game(index:int):
	if League.fresh(index,target_slot):
		enter_club("Welcome to "+str(League.team().name)+".")
	else:
		open_saves("Could not start this career. Check free space and choose an empty slot.",true)

func overview():
	var t:=League.team()
	var opp:=League.next_opponent()
	if not League.roster_ready():
		A.cap(self,"Founding roster",230,87,244,34,GOLD,HORIZONTAL_ALIGNMENT_LEFT,20)
		A.words(self,"%d   /   5"%League.starters().size(),463,85,144,36,26,BLUE,S.NUMBER,RIGHT)
		A.words(self,"Build your five",228,127,411,51,30,LIGHT,S.title(2))
		A.words(self,"Sign one player for each role to play.",229,186,387,34,21,TEXT,S.BODY)
		A.words(self,"Staff hires are optional.",229,223,399,33,19,MUTED,S.BODY)
		A.button(self,"Free agents",recruit.bind("Free agents"),225,285,219,57,"user-search",true)
		A.button(self,"Academy",recruit.bind("Academy"),452,285,182,57,"graduation-cap")
	elif opp>=0 and League.data.stage!="Offseason":
		A.cap(self,"Next fixture",230,87,172,34,GOLD,HORIZONTAL_ALIGNMENT_LEFT,20)
		var tactics_link=A.blank(self,show_page.bind("Tactics"),396,74,221,54)
		A.words(tactics_link,League.PLANS[League.active_plan()],4,11,178,34,18,BLUE,S.BOLD,RIGHT)
		S.picture(tactics_link,S.icon("route"),192,19,18,18,BLUE)
		var rival:Dictionary=League.data.teams[opp]
		for i in range(2):
			var team:Dictionary=t if i==0 else rival
			var y:int=127+i*80
			var color:Color=A.club_color(team.tag)
			S.fade(self,228,y,360,61,Color(color,.115),Color(color,0),false)
			A.crest(self,team.tag,234,y-1,62)
			A.words(self,team.name,306,y-2,312,39,26,TEXT)
			A.cap(self,"%d W    /    %d L     ·     %s"%[int(team.wins),int(team.losses),str(team.region)],307,y+33,282,27,color,HORIZONTAL_ALIGNMENT_LEFT,17)
		A.mark(self,"rule",233,196,157,3)
		A.words(self,"VS",394,181,50,31,16,LIGHT,S.title(),CENTER)
		A.mark(self,"rule",446,196,148,3)
		var action_label:="Resume match" if not League.data.pending.is_empty() else ("Resume draft" if League.busy() else "Watch draft")
		A.button(self,action_label,watch,225,285,219,57,"play",true)
		A.button(self,"Instant result",instant,452,285,182,57,"zap")
	else:
		var ended:bool=League.data.stage=="Offseason"
		A.cap(self,str(League.data.stage),229,104,371,35,BLUE)
		A.words(self,"Season complete" if ended else "No fixture this week",227,141,394,64,32,LIGHT,S.title())
		if ended:
			if not League.data.champions.is_empty():
				var champ:Dictionary=League.data.champions.back()
				A.words(self,"Champions    /    "+str(League.data.teams[int(champ.team)].name),229,204,388,39,21,TEXT)
			A.button(self,"Start next season",func():
				League.new_season()
				last_message="New season and academy intake."
				show_page("Overview"),226,268,277,59,"calendar-days",true)
		else:
			A.button(self,"Advance week",func():
				League.settle_week()
				last_message="Week completed."
				show_page("Overview"),226,260,261,59,"chevron-right",true)
	var rank:=League.standings(str(t.region)).find(int(League.data.club))+1
	var percentage:float=float(t.wins)/maxi(1,int(t.wins)+int(t.losses))
	var dial=A.blank(self,show_page.bind("Standings"),1073,222,178,178)
	A.mark(dial,"rank",0,0,178,178,GOLD,0,false,percentage)
	A.mark(dial,"orbit",0,0,178,178)
	A.cap(dial,str(t.region)+" RANK",32,34,114,25,LIGHT,CENTER)
	A.words(dial,"#%d"%rank,17,50,144,63,46,TEXT,S.title(),CENTER)
	A.cap(dial,"%.0f%% WON"%(100*percentage),31,109,116,29,BLUE,CENTER,18)
	A.cap(self,"Starting five",230,350,137,37,LIGHT,HORIZONTAL_ALIGNMENT_LEFT,20)
	A.mark(self,"rule",370,366,47,3)
	var lock:bool=not League.data.pending.is_empty()
	var pick_note:="Preferred picks" if picks.is_empty() else ("Locked picks" if lock else "Draft in progress")
	if not League.roster_ready(): pick_note="Tap a vacancy"
	A.cap(self,pick_note,432,351,192,35,BLUE,HORIZONTAL_ALIGNMENT_LEFT,17)
	var anchors:Array=[]
	for i in range(5): anchors.append(Vector2(327+205*i,[411,395,381,395,411][i]))
	A.mark(self,"thread",0,0,1280,627,GOLD,0,false,0,anchors)
	for role in range(5):
		var player_id:int=int(t.roster[role])
		if player_id<0:
			vacant_charm(role,anchors[role])
			continue
		var p:Dictionary=League.player(player_id)
		var pick:String=picks[role] if not picks.is_empty() else p.champion
		var b=A.blank(self,profile.bind(player_id),anchors[role].x-99,anchors[role].y+14,198,219)
		var tint:Color=A.ROLE[role]
		A.mark(b,"charm",0,0,198,219,tint,role)
		A.mark(b,"flag",66,97,66,23,INK)
		A.cap(b,League.ROLES[role],66,96,66,25,tint,CENTER,16)
		A.words(b,p.name,19,119,160,29,24,TEXT,S.BOLD,CENTER)
		var pick_info:="Awaiting pick" if pick=="" else "%s  ·  %s"%[pick,League.Champions.style(role,pick)]
		A.words(b,pick_info,14,147,170,24,16,tint,S.BODY,CENTER)
		A.cap(b,"%d OVR"%League.overall(p),23,172,73,28,LIGHT,CENTER,20)
		A.strip(b,99,178,1,16,Color("#4d4641"))
		A.cap(b,"%d POT"%int(p.potential),103,172,73,28,MUTED,CENTER,18)
	var report=A.blank(self,training_report,224,651,1028,55)
	A.mark(report,"flag",0,0,1028,54,Color("#151418f9"))
	S.picture(report,S.icon("chart-no-axes-combined"),23,15,23,23,GOLD)
	A.cap(report,"Training",58,7,111,39,LIGHT,HORIZONTAL_ALIGNMENT_LEFT,19)
	A.strip(report,150,15,1,24,A.LINE)
	var updates:Array=League.data.last_training
	var summary:String="Auto training is on. No new improvements this week." if updates.is_empty() else str(updates[0])
	if League.contracted().is_empty(): summary="Automatic training starts when you sign a player."
	A.words(report,summary,173,6,685,41,20,TEXT,S.BODY)
	if updates.size()>1: A.words(report,"+%d more"%(updates.size()-1),868,6,94,41,18,BLUE,S.BOLD,RIGHT)
	S.picture(report,S.icon("chevron-right"),979,16,20,20,GOLD)

func training_report():
	show_page("Training")

func watch():
	if not League.roster_ready() or League.next_opponent()<0: return
	if League.data.pending.is_empty():
		show_page("Draft")
	else: launch_match()

func launch_match():
	if broadcast.active() or not League.prepare_match(): return
	if League.save_failed and not League.save_game():
		show_page("Overview")
		return
	if not broadcast.begin(League):
		get_tree().change_scene_to_file("res://Match.tscn")
		return
	# Prevent a double launch and stop draft timers while Android changes activity.
	for c in get_children():
		remove_child(c)
		c.queue_free()
	body=null
	page="Broadcast"
	A.sky(self,"Overview")
	A.words(self,"Opening match…",0,320,1280,80,32,LIGHT,S.title(2),CENTER)
	set_process(true)

func _process(delta:float):
	if not broadcast.active():
		set_process(false)
		return
	var status:String=broadcast.poll(League,delta)
	if status=="waiting": return
	set_process(false)
	if status=="fallback":
		get_tree().change_scene_to_file("res://Match.tscn")
		return
	if status=="cancelled":
		last_message="Match saved. Resume match will continue with the same result."
	show_page("Overview")

func instant():
	if not League.prepare_match(): return
	var pending:Dictionary=League.pending_match
	var result:Dictionary=pending.result
	var other:String=str(League.data.teams[int(pending.opponent)].tag)
	last_message="%s %s  %d–%d  vs %s  ·  %d min" % ["VICTORY" if int(result.winner)==0 else "DEFEAT",League.team().tag,int(result.kills[0]),int(result.kills[1]),other,int(result.duration)]
	League.finish_pending()
	show_page("History")

func player_row(id:int,mode:String):
	var p:Dictionary=League.player(id)
	var role:=int(p.role)
	var color:Color=A.ROLE[role]
	var locked:bool=League.busy()
	var line=sheet_row(96)
	A.mark(line,"ledger",0,2,1016,91,color)
	var open=A.blank(line,profile.bind(id),0,1,347,92)
	A.mark(open,"mask",4,7,78,78,color,role)
	var pick:String=picks[role] if mode=="Starter" and not picks.is_empty() else p.champion
	A.words(open,p.name,99,9,175,38,23,TEXT)
	A.words(open,League.ROLES[role]+"  /  "+("Awaiting pick" if pick=="" else pick),100,47,181,31,17,color,S.BODY)
	S.picture(open,S.icon("chevron-right"),260,33,20,20,color)
	for n in range(2):
		var x:int=283+68*n
		var amount:=League.overall(p) if n==0 else int(p.potential)
		A.words(line,str(amount),x,9,64,43,32,LIGHT if n==0 else BLUE,S.NUMBER,CENTER)
		A.cap(line,"OVR" if n==0 else "POT",x,50,64,26,MUTED,CENTER,16)
	A.strip(line,430,19,1,56,A.LINE)
	if mode=="Training":
		A.words(line,p.trainer,451,14,191,31,18,TEXT)
		A.words(line,"Age %d"%int(p.age),452,47,191,28,17,MUTED,S.BODY)
		training_picker(line,id,636,21,278)
		var focus:=League.focus(p)
		A.words(line,str(int(p.ratings[focus])) if focus!="" else "MAX",918,15,85,56,30,color,S.NUMBER,CENTER)
		return
	A.words(line,"$%s / yr"%format_number(int(p.salary)),449,14,188,30,19,TEXT)
	var terms:String="%d yr%s left"%[int(p.years),"" if int(p.years)==1 else "s"]
	A.words(line,"Age %d    /    %s"%[int(p.age),terms],450,46,183,26,17,MUTED,S.BODY)
	if mode=="Bench":
		A.disable(A.button(line,"Start",action.bind("promote",id),646,21,94,52,"",true),locked)
		A.disable(A.button(line,"Release",action.bind("release",id),742,21,113,52,"",false,true),locked)
		line.get_child(-1).get_node("Caption").add_theme_color_override("font_color",RED)
	else:
		A.words(line,p.trainer,648,19,199,57,18,color)
	A.disable(A.button(line,"Extend",action.bind("renew",id),861,21,130,52,"calendar-days"),locked)

func squad():
	heading("Squad","%d of 5 starters     /     %d of 5 reserves"%[League.starters().size(),League.team().bench.size()])
	make_body(226,144,1032,562,6)
	for role in range(5):
		var raw:=int(League.team().roster[role])
		if raw<0: vacant_row(role)
		else: player_row(raw,"Starter")
	if not League.team().bench.is_empty():
		label_bar("Reserves")
		for raw in League.team().bench: player_row(int(raw),"Bench")

func market(academy:bool):
	heading("Academy intake" if academy else "Free agents")
	if not League.roster_ready() and not academy:
		A.cap(self,"Gold fills an open role    /    %d of 5 signed"%League.starters().size(),533,83,475,44,GOLD,RIGHT,19)
	var options:Array=["All roles"]+League.ROLES
	A.select(self,options,market_role+1,func(index):
		market_role=index-1
		show_page(page),824 if academy else 1038,81,210,49)
	if academy:
		var b=A.button(self,"Reroll intake",func():
			last_message=League.reroll_youth()
			show_page(page),1045,81,202,49,"refresh-cw")
		A.disable(b,not League.intake_open() or League.busy())
		if Staff.effect(League.data,Staff.SCOUT)>0:
			var scout=A.button(self,"Scout  ·  %d left"%League.reports_left(),scout_role,600,81,207,49,"search")
			A.disable(scout,League.reports_left()==0 or League.busy())
	var ids:Array=League.data.youth if academy else League.data.market
	var sorted:Array=ids.duplicate()
	sorted.sort_custom(func(a,b): return League.overall(League.player(int(a)))>League.overall(League.player(int(b))))
	make_body(222,141,1037,570,6)
	var line:Control=null
	var displayed:=0
	for raw in sorted:
		var id:int=int(raw)
		var p:=League.player(id)
		var role:=int(p.role)
		if market_role>=0 and role!=market_role: continue
		if displayed%4==0: line=sheet_row(278)
		var x:int=256*(displayed%4)
		var color:Color=A.ROLE[role]
		var ticket=A.blank(line,profile.bind(id),x,0,248,275)
		A.strip(ticket,7,6,234,261,Color("#101013f7"))
		A.mark(ticket,"corners",8,7,232,258,color)
		S.fade(ticket,10,9,228,129,Color(color,.17),Color(color,0))
		A.mark(ticket,"mask",81,9,86,86,color,role)
		A.cap(ticket,"OVR",18,16,56,25,MUTED,CENTER,16)
		A.words(ticket,str(League.overall(p)),14,34,64,46,33,LIGHT,S.NUMBER,CENTER)
		A.cap(ticket,"POT",174,16,56,25,MUTED,CENTER,16)
		A.words(ticket,str(int(p.potential)),170,34,64,46,33,BLUE,S.NUMBER,CENTER)
		A.words(ticket,p.name,18,96,212,29,23,TEXT,S.BOLD,CENTER)
		var origin:="Scout  ·  " if id in League.data.get("scouted",[]) else ""
		A.cap(ticket,"%s%s   /   Age %d   /   %s"%[origin,League.ROLES[role],int(p.age),str(p.champion)],15,126,218,25,color,CENTER,16)
		A.words(ticket,p.trainer,17,150,214,25,17,TEXT,S.BODY,CENTER)
		A.words(ticket,"$%s / yr    ·    2 yrs"%format_number(int(p.salary)),15,176,218,28,17,MUTED,S.BODY,CENTER)
		var opening:bool=int(League.team().roster[role])<0
		var label:="Sign   $"
		var sign=A.button(line,label+format_number(League.signing_fee(p)),action.bind("sign",id),x+19,209,210,49,"plus",opening)
		A.disable(sign,League.busy())
		displayed+=1
	if not displayed: label_bar("No players available in this role.")

func training():
	var fixed:int=League.contracted().filter(func(id):return League.player(int(id)).has("manual_focus")).size()
	heading("Training","" if fixed else "Auto prioritises weaker skills for each role.")
	if fixed:
		A.cap(self,"%d individual focus%s"%[fixed,"es" if fixed>1 else ""],641,85,391,40,BLUE,RIGHT,18)
		A.button(self,"Auto all",func():
			League.auto_all()
			show_page("Training"),1055,81,187,49,"sparkles",true)
	make_body(226,140,1032,563,6)
	var updates:Array=League.data.last_training
	for i in range(0,updates.size(),2):
		var note=sheet_row(39)
		for j in range(mini(2,updates.size()-i)):
			var x:=509*j
			A.mark(note,"rule",x+5,17,29,4,BLUE)
			A.words(note,updates[i+j],x+50,0,446,38,19,BLUE)
	for raw in League.contracted(): player_row(int(raw),"Training")
	if League.contracted().is_empty():
		var empty=sheet_row(458)
		A.words(empty,"Training is automatic",15,130,966,65,30,LIGHT,S.title(2),CENTER)
		A.words(empty,"Sign your first player to start weekly development.",15,212,966,39,20,MUTED,S.BODY,CENTER)
		A.button(empty,"Recruit a player",recruit.bind("Free agents"),378,291,243,58,"plus",true)

func action(kind:String,id:int):
	if League.busy():
		last_message="Finish the current fixture first."
		show_page(page)
		return
	remember_scroll()
	match kind:
		"sign":
			var count:=League.starters().size()
			last_message=League.sign(id)
			if League.starters().size()>count and market_role>=0:
				market_role=League.vacancy()
				scroll_y=0
				if League.roster_ready():
					last_message="All five starters signed. Your club is ready to play."
					show_page("Overview")
					return
		"promote": last_message=League.promote(id)
		"release": last_message=League.release(id)
		"renew": last_message=League.renew(id)
	show_page(page)

func modal()->Panel:
	var shade=ColorRect.new()
	shade.color=Color("#040407e8")
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	S.pos(self,shade,0,0,1280,720)
	var sheet=S.panel_at(shade,72,48,1136,623,Color("#101014"),Color("#8b7352"),1)
	sheet.mouse_filter=Control.MOUSE_FILTER_STOP
	A.mark(sheet,"corners",0,0,1136,623)
	A.button(sheet,"Close",shade.queue_free,975,20,136,47,"x")
	return sheet

func profile(id:int):
	var p:Dictionary=League.player(id)
	var role:=int(p.role)
	var color:Color=A.ROLE[role]
	var sheet=modal()
	A.totem(sheet,role,2,2,274,619)
	S.fade(sheet,2,273,274,348,Color("#08090c00"),Color("#09090dff"))
	A.strip(sheet,2,412,274,209,Color("#0a0b0fbb"))
	A.mark(sheet,"corners",9,10,260,602,LIGHT)
	A.cap(sheet,League.ROLES[role]+"    /    AGE %d"%int(p.age),20,418,238,32,color,CENTER,19)
	A.words(sheet,p.name,19,450,239,50,32,TEXT,S.BOLD,CENTER)
	A.cap(sheet,"%d OVR     /     %d POT"%[League.overall(p),int(p.potential)],19,502,238,42,LIGHT,CENTER,25)
	A.words(sheet,p.trainer,15,548,246,39,19,TEXT,S.BODY,CENTER)
	A.words(sheet,"Player profile",306,13,426,53,28,LIGHT,S.title(2))
	if int(p.team)==int(League.data.club) or League.data.market.has(id) or League.data.youth.has(id):
		A.button(sheet,"Edit nickname",edit_name.bind(id),768,20,191,47)
	var terms="2-year deal" if int(p.team)<0 else "%d year%s left"%[int(p.years),"" if int(p.years)==1 else "s"]
	A.words(sheet,"$%s per year    /    %s"%[format_number(int(p.salary)),terms],307,65,758,35,19,MUTED,S.BODY)
	var stat:Dictionary=p.stats
	A.mark(sheet,"rule",311,107,792,4)
	var numbers=[stat.games,stat.kills,stat.deaths,stat.assists,stat.cs,stat.wards]
	for i in range(6):
		var x:int=305+i*134
		var caption:String=["Games","Kills","Deaths","Assists","CS","Wards"][i]
		A.words(sheet,str(int(numbers[i])),x,111,126,40,28,BLUE if i in [1,3] else TEXT,S.NUMBER,CENTER)
		A.cap(sheet,caption,x,148,126,24,MUTED,CENTER,16)
		if i: A.strip(sheet,x-4,122,1,42,A.LINE)
	A.mark(sheet,"rule",311,175,792,4)
	for i in range(2):
		var keys:Array=League.COMMON if not i else League.SPECIAL[role]
		var x:int=306+i*411
		A.cap(sheet,"Core attributes" if not i else "Role attributes",x,189,380,34,color if i else GOLD,HORIZONTAL_ALIGNMENT_LEFT,20)
		for j in range(keys.size()):
			var k:String=keys[j]
			var score=int(p.ratings[k])
			var y:int=231+j*33
			A.words(sheet,k,x,y,191,28,18,TEXT,S.BODY)
			A.mark(sheet,"gauge",x+194,y+4,137,19,color if i else GOLD,0,false,score/100.0)
			A.words(sheet,str(score),x+343,y-2,42,31,20,TEXT,S.NUMBER,RIGHT)
	A.mark(sheet,"rule",312,500,784,4)
	var own:bool=int(p.team)==int(League.data.club)
	var starting:bool=own and int(League.team().roster[role])==id and not picks.is_empty() and picks[role]!=""
	var pick:String=picks[role] if starting else p.champion
	if own and League.data.pending.is_empty():
		A.cap(sheet,"Training",307,511,226,28,MUTED)
		training_picker(sheet,id,307,542,370,true)
	var left:int=714 if own and League.data.pending.is_empty() else 307
	A.cap(sheet,"Locked pick" if starting else "Preferred champion",left,511,368,28,MUTED)
	A.words(sheet,pick+"    /    "+League.Champions.style(role,pick),left,544,362,49,21,color)

func edit_name(id:int):
	var p:=League.player(id)
	var shade=ColorRect.new()
	shade.color=Color("#040407e8")
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	S.pos(self,shade,0,0,1280,720)
	# Keep all input and actions above the landscape keyboard.
	var panel=S.panel_at(shade,254,36,772,235,Color("#141417"),Color("#8b765d"),6)
	panel.mouse_filter=Control.MOUSE_FILTER_STOP
	A.totem(panel,int(p.role),2,2,146,231)
	S.fade(panel,2,116,146,117,Color("#0d0e1000"),Color("#0d0e10f8"))
	A.words(panel,League.ROLES[int(p.role)],13,184,121,37,23,A.ROLE[int(p.role)],S.NUMBER,HORIZONTAL_ALIGNMENT_CENTER)
	A.words(panel,"Edit nickname",174,13,456,46,26,GOLD,S.title())
	var entry=LineEdit.new()
	entry.text=p.name
	entry.max_length=16
	entry.placeholder_text="Nickname"
	entry.clear_button_enabled=true
	entry.add_theme_font_size_override("font_size",25)
	entry.add_theme_color_override("font_color",TEXT)
	entry.add_theme_color_override("caret_color",BLUE)
	entry.add_theme_stylebox_override("normal",S.box(A.CARD,A.LINE))
	entry.add_theme_stylebox_override("focus",S.box(Color.TRANSPARENT,BLUE))
	S.pos(panel,entry,176,68,567,55)
	var note=A.words(panel,"Use a unique nickname of up to 16 characters.",176,125,560,35,17,MUTED,S.BODY)
	var apply=func():
		var error:=League.rename_player(id,entry.text)
		if not error.is_empty():
			note.text=error
			note.add_theme_color_override("font_color",RED)
			return
		last_message="Nickname updated to "+str(p.name)+"."
		entry.release_focus()
		remember_scroll()
		show_page(page)
		profile(id)
	A.button(panel,"Cancel",shade.queue_free,348,166,154,49)
	A.button(panel,"Save nickname",apply,516,166,226,49,"check",true)
	entry.text_submitted.connect(func(_value): apply.call())
	entry.grab_focus()
	entry.select_all()

func tactics():
	heading("Tactics","Finish or reset the draft or match to make changes." if League.busy() else "Tap a symbol to set your default plan.")
	var descriptions=[
		"Adapt to each lane without trading away the late game.",
		"Pressure lanes and invade before minute 15.",
		"Trade early pressure for stronger late fights.",
		"Secure vision and fight around dragons and Baron.",
		"Send a strong duelist to pressure the side lanes.",
		"Keep the carry safe and group for teamfights.",
		"Give the mid laner priority to roam."
	]
	var icons=["compass","zap","chart-no-axes-combined","focus","route","shield","layers"]
	var locked:bool=League.busy()
	var plan:=int(League.data.plan)
	var center:=Vector2(532,409)
	var ellipse:=Vector2(235,202)
	var points:Array=[]
	for i in range(7):
		var rad:float=TAU*i/7-PI*.5
		points.append(ellipse+Vector2.from_angle(rad)*ellipse)
	A.mark(self,"orbit_map",center.x-ellipse.x,center.y-ellipse.y,ellipse.x*2,ellipse.y*2,GOLD,plan,false,0,points)
	A.mark(self,"planet",center.x-122,center.y-122,244,244)
	A.mark(self,"orbit",center.x-122,center.y-122,244,244)
	A.cap(self,"Default",center.x-75,center.y-74,150,29,BLUE,CENTER,17)
	A.words(self,League.PLANS[plan],center.x-108,center.y-48,216,40,23,LIGHT,S.BOLD,CENTER)
	var desc=A.words(self,"",center.x-94,center.y-5,188,82,17,TEXT,S.BODY,CENTER)
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	desc.text=descriptions[plan]
	for i in range(7):
		var point:Vector2=center+points[i]-ellipse
		var b=A.blank(self,set_plan.bind(i),point.x-81,point.y-29,162,94,League.PLANS[i])
		var on:bool=i==plan
		A.mark(b,"seal",51,0,60,60,GOLD,0,on)
		S.picture(b,S.icon(icons[i]),67,16,28,28,TEXT if on else LIGHT)
		A.mark(b,"flag",4,57,154,33,A.PAPER if on else Color("#151317"),0,on)
		A.words(b,League.PLANS[i],14,56,134,34,17,LIGHT if on else TEXT,S.BOLD,CENTER)
		b.disabled=locked
	var opp:=League.next_opponent()
	A.mark(self,"corners",861,156,380,518,GOLD)
	A.strip(self,862,157,378,516,Color("#101013d9"))
	S.picture(self,A.SEA,869,165,364,205)
	S.fade(self,868,290,365,85,Color(INK,0),INK)
	if opp>=0:
		var team:Dictionary=League.data.teams[opp]
		A.mark(self,"seal",1012,299,78,78)
		A.crest(self,team.tag,1018,305,66)
		A.cap(self,"Opponent plan",880,380,341,31,BLUE,CENTER,18)
		A.words(self,team.name,883,409,335,42,25,TEXT,S.BOLD,CENTER)
		var choices:Array=["Use default"]+League.PLANS
		var choice=A.select(self,choices,int(League.data.opponent_plans.get(str(opp),-1))+1,func(i):
			if i==0: League.data.opponent_plans.erase(str(opp))
			else: League.data.opponent_plans[str(opp)]=i-1
			League.save_game()
			show_page("Tactics"),885,465,333,53)
		choice.disabled=locked
		A.cap(self,"Active plan",884,536,334,28,MUTED,CENTER,17)
		A.words(self,League.PLANS[League.active_plan()],876,562,350,42,25,LIGHT,S.BOLD,CENTER)
		A.mark(self,"rule",894,612,312,4)
		var intel:="Your draft follows the active plan."
		if Staff.effect(League.data,Staff.ANALYST)>0: intel="Rival plan   /   "+League.PLANS[League.opponent_plan()]
		A.words(self,intel,876,624,350,32,17,BLUE,S.BODY,CENTER)
	else:
		A.words(self,"No fixture this week",884,406,332,58,25,LIGHT,S.BOLD,CENTER)

func set_plan(i:int):
	if not League.busy():
		League.data.plan=i
		League.save_game()
		show_page("Tactics")

func standings():
	heading("Standings")
	var options:Array=["All"]+League.REGIONS
	A.select(self,options,options.find(region_filter),func(index):
		region_filter=str(options[index])
		show_page("Standings"),1014,82,227,49)
	make_body(224,141,1035,565,4)
	if League.data.stage=="World playoffs":
		label_bar("World playoffs")
		for pair in League.data.playoff:
			var fixture=sheet_row(37)
			A.words(fixture,"%s   /   %s"%[League.data.teams[int(pair[0])].name,League.data.teams[int(pair[1])].name],15,0,960,34,21,TEXT)
	var head=sheet_row(38)
	var columns=[16,130,471,596,695,808]
	for n in range(6):
		A.cap(head,["Rank","Club","Region","Wins","Losses","Win rate"][n],columns[n],0,118,34,GOLD)
	A.mark(head,"rule",11,34,987,3)
	var order=League.standings(region_filter)
	for i in range(order.size()):
		var id:int=order[i]
		var club:Dictionary=League.data.teams[id]
		var current:bool=id==int(League.data.club)
		var line=sheet_row(65)
		var pct:=float(club.wins)/maxi(1,int(club.wins)+int(club.losses))
		var color:=GOLD if current else A.club_color(club.tag)
		A.mark(line,"ledger",2,0,1013,64,color,0,current)
		A.mark(line,"seal",6,7,50,50,GOLD,0,current)
		A.words(line,str(i+1),6,9,50,46,23,LIGHT if i<3 else TEXT,S.NUMBER,CENTER)
		A.crest(line,club.tag,66,5,54)
		var values:Array=[str(i+1),club.name,club.region,str(int(club.wins)),str(int(club.losses)),"%.1f%%"%(pct*100)]
		for j in range(1,6):
			A.words(line,values[j],columns[j],8,320 if j==1 else 90,47,21,LIGHT if current else (color if j==2 else TEXT),S.BOLD if j==1 else S.NUMBER)
		A.mark(line,"gauge",878,22,106,20,color,0,false,pct)
	var foot=sheet_row(53)
	A.words(foot,"The top two from each region and the four best third-place teams qualify for the world playoffs.",9,4,974,44,17,MUTED,S.BODY)

func history():
	heading("History","Your last 40 matches")
	make_body(221,144,1036,560,8)
	var shown:=0
	for r in League.data.history:
		if int(r.a)!=int(League.data.club) and int(r.b)!=int(League.data.club): continue
		var a:Dictionary=League.data.teams[int(r.a)]
		var b:Dictionary=League.data.teams[int(r.b)]
		var win:bool=int(r.winner)==int(League.data.club)
		var line=sheet_row(95)
		var tint=BLUE if win else RED
		A.mark(line,"ledger",0,2,1018,90,tint)
		A.mark(line,"moon",4,16,62,62,tint,0 if win else 3)
		if win: S.picture(line,S.icon("crown"),19,31,32,32,INK)
		A.cap(line,"Victory" if win else "Defeat",82,12,126,37,tint,HORIZONTAL_ALIGNMENT_LEFT,24)
		A.cap(line,"%d min"%int(r.duration),82,47,109,31,MUTED,HORIZONTAL_ALIGNMENT_LEFT,18)
		A.words(line,str(r.stage),208,14,174,34,19,TEXT)
		A.cap(line,"%d  /  W%02d"%[int(r.year),int(r.week)+1],208,47,173,29,MUTED)
		A.crest(line,a.tag,368,15,62)
		A.crest(line,b.tag,754,15,62)
		A.words(line,a.tag,425,20,91,53,25,A.club_color(a.tag),S.NUMBER,CENTER)
		A.words(line,"%d   –   %d"%[int(r.kills[0]),int(r.kills[1])],516,13,150,67,36,LIGHT,S.NUMBER,CENTER)
		A.words(line,b.tag,663,20,91,53,25,A.club_color(b.tag),S.NUMBER,CENTER)
		A.button(line,"Box score",box_score.bind(r),835,22,155,51,"chart-column")
		shown+=1
		if shown>=40: break
	if shown==0:
		var empty=sheet_row(497)
		S.picture(empty,A.SEA,221,17,577,325)
		A.words(empty,"No matches played yet",18,346,975,55,26,LIGHT,S.title(1),CENTER)
		A.words(empty,"Your results and individual player stats will appear here.",18,412,975,38,19,MUTED,S.BODY,CENTER)

func box_score(r:Dictionary):
	var sheet=modal()
	A.words(sheet,"Match report",26,11,549,60,29,LIGHT,S.title(2))
	A.cap(sheet,"%d    /    Week %d    /    %d min"%[int(r.year),int(r.week)+1,int(r.duration)],556,17,389,50,MUTED,RIGHT,21)
	A.mark(sheet,"rule",32,76,1074,4)
	for side in range(2):
		var x:int=25+side*552
		var team_id:int=int(r.a) if side==0 else int(r.b)
		var t:Dictionary=League.data.teams[team_id]
		var tone=BLUE if int(r.winner)==team_id else RED
		A.crest(sheet,t.tag,x,89,61)
		A.words(sheet,t.name,x+76,86,301,37,23,TEXT)
		A.cap(sheet,"Victory" if int(r.winner)==team_id else "Defeat",x+76,121,217,27,tone,HORIZONTAL_ALIGNMENT_LEFT,17)
		A.cap(sheet,"%d kills"%int(r.kills[side]),x+374,91,137,47,GOLD,RIGHT,24)
		for role in range(5):
			var p:Dictionary=r.players[side][role]
			var y:int=166+role*87
			A.mark(sheet,"ledger",x,y,529,77,A.ROLE[role])
			A.mark(sheet,"mask",x+4,y+6,64,64,A.ROLE[role],role)
			A.words(sheet,p.name,x+81,y+8,160,29,20,TEXT)
			A.words(sheet,p.champion,x+81,y+37,180,28,17,A.ROLE[role])
			A.words(sheet,"%d / %d / %d"%[int(p.kills),int(p.deaths),int(p.assists)],x+244,y+7,258,30,20,TEXT,S.BOLD,RIGHT)
			A.words(sheet,"%d CS    ·    $%s    ·    %d wards"%[int(p.cs),format_number(int(p.gold)),int(p.wards)],x+239,y+37,264,29,17,MUTED,S.BODY,RIGHT)

func staff_select(i:int):
	staff_index=i
	show_page("Staff")

func staff_page():
	var staff_count:int=League.data.get("staff",{}).size()
	var wage:=Staff.pay(League.data)
	heading("Club staff","%d of 8 hired      /      $%s per week"%[staff_count,format_number(wage)])
	var locked:=League.busy()
	var pos:=staff_index
	var colour:Color=A.Mark.RAYS[pos]
	var item:=Staff.member(League.data,pos)
	var occupied:=not item.is_empty()
	var title:String=Staff.ROLES[pos]
	for i in range(8):
		var colour_i:Color=A.Mark.RAYS[i]
		var member:=Staff.member(League.data,i)
		var b=A.blank(self,staff_select.bind(i),224+232*(i%2),145+122*(i/2),225,116,Staff.ROLES[i])
		var current:=i==pos
		A.strip(b,4,4,217,108,Color("#251d20ed") if current else Color("#131316ee"))
		A.mark(b,"bloom",-6,0,234,118,Color(colour_i,.24 if current else .06))
		if current: A.mark(b,"corners",4,4,217,108,colour_i)
		else: A.mark(b,"rule",15,109,193,3,Color(colour_i,.6))
		A.mark(b,"halo",13,16,42,42,colour_i,i,current)
		S.picture(b,S.icon(Staff.ICONS[i]),24,27,20,20,Color.WHITE if current else colour_i)
		A.words(b,Staff.ROLES[i],63,14,149,43,20,colour_i)
		A.words(b,member.get("name","Vacant"),12,62,201,36,19,TEXT if member else MUTED,S.BOLD if member else S.BODY,CENTER)
	var caption:="No staff costs until you hire."
	if locked: caption="Finish the fixture or reset your draft to hire."
	elif staff_count:
		caption="Last week’s net income from staff    "+money_delta(int(League.data.staff_net)) if League.data.has("staff_net") else "Weekly pay starts when you advance."
	A.strip(self,226,639,455,49,Color("#121216df"))
	A.words(self,caption,225,640,456,48,18,MUTED,S.BODY,CENTER)
	var desk=A.strip(self,704,145,539,546,Color("#111115f5"))
	A.mark(desk,"bloom",0,-10,539,154,Color(colour,.12))
	A.mark(desk,"corners",0,0,539,546,colour)
	A.words(desk,title,24,9,487,44,26,LIGHT,S.title(1))
	var detail=A.words(desk,"",25,55,488,58,18,TEXT,S.BODY)
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	detail.text=Staff.ABOUT[pos]
	A.mark(desk,"rule",24,119,490,4,colour)
	if occupied:
		A.words(desk,item.name+"   /   $"+format_number(item.wage)+" per week",25,130,334,30,18,TEXT)
		A.words(desk,Staff.benefit(pos,int(item.rank)+1),25,158,330,32,18,colour,S.BODY)
		A.disable(A.button(desk,"Dismiss",staff_confirm.bind(-1),377,135,137,48,"x"),locked)
	else:
		A.cap(desk,"Vacant",25,126,477,36,colour,HORIZONTAL_ALIGNMENT_LEFT,20)
		A.words(desk,"Choose an applicant to review the offer.",26,159,483,29,18,MUTED,S.BODY)
	A.cap(desk,"Applicants   /   %d"%int(League.data.year),24,201,229,32,GOLD,HORIZONTAL_ALIGNMENT_LEFT,18)
	A.cap(desk,"Signing fee",340,201,174,32,GOLD,RIGHT,18)
	for rank in range(3):
		var offer:=Staff.candidate(League.data,pos,rank)
		var y:int=237+rank*97
		var active:bool=occupied and item.name==offer.name and int(item.rank)==rank
		A.strip(desk,16,y,507,89,Color("#1a191d") if not active else Color("#1b2826"))
		A.words(desk,offer.name+"    /    "+Staff.TIERS[rank],26,y+1,319,31,20,TEXT)
		A.words(desk,Staff.benefit(pos,rank+1),26,y+31,308,27,18,colour)
		A.words(desk,"$%s per week"%format_number(offer.wage),26,y+57,289,28,17,MUTED,S.BODY)
		var label:="On staff" if active else "$"+format_number(offer.fee)
		var b=A.button(desk,label,staff_confirm.bind(rank),353,y+17,157,54,"check" if active else "plus")
		A.disable(b,active or locked)

func money_delta(amount:int)->String:
	return ("−" if amount<0 else "+")+"$"+format_number(absi(amount))

func staff_confirm(rank:int):
	if League.busy(): return
	var pos:=staff_index
	var old:=Staff.member(League.data,pos)
	var shade=ColorRect.new()
	shade.color=Color("#040407e8")
	S.pos(self,shade,0,0,1280,720)
	var sheet=A.strip(shade,292,146,696,427,Color("#111116"))
	sheet.mouse_filter=Control.MOUSE_FILTER_STOP
	A.mark(sheet,"corners",0,0,696,427,GOLD)
	A.cap(sheet,Staff.ROLES[pos],33,19,612,38,GOLD,HORIZONTAL_ALIGNMENT_LEFT,21)
	var hire:=rank>=0
	var member:=Staff.candidate(League.data,pos,rank) if hire else old
	A.words(sheet,member.name,33,63,630,58,32,LIGHT,S.title(2))
	A.mark(sheet,"rule",35,133,621,4)
	var terms:="Leave this position vacant. There is no severance fee."
	var impact:="This ends the weekly wage and all benefits of this hire."
	var note:="The original signing fee is not refunded."
	var proceed:=true
	if hire:
		terms="Pay $%s now, then $%s per week."%[format_number(member.fee),format_number(member.wage)]
		impact=Staff.benefit(pos,rank+1)
		note="Cash after signing    $"+format_number(int(League.data.cash)-int(member.fee))
		if old: note="Replaces %s. "%old.name+note
		if int(League.data.cash)<int(member.fee):
			proceed=false
			note="Insufficient cash for this signing fee."
	A.words(sheet,terms,34,152,626,43,22,TEXT)
	A.words(sheet,impact,34,203,626,39,20,BLUE)
	A.words(sheet,note,34,258,626,41,20,MUTED if proceed else RED,S.BODY)
	A.button(sheet,"Cancel",shade.queue_free,35,334,207,58,"x")
	var confirm=A.button(sheet,"Hire" if hire else "Confirm dismissal",func():
		last_message=League.hire_staff(pos,rank) if hire else League.dismiss_staff(pos)
		show_page("Staff"),345,334,312,58,"check",true)
	A.disable(confirm,not proceed)

func scout_role():
	var shade=ColorRect.new()
	shade.color=Color("#040407e8")
	S.pos(self,shade,0,0,1280,720)
	var sheet=A.strip(shade,176,178,928,364,Color("#111116"))
	A.mark(sheet,"corners",0,0,928,364,GOLD)
	A.words(sheet,"Scout a prospect",32,16,673,65,30,LIGHT,S.title(2))
	A.button(sheet,"Cancel",shade.queue_free,744,25,149,50,"x")
	A.words(sheet,"Choose a role. Your scout will add one player to the intake. You decide whether to sign.",35,93,856,46,19,MUTED,S.BODY)
	for i in range(5):
		var b=A.blank(sheet,send_scout.bind(i),24+176*i,153,172,171,"Scout "+League.ROLES[i])
		A.mark(b,"mask",37,4,98,98,A.ROLE[i],i)
		A.mark(b,"flag",14,115,144,43,A.CARD)
		A.cap(b,League.ROLES[i],16,116,140,41,A.ROLE[i],CENTER,21)

func send_scout(role:int):
	last_message=League.scout_prospect(role)
	market_role=role
	show_page("Academy")
