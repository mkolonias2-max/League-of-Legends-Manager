extends Node3D

# Original, low-poly 3D MOBA arena. The visuals replay the seeded game events.
const Encounter=preload("res://combat/encounter.gd")
const SECONDS_PER_MINUTE=3.45
const SPEEDS=[.5,1.0,2.0,4.0]
const S=preload("res://ui/skin.gd")
const Crest=preload("res://ui/crest.gd")
const MUTED=S.MUTED
const TEXT=S.TEXT
const BLUE=Color("#6edaff")
const RED=Color("#ff8588")
const GOLD=S.GOLD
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
var speed:float=1.0
var hud:Control
var study
var replay_btn:Button
var scene_btn:Button
var log_btn:Button
var resume_after_log:bool=false
var scene_index:int=-1
var previous_scene:int=-1
var reviewing:bool=false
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
var objective_lines:Array=[]
var headline:Label
var speed_keys:Array=[]
var skip_btn:Button
var stat_labels:Array=[[],[]]
var play_btn:Button
var finish_btn:Button
var camera_btn:Button
var progress:ProgressBar
var event_panel:Panel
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
		study=Encounter.new()
		add_child(study)
		study.build(result.players[0]+result.players[1],[own_tag,opp_tag])
		study.resume_requested.connect(close_log)
		study.jump_requested.connect(jump_to_cast)
		camera.current=true

func material(c:Color,glow:bool=false)->StandardMaterial3D:
	var key:String=str(c)+str(glow)
	if mats.has(key): return mats[key]
	var m=StandardMaterial3D.new()
	m.albedo_color=c
	m.roughness=0.82
	if glow:
		m.emission_enabled=true
		m.emission=c
		m.emission_energy_multiplier=0.49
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

# One draw call per material for the small stones, river glints and low shrubs.
func scenery_batch(model:Mesh,tint:Color,poses:Array,glow:bool=false):
	if poses.is_empty(): return
	var scatter=MultiMesh.new()
	scatter.transform_format=MultiMesh.TRANSFORM_3D
	scatter.mesh=model
	scatter.instance_count=poses.size()
	for i in range(poses.size()): scatter.set_instance_transform(i,poses[i])
	var batch=MultiMeshInstance3D.new()
	batch.multimesh=scatter
	batch.material_override=material(tint,glow)
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_root.add_child(batch)

func dress_board():
	var scatter_rng=RandomNumberGenerator.new()
	scatter_rng.seed=9881
	var stones=[[],[],[]]
	var shrubs=[[],[],[]]
	var waves=[]
	# Path segments sit just above the base strip. The small gaps expose the mortar.
	for lane in PATHS:
		for i in range(lane.size()-1):
			var a:Vector3=lane[i]
			var edge:Vector3=lane[i+1]-a
			var count:int=roundi(edge.length()/1.08)
			var angle:float=-atan2(edge.z,edge.x)
			var normal:Vector3=edge.normalized().cross(Vector3.UP)
			for k in range(count):
				var center:Vector3=a+edge*(k+.5)/count
				for sign in [-1,1]:
					var pos:Vector3=center+normal*(sign*.62)+Vector3.UP*.213
					var basis=Basis(Vector3.UP,angle) * Basis.from_scale(Vector3(edge.length()/count-.042,.04,1.19))
					stones[scatter_rng.randi_range(0,2)].append(Transform3D(basis,pos))
	var base_box=BoxMesh.new()
	for i in range(3): scenery_batch(base_box,[Color("#68706b"),Color("#7b7f77"),Color("#737972")][i],stones[i])
	for i in range(1440):
		var pos=Vector3(scatter_rng.randf_range(-20,20),0,scatter_rng.randf_range(-20,20))
		if distance_to_path(pos)<2.06: continue
		var river:float=absf(pos.x-pos.z)
		if river<1.6:
			var size=Vector3(scatter_rng.randf_range(.2,.82),.018,.046)
			waves.append(Transform3D(Basis(Vector3.UP,-PI/4) * Basis.from_scale(size),pos+Vector3.UP*.14))
			continue
		if river<3 or absf(pos.x)+absf(pos.z)>36: continue
		var height=scatter_rng.randf_range(.22,1.12)
		var rot=Basis(Vector3.UP,scatter_rng.randf_range(0,TAU))
		var shape=rot * Basis.from_scale(Vector3(height*.8,height*.55,height))
		shrubs[scatter_rng.randi_range(0,2)].append(Transform3D(shape,pos+Vector3.UP*.11))
	scenery_batch(base_box,Color("#41b8c5"),waves,true)
	var bush=SphereMesh.new()
	bush.radial_segments=5
	bush.rings=2
	for i in range(3): scenery_batch(bush,[Color("#1a4a40"),Color("#305545"),Color("#316451")][i],shrubs[i])
	# Inlaid rim of the floating board.
	for sign in [-1.0,1.0]:
		box(map_root,Vector3(0,-.04,21*sign),Vector3(42.15,.18,.14),Color("#c79b57"))
		box(map_root,Vector3(21*sign,-.04,0),Vector3(.14,.18,42.15),Color("#c79b57"))
	for side in range(2):
		var b:Vector3=Vector3(-17,0,17) if side==0 else Vector3(17,0,-17)
		var hue:Color=side_colors[side]
		cylinder(map_root,b+Vector3.UP*.38,3.55,.1,hue.darkened(.32),3.49)
		cylinder(map_root,b+Vector3.UP*.45,3.26,.1,Color("#20374a"),3.2)
		cylinder(map_root,b+Vector3.UP*.53,2.4,.08,Color("#d3ae70"),2.37)
		for i in range(8):
			var u:float=TAU*i/8.0
			var offset=Vector3(cos(u)*2.85,.56,sin(u)*2.85)
			var notch=box(map_root,b+offset,Vector3(.42,.1,.23),hue)
			notch.rotation.y=-u

