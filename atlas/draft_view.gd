extends Control
# The manager owns the clock. The match is simulated only after the draft.
const S=preload("res://ui/skin.gd")
const A=preload("res://atlas/ink.gd")
const Crest=preload("res://ui/crest.gd")
const Draft=preload("res://draft.gd")
const C=preload("res://champions.gd")
const Staff=preload("res://staff.gd")
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const PER_PAGE=12
const SPEEDS=[1,2,4]
const COLORS=[Color("#70f4e4"),Color("#ffa083")]
var club
var board:Draft
var clubs:Array
var manual:=false
var paused:=false
var speed_index:=0
var elapsed:=0.0
var selected:=""
var role:=0
var offset:=0
var suggestion:Dictionary={}
var clock:Control
var root_layer:Control
var leaving:=false
var confirming:=false

func _ready():
	board=League.draft_board()
	if not board:
		club.call_deferred("show_page","Overview")
		set_process(false)
		return
	clubs=[League.team(),League.data.teams[League.next_opponent()]]
	manual=bool(League.data.get("draft_manual",false))
	begin_turn()

func waiting()->bool:
	return manual and (board.complete() or board.side()==0)

func _process(delta):
	if paused or waiting() or leaving or confirming or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): return
	var seconds:=4.0 if board.complete() else 3.0
	elapsed+=minf(delta,.25)*(1 if board.complete() else SPEEDS[speed_index])
	if is_instance_valid(clock): clock.size.x=420*clampf(1.0-elapsed/seconds,0.0,1.0)
	if elapsed<seconds: return
	if board.complete(): launch()
	else: step()

func begin_turn():
	elapsed=0.0
	suggestion=board.suggest()
	role=int(suggestion.get("role",0))
	selected=suggestion.get("champion","")
	offset=0
	if not selected.is_empty(): offset=choices().find(selected)/PER_PAGE*PER_PAGE
	render()

func step():
	if leaving or board.complete() or waiting(): return
	if board.advance():
		League.checkpoint(board,manual)
		begin_turn()

func take_over():
	manual=not manual
	paused=false
	League.checkpoint(board,manual)
	begin_turn()

func undo():
	if not board.undo(): return
	manual=true
	paused=false
	League.checkpoint(board,manual)
	begin_turn()

func toggle_pause():
	paused=not paused
	render()

func speed():
	speed_index=(speed_index+1)%SPEEDS.size()
	render()

func launch():
	if leaving or confirming: return
	leaving=true
	League.checkpoint(board,manual)
	club.launch_match()

func back():
	if leaving: return
	leaving=true
	League.checkpoint(board,manual)
	club.show_page("Overview")

func ask_reset():
	confirming=true
	var shade=ColorRect.new()
	shade.color=Color("#010710e8")
	S.pos(self,shade,0,0,1280,720)
	var sheet=A.strip(shade,319,204,642,292,Color("#081831"))
	A.mark(sheet,"corners",0,0,642,292)
	A.words(sheet,"Reset draft?",24,20,590,60,30,A.LIGHT,S.title(1),CENTER)
	A.words(sheet,"Discard all picks and bans and unlock your squad and tactics.",26,93,590,52,20,A.TEXT,S.BODY,CENTER)
	A.button(sheet,"Keep drafting",func():
		shade.queue_free()
		confirming=false,40,190,258,58)
	A.button(sheet,"Reset draft",func():
		leaving=true
		League.reset_draft()
		club.show_page("Overview"),349,190,251,58,"refresh-cw",true)

func choices()->Array:
	return C.pools[role].filter(func(option): return not board.used.has(option))

func set_role(r:int):
	if not board.available(r): return
	role=r
	offset=0
	selected=""
	render()

func choose(option:String):
	if not waiting() or not board.legal(role,option): return
	selected=option
	render()

func page(delta:int):
	offset=clampi(offset+delta*PER_PAGE,0,(choices().size()-1)/PER_PAGE*PER_PAGE)
	render()

func commit():
	if not waiting() or not board.lock(role,selected): return
	League.checkpoint(board,manual)
	begin_turn()

