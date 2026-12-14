extends Node3D

# Original, low-poly 3D MOBA arena. The visuals replay the seeded game events.
const BLUE=Color("#42b9ed")
const RED=Color("#ec5359")
const GOLD=Color("#dfba70")
const WHITE=Color("#eaf1f5")
const BG=Color("#081822")
const PATHS=[
	[Vector3(-17,0,17),Vector3(-17,0,-16),Vector3(17,0,-16)],
	[Vector3(-17,0,17),Vector3(17,0,-17)],
	[Vector3(-17,0,17),Vector3(17,0,17),Vector3(17,0,-17)]
]
const CAMPS=[Vector3(-10,0,6),Vector3(-10,0,-6),Vector3(-5,0,10),Vector3(10,0,-6),Vector3(10,0,6),Vector3(5,0,-10)]
const ROLE_COLORS=[Color("#b5a17b"),Color("#55ae70"),Color("#a27bec"),Color("#e4be62"),Color("#79daca")]
var mats:Dictionary={}
var camera:Camera3D
var camera_mode:int=0
var result:Dictionary={}
var timeline:Array=[]
var at:int=0
var elapsed:float=0
var anim_time:float=0
var speed:float=2
var playing:bool=true
var ended:bool=false
var side_colors:Array=[BLUE,RED]
var towers:Array=[[],[]]
var nexuses:Array=[]
var champs:Array=[[],[]]
var destinations:Array=[[],[]]
var nameplates:Array=[[],[]]
var minions:Array=[]
var orbs:Array=[]
var jungle_crystals:Array=[]
var local_rng=RandomNumberGenerator.new()
var clock:Label
var score:Label
var objectives:Label
var headline:Label
var plan_label:Label
var stat_labels:Array=[[],[]]
var play_btn:Button
var finish_btn:Button
var camera_btn:Button
var progress:ProgressBar
var event_panel:PanelContainer
var timeline_label:Label
var own_tag:String=""
var opp_tag:String=""
var active_lane:int=1
var target_focus:Vector3=Vector3.ZERO
var map_root:Node3D

func _ready():
	if League.data.is_empty():
		get_tree().call_deferred("change_scene_to_file","res://Main.tscn")
		return
	if League.pending_match.is_empty(): League.pending_match=League.data.get("pending",{}).duplicate(true)
	if League.pending_match.is_empty():
		get_tree().call_deferred("change_scene_to_file","res://Main.tscn")
		return
	result=League.pending_match.result
	timeline=result.timeline
	own_tag=str(League.team().tag)
	opp_tag=str(League.data.teams[int(League.pending_match.opponent)].tag)
	local_rng.seed=64937
	build_world()
	build_hud()
	if timeline.is_empty():
		complete_view()
	else:
		apply_frame(0,true)

func material(c:Color,glow:bool=false)->StandardMaterial3D:
	var key:String=str(c)+str(glow)
	if mats.has(key): return mats[key]
	var m=StandardMaterial3D.new()
	m.albedo_color=c
	m.roughness=0.82
	if glow:
		m.emission_enabled=true
		m.emission=c
		m.emission_energy_multiplier=0.75
	mats[key]=m
	return m

func mesh(parent:Node3D,m:Mesh,pos:Vector3,color:Color,glow:bool=false)->MeshInstance3D:
	var n=MeshInstance3D.new()
	n.mesh=m
	n.material_override=material(color,glow)
	parent.add_child(n)
	n.position=pos
	return n

func box(parent:Node3D,pos:Vector3,size:Vector3,color:Color)->MeshInstance3D:
	var b=BoxMesh.new()
	b.size=size
	return mesh(parent,b,pos,color)

func cylinder(parent:Node3D,pos:Vector3,radius:float,height:float,color:Color,top:float=-1,glow:bool=false)->MeshInstance3D:
	var m=CylinderMesh.new()
	m.bottom_radius=radius
	m.top_radius=radius if top<0 else top
	m.height=height
	m.radial_segments=8
	return mesh(parent,m,pos,color,glow)