func build_world():
	map_root=Node3D.new()
	add_child(map_root)
	var world=WorldEnvironment.new()
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#081829")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#9ab6de")
	env.ambient_light_energy=0.51
	world.environment=env
	add_child(world)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-56,-38,0)
	sun.light_energy=0.81
	sun.light_color=Color("#fff2dd")
	sun.shadow_enabled=true
	add_child(sun)
	box(map_root,Vector3(0,-0.65,0),Vector3(43,1,43),Color("#142b3a"))
	box(map_root,Vector3(0,-0.13,0),Vector3(41,0.23,41),Color("#214339"))
	# River valley, pale stone lanes and elevated bank edges.
	strip(Vector3(-20,0,-20),Vector3(20,0,20),4.4,0.04,Color("#13525b"),map_root)
	strip(Vector3(-20,0,-20),Vector3(20,0,20),2.8,0.07,Color("#157c8a"),map_root)
	for lane in PATHS:
		for i in range(lane.size()-1):
			strip(lane[i],lane[i+1],3.7,0.08,Color("#344342"),map_root)
			strip(lane[i],lane[i+1],2.65,0.15,Color("#404844"),map_root)
	for side in range(2):
		var base:Vector3=Vector3(-17,0,17) if side==0 else Vector3(17,0,-17)
		var c:Color=side_colors[side]
		box(map_root,base+Vector3(0,0.14,0),Vector3(7.5,0.42,7.5),Color("#2e4356"))
		cylinder(map_root,base+Vector3(0,0.55,0),2.15,0.45,Color("#63798c"),1.85)
		nexuses.append(crystal(map_root,base+Vector3(0,2.25,0),1.0,3.0,c))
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
	dress_board()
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
	cylinder(n,Vector3(0,0.23,0),0.85,0.46,Color("#41586a"),0.70)
	cylinder(n,Vector3(0,0.91,0),0.48,1.22,Color("#2b3d51"),0.35)
	cylinder(n,Vector3(0,1.58,0),0.63,0.32,Color("#d5a967"),0.48)
	crystal(n,Vector3(0,2.08,0),0.37,0.92,c)
	return n

func tree(pos:Vector3,s:float):
	var n=Node3D.new()
	map_root.add_child(n)
	n.position=pos
	n.scale=Vector3.ONE*s
	cylinder(n,Vector3(0,0.62,0),0.15,1.24,Color("#504a3b"))
	cylinder(n,Vector3(0,1.38,0),0.84,1.6,Color("#104338"),0.0)
	cylinder(n,Vector3(0,2.06,0),0.6,1.42,Color("#1c5943"),0.0)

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
	tag.font_size=34
	tag.pixel_size=0.027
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
	tag.font_size=34
	tag.outline_size=7
	tag.pixel_size=0.026
	tag.modulate=side_colors[side].lightened(.38)
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	tag.position=Vector3(0,1.98,0)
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

