extends Control
# Screen-space light and impact layers anchored to the animated 3D joints.
const Seq=preload("res://combat/sequence.gd")
const S=preload("res://ui/skin.gd")
const ICE=Color("#b9f7ff")
const WHITE=Color("#fffcea")
const DARK=Color("#051123")
const TEAM=[Color("#5edfff"),Color("#ff6869")]
var time:float
var base:Array=[]
var emitters:Array=[]
var hitbox:Array=[]
var heads:Array=[]
var lamps:Array=[]
var vitality:Array=[]
var down:Array=[]
var log_data:Dictionary={}
var bloom:GradientTexture2D
var visible_hits:Array=[]

func _init():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	bloom=GradientTexture2D.new()
	bloom.fill=GradientTexture2D.FILL_RADIAL
	bloom.fill_from=Vector2(.5,.5)
	bloom.fill_to=Vector2(1,.5)
	bloom.width=96
	bloom.height=96
	var grad=Gradient.new()
	grad.offsets=PackedFloat32Array([0.0,.22,.52,.78,1.0])
	grad.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.69),Color(1,1,1,.235),Color(1,1,1,.066),Color(1,1,1,0)])
	bloom.gradient=grad

func halo(p:Vector2,r:float,hue:Color,alpha:float=.77,stretch:float=1.0):
	var size2:=Vector2(r,r*stretch)
	draw_texture_rect(bloom,Rect2(p-size2,size2*2),false,Color(hue,clampf(alpha,0,1)))

func line(a:Vector2,b:Vector2,c:Color,width:float):
	draw_line(a,b,c,maxf(.16,width),true)

func shard(a:Vector2,b:Vector2,c:Vector2,color:Color):
	if absf((b-a).cross(c-a))>.01: draw_colored_polygon(PackedVector2Array([a,b,c]),color)

func oval(p:Vector2,r:float,c:Color,w:float,ratio:float=.48):
	if r<.1: return
	var pts:=PackedVector2Array()
	for i in range(41):
		var a:float=TAU*i/40
		pts.append(p+Vector2(cos(a),sin(a)*ratio)*r)
	draw_polyline(pts,c,maxf(.16,w),true)

func glint(p:Vector2,r:float,hue:Color,alpha:float):
	halo(p,r*3.1,hue,alpha)
	for i in range(4):
		var axis:=Vector2.from_angle(PI*.5*i+.14)
		shard(p-axis.orthogonal()*.121*r,p+axis*r,p+axis.orthogonal()*.121*r,Color(WHITE,alpha))

func sparks(p:Vector2,r:float,hue:Color,u:float,count:int,seed_value:int=1):
	for i in range(count):
		var a:=Vector2.from_angle(i*2.39+seed_value)
		var d:=r*(.43+.56*fposmod(i*1.325+seed_value*.23,1))
		var pt:=p+a*(u*d)+Vector2(0,39*u*u-25*u)
		line(pt,pt+a*d*.102,Color(WHITE.lerp(hue,.45),1-u),2.6*(1-u))
		if i%4==0: halo(pt,11,hue,1-u)

func fire(a:Vector2,b:Vector2,u:float,power:float):
	var head:=a.lerp(b,pow(u,1.33))
	var delta:=head-a
	var side:=delta.normalized().orthogonal()
	var hot:=Color("#ff5c12")
	var gold:=Color("#ffbc29")
	var start:float=0 if power>1.3 else maxf(0,1-174/maxf(1,delta.length()))
	for i in range(22):
		var f:=lerpf(start,1.0,(i+1)/22.0)
		var radius:=power*lerpf(8,21,f)
		var pos:=a.lerp(head,f)+side*noise(i)*radius*.46
		var up:=Vector2.UP*(.33+.36*noise(i+9)+.42*absf(sin(i+time*11)))*radius*2.57
		halo(pos,radius*2.45,hot,.51)
		shard(pos+side*radius*.78,pos+up+delta.normalized()*radius*.27,pos-side*radius*.55,Color("#ff6418be"))
		draw_circle(pos,radius*(.42+.193*noise(13+i)),Color(gold,.84))
		halo(pos+up*.37,radius*.94,gold,.78)
		if i%2: line(pos,pos+up*.48,Color(WHITE,.79),2.4)
		var ember:=pos+Vector2(8*noise(i+4),-19-absf(noise(i))*radius*2.64)
		line(ember,ember+Vector2(3,-6),gold,1.78)
	halo(head,48*power,gold,.8)
	draw_circle(head,8.5*power,WHITE)

