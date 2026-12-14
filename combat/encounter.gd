extends Node3D

const Sequence=preload("res://combat/sequence.gd")
const Court=preload("res://combat/court.gd")
const Agent=preload("res://combat/avatars.gd")
const Guardian=preload("res://combat/guardian.gd")
const Effects=preload("res://combat/effects.gd")
const S=preload("res://ui/skin.gd")
const Crest=preload("res://ui/crest.gd")
const TEAM=Effects.TEAM
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const POSITIONS=[Vector3(3.76,0,-.09),Vector3(2.26,0,3.98),Vector3(5.45,0,-4.11),Vector3(7.91,0,.22),Vector3(5.63,0,3.97)]
var fighters:Array=[]
var guardians:Dictionary={}
var guardian
var camera:Camera3D
var court
var fx
var screen:Control
var labels:Array=[]
var totals:Array=[]
var title:Label
var status:Label
var health:ProgressBar
var track:ProgressBar
var names:Array
var log_data:Dictionary={}
var objective:bool=false
var initial_kills:Array=[]
var cursor:float=0
var active:bool=false
var current_index:int=-2
var log_panel:Control
signal resume_requested
signal jump_requested(time:float)

func build(units:Array,tags:Array):
	names=tags
	court=Court.new()
	add_child(court)
	court.build()
	for i in range(10):
		var body=Agent.new()
		add_child(body)
		body.build(units[i],int(i/5))
		fighters.append(body)
	for kind in ["dragon","baron"]:
		var boss=Guardian.new()
		add_child(boss)
		boss.build(kind)
		boss.visible=false
		boss.position=Vector3(0,0,-1.465)
		guardians[kind]=boss
	camera=Camera3D.new()
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=11.8
	camera.current=false
	var key=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-32,148,0)
	key.light_color=Color("#b5c6fd")
	key.light_energy=.42
	add_child(key)
	var layer:=CanvasLayer.new()
	layer.layer=3
	add_child(layer)
	screen=Control.new()
	screen.theme=S.game_theme()
	layer.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var stage=Control.new()
	stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stage.clip_contents=true
	S.pos(screen,stage,0,0,1280,641)
	fx=Effects.new()
	S.pos(stage,fx,0,0,1280,641)
	S.fade(screen,0,0,1280,159,Color("#040c19e5"),Color("#05122200"))
	S.fade(screen,0,503,1280,138,Color("#040c1900"),Color("#050f1dff"))
	var band=S.panel_at(screen,10,9,1260,74,Color("#041222f2"),Color("#928059"))
	for side in range(2):
		var left:int=0 if side==0 else 904
		var shade:Color=TEAM[side]
		S.fade(band,left+1,1,354,72,Color(shade,.21) if side==0 else Color(shade,.0),Color(shade,.0) if side==0 else Color(shade,.21),false)
		Crest.place(band,names[side],left+(16 if side==0 else 279),5,64)
		S.text_at(band,names[side],left+90,8,175,31,24,shade,S.BOLD,HORIZONTAL_ALIGNMENT_LEFT if not side else HORIZONTAL_ALIGNMENT_RIGHT)
		S.text_at(band,"BLUE SIDE" if side==0 else "RED SIDE",left+90,38,175,27,17,S.MUTED,S.NUMBER,HORIZONTAL_ALIGNMENT_LEFT if not side else HORIZONTAL_ALIGNMENT_RIGHT)
		totals.append(S.text_at(band,"",left+(242 if not side else 8),6,103,59,39,S.TEXT,S.NUMBER,CENTER))
	S.panel_at(band,350,13,1,48,S.LINE)
	S.panel_at(band,909,13,1,48,S.LINE)
	title=S.text_at(band,"",365,1,530,38,24,S.GOLD,S.title(2),CENTER)
	status=S.text_at(band,"",368,36,524,26,18,S.TEXT,S.BOLD,CENTER)
	health=ProgressBar.new()
	health.show_percentage=false
	S.pos(band,health,432,64,396,5)
	# Keep the latest two impacts large enough to read on a phone.
	for i in range(2):
		var card=S.panel_at(screen,15+i*628,548,622,84,Color("#071828f5"),Color("#38566b"))
		var portrait=S.role_art(card,0,1,1,73,82)
		var neutral=S.picture(card,S.BADGE,11,16,52,52,S.GOLD)
		var bar=S.panel_at(card,74,1,3,82,S.LINE,Color.TRANSPARENT,0)
		var who=S.text_at(card,"",90,5,278,33,20,S.TEXT)
		var spell=S.text_at(card,"",90,36,279,39,23,S.GOLD)
		var on_target=S.text_at(card,"",370,7,232,31,18,S.MUTED,S.BODY,HORIZONTAL_ALIGNMENT_RIGHT)
		var outcome=S.text_at(card,"",370,38,232,35,22,S.TEXT,S.NUMBER,HORIZONTAL_ALIGNMENT_RIGHT)
		labels.append([card,portrait,bar,who,spell,on_target,outcome,neutral])
	track=ProgressBar.new()
	track.show_percentage=false
	S.pos(screen,track,17,536,1246,5)
	close()