func build_hud():
	var layer=CanvasLayer.new()
	add_child(layer)
	var canvas=Control.new()
	canvas.theme=S.game_theme()
	layer.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud=Control.new()
	canvas.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var base=hud
	base.mouse_filter=Control.MOUSE_FILTER_IGNORE
	S.fade(base,0,0,1280,180,Color("#030b16ee"),Color("#030b1600"))
	S.fade(base,0,508,1280,212,Color("#030b1600"),Color("#030b16fb"))
	# Mirror the two teams around the match clock.
	for side in range(2):
		var tag=own_tag if side==0 else opp_tag
		var shade:Color=side_colors[side]
		var header=S.panel_at(base,16+741*side,13,507,79,Color("#081728f5"))
		S.fade(header,1,1,505,77,Color(shade,.21) if side==0 else Color(shade,.02),Color(shade,.02) if side==0 else Color(shade,.21),false)
		S.panel_at(header,0,77,507,2,shade,Color.TRANSPARENT,0)
		Crest.place(header,tag,13 if side==0 else 428,6,66)
		var align=HORIZONTAL_ALIGNMENT_LEFT if side==0 else HORIZONTAL_ALIGNMENT_RIGHT
		var dx=87 if side==0 else 11
		S.text_at(header,tag+"    /    "+str(result.plans[side]).to_upper(),dx,5,410,31,20,shade,S.NUMBER,align)
		var counters=S.text_at(header,"",dx,36,410,34,20,WHITE,S.NUMBER,align)
		objective_lines.append(counters)
		var column=S.panel_at(base,16+1016*side,106,232,389,Color("#061523ee"),Color(shade,.44))
		S.text_at(column,"BLUE SIDE" if side==0 else "RED SIDE",15,5,130,33,18,shade,S.NUMBER)
		S.text_at(column,"K / D / A",129,5,90,33,16,MUTED,S.NUMBER,HORIZONTAL_ALIGNMENT_RIGHT)
		for role in range(5):
			var y=40+role*69
			S.panel_at(column,10,y,212,1,Color("#284150"),Color.TRANSPARENT,0)
			S.role_art(column,role,11,y+9,41,51)
			var title=S.text_at(column,"",62,y+2,91,25,17,WHITE)
			var pick=S.text_at(column,"",62,y+22,158,23,16,S.ROLES[role],S.BODY)
			var line=S.text_at(column,"",62,y+42,166,21,15,MUTED,S.BODY)
			var kda=S.text_at(column,"",149,y+2,74,25,17,shade,S.NUMBER,HORIZONTAL_ALIGNMENT_RIGHT)
			stat_labels[side].append([title,pick,line,kda])
	var center=S.panel_at(base,531,10,218,87,Color("#051322fd"),GOLD)
	score=S.text_at(center,"",5,0,208,51,39,TEXT,S.NUMBER,HORIZONTAL_ALIGNMENT_CENTER)
	clock=S.text_at(center,"",7,47,204,30,23,GOLD,S.NUMBER,HORIZONTAL_ALIGNMENT_CENTER)
	event_panel=S.panel_at(base,252,557,776,79,Color("#061422ee"),Color("#876943"))
	headline=S.text_at(event_panel,"",13,3,750,41,23,Color.WHITE,S.BOLD,HORIZONTAL_ALIGNMENT_CENTER)
	timeline_label=S.text_at(event_panel,"",13,41,750,31,18,MUTED,S.BODY,HORIZONTAL_ALIGNMENT_CENTER)
	var controls=S.panel_at(canvas,15,645,1250,66,Color("#071421f7"))
	play_btn=S.touch(controls,"Pause",toggle_play,9,8,121,50,"pause")
	for i in range(SPEEDS.size()):
		var rate:float=SPEEDS[i]
		var label:String="½×" if i==0 else "%d×"%int(rate)
		speed_keys.append(S.touch(controls,label,set_speed.bind(rate),140+i*65,8,60,50))
	set_speed(speed)
	camera_btn=S.touch(controls,"Broadcast",switch_camera,412,8,180,50,"camera")
	replay_btn=S.touch(controls,"Replay",replay_scene,607,8,199,50,"refresh-cw")
	replay_btn.hide()
	scene_btn=S.touch(controls,"Skip scene",finish_scene,412,8,180,50,"chevron-right")
	scene_btn.hide()
	log_btn=S.touch(controls,"Fight log",view_log,1040,8,199,50,"book-open",true)
	log_btn.hide()
	progress=ProgressBar.new()
	progress.show_percentage=false
	progress.max_value=maxi(1,timeline.size()-1)
	progress.step=.01
	S.pos(controls,progress,607,29,210,8)
	skip_btn=S.touch(controls,"Instant result",skip,839,8,190,50,"fast-forward")
	finish_btn=S.touch(controls,"Return to club",return_to_club,1040,8,199,50,"chevron-right",true)
	finish_btn.disabled=true