func noise(index:int)->float:
	return sin(index*125.27+time*17.0)

func frost(p:Vector2,u:float):
	var fade:=1.0-smoothstep(.57,1,u)
	var r:=smoothstep(.0,.35,u)*83
	halo(p,r*1.8,Color("#277dff"),fade*.91,.72)
	for i in range(8):
		var angle:float=i*PI/4+.14
		var dir:=Vector2(cos(angle),sin(angle)*.5)
		var pos:=p+dir*r
		line(p,pos,Color(ICE,.77*fade),2.2)
		for k in [-1,1]:
			line(p.lerp(pos,.65),p.lerp(pos,.82)+dir.orthogonal()*k*11,Color(ICE,fade),1.7)
		var mid:=p+dir*r*.76
		var top:=mid+Vector2(dir.x*.26,-.776-absf(sin(3.47*i))*.39)*r*fade
		var left:=mid+Vector2(-12,-6)
		var right:=mid+Vector2(11,-8)
		var spine:=mid+Vector2(2,-12)
		shard(left,top,mid,Color("#56beff",.82*fade))
		shard(right,top,mid,Color("#e4ffff",.88*fade))
		line(spine,top,Color(WHITE,fade),1.82)
		line(left,top,Color(ICE,fade),1.26)
	for i in range(27):
		var flake:=p+Vector2(sin(15.27*i+time)*119,113*fposmod(time*.77+i*3.628,1)-94)
		draw_circle(flake,1.5+float(i%3)*.51,Color(WHITE,fade))
		if i%6==0: glint(flake,6.6,ICE,fade)

func laser(origin:Vector2,tip:Vector2,u:float,c:Color):
	var flash:float=sin(PI*clampf(u,0,1))
	var dir:=(tip-origin).normalized()
	var normal:=dir.orthogonal()
	var end:=origin.lerp(tip,smoothstep(.0,.41,u))
	var width:float=(.19+.81*flash)*8
	var hue:=c.lerp(Color.WHITE,.39)
	for i in range(6):
		line(origin,end,Color(c,.065+.08*i),width*(6.85-1.11*i))
	line(origin,end,WHITE,width*.62)
	for k in [-1,1]:
		var shift:Vector2=normal*k*width*1.82
		line(origin+shift,end+shift,Color(hue,.78),1.5)
		for i in range(4):
			var p:=origin.lerp(end,fposmod(.238*i+time*1.968,1))+shift*1.7
			line(p,p-dir*19,Color(hue,.82),1.95)
	halo(origin,98,c)
	halo(end,123*flash,c)
	glint(end,47*flash,hue,1.0)

func lightning(a:Vector2,b:Vector2,u:float,c:Color):
	var normal:=(b-a).orthogonal().normalized()
	var last:=a
	for i in range(1,19):
		var t:=float(i)/18.0
		var end:=a.lerp(b,t)+normal*(noise(i)*21*sin(t*PI))
		line(last,end,Color(c,.26),13.3)
		line(last,end,c,6)
		line(last,end,WHITE,2.4)
		if i%4==0:
			var j:=end+normal*noise(i+11)*31
			var h:=j+(b-a)*.06+normal*noise(i+5)*29
			line(end,j,ICE,1.6)
			line(j,h,c,1.7)
		last=end
	halo(b,67,c,.47+.51*u)

