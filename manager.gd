extends Control

const BG=Color("#07131e")
const PANEL=Color("#102432")
const CARD=Color("#162d3d")
const GOLD=Color("#d4b674")
const TEXT=Color("#e0e8ed")
const MUTED=Color("#91aab9")
const BLUE=Color("#58b8e4")
var body:VBoxContainer
var top_info:Label
var status:Label
var page:String="Overview"
var selected_team:int=0
var market_role:int=-1
var region_filter:String="All"
var last_message:String=""
var menu_nodes:Dictionary={}

func style(fill:Color,border:Color=Color("#2b4353"),radius:int=6)->StyleBoxFlat:
	var s=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left=12
	s.content_margin_right=12
	s.content_margin_top=8
	s.content_margin_bottom=8
	return s

func _ready():
	var theme_res=Theme.new()
	theme_res.default_font_size=19
	theme_res.set_color("font_color","Label",TEXT)
	theme_res.set_color("font_color","Button",TEXT)
	theme_res.set_color("font_hover_color","Button",GOLD)
	theme_res.set_stylebox("normal","Button",style(CARD))
	theme_res.set_stylebox("hover","Button",style(Color("#234559"),GOLD))
	theme_res.set_stylebox("pressed","Button",style(Color("#24465a"),GOLD))
	theme_res.set_stylebox("disabled","Button",style(Color("#13202a"),Color("#24313b")))
	theme_res.set_stylebox("normal","OptionButton",style(CARD))
	theme_res.set_stylebox("hover","OptionButton",style(Color("#234559"),GOLD))
	theme_res.set_stylebox("pressed","OptionButton",style(CARD,GOLD))
	theme_res.set_stylebox("panel","PanelContainer",style(PANEL))
	theme=theme_res
	show_page("Overview")

func label_for(parent:Node,value:String,size:int=19,color:Color=TEXT)->Label:
	var l=Label.new()
	l.text=value
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l

func text_wrap(parent:Node,value:String,size:int=18,color:Color=MUTED)->Label:
	var l=label_for(parent,value,size,color)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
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

func heading(title:String,subtitle:String=""):
	label_for(body,title,29,GOLD)
	if not subtitle.is_empty(): text_wrap(body,subtitle,17,MUTED)

func select_box(parent:Node,options:Array,initial:int,callback:Callable)->OptionButton:
	var o=OptionButton.new()
	o.custom_minimum_size=Vector2(190,42)
	for option in options: o.add_item(str(option))
	o.selected=clampi(initial,0,maxi(0,options.size()-1))
	o.item_selected.connect(callback)
	parent.add_child(o)
	return o

func show_page(next:String):
	page=next
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var background=ColorRect.new()
	background.color=BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin=MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,16)
	add_child(margin)
	var shell=VBoxContainer.new()
	shell.add_theme_constant_override("separation",8)
	margin.add_child(shell)
	var banner=row(shell)
	label_for(banner,"RIFT  /  MANAGER",29,GOLD)
	expanding(banner)
	var active:bool=not League.data.is_empty()
	if active:
		label_for(banner,"%s  ·  %s  ·  %s %d" % [League.team().name,League.team().region,League.data.stage,int(League.data.year)],18,TEXT)
		label_for(banner,"$%s" % format_number(int(League.data.cash)),22,GOLD)
	else: label_for(banner,"2026 DATABASE  ·  60 CLUBS",20,MUTED)
	var divider=HSeparator.new()
	shell.add_child(divider)
	if active:
		var nav=row(shell)
		for tab in ["Overview","Squad","Free agents","Academy","Training","Tactics","Standings","History"]:
			var b=button_for(nav,tab,show_page.bind(tab))
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			if tab==page: b.add_theme_stylebox_override("normal",style(Color("#234559"),GOLD))
		var msg=row(shell)
		status=label_for(msg,last_message if not last_message.is_empty() else "Week %d  ·  %s" % [int(League.data.week)+1,League.data.stage],16,MUTED)
		expanding(msg)
	var scroll=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	shell.add_child(scroll)
	body=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",9)
	scroll.add_child(body)
	if not active:
		club_selection()
		return
	match page:
		"Overview": overview()
		"Squad": squad()
		"Free agents": market(false)
		"Academy": market(true)
		"Training": training()
		"Tactics": tactics()
		"Standings": standings()
		"History": history()
		_: overview()