func apply_frame(index:int,first:bool=false):
	if timeline.is_empty(): return
	at=clampi(index,0,timeline.size()-1)
	var f:Dictionary=timeline[at]
	var minutes:int=int(f.time)/60
	clock.text="%02d:00" % minutes
	score.text="%d   –   %d" % [int(f.kills[0]),int(f.kills[1])]
	for side in range(2):
		objective_lines[side].text="%.1fk gold   /   %d towers   /   %d dragons   /   %d Baron" % [float(f.gold[side])/1000,int(f.towers[side]),int(f.dragons[side]),int(f.barons[side])]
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
			titles[0].text=str(p.name)
			titles[1].text=str(p.champion)
			titles[2].text="%d CS    ·    %d wards" % [int(p.cs),int(p.wards)]
			titles[3].text="%d/%d/%d" % [int(p.kills),int(p.deaths),int(p.assists)]
			nameplates[side][role].text=League.ROLES[role]
			var location:Vector3=role_location(side,role,f,minutes)
			destinations[side][role]=location
			if first or at==timeline.size()-1: champs[side][role].position=location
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
	if role==4: p+=Vector3(-1.6*sign,0,1.8*sign)
	var kind:String=str(f.kind)
	if kind in ["fight","dragon","baron","gank","nexus"]:
		var focus:Vector3=Vector3.ZERO
		if kind=="dragon": focus=Vector3(6,0,6)
		elif kind=="baron": focus=Vector3(-6,0,-6)
		elif kind=="nexus": focus=Vector3(16,0,-16) if int(f.side)==0 else Vector3(-16,0,16)
		elif int(f.lane)<3: focus=path_point(int(f.lane),0.5)
		if kind!="gank" or role==1 or lane==int(f.lane):
			p=focus+Vector3(-sign*1.5+float(role-2)*1.6,0,sign*1.8+sign*float(role%2)*1.8)
			target_focus=focus
	elif int(f.lane)<3: target_focus=path_point(int(f.lane),0.5)
	p.y=0.27
	return p

func position_camera():
	if camera==null: return
	if camera_mode==0:
		camera.position=Vector3(10,27,38)
		camera.size=49
		camera.look_at(Vector3.ZERO,Vector3.UP)
		camera.translate_object_local(Vector3(0,-2.0,0))
	elif camera_mode==1:
		camera.position=Vector3(0,60,0.01)
		camera.size=69
		camera.look_at(Vector3.ZERO,Vector3.FORWARD)
		camera.translate_object_local(Vector3(0,-3.0,0))
	else:
		camera.position=target_focus+Vector3(9,18,17)
		camera.size=19
		camera.look_at(target_focus,Vector3.UP)

func switch_camera():
	camera_mode=(camera_mode+1)%3
	camera_btn.text=["Broadcast","Overhead","Action focus"][camera_mode]
	position_camera()

func toggle_play():
	if ended and (not study or not study.active): return
	playing=not playing
	play_btn.text="Pause" if playing else "Play"
	play_btn.icon=S.icon("pause" if playing else "play")

func set_speed(value:float):
	speed=value
	for i in range(speed_keys.size()):
		var active:bool=speed==SPEEDS[i]
		speed_keys[i].add_theme_stylebox_override("normal",S.box(Color("#185061") if active else S.CARD,S.AQUA if active else S.LINE))

func view_log():
	if not study or not study.active: return
	resume_after_log=playing
	if playing: toggle_play()
	study.open_log()

func close_log():
	study.close_log()
	if resume_after_log and not playing: toggle_play()