func render():
	if root_layer:
		remove_child(root_layer)
		root_layer.queue_free()
	clock=null
	root_layer=Control.new()
	S.pos(self,root_layer,0,0,1280,720)
	var r:=root_layer
	A.strip(r,0,0,1280,720,Color("#030e26cc"))
	A.mark(r,"bloom",213,-191,852,841,Color(COLORS[maxi(0,board.side())],.105))
	A.button(r,"Back to club",back,24,16,178,51,"arrow-left")
	A.words(r,"Live draft",231,6,278,67,31,A.LIGHT,S.title(2))
	var index:=board.moves.size()
	var status:="Complete" if board.complete() else ("Manual" if manual else "Automatic")
	if paused: status="Paused"
	if League.save_failed: status="Save failed"
	A.cap(r,status,506,17,192,50,A.RED if League.save_failed else A.BLUE,CENTER,21)
	A.cap(r,"%d of 20 locked"%index,743,17,280,50,A.MUTED,CENTER,20)
	A.button(r,"Reset",ask_reset,1087,17,162,49,"refresh-cw")
	A.mark(r,"rule",27,79,1224,4)
	for side in range(2): team_panel(side)
	if waiting() and not board.complete(): selection()
	else: broadcast()
	controls()

func team_panel(side:int):
	var tint:Color=COLORS[side]
	var x:=20 if side==0 else 905
	var panel=A.strip(root_layer,x,94,355,538,Color("#05132bb8"))
	var t:Dictionary=clubs[side]
	var on:=board.side()==side
	if on: A.mark(panel,"corners",0,0,355,538,tint)
	S.fade(panel,2,2,351,80,Color(tint,.16 if on else .06),Color(tint,0))
	Crest.place(panel,t.tag,12,10,57)
	A.words(panel,t.name,78,6,260,35,22,tint)
	var intel:bool=side==0 or Staff.effect(League.data,Staff.ANALYST)>0
	var tactic:String=League.PLANS[board.plans[side]] if intel else "Plan hidden"
	A.words(panel,("You" if side==0 else "Rival")+"   /   "+tactic,79,39,264,27,17,A.MUTED,S.BODY)
	for pos in range(5):
		var player:Dictionary=board.lineups[side][pos]
		var y:=77+pos*72
		var pick:String=board.picks[side][pos]
		var active:bool=on and not board.is_ban() and role==pos
		if active: S.fade(panel,6,y,341,69,Color(tint,.21),Color(tint,0),false)
		A.mark(panel,"mask",16,y+7,53,53,A.ROLE[pos],pos).modulate=Color.WHITE if not pick.is_empty() or active else Color(.6,.7,.87,.78)
		A.cap(panel,League.ROLES[pos],81,y+2,43,30,A.ROLE[pos],HORIZONTAL_ALIGNMENT_LEFT,16)
		A.words(panel,player.name,128,y+2,207,30,18,A.TEXT)
		var message:=pick if pick!="" else ("Choosing…" if active else "Open")
		A.words(panel,message,80,y+31,162,31,20,tint if pick!="" or active else A.MUTED)
		if pick!="": A.cap(panel,C.style(pos,pick),235,y+31,103,30,A.MUTED,HORIZONTAL_ALIGNMENT_RIGHT,15)
		A.strip(panel,81,y+67,253,1,Color(tint,.20))
	A.cap(panel,"Bans     /     %d"%board.bans[side].size(),14,437,139,27,tint)
	A.mark(panel,"rule",147,448,182,4,tint)
	for j in range(5):
		var name_:String=board.bans[side][j] if j<board.bans[side].size() else "—"
		var left:int=13+(j%3)*110+(55 if j>=3 else 0)
		var y:=466+(j/3)*31
		A.mark(panel,"flag",left,y,106,26,Color("#131f34"))
		A.words(panel,name_,left+6,y-2,94,30,16,A.TEXT if name_!="—" else A.MUTED,S.BOLD,CENTER)