func format_number(n:int)->String:
	var value:String=str(absi(n))
	var result:String=""
	for i in range(value.length()):
		if i>0 and (value.length()-i)%3==0: result+=","
		result+=value[i]
	return ("-" if n<0 else "")+result

func club_selection():
	heading("Choose your organisation","Select one of 60 real clubs. The initial squads are a historical 2026 scenario; ratings, ages, finances and player availability are game estimates.")
	var filter=row(body)
	label_for(filter,"Region",18,MUTED)
	var options:Array=["All"]+League.REGIONS
	select_box(filter,options,options.find(region_filter),func(index):
		region_filter=str(options[index])
		show_page("Overview"))
	var grid=GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",8)
	body.add_child(grid)
	for i in range(League.seed_rows.size()):
		var t:Dictionary=League.seed_rows[i]
		if region_filter!="All" and t.region!=region_filter: continue
		var b=button_for(grid,"%s   %s\n%s · %d OVR" % [t.tag,t.name,t.region,int(t.base)],new_game.bind(i))
		b.custom_minimum_size=Vector2(370,74)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if League.seed_rows.is_empty(): label_for(body,"Roster data could not be loaded.",23,Color("#f28888"))

func new_game(index:int):
	League.fresh(index)
	last_message="Welcome to "+str(League.team().name)+"."
	show_page("Overview")

func overview():
	var t:Dictionary=League.team()
	heading(str(t.name),"Manage your roster, train the team and choose how to play the next fixture.")
	var h=row(body)
	var left=block(h)
	var right=block(h)
	label_for(left,"NEXT MATCH",19,GOLD)
	var opp:int=League.next_opponent()
	if League.data.stage=="Offseason":
		label_for(left,"Season complete",27)
		button_for(left,"Start next season",func():
			League.new_season()
			last_message="New season and academy intake."
			show_page("Overview"))
	elif opp>=0:
		label_for(left,"%s  vs  %s" % [t.tag,League.data.teams[opp].tag],32)
		label_for(left,str(League.data.teams[opp].name),20,MUTED)
		label_for(left,"Game plan: "+str(League.PLANS[League.active_plan()]),18,BLUE)
		var actions=row(left)
		button_for(actions,"Watch 3D match",watch,170)
		button_for(actions,"Instant result",instant,170)
	else:
		label_for(left,"No club fixture this week",26)
		button_for(left,"Advance week",func():
			League.settle_week()
			last_message="Week completed."
			show_page("Overview"))
	label_for(right,"SEASON RECORD",19,GOLD)
	label_for(right,"%d W   /   %d L" % [int(t.wins),int(t.losses)],31)
	label_for(right,"Regional rank  #%d" % (League.standings(str(t.region)).find(int(League.data.club))+1),20)
	if not League.data.champions.is_empty():
		var c:Dictionary=League.data.champions.back()
		text_wrap(right,"Last world champion: "+str(League.data.teams[int(c.team)].name),16)
	var squad_panel=block(body)
	label_for(squad_panel,"STARTING FIVE",19,GOLD)
	var starters=row(squad_panel)
	for id in t.roster:
		var p:Dictionary=League.player(int(id))
		var v=block(starters)
		label_for(v,League.ROLES[int(p.role)],16,BLUE)
		label_for(v,str(p.name),22)
		label_for(v,"%d OVR  ·  %d POT" % [League.overall(p),int(p.potential)],17,MUTED)
	var report=block(body)
	label_for(report,"TRAINING REPORT",19,GOLD)
	if League.data.last_training.is_empty(): label_for(report,"No new improvements this week.",17,MUTED)
	else:
		for entry in League.data.last_training: label_for(report,str(entry),17,TEXT)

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