func crystal(parent:Node3D,pos:Vector3,radius:float,height:float,color:Color)->Node3D:
	var n=Node3D.new()
	parent.add_child(n)
	n.position=pos
	cylinder(n,Vector3(0,height*0.25,0),radius,height*0.5,color,0.0,true)
	cylinder(n,Vector3(0,-height*0.25,0),0.0,height*0.5,color,radius,true)
	return n

func sphere(parent:Node3D,pos:Vector3,radius:float,color:Color,glow:bool=false)->MeshInstance3D:
	var m=SphereMesh.new()
	m.radius=radius
	m.height=radius*2
	m.radial_segments=8
	m.rings=4
	return mesh(parent,m,pos,color,glow)

func strip(a:Vector3,b:Vector3,width:float,y:float,color:Color,parent:Node3D):
	var d:Vector3=b-a
	var center:Vector3=(a+b)*0.5
	center.y=y
	var n=box(parent,center,Vector3(d.length(),0.11,width),color)
	n.rotation.y=-atan2(d.z,d.x)

func path_point(lane:int,p:float)->Vector3:
	var path:Array=PATHS[lane]
	var v:float=clampf(p,0.0,1.0)*float(path.size()-1)
	var i:int=mini(path.size()-2,int(floor(v)))
	return Vector3(path[i]).lerp(Vector3(path[i+1]),v-float(i))

func distance_to_path(p:Vector3)->float:
	var best:float=100
	for lane in PATHS:
		for i in range(lane.size()-1):
			var a:Vector3=lane[i]
			var b:Vector3=lane[i+1]
			var d:Vector3=b-a
			var t:float=clampf((p-a).dot(d)/d.length_squared(),0.0,1.0)
			best=minf(best,p.distance_to(a+d*t))
	return best

func build_world():
	map_root=Node3D.new()
	add_child(map_root)
	var world=WorldEnvironment.new()
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#08121a")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#b8c5ba")
	env.ambient_light_energy=0.72
	world.environment=env
	add_child(world)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-56,-38,0)
	sun.light_energy=1.25
	sun.shadow_enabled=true
	add_child(sun)
	box(map_root,Vector3(0,-0.65,0),Vector3(43,1,43),Color("#183325"))
	box(map_root,Vector3(0,-0.13,0),Vector3(41,0.23,41),Color("#304b2e"))
	# River valley, pale stone lanes and elevated bank edges.
	strip(Vector3(-20,0,-20),Vector3(20,0,20),4.4,0.04,Color("#244a4b"),map_root)
	strip(Vector3(-20,0,-20),Vector3(20,0,20),2.8,0.07,Color("#326b77"),map_root)
	for lane in PATHS:
		for i in range(lane.size()-1):
			strip(lane[i],lane[i+1],3.7,0.08,Color("#53634b"),map_root)
			strip(lane[i],lane[i+1],2.65,0.15,Color("#9a9981"),map_root)
	for side in range(2):
		var base:Vector3=Vector3(-17,0,17) if side==0 else Vector3(17,0,-17)
		var c:Color=side_colors[side]
		box(map_root,base+Vector3(0,0.14,0),Vector3(7.5,0.42,7.5),Color("#56616a"))
		cylinder(map_root,base+Vector3(0,0.55,0),2.15,0.45,Color("#8b9b9e"),1.85)
		nexuses.append(crystal(map_root,base+Vector3(0,1.65,0),0.9,2.4,c))
		for lane in range(3):
			var p:Vector3=path_point(lane,0.15 if side==0 else 0.85)
			var inhibitor=crystal(map_root,p+Vector3(0,0.9,0),0.43,1.2,c)
			inhibitor.rotation.y=lane*0.6
			var lane_towers:Array=[]
			for tier in range(3):
				var t:float=0.37-float(tier)*0.10
				var position:Vector3=path_point(lane,t if side==0 else 1.0-t)
				lane_towers.append(build_turret(position,c))
			towers[side].append(lane_towers)
	# Rocky jungle ridges and dense original conifer clusters.
	for i in range(165):
		var p=Vector3(local_rng.randf_range(-18,18),0,local_rng.randf_range(-18,18))
		if distance_to_path(p)<2.8 or absf(p.x-p.z)<3.1: continue
		var near_camp:bool=false
		for camp in CAMPS:
			if p.distance_to(camp)<2.0: near_camp=true
		if near_camp: continue
		if local_rng.randf()<0.72:
			tree(p,local_rng.randf_range(0.65,1.35))
		else:
			var rock=sphere(map_root,p+Vector3(0,0.45,0),local_rng.randf_range(0.5,1.15),Color("#66736b"))
			rock.scale=Vector3(1.0,0.8,1.25)
	for camp in CAMPS:
		cylinder(map_root,Vector3(camp)+Vector3(0,0.12,0),1.25,0.25,Color("#687365"),1.05)
		var gem=crystal(map_root,Vector3(camp)+Vector3(0,0.75,0),0.35,1.05,Color("#b79b69"))
		jungle_crystals.append(gem)
	build_pit(Vector3(-6,0,-6),Color("#bd8ce6"),"BARON")
	build_pit(Vector3(6,0,6),Color("#e7a456"),"DRAGON")
	for i in range(36):
		var p=Vector3(local_rng.randf_range(-19,19),0.22,local_rng.randf_range(-19,19))
		if distance_to_path(p)>1.9: continue
		var tile=box(map_root,p,Vector3(0.8,0.04,0.35),Color("#b1ae98"))
		tile.rotation.y=local_rng.randf_range(0,TAU)
	for side in range(2):
		for role in range(5):
			var champ=make_champion(side,role)
			champs[side].append(champ)
			destinations[side].append(Vector3.ZERO)
		for lane in range(3):
			for i in range(4):
				var m=make_minion(side)
				minions.append({"node":m,"side":side,"lane":lane,"offset":float(i)*0.035})
	camera=Camera3D.new()
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=48
	camera.current=true
	position_camera()