func jump_to_cast(moment:float):
	study.close_log()
	study.seek(moment)
	if not playing: toggle_play()

func next_frame():
	if at>=timeline.size()-1: return
	var index:=at+1
	var f:Dictionary=timeline[index]
	if f.has("encounter") or f.kind in ["fight","baron","dragon"]:
		open_scene(index,false)
	else:
		apply_frame(index)

func open_scene(index:int,replay:bool):
	if not study or index<=0 or index>=timeline.size(): return
	study.start(timeline[index],timeline[index-1])
	if not study.active:
		if not replay: apply_frame(index)
		return
	scene_index=index
	previous_scene=index
	reviewing=replay
	hud.hide()
	map_root.hide()
	camera_btn.hide()
	progress.hide()
	scene_btn.show()
	log_btn.show()
	replay_btn.show()
	replay_btn.text="Replay"
	finish_btn.hide()
	skip_btn.disabled=false
	play_btn.disabled=false
	if replay and not playing:
		playing=true
		play_btn.text="Pause"
		play_btn.icon=S.icon("pause")

func leave_scene():
	if not study or not study.active: return
	study.close()
	log_btn.hide()
	camera.current=true
	hud.show()
	map_root.show()
	scene_btn.hide()
	camera_btn.show()
	replay_btn.text="Last fight"
	finish_btn.show()
	position_camera()

func finish_scene():
	if not study or not study.active: return
	leave_scene()
	if not reviewing:
		apply_frame(scene_index)
	elif ended:
		complete_view()
	reviewing=false

func replay_scene():
	if not study: return
	if study.active:
		study.seek(0)
		if not playing:
			playing=true
			play_btn.text="Pause"
			play_btn.icon=S.icon("pause")
	elif previous_scene>0:
		open_scene(previous_scene,true)

func skip():
	leave_scene()
	reviewing=false
	if timeline.is_empty(): complete_view()
	else: apply_frame(timeline.size()-1,true)

func complete_view():
	ended=true
	playing=false
	var winner:int=int(result.get("winner",0))
	if winner>=0 and winner<2 and nexuses.size()==2: nexuses[1-winner].visible=false
	headline.text=("VICTORY" if winner==0 else "DEFEAT")+"  •  "+(own_tag if winner==0 else opp_tag)+" destroys the Nexus"
	timeline_label.text="%d minutes  ·  %d–%d kills  ·  Full box score available in History" % [int(result.get("duration",0)),int(result.kills[0]),int(result.kills[1])]
	skip_btn.disabled=true
	play_btn.disabled=true
	finish_btn.disabled=false

func return_to_club():
	if not ended: return
	League.finish_pending()
	get_tree().change_scene_to_file("res://Main.tscn")

func _process(delta:float):
	if timeline.is_empty() or camera==null: return
	if study and study.active:
		if playing and study.advance(minf(delta,.15)*speed): finish_scene()
		return
	if not playing or ended: return
	anim_time+=delta*speed
	for side in range(2):
		for role in range(5):
			var n:Node3D=champs[side][role]
			var dest:Vector3=destinations[side][role]
			var d:Vector3=dest-n.position
			if d.length()>0.1:
				n.rotation.y=lerp_angle(n.rotation.y,atan2(d.x,d.z),minf(delta*8,1))
				n.position=n.position.lerp(dest,minf(delta*speed*1.72,1))
	for item in minions:
		var side:int=int(item.side)
		var p:float=fmod(anim_time*0.065+float(item.offset),0.48)
		if side==1: p=1.0-p
		var point:Vector3=path_point(int(item.lane),p)
		item.node.position=point+Vector3(0.25 if side==0 else -0.25,0.25,0.25)
	for i in range(jungle_crystals.size()): jungle_crystals[i].rotation.y=anim_time*0.6+i
	if camera_mode==2: position_camera()
	elapsed+=minf(delta,.2)*speed
	if elapsed>=SECONDS_PER_MINUTE:
		elapsed-=SECONDS_PER_MINUTE
		next_frame()
	elif not ended:
		var sec:int=mini(59,int(60.0*elapsed/SECONDS_PER_MINUTE))
		clock.text="%02d:%02d" % [int(timeline[at].time)/60,sec]
		progress.value=at+elapsed/SECONDS_PER_MINUTE