func squad():
	heading("First team","Tap a player to inspect every role attribute, choose training and set a preferred champion.")
	var t:Dictionary=League.team()
	var lock:bool=not League.data.pending.is_empty()
	for section in ["Starting lineup","Reserves"]:
		label_for(body,section,21,GOLD)
		var ids:Array=t.roster if section=="Starting lineup" else t.bench
		if ids.is_empty(): label_for(body,"No reserves signed.",17,MUTED)
		for raw in ids:
			var id:int=int(raw)
			var p:Dictionary=League.player(id)
			var v=block(body)
			var h=row(v)
			label_for(h,League.ROLES[int(p.role)],19,BLUE)
			var name_button=button_for(h,str(p.name),profile.bind(id),165)
			label_for(h,"%d OVR" % League.overall(p),20,GOLD)
			label_for(h,"%d POT" % int(p.potential),18)
			label_for(h,"%d yrs old  ·  $%s / yr  ·  %d yrs left" % [int(p.age),format_number(int(p.salary)),int(p.years)],16,MUTED)
			expanding(h)
			var renew_btn=button_for(h,"Extend",action.bind("renew",id))
			renew_btn.disabled=lock
			if section=="Reserves":
				var start_btn=button_for(h,"Start",action.bind("promote",id))
				start_btn.disabled=lock
				var release_btn=button_for(h,"Release",action.bind("release",id))
				release_btn.disabled=lock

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

func profile(id:int):
	var p:Dictionary=League.player(id)
	var popup=Window.new()
	popup.title=str(p.name)+"  ·  "+League.ROLES[int(p.role)]
	popup.size=Vector2i(850,560)
	popup.exclusive=true
	popup.unresizable=true
	popup.transient=true
	add_child(popup)
	popup.close_requested.connect(popup.queue_free)
	var root=MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: root.add_theme_constant_override("margin_"+edge,18)
	popup.add_child(root)
	var v=VBoxContainer.new()
	root.add_child(v)
	label_for(v,"%s  /  %d OVR  /  %d POT" % [p.name,League.overall(p),int(p.potential)],24,GOLD)
	label_for(v,"%s  ·  %s" % [League.ROLES[int(p.role)],p.trainer],17,MUTED)
	var h=row(v)
	var common=block(h)
	var special=block(h)
	label_for(common,"CORE ATTRIBUTES",19,GOLD)
	label_for(special,"ROLE ATTRIBUTES",19,GOLD)
	for k in League.COMMON: attribute_line(common,str(k),int(p.ratings[k]))
	for k in League.SPECIAL[int(p.role)]: attribute_line(special,str(k),int(p.ratings[k]))
	var st:Dictionary=p.stats
	label_for(v,"Career: %d games  ·  %d/%d/%d KDA  ·  %d CS  ·  %d wards" % [int(st.games),int(st.kills),int(st.deaths),int(st.assists),int(st.cs),int(st.wards)],17)
	if int(p.team)==int(League.data.club) and League.data.pending.is_empty():
		var selectors=row(v)
		label_for(selectors,"Train:",16)
		var skills:Array=League.COMMON+League.SPECIAL[int(p.role)]
		select_box(selectors,skills,skills.find(p.training),func(i):
			p.training=skills[i]
			League.save_game())
		label_for(selectors,"Champion:",16)
		var champs:Array=League.CHAMPS[int(p.role)]
		select_box(selectors,champs,champs.find(p.champion),func(i):
			p.champion=champs[i]
			League.save_game())
	button_for(v,"Close",popup.queue_free)
	popup.popup_centered()

func attribute_line(parent:Node,k:String,value:int):
	var h=row(parent)
	var l=label_for(h,k,16)
	l.custom_minimum_size.x=168
	var progress=ProgressBar.new()
	progress.custom_minimum_size=Vector2(120,12)
	progress.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	progress.show_percentage=false
	progress.max_value=100
	progress.value=value
	h.add_child(progress)
	label_for(h,str(value),17,GOLD if value>=90 else TEXT)