func build_turret(pos:Vector3,c:Color)->Node3D:
	var n=Node3D.new()
	map_root.add_child(n)
	n.position=pos
	cylinder(n,Vector3(0,0.23,0),0.85,0.46,Color("#78868b"),0.70)
	cylinder(n,Vector3(0,0.91,0),0.48,1.22,Color("#77858b"),0.35)
	cylinder(n,Vector3(0,1.58,0),0.63,0.32,Color("#adb7b9"),0.48)
	crystal(n,Vector3(0,2.08,0),0.37,0.92,c)
	return n

func tree(pos:Vector3,s:float):
	var n=Node3D.new()
	map_root.add_child(n)
	n.position=pos
	n.scale=Vector3.ONE*s
	cylinder(n,Vector3(0,0.62,0),0.15,1.24,Color("#504a3b"))
	cylinder(n,Vector3(0,1.38,0),0.84,1.6,Color("#244c38"),0.0)
	cylinder(n,Vector3(0,2.06,0),0.6,1.42,Color("#326046"),0.0)

func build_pit(pos:Vector3,c:Color,title:String):
	cylinder(map_root,pos+Vector3(0,0.14,0),2.1,0.32,Color("#6a7470"),1.85)
	for i in range(9):
		var theta:float=float(i)*TAU/10.0
		var p:Vector3=pos+Vector3(cos(theta)*2.1,0.68,sin(theta)*2.1)
		var stone=sphere(map_root,p,0.62,Color("#77827a"))
		stone.scale.y=1.5
	var monster=Node3D.new()
	map_root.add_child(monster)
	monster.position=pos
	sphere(monster,Vector3(0,0.84,0),0.67,c)
	crystal(monster,Vector3(0,1.5,0),0.35,0.85,c)
	var tag=Label3D.new()
	tag.text=title
	tag.font_size=28
	tag.pixel_size=0.025
	tag.modulate=c
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	tag.outline_size=6
	tag.position=Vector3(0,2.2,0)
	monster.add_child(tag)