func start(frame:Dictionary,prev:Dictionary):
	log_data=Sequence.build(frame,prev)
	if log_data.is_empty(): return
	initial_kills=prev.kills.duplicate()
	objective=log_data.kind!="fight"
	guardian=guardians.get(log_data.kind)
	for b in guardians.values(): b.visible=b==guardian
	var where:String=log_data.kind.capitalize()+" pit" if objective else ["Top lane","Mid lane","Bot lane","River"][clampi(int(log_data.lane),0,3)]
	title.text="%02d:00   /   %s"%[int(log_data.time)/60,where if objective else "Teamfight"]
	health.visible=objective
	health.max_value=log_data.hp[10]
	health.add_theme_stylebox_override("fill",S.box(Color("#ee8654") if log_data.kind=="dragon" else Color("#bc90ff"),Color.TRANSPARENT,2,0,0))
	status.text=where
	track.max_value=log_data.duration
	fx.log_data=log_data
	current_index=-2
	active=true
	visible=true
	screen.visible=true
	camera.current=true
	seek(0)

func close():
	close_log()
	active=false
	visible=false
	screen.visible=false
	camera.current=false

func close_log():
	if is_instance_valid(log_panel):
		screen.remove_child(log_panel)
		log_panel.queue_free()
	log_panel=null

func open_log():
	close_log()
	var shade:=ColorRect.new()
	shade.color=Color("#010710c7")
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	log_panel=S.pos(screen,shade,0,0,1280,720)
	var sheet=S.panel_at(shade,70,42,1140,635,Color("#071525fa"),Color("#987e4e"))
	sheet.mouse_filter=Control.MOUSE_FILTER_STOP
	S.text_at(sheet,"Fight log",28,9,290,61,31,S.GOLD,S.title())
	S.text_at(sheet,"Tap a cast to replay it.",314,17,521,42,19,S.MUTED,S.BODY)
	S.touch(sheet,"Back to fight",func(): resume_requested.emit(),901,13,211,52,"arrow-left",true)
	var headings=["TIME","CASTER","ABILITY","TARGET","IMPACT"]
	for i in range(5):
		S.text_at(sheet,headings[i],[31,128,396,612,887][i],73,170,28,17,S.GOLD,S.NUMBER)
	var scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone=10
	S.pos(sheet,scroll,19,108,1102,508)
	var rows=VBoxContainer.new()
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",6)
	scroll.add_child(rows)
	if current_index<0:
		S.text_at(sheet,"The first cast is still in flight.",156,268,837,61,24,S.TEXT,S.BOLD,CENTER)
	for j in range(current_index,-1,-1):
		var c:Dictionary=log_data.casts[j]
		var btn:=Button.new()
		btn.custom_minimum_size=Vector2(1031,58)
		rows.add_child(btn)
		btn.pressed.connect(request_cast.bind(float(c.hit)-float(c.duration)-.16))
		var tone:Color=TEAM[int(c.src/5)] if c.src<10 else S.GOLD
		S.panel_at(btn,0,6,3,46,tone,Color.TRANSPARENT,0)
		S.text_at(btn,"%.2f s"%float(c.hit),12,2,91,54,18,S.MUTED,S.NUMBER)
		S.text_at(btn,unit_label(c.src),109,2,259,54,20,tone)
		S.text_at(btn,c.title,377,2,208,54,20,Sequence.PALETTE[c.fx].lightened(.31))
		S.text_at(btn,unit_label(c.dst),593,2,268,54,18,S.TEXT,S.BODY)
		var label:="%d damage"%int(c.amount)
		if int(c.amount)<0: label="+%d %s"%[-int(c.amount),"shield" if c.fx=="guard" else "health"]
		if c.ko: label="Secured" if c.dst==10 else "Takedown"
		S.text_at(btn,label,868,2,151,54,19,S.GOLD if c.ko else S.TEXT)
		S.picture(btn,S.icon("refresh-cw"),1036,18,22,22,S.MUTED)