func market(academy:bool):
	heading("Academy intake" if academy else "Free agents","Eight annual prospects. Sign, train and promote your future stars." if academy else "Sign available players into your bench and promote them into the starting five. Availability is for this historical game scenario.")
	var filters=row(body)
	var options:Array=["All roles"]+League.ROLES
	select_box(filters,options,market_role+1,func(index):
		market_role=index-1
		show_page(page))
	expanding(filters)
	if academy:
		var b=button_for(filters,"Reroll intake (1 per year)",func():
			last_message=League.reroll_youth()
			show_page(page))
		b.disabled=bool(League.data.rerolled) or not League.data.pending.is_empty()
	var ids:Array=League.data.youth if academy else League.data.market
	var sorted:Array=ids.duplicate()
	sorted.sort_custom(func(a,b): return League.overall(League.player(int(a)))>League.overall(League.player(int(b))))
	for raw in sorted:
		var id:int=int(raw)
		var p:Dictionary=League.player(id)
		if market_role>=0 and int(p.role)!=market_role: continue
		var v=block(body)
		var h=row(v)
		label_for(h,League.ROLES[int(p.role)],18,BLUE)
		button_for(h,str(p.name),profile.bind(id),180)
		label_for(h,"%d OVR" % League.overall(p),20,GOLD)
		label_for(h,"%d POT" % int(p.potential),18)
		label_for(h,"Age %d   ·   $%s / year" % [int(p.age),format_number(int(p.salary))],17,MUTED)
		expanding(h)
		var sign_btn=button_for(h,"Sign • $%s" % format_number(int(p.salary)*2/10),action.bind("sign",id))
		sign_btn.disabled=not League.data.pending.is_empty()
	if ids.is_empty(): label_for(body,"No players available.",20,MUTED)

func training():
	heading("Development centre","Training is processed each week. Trainer traits and age influence attribute gains; potential limits growth.")
	for raw in League.team().roster+League.team().bench:
		var id:int=int(raw)
		var p:Dictionary=League.player(id)
		var v=block(body)
		var h=row(v)
		button_for(h,str(p.name),profile.bind(id),155)
		label_for(h,League.ROLES[int(p.role)],17,BLUE)
		label_for(h,"%d / %d" % [League.overall(p),int(p.potential)],20,GOLD)
		label_for(h,str(p.trainer),17,MUTED)
		expanding(h)
		var keys:Array=League.COMMON+League.SPECIAL[int(p.role)]
		var o=select_box(h,keys,keys.find(p.training),func(index):
			p.training=keys[index]
			League.save_game())
		o.disabled=not League.data.pending.is_empty()
		label_for(v,"Current target: %s (%d)" % [p.training,int(p.ratings[p.training])],16)

func tactics():
	heading("Match strategy","Use a global game plan or save an opponent-specific approach. Role ratings affect laning, farming, vision, ganks, teamfights and objective contests.")
	var v=block(body)
	label_for(v,"DEFAULT TEAM PLAN",20,GOLD)
	var descriptions:Array=["Flexible, even approach across the map.","Fight early and pressure lanes.","Trade early pressure for stronger late fights.","Prioritise vision, dragons, Baron and Smite.","Play around top-lane side pressure.","Protect and enable the ADC in fights.","Prioritise mid-lane control and roaming."]
	for i in range(League.PLANS.size()):
		var h=row(v)
		var b=button_for(h,("✓  " if int(League.data.plan)==i else "")+League.PLANS[i],func():
			if League.data.pending.is_empty():
				League.data.plan=i
				League.save_game()
				show_page("Tactics"),220)
		b.disabled=not League.data.pending.is_empty()
		label_for(h,descriptions[i],18,MUTED)
	var opp:int=League.next_opponent()
	if opp>=0:
		var o=block(body)
		label_for(o,"PLAN FOR "+str(League.data.teams[opp].name),20,GOLD)
		var choices:Array=["Use default"]+League.PLANS
		var choice=select_box(o,choices,int(League.data.opponent_plans.get(str(opp),-1))+1,func(i):
			if i==0: League.data.opponent_plans.erase(str(opp))
			else: League.data.opponent_plans[str(opp)]=i-1
			League.save_game())
		choice.disabled=not League.data.pending.is_empty()