func slash(a:Vector2,b:Vector2,u:float,c:Color):
	var dir:=(b-a).normalized()
	var n:=dir.orthogonal()
	var tip:=a.lerp(b,smoothstep(.05,1,u))
	var last:Vector2=tip+n*48-dir*32
	for i in range(1,20):
		var v:float=i/19.0
		var pos:=tip+n*48*(1-2*v)-dir*32*pow(1-2*v,2)
		line(last,pos,Color(c,.37),5+17*sin(v*PI))
		line(last,pos,WHITE,1+6*sin(v*PI))
		if i%3==0: line(pos,pos-dir*47,Color(c,.68),2)
		last=pos

func orb(a:Vector2,b:Vector2,u:float,hue:Color,fx:String):
	var normal:=(b-a).orthogonal().normalized()
	for i in range(17):
		var s:=clampf(u-float(i)*.017,0,1)
		var glow:float=1.0-i/18.0
		var pt:=a.lerp(b,s)+Vector2.UP*38*sin(s*PI)
		halo(pt,29*glow,hue,.7)
		draw_circle(pt,7*glow,Color(WHITE.lerp(hue,.26),glow))
		if fx in ["volley","ice","bloom","tide"]:
			for k in [-1,1]:
				var offset:Vector2=normal*(22+19*sin(s*PI))*k
				draw_circle(pt+offset*maxf(.0,sin(s*PI)),4.82*glow,Color(hue,glow))
		elif i==0:
			glint(pt,22,hue,1)

func erupt(p:Vector2,c:Color,u:float,fx:String):
	var radius:=sqrt(u)*93
	var alpha:=1.0-u
	halo(p,radius*1.7,c,alpha*.71)
	oval(p,radius,c.lerp(Color.WHITE,.21),4.4*alpha)
	oval(p,radius*1.22,Color(c,alpha),2.4*alpha)
	sparks(p,106,c,u,21)
	match fx:
		"ice": frost(p,u)
		"fire":
			for i in range(23):
				var r:=15+9*noise(i)
				var root:=p+Vector2(sin(i*1.681)*radius*.66,noise(i)*radius*.28)
				var tip:=root+Vector2(9*sin(i+time*4.3),-(53+28*noise(i))*alpha)
				shard(root-Vector2.RIGHT*r,root+Vector2.RIGHT*r,tip,Color(c,alpha*.78))
				halo(tip.lerp(root,.51),36,Color("#ffad21"),alpha*.86)
				draw_circle(root,7*alpha,Color("#ffe681",alpha))
		"void","tide","wind":
			for i in range(5):
				var angle:float=time*6+i*1.256
				draw_arc(p,radius*.86+.5,angle,angle+.87,14,Color(WHITE,alpha*.89),maxf(.3,alpha*6),true)
			if fx=="void": draw_circle(p,radius*.64,Color("#100c29",alpha*.91))
		"bloom":
			for i in range(9):
				var root:=p+Vector2.from_angle(i*.7)*radius*.83
				shard(root+Vector2(-6,2),root+Vector2(6,1),root.lerp(p,.24)+Vector2.UP*56*alpha,Color(c,alpha))
		"guard","heal":
			var center:=p+Vector2.UP*39
			halo(center,75,c,alpha)
			draw_arc(center,49,0,TAU,36,Color(c,alpha),maxf(1,4*alpha),true)
			for i in range(6):
				var pt:=center+Vector2(sin(i*2.8)*47,cos(i)*36-50*u)
				line(pt+Vector2.UP*5,pt+Vector2.DOWN*5,Color(WHITE,alpha),2.4)
				line(pt+Vector2.LEFT*5,pt+Vector2.RIGHT*5,Color(WHITE,alpha),2.4)
		"sun","star","smite","beam":
			glint(p,83*alpha,c,alpha*.82)
			glint(p+Vector2.UP*42,64*alpha,c,alpha)