func make_champion(side:int,role:int)->Node3D:
	var n=Node3D.new()
	map_root.add_child(n)
	var color:Color=side_colors[side]
	cylinder(n,Vector3(0,0.08,0),0.63,0.09,color,0.63,true)
	cylinder(n,Vector3(-0.15,0.25,0),0.115,0.43,Color("#263440"),0.10)
	cylinder(n,Vector3(0.15,0.25,0),0.115,0.43,Color("#263440"),0.10)
	var torso=cylinder(n,Vector3(0,0.65,0),0.28 if role==0 or role==4 else 0.22,0.6,ROLE_COLORS[role],0.25)
	sphere(n,Vector3(0,1.09,0),0.19,Color("#c9bea6"))
	var shoulder=box(n,Vector3(0.0,0.9,0.03),Vector3(0.63,0.17,0.35),color)
	if role==0:
		box(n,Vector3(0.40,0.64,0),Vector3(0.14,0.86,0.15),Color("#ddd9bc"))
		box(n,Vector3(-0.38,0.64,0),Vector3(0.2,0.63,0.55),Color("#8fa7af"))
	elif role==1:
		box(n,Vector3(0.42,0.57,0),Vector3(0.13,0.72,0.13),Color("#bfc8a0"))
	elif role==2:
		cylinder(n,Vector3(0.39,0.74,0),0.055,1.0,Color("#b9a2c6"))
		crystal(n,Vector3(0.39,1.36,0),0.18,0.43,ROLE_COLORS[role])
	elif role==3:
		box(n,Vector3(0.39,0.70,0.06),Vector3(0.13,0.15,0.85),Color("#d4bb7e"))
	else:
		crystal(n,Vector3(0.38,0.96,0),0.19,0.52,ROLE_COLORS[role])
	var tag=Label3D.new()
	tag.font_size=28
	tag.outline_size=7
	tag.pixel_size=0.022
	tag.modulate=WHITE
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	tag.position=Vector3(0,1.67,0)
	tag.no_depth_test=true
	n.add_child(tag)
	nameplates[side].append(tag)
	return n

func make_minion(side:int)->Node3D:
	var n=Node3D.new()
	map_root.add_child(n)
	cylinder(n,Vector3(0,0.23,0),0.16,0.4,side_colors[side],0.11)
	sphere(n,Vector3(0,0.49,0),0.105,Color("#d1c9a7"))
	return n

func hud_panel(parent:Node,position:Vector2,size:Vector2,fill:Color=BG)->PanelContainer:
	var p=PanelContainer.new()
	p.position=position
	p.size=size
	var s=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=Color("#395060")
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.content_margin_left=10
	s.content_margin_right=10
	s.content_margin_top=6
	s.content_margin_bottom=6
	p.add_theme_stylebox_override("panel",s)
	parent.add_child(p)
	return p

func hud_label(parent:Node,value:String,size:int,color:Color=WHITE)->Label:
	var l=Label.new()
	l.text=value
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l