func standings():
	heading("Regional standings","The top two teams in each league and the four best third-place teams qualify for the 16-team world playoffs.")
	var h=row(body)
	var options:Array=["All"]+League.REGIONS
	select_box(h,options,options.find(region_filter),func(i):
		region_filter=str(options[i])
		show_page("Standings"))
	var v=block(body)
	var head=row(v)
	for name in ["#","CLUB","LEAGUE","WINS","LOSSES","WIN %"]:
		var l=label_for(head,name,16,GOLD)
		l.custom_minimum_size.x=270 if name=="CLUB" else 110
	for i in range(League.standings(region_filter).size()):
		var id:int=int(League.standings(region_filter)[i])
		var t:Dictionary=League.data.teams[id]
		var line=row(v)
		var values:Array=[str(i+1),str(t.name),str(t.region),str(int(t.wins)),str(int(t.losses)),"%.1f%%" % (100.0*float(t.wins)/maxi(1,int(t.wins)+int(t.losses)))]
		for j in range(values.size()):
			var l=label_for(line,values[j],18,GOLD if id==int(League.data.club) else TEXT)
			l.custom_minimum_size.x=270 if j==1 else 110
	if League.data.stage=="World playoffs":
		label_for(body,"WORLD PLAYOFFS",24,GOLD)
		for pair in League.data.playoff:
			label_for(body,"%s  vs  %s" % [League.data.teams[int(pair[0])].name,League.data.teams[int(pair[1])].name],19)

func history():
	heading("Match history","Recorded matches and individual box scores.")
	var shown:int=0
	for r in League.data.history:
		if int(r.a)!=int(League.data.club) and int(r.b)!=int(League.data.club): continue
		var v=block(body)
		var a:Dictionary=League.data.teams[int(r.a)]
		var b:Dictionary=League.data.teams[int(r.b)]
		var h=row(v)
		label_for(h,"%d · %s · Week %d" % [int(r.year),r.stage,int(r.week)+1],16,MUTED)
		label_for(h,"%s %d – %d %s" % [a.tag,int(r.kills[0]),int(r.kills[1]),b.tag],23)
		label_for(h,"WIN" if int(r.winner)==int(League.data.club) else "LOSS",19,BLUE if int(r.winner)==int(League.data.club) else Color("#e88b88"))
		expanding(h)
		button_for(h,"Box score",box_score.bind(r))
		shown+=1
		if shown>=40: break
	if shown==0: label_for(body,"No matches played yet.",20,MUTED)

func box_score(r:Dictionary):
	var popup=Window.new()
	popup.title="Match box score"
	popup.size=Vector2i(940,510)
	popup.exclusive=true
	popup.transient=true
	add_child(popup)
	popup.close_requested.connect(popup.queue_free)
	var margin=MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,16)
	popup.add_child(margin)
	var v=VBoxContainer.new()
	margin.add_child(v)
	label_for(v,"%s vs %s  ·  %d min" % [League.data.teams[int(r.a)].name,League.data.teams[int(r.b)].name,int(r.duration)],23,GOLD)
	var columns=row(v)
	for side in range(2):
		var panel=block(columns)
		label_for(panel,"BLUE SIDE" if side==0 else "RED SIDE",20,BLUE if side==0 else Color("#ef8b8b"))
		for p in r.players[side]:
			label_for(panel,"%s  ·  %s" % [p.name,p.champion],18)
			label_for(panel,"%d/%d/%d  ·  %d CS  ·  %d wards  ·  %s dmg" % [int(p.kills),int(p.deaths),int(p.assists),int(p.cs),int(p.wards),format_number(int(p.damage))],16,MUTED)
	button_for(v,"Close",popup.queue_free)
	popup.popup_centered()