func broadcast():
	var r:=root_layer
	var side:=board.side()
	var done:=board.complete()
	var tint:Color=A.LIGHT if done else COLORS[side]
	A.mark(r,"bloom",390,82,500,481,Color(tint,.18))
	var phase:="Draft complete" if done else ("Ban" if board.is_ban() else "Pick")
	if not done: phase=str(clubs[side].tag)+"   /   "+phase
	A.words(r,phase,390,104,500,53,30,tint,S.title(2),CENTER)
	var sub:="Ready to play" if done else ("You control your turns" if manual else "Considering")
	if paused: sub="Clock paused"
	A.cap(r,sub,416,158,448,35,A.MUTED,CENTER,19)
	A.mark(r,"halo",550,207,180,180,tint,role,true)
	if done:
		A.mark(r,"compass",574,231,132,132,A.LIGHT)
	else:
		A.mark(r,"mask",572,229,136,136,A.ROLE[role],role)
		if board.is_ban():
			A.mark(r,"flag",592,332,96,31,Color("#571936"))
			A.cap(r,"Ban",592,332,96,31,Color("#ffb596"),CENTER,19)
	var title:="Ten picks locked" if done else selected
	A.words(r,title,400,398,480,56,35,A.TEXT,S.BOLD,CENTER)
	var caption:String="Press Start match to play." if done else League.ROLES[role]+"     /     "+C.style(role,selected)
	if done and not manual: caption="The match starts automatically."
	A.words(r,caption,407,454,466,33,20,tint,S.BOLD,CENTER)
	var hint:="Undo to revise your last turn." if done else str(C.HINTS[C.style_id(role,selected)])
	A.words(r,hint,403,492,474,37,18,A.MUTED,S.BODY,CENTER)
	A.strip(r,430,542,420,4,A.LINE)
	clock=A.strip(r,430,542,420,4,tint)
	var message:="Opening bans"
	if board.moves.size()>0:
		var last:Dictionary=board.moves.back()
		message=str(clubs[last.side].tag)+(" banned " if last.ban else " locked ")+last.champion
	A.words(r,message,399,562,482,46,21,A.TEXT,S.BOLD,CENTER)

func selection():
	var r:=root_layer
	var ban:=board.is_ban()
	var label:="Ban a champion" if ban else "Choose your pick"
	A.words(r,label,398,91,483,42,27,A.LIGHT,S.title(1),CENTER)
	for i in range(5):
		var b=A.button(r,League.ROLES[i],set_role.bind(i),392+100*i,144,94,46,"",role==i)
		A.disable(b,not board.available(i))
	var pool:=choices()
	for j in range(mini(PER_PAGE,pool.size()-offset)):
		var pick:String=pool[offset+j]
		var x:int=394+(j%3)*166
		var y:int=204+(j/3)*57
		var b=A.button(r,pick,choose.bind(pick),x,y,156,49,"",pick==selected)
		if pick==suggestion.champion: A.mark(b,"rule",49,47,58,4,A.BLUE)
	A.disable(A.button(r,"Prev",page.bind(-1),394,436,115,44,"chevron-left"),offset<=0)
	A.words(r,"%d   /   %d"%[offset/PER_PAGE+1,ceili(float(pool.size())/PER_PAGE)],516,436,250,42,19,A.TEXT,S.BOLD,CENTER)
	A.disable(A.button(r,"Next",page.bind(1),769,436,113,44,"chevron-right"),offset+PER_PAGE>=pool.size())
	var detail:String="Select a champion"
	var hint:="The turquoise line marks the suggested choice."
	if selected!="":
		detail=selected+"   /   "+C.style(role,selected)
		hint=C.HINTS[C.style_id(role,selected)]
	A.words(r,detail,401,488,478,36,22,A.BLUE,S.BOLD,CENTER)
	A.words(r,hint,400,527,480,33,17,A.MUTED,S.BODY,CENTER)
	A.disable(A.button(r,"Lock ban" if ban else "Lock pick",commit,446,570,388,54,"check",true),selected.is_empty())

func controls():
	var r:=root_layer
	A.mark(r,"rule",25,646,1229,4)
	var done:=board.complete()
	A.disable(A.button(r,"Resume" if paused else "Pause",toggle_pause,25,659,153,49,"play" if paused else "pause"),waiting())
	A.disable(A.button(r,"%d×"%SPEEDS[speed_index],speed,194,659,112,49,"fast-forward"),done)
	A.disable(A.button(r,"Step",step,322,659,132,49,"chevron-right"),waiting() or done)
	var mode:="Return to auto" if manual else ("Hold draft" if done else "Take control")
	A.button(r,mode,take_over,471,657,237,53,"sparkles",not manual)
	A.disable(A.button(r,"Undo my turn",undo,723,659,220,49,"arrow-left"),board.previous_own()<0)
	A.button(r,"Start match" if done else "Skip to match",launch,963,657,291,53,"play",done)