func request_cast(time:float):
	jump_requested.emit(maxf(0,time))

func advance(seconds:float)->bool:
	seek(cursor+seconds)
	return cursor>=log_data.duration

func unit_label(index:int)->String:
	if index==10: return log_data.kind.capitalize()
	var p:Dictionary=log_data.units[index]
	return p.name+"   /   "+p.champion

func show_feed(index:int):
	if current_index==index: return
	current_index=index
	for k in range(2):
		var row:Array=labels[k]
		var j:=index-1+k
		row[0].visible=j>=0
		if j<0: continue
		var c:Dictionary=log_data.casts[j]
		var side:=int(c.src/5)
		var hue:Color=S.GOLD if side>1 else TEAM[side]
		var accent:Color=Sequence.PALETTE[c.fx].lightened(.31)
		row[7].visible=c.src==10
		row[1].visible=c.src!=10
		if c.src!=10:
			var texture:AtlasTexture=row[1].texture
			texture.region.position.x=roundf(S.FACES.get_width()/5.0*(int(c.src)%5+.5)-texture.region.size.x/2)
		row[2].add_theme_stylebox_override("panel",S.box(hue,Color.TRANSPARENT,0))
		row[3].text=unit_label(c.src)
		var font_size:=20
		while font_size>16 and S.BOLD.get_string_size(row[3].text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>273:
			font_size-=1
		row[3].add_theme_font_size_override("font_size",font_size)
		row[3].add_theme_color_override("font_color",hue.lightened(.22))
		row[4].text=c.title
		row[4].add_theme_color_override("font_color",accent)
		row[5].text=unit_label(c.dst)
		row[6].text="%d DAMAGE" % int(c.amount)
		if int(c.amount)<0:
			row[6].text="+%d %s"%[-int(c.amount),"SHIELD" if c.fx=="guard" else "HEALTH"]
		if c.ko:
			row[6].text="%s   /   %s"%[names[side],"SECURED" if c.dst==10 else "TAKEDOWN"]
		row[6].add_theme_color_override("font_color",S.GOLD if c.ko else S.TEXT)
		row[0].modulate=Color(1,1,1,.84 if k==0 else 1)

func seek(t:float):
	cursor=clampf(t,0.0,float(log_data.duration))
	track.value=cursor
	var elapsed:=cursor
	var fraction:float=elapsed/log_data.duration
	var move_in:=smoothstep(.0,1.08,elapsed)
	var focus:=Vector3(.34*sin(fraction*TAU),.51,0)
	camera.position=focus+Vector3(.98*sin(fraction*PI+.17),11.06,20.5)
	camera.look_at(focus,Vector3.UP)
	camera.size=11.95+(1.0-move_in)*1.37-.25*fraction
	# Ease toward the secured objective once the final hit has landed.
	var finish:=smoothstep(float(log_data.duration)-1.77,float(log_data.duration)-.6,elapsed)
	if objective: camera.size-=finish*.36
	var current:Array=log_data.hp.duplicate()
	var down:Array=[]
	var cast_power:Array=[]
	var impacts:Array=[]
	var to:Array=[]
	var numbers:=initial_kills.duplicate()
	for i in range(11):
		down.append(-1.0)
		cast_power.append(0.0)
		impacts.append(0.0)
		to.append(-1)
	var index:=-1
	fx.visible_hits=[]
	for c in log_data.casts:
		var age:float=elapsed-c.hit
		if age< -1.08: break
		if age>=0:
			index+=1
			current[c.dst]=c.after
			if c.ko:
				down[c.dst]=age
				if c.dst!=10: numbers[int(c.src/5)]+=1
		if age>=-float(c.duration) and age<.98: fx.visible_hits.append(c)
		if age>=-1.08 and age<.14:
			var swing:float=smoothstep(-1.08,-.604,age)*(1.0-smoothstep(-.123,.14,age))
			if swing>cast_power[c.src]:
				cast_power[c.src]=swing
				to[c.src]=int(c.dst)
		if age>=0 and age<.265: impacts[c.dst]=sin(age*PI/.265)
	show_feed(index)
	for s in range(2): totals[s].text=str(int(numbers[s]))
	if objective:
		health.value=current[10]
		status.text="%s   /   %s HP"%[str(current[10]),str(log_data.hp[10])]
		if current[10]==0: status.text="%s secured %s" % [names[log_data.side],str(log_data.kind).capitalize()]
	else:
		var a:int=numbers[0]-initial_kills[0]
		var b:int=numbers[1]-initial_kills[1]
		var lane:String=["Top lane","Mid lane","Bot lane","River"][clampi(int(log_data.lane),0,3)]
		status.text="%s    •    %d – %d this fight" % [lane,a,b]
	var points:Array=[]
	for i in range(10):
		var role:=i%5
		var dir:=1.0 if i<5 else -1.0
		var spot:Vector3=POSITIONS[role]
		if not objective:
			spot.x-=[2.1,.19,.63,.64,.21][role]
			spot.z+=[-.47,-.39,.31,-.34,-.03][role]
		spot.x+=1.46*(1-move_in)+.183*cos(elapsed*1.969+i*3)
		spot.z+=.296*sin(elapsed*1.714+i)
		spot.x*=-dir
		points.append(spot)
	points.append(Vector3(0,0,-1.465))
	# Project the moving hand, centre of mass and head independently.
	fx.base=[]
	fx.hitbox=[]
	fx.emitters=[]
	fx.heads=[]
	fx.lamps=[]
	fx.time=elapsed
	fx.down=down
	fx.vitality=current
	for pos in court.lamps: fx.lamps.append(camera.unproject_position(pos))
	for i in range(10):
		var actor=fighters[i]
		var dir:=1.0 if i<5 else -1.0
		var home:Vector3=points[i]
		var aim:Vector3=points[to[i]] if int(to[i])>=0 else Vector3(0,0,home.z*.61)
		var facing:=clampf(atan2(absf(aim.x-home.x),aim.z-home.z),.49,1.42)
		var movement:float=cast_power[i]
		var dash:float=(.99 if i%5<2 else .32)*movement
		if to[i]>=0 and i%5<2 and not objective:
			dash=minf(home.distance_to(aim)*.295,1.48)*movement
		actor.position=home+home.direction_to(aim)*dash-Vector3.RIGHT*dir*.182*impacts[i]
		actor.rotation.y=lerp_angle(dir*1.04,dir*facing,movement)
		actor.pose(elapsed,movement,maxf(.13,1-move_in+movement*.37),impacts[i],maxf(0,down[i]))
		fx.base.append(camera.unproject_position(actor.position))
		fx.hitbox.append(camera.unproject_position(actor.position+Vector3.UP*actor.height))
		fx.emitters.append(camera.unproject_position(actor.hand.global_position))
		fx.heads.append(camera.unproject_position(actor.position+Vector3.UP*actor.height*2.365))
	if objective:
		guardian.pose(elapsed,cast_power[10],impacts[10],maxf(0,down[10]))
		fx.base.append(camera.unproject_position(guardian.position))
		fx.hitbox.append(camera.unproject_position(guardian.position+Vector3(0,1.72,.45)))
		fx.emitters.append(camera.unproject_position(guardian.muzzle.global_position))
	fx.queue_redraw()