func hud_button(parent:Node,value:String,action:Callable,width:int=100)->Button:
	var b=Button.new()
	b.text=value
	b.custom_minimum_size=Vector2(width,40)
	b.add_theme_font_size_override("font_size",17)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func build_hud():
	var layer=CanvasLayer.new()
	add_child(layer)
	var base=Control.new()
	layer.add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var top=hud_panel(base,Vector2(12,9),Vector2(1256,91),Color("#0c202dea"))
	var v=VBoxContainer.new()
	top.add_child(v)
	var h=HBoxContainer.new()
	h.alignment=BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	hud_label(h,own_tag,27,BLUE)
	score=hud_label(h,"0   –   0",32,WHITE)
	hud_label(h,opp_tag,27,RED)
	clock=hud_label(h,"00:00",24,GOLD)
	var mid=HBoxContainer.new()
	mid.alignment=BoxContainer.ALIGNMENT_CENTER
	v.add_child(mid)
	objectives=hud_label(mid,"Gold   •   Turrets   •   Dragons   •   Baron",18)
	plan_label=hud_label(mid,"",15,Color("#9fb2bf"))
	# Two compact spectator scoreboard columns; the central area stays clear.
	for side in range(2):
		var p=hud_panel(base,Vector2(12 if side==0 else 1054,111),Vector2(214,282),Color("#0a1a25de"))
		var column=VBoxContainer.new()
		p.add_child(column)
		hud_label(column,own_tag if side==0 else opp_tag,20,side_colors[side])
		for role in range(5):
			var title=hud_label(column,"",17,WHITE)
			var line=hud_label(column,"",14,Color("#9fb2bf"))
			stat_labels[side].append([title,line])
	# Event strip above control bar.
	event_panel=hud_panel(base,Vector2(230,583),Vector2(820,65),Color("#0c202de8"))
	var ev=VBoxContainer.new()
	event_panel.add_child(ev)
	headline=hud_label(ev,"Match begins",23,GOLD)
	timeline_label=hud_label(ev,"Event-driven broadcast simulation",15,Color("#a1b4bd"))
	var footer=hud_panel(base,Vector2(12,657),Vector2(1256,54),Color("#0c202df4"))
	var controls=HBoxContainer.new()
	footer.add_child(controls)
	play_btn=hud_button(controls,"Pause",toggle_play,110)
	hud_button(controls,"1×",set_speed.bind(1.0),60)
	hud_button(controls,"2×",set_speed.bind(2.0),60)
	hud_button(controls,"4×",set_speed.bind(4.0),60)
	camera_btn=hud_button(controls,"Broadcast",switch_camera,130)
	hud_button(controls,"Instant result",skip,145)
	progress=ProgressBar.new()
	progress.custom_minimum_size=Vector2(200,24)
	progress.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	progress.show_percentage=false
	progress.max_value=maxi(1,timeline.size()-1)
	controls.add_child(progress)
	finish_btn=hud_button(controls,"Return to club",return_to_club,160)
	finish_btn.disabled=true

func apply_frame(index:int,first:bool=false):
	if timeline.is_empty(): return
	at=clampi(index,0,timeline.size()-1)
	var f:Dictionary=timeline[at]
	var minutes:int=int(f.time)/60
	clock.text="%02d:00" % minutes
	score.text="%d   –   %d" % [int(f.kills[0]),int(f.kills[1])]
	objectives.text="GOLD %.1fk / %.1fk    •    TURRETS %d / %d    •    DRAGONS %d / %d    •    BARON %d / %d" % [float(f.gold[0])/1000,float(f.gold[1])/1000,int(f.towers[0]),int(f.towers[1]),int(f.dragons[0]),int(f.dragons[1]),int(f.barons[0]),int(f.barons[1])]
	plan_label.text=""
	var label_prefix:String=""
	if int(f.side)>=0: label_prefix=(own_tag if int(f.side)==0 else opp_tag)+"  ·  "
	headline.text=label_prefix+str(f.event)
	headline.modulate=side_colors[int(f.side)] if int(f.side)>=0 else GOLD
	timeline_label.text="Laning phase" if minutes<14 else ("Mid-game rotations" if minutes<25 else "Late-game teamfights")
	progress.value=at
	active_lane=int(f.lane)
	for side in range(2):
		for lane in range(3):
			for tier in range(3):
				towers[side][lane][tier].visible=tier>=int(f.lane_towers[1-side][lane])
		for role in range(5):
			var p:Dictionary=f.players[side][role]
			var titles:Array=stat_labels[side][role]
			titles[0].text="%s  %s" % [p.name,p.champion]
			titles[0].text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			titles[0].custom_minimum_size.x=190
			titles[1].text="%d/%d/%d  ·  CS %d  ·  W %d" % [int(p.kills),int(p.deaths),int(p.assists),int(p.cs),int(p.wards)]
			nameplates[side][role].text=str(p.champion)
			var location:Vector3=role_location(side,role,f,minutes)
			destinations[side][role]=location
			if first: champs[side][role].position=location
	if at==timeline.size()-1:
		complete_view()