func show_cast(c:Dictionary):
	var fx:String=c.fx
	var hue:Color=Seq.PALETTE[fx]
	var src:int=c.src
	var dst:int=c.dst
	var a:Vector2=emitters[src]
	var b:Vector2=hitbox[dst]
	var age:=time-float(c.hit)
	var progress:=clampf(1.0+age/c.duration,0,1)
	if age<.0:
		halo(a,63,hue,.69)
		glint(a,20,hue,.91)
		if dst!=10:
			oval(base[dst],62-23*progress,Color(hue,.79),2)
		match fx:
			"fire": fire(a,b,progress,1.51 if src==10 else .86)
			"beam": laser(a,b,progress,hue)
			"smite":
				laser(b+Vector2.UP*447,b,progress,hue)
				lightning(a,b,progress,hue)
			"storm":
				if progress>.26: lightning(a,b,progress,hue)
			"cut","wind": slash(a,b,progress,hue)
			_: orb(a,b,progress,hue,fx)
	elif age<.98:
		var u:float=age/.98
		var point:Vector2=base[dst] if dst!=10 else b
		erupt(point,hue,u,fx)
		if age<.24: halo(b,92,hue,.87-age*3)
		if c.ko:
			var top:=point+Vector2.UP*340
			line(point,top,Color(WHITE,.41*(1-u)),16*(1-u))
			halo(point+Vector2.UP*93,68,hue,(1-u)*.74,2.95)
			sparks(point,158,hue,u,32)

func number_label(text:String,p:Vector2,colour:Color,pt:int):
	var at:=p-Vector2(S.NUMBER.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x*.5,0)
	draw_string_outline(S.NUMBER,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,6,Color(DARK,colour.a))
	draw_string(S.NUMBER,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,colour)

func _draw():
	if log_data.is_empty() or heads.size()<10: return
	var dragon:bool=log_data.kind=="dragon"
	var pit:bool=log_data.kind!="fight"
	var light:Color=Color("#ffa046") if dragon else (Color("#b87bff") if pit else Color("#65ebdc"))
	for p in lamps: halo(p,73,light,.53)
	if pit and down[10]<0:
		halo(base[10],222,light,.42,.53)
		for j in range(12):
			var angle:float=j*TAU/12+time*.41
			var pt:Vector2=base[10]+Vector2(119*cos(angle),53*sin(angle))
			glint(pt,4.42+1.65*sin(j*3.51+time*3),light,.73)
			var mark:=PackedVector2Array()
			for k in range(12):
				var u:=angle+k*.035
				mark.append(base[10]+Vector2(119*cos(u),53*sin(u)))
			draw_polyline(mark,Color(light,.71),1.52,true)
	for i in range(48):
		var p:=Vector2(fposmod(i*277.131+sin(time*.99+i)*18,1280),565-fposmod(67*i+time*(28+i%13 if pit else 11+i%6),526))
		halo(p,7 if pit else 5,light.lightened(.4),.46+.33*sin(time+i))
	for i in range(10):
		if down[i]>0: continue
		var hue:Color=TEAM[int(i/5)]
		oval(base[i],29,Color(hue,.76),2.2)
		halo(base[i],56,hue,.35,.41)
	for c in visible_hits: show_cast(c)
	for i in range(10):
		if down[i]>.72: continue
		var str_name:String=log_data.units[i].champion
		var hue:Color=TEAM[int(i/5)]
		var p:Vector2=heads[i]
		var w:float=clampf(S.NUMBER.get_string_size(str_name,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+13,74,142)
		p.x=clampf(p.x,w*.51+8,1272-w*.51)
		p.y=clampf(p.y,109,496)
		draw_rect(Rect2(p.x-w/2,p.y-18,w,29),Color("#061021db"))
		number_label(str_name,p,hue.lightened(.42),17)
		draw_rect(Rect2(p.x-w/2+3,p.y+3,(w-6)*float(vitality[i])/log_data.hp[i],5),hue)
	for c in visible_hits:
		var age:=time-float(c.hit)
		if age<0 or age>.94: continue
		var pos:Vector2=hitbox[c.dst]+Vector2(29*signf(640-hitbox[c.dst].x),-34*age-16)
		var amount:=int(c.amount)
		var label:String="KO" if c.ko and int(c.dst)!=10 else ("+"+str(-amount) if amount<0 else str(amount))
		var hue:Color=Color("#8dffbd") if amount<0 else (S.GOLD if c.ko or amount>400 else WHITE)
		number_label(label,pos,Color(hue,1-smoothstep(.58,.94,age)),31 if c.ko else 23)