func role_location(side:int,role:int,f:Dictionary,minute:int)->Vector3:
	var lane:int=0 if role==0 else (1 if role==2 else 2)
	var sign:float=1.0 if side==0 else -1.0
	var offset:float=0.06*sign
	var pressure:float=float(f.pressure[lane])
	var p:Vector3=path_point(lane,0.5-offset+pressure*0.09)
	if minute<1: p=path_point(lane,0.04 if side==0 else 0.96)
	if role==1:
		p=CAMPS[(minute+side*3)%CAMPS.size()]
	if role==4: p+=Vector3(-0.7*sign,0,0.9*sign)
	var kind:String=str(f.kind)
	if kind in ["fight","dragon","baron","gank","nexus"]:
		var focus:Vector3=Vector3.ZERO
		if kind=="dragon": focus=Vector3(6,0,6)
		elif kind=="baron": focus=Vector3(-6,0,-6)
		elif kind=="nexus": focus=Vector3(16,0,-16) if int(f.side)==0 else Vector3(-16,0,16)
		elif int(f.lane)<3: focus=path_point(int(f.lane),0.5)
		if kind!="gank" or role==1 or lane==int(f.lane):
			p=focus+Vector3(-sign*1.1+float(role-2)*0.5,0,sign*1.3+float(role%2)*0.7)
			target_focus=focus
	elif int(f.lane)<3: target_focus=path_point(int(f.lane),0.5)
	p.y=0.27
	return p

func position_camera():
	if camera==null: return
	if camera_mode==0:
		camera.position=Vector3(10,41,38)
		camera.size=48
		camera.look_at(Vector3.ZERO,Vector3.UP)
	elif camera_mode==1:
		camera.position=Vector3(0,60,0.01)
		camera.size=44
		camera.look_at(Vector3.ZERO,Vector3.FORWARD)
	else:
		camera.position=target_focus+Vector3(9,18,17)
		camera.size=24
		camera.look_at(target_focus,Vector3.UP)

func switch_camera():
	camera_mode=(camera_mode+1)%3
	camera_btn.text=["Broadcast","Overhead","Action focus"][camera_mode]
	position_camera()

func toggle_play():
	if ended: return
	playing=not playing
	play_btn.text="Pause" if playing else "Play"

func set_speed(value:float):
	speed=value

func skip():
	if timeline.is_empty(): complete_view()
	else: apply_frame(timeline.size()-1)

func complete_view():
	ended=true
	playing=false
	var winner:int=int(result.get("winner",0))
	if winner>=0 and winner<2 and nexuses.size()==2: nexuses[1-winner].visible=false
	headline.text=("VICTORY" if winner==0 else "DEFEAT")+"  •  "+(own_tag if winner==0 else opp_tag)+" destroys the Nexus"
	timeline_label.text="%d minutes  ·  %d–%d kills  ·  Full box score available in History" % [int(result.get("duration",0)),int(result.kills[0]),int(result.kills[1])]
	play_btn.disabled=true
	finish_btn.disabled=false

func return_to_club():
	if not ended: return
	League.finish_pending()
	get_tree().change_scene_to_file("res://Main.tscn")

func _process(delta:float):
	if timeline.is_empty() or camera==null: return
	anim_time+=delta
	for side in range(2):
		for role in range(5):
			var n:Node3D=champs[side][role]
			var dest:Vector3=destinations[side][role]
			var d:Vector3=dest-n.position
			if d.length()>0.1:
				n.rotation.y=lerp_angle(n.rotation.y,atan2(d.x,d.z),minf(delta*8,1))
				n.position=n.position.lerp(dest,minf(delta*4.8,1))
	for item in minions:
		var side:int=int(item.side)
		var p:float=fmod(anim_time*0.065+float(item.offset),0.48)
		if side==1: p=1.0-p
		var point:Vector3=path_point(int(item.lane),p)
		item.node.position=point+Vector3(0.25 if side==0 else -0.25,0.25,0.25)
	for i in range(jungle_crystals.size()): jungle_crystals[i].rotation.y=anim_time*0.6+i
	if camera_mode==2: position_camera()
	if playing and not ended:
		elapsed+=delta*speed
		if elapsed>=1.15:
			elapsed=0.0
			apply_frame(at+1)
