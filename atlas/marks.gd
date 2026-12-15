extends Control
# The management pages use a paper atlas. All marks are drawn in canvas coordinates
# so the illuminated parts and their corresponding touch areas stay aligned.
const SEA=preload("res://atlas/sea.webp")
const MASKS=preload("res://atlas/masks.webp")
const GOLD=Color("#b19a78")
const LIGHT=Color("#d5c6ab")
const BLUE=Color("#90afa8")
const INK=Color("#090a0d")
const CLARET=Color("#752d32")
const LINE=Color("#605445")
const TWILIGHT=Color("#211f22")
const ROLE=[Color("#c6a579"),Color("#91ab97"),Color("#b7a0bb"),Color("#c78471"),Color("#91adb8")]
const STOPS=[Vector2(39,121),Vector2(35,181),Vector2(42,241),Vector2(38,301),Vector2(34,361),Vector2(41,421),Vector2(38,481),Vector2(35,541),Vector2(40,601)]
var shape:String
var tone:Color=GOLD
var value:float=0
var index:int=0
var points:Array=[]
var lit:bool=false
var time:float=0
var stars:Array=[]

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_process(shape in ["rain","orbit","needle","route","halo"])
	if shape=="rain":
		var r=RandomNumberGenerator.new()
		r.seed=86007
		for i in range(135):
			stars.append(Vector3(r.randf()*size.x,r.randf()*size.y,r.randf_range(.62,2.1)))

func _process(delta):
	time+=delta
	queue_redraw()

func line(a:Vector2,b:Vector2,c:Color,w:float=1):
	draw_line(a,b,c,w,true)

func circle(p:Vector2,r:float,c:Color,w:float=1):
	draw_arc(p,r,0,TAU,92,c,w,true)

func diamond(p:Vector2,s:float,c:Color,ratio:float=1):
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*s,p+Vector2.RIGHT*s*ratio,p+Vector2.DOWN*s,p+Vector2.LEFT*s*ratio]),c)

func star(p:Vector2,r:float,c:Color):
	var v:=PackedVector2Array()
	for i in range(8):
		var radius:=r if i%2==0 else .19*r
		v.append(p+Vector2.from_angle(PI*i/4)*radius)
	draw_colored_polygon(v,c)

func tile(path:PackedVector2Array,fill:Color,stroke:Color,width:float=1.0):
	if fill.a>.01: draw_colored_polygon(path,fill)
	if stroke.a>.01:
		path.append(path[0])
		draw_polyline(path,stroke,width,true)

func ellipse(p:Vector2,radius:Vector2,hue:Color,angle:float=0.0):
	var v:=PackedVector2Array()
	for i in range(121): v.append(p+(Vector2.from_angle(i*TAU/120.0)*radius).rotated(angle))
	draw_polyline(v,hue,1.05,true)

func ticks(p:Vector2,r:float,n:int,ink:Color,phase:float=0):
	for i in range(n):
		var dir:=Vector2.from_angle(TAU*i/n+phase)
		line(p+dir*r,p+dir*(r+ (6.2 if i%5==0 else 2.5)),ink,1.45 if i%5==0 else .93)

func medallion(p:Vector2,r:float):
	var colour:Color=ROLE[index]
	draw_circle(p,r+3.45,INK,true,-1,true)
	var xy:=PackedVector2Array()
	var uv:=PackedVector2Array()
	# Anchor on the eyes rather than on the tall ornamental collars.
	var img:Vector2=MASKS.get_size()
	for i in range(64):
		var d:=Vector2.from_angle(i*TAU/64)
		xy.append(p+d*(r-1.42))
		uv.append(Vector2((index+.5)/5.0,.452)+d*(img.x/5.0-8)/2.0/img)
	draw_polygon(xy,PackedColorArray([Color.WHITE]),uv,MASKS)
	circle(p,r-1,colour,1.65)
	circle(p,r+2.6,GOLD,1.0)
	if r>45:
		circle(p,r+7,Color(colour,.51))
		for k in range(4): diamond(p+Vector2.from_angle(PI*.5*k)*(r+7),4.3,LIGHT,.78)

func medal(p:Vector2,r:float):
	draw_circle(p,r,INK,true,-1,true)
	circle(p,r,tone,1.2)
	circle(p,r-4,Color(tone,.54))
	var phase:=index%5
	if phase==0:
		draw_circle(p,r-8,tone,true,-1,true)
	elif phase==4:
		circle(p,r-8,tone,1.2)
	else:
		var path:=PackedVector2Array()
		var amount:=float(phase-2)*.62
		for j in range(33): path.append(p+Vector2.from_angle(PI*.5+j*PI/32)*(r-8))
		for j in range(33):
			var angle:float=-PI*.5+j*PI/32.0
			path.append(p+Vector2(-cos(angle)*amount,sin(angle))*(r-8))
		draw_colored_polygon(path,tone)
		circle(p,r-8,Color(tone,.54))
	if phase!=0: star(p+Vector2(r*.31,-r*.22),r*.16,LIGHT)

static var mist:GradientTexture2D
const RAYS=[Color("#cdbb9b"),Color("#a4adae"),Color("#b6a4b3"),Color("#a2ac93"),Color("#a4aeb9"),Color("#b899a3"),Color("#c5a988"),Color("#a5b2b1"),Color("#a9a2b3")]

func glow(p:Vector2,extent:Vector2,colour:Color):
	if not mist:
		var g=Gradient.new()
		g.offsets=PackedFloat32Array([0,.17,.48,.8,1])
		g.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.76),Color(1,1,1,.32),Color(1,1,1,.055),Color(1,1,1,0)])
		mist=GradientTexture2D.new()
		mist.gradient=g
		mist.width=128
		mist.height=128
		mist.fill=GradientTexture2D.FILL_RADIAL
		mist.fill_from=Vector2(.5,.5)
		mist.fill_to=Vector2(1,.5)
	draw_texture_rect(mist,Rect2(p-extent*.5,extent),false,colour)

func halo(p:Vector2,r:float,hue:Color,active:bool,phase:float):
	var turn:=time*.45+phase
	var shine:=.5+.5*sin(turn*2)
	glow(p,Vector2.ONE*r*(4.4+.22*shine),Color(hue,.32 if active else .09))
	glow(p,Vector2.ONE*r*2.7,Color(hue,.31 if active else .13))
	draw_circle(p,r,Color("#100f12e4"),true,-1,true)
	glow(p+Vector2(-1,5),Vector2(r*2,r*1.7),Color(hue,.27 if active else .11))
	circle(p,r-1,Color(hue,.72 if active else .35),.9)
	draw_arc(p,r+2,turn,turn+2.35,27,Color(hue,.54),1,true)
	draw_arc(p,r+2,turn+PI,turn+PI+2.5,27,Color(hue,.46),1,true)
	ellipse(p,Vector2(r*1.34,r*.76),Color(hue,.35 if active else .21),-.68+.16*sin(turn))
	for k in range(2):
		var spot:=p+Vector2.from_angle(turn+k*PI)*(r+2)
		glow(spot,Vector2(27,20),Color(hue,.54))
		star(spot,(6.1 if active else 3.1)+shine,Color(LIGHT,.81))
	if active:
		for k in [0,1]:
			var tip:=p+Vector2.from_angle(float(k)*PI-PI*.5)*(r+4)
			diamond(tip,4.0,LIGHT,.52)

func tracery():
	# Silver filaments float behind stationary controls.
	for n in range(7):
		var path:=PackedVector2Array()
		for step in range(64):
			var y:=float(step)*9+77
			var x:=34+sin(y*.019+time*.29+n*.24)*15+sin(y*.035-time*.4+n*.4)*4
			path.append(Vector2(x,y))
		draw_polyline(path,Color(RAYS[n],.035 if n not in [1,5] else .095),.9 if n%2 else 1.65,true)
	var at:Vector2=STOPS[index]
	var col:Color=RAYS[index]
	glow(Vector2(102,at.y),Vector2(240,78),Color(col,.19))
	for i in range(9):
		var p:Vector2=STOPS[i]
		var c:Color=RAYS[i]
		var live:=i==index
		glow(Vector2(98,p.y+5),Vector2(181,42),Color(c,.095 if live else .022))
		if live:
			for n in range(5):
				var ribbon:=PackedVector2Array()
				var colors:=PackedColorArray()
				for step in range(46):
					var t:=step/45.0
					var x:=p.x-23+t*(216-p.x)
					var y:=p.y+sin(PI*t)*(20+4*sin(8*t+time+n*.54))*(1 if n<3 else -1)
					ribbon.append(Vector2(x,y))
					colors.append(Color(c,.08+sin(PI*t)*(.29 if n in [0,3] else .085)))
				draw_polyline_colors(ribbon,colors,1.1,true)
			var tip:=Vector2(191,p.y)
			glow(tip,Vector2(44,55),Color(c,.36))
			star(tip,7+sin(time*1.6)*2,LIGHT)
			diamond(tip,5,c,.48)
		halo(p,20 if live else 16,c,live,i*1.28)
	for i in range(45):
		var y:=fposmod(i*48.722-time*(3+i%6),542.0)+88
		var point:=Vector2(30+24*sin(i*7.31+time*.24)+i%3*13,y)
		var pulse:float=.48+.45*sin(i*.86+time*1.4)
		star(point,1.4+pulse*2.1,Color(RAYS[i%9],pulse*.47))
	draw_arc(Vector2(-1381,355),1583,-.23,.23,80,Color(GOLD,.3),1.2,true)
	draw_arc(Vector2(-1376,355),1583,-.23,.23,80,Color("#8e745948"),1,true)

func _draw():
	var w:float=size.x
	var h:float=size.y
	var center:=size*.5
	var clear:=Color.TRANSPARENT
	match shape:
		"mask":
			medallion(center,w*.5-3.5)
		"moon":
			medal(center,w*.5-1)
		"rain":
			# Short, windblown strokes over the mountains. Fade at the panel edges.
			for drop in stars:
				var fall:float=fposmod(drop.y+time*(54+47*drop.z),h)
				var x:=fposmod(float(drop.x)-fall*.36,w)
				var p:=Vector2(x,fall)
				var fade:float=sin(PI*fall/h)*sin(PI*x/w)
				draw_line(p,p+Vector2(-2.2,6.2)*drop.z,Color("#b0b0b0",.066*fade*drop.z),.8,true)
		"compass":
			var r:=w*.423
			draw_circle(center,r*.97,Color("#110f12"),true,-1,true)
			circle(center,r,GOLD,1.06)
			circle(center,.85*r,Color(GOLD,.68))
			ticks(center,r*.68,32,Color(GOLD,.55),PI/16)
			for i in range(8):
				var u:=Vector2.from_angle(PI*i*.25)
				var d:=u.orthogonal()
				var tip:=center+u*r*(1.135 if i%2==0 else .662)
				var shoulder:=d*r*.145
				tile(PackedVector2Array([center,tip,center+shoulder]),LIGHT,clear)
				tile(PackedVector2Array([center,tip,center-shoulder]),CLARET if i%2==0 else GOLD.darkened(.29),clear)
			draw_circle(center,r*.224,INK)
			draw_circle(center,r*.137,CLARET)
		"route": tracery()
		"halo": halo(center,w*.42,tone,lit,float(index))
		"bloom": glow(center,size,tone)
		"rule":
			line(Vector2(0,h*.5),Vector2(w,h*.5),Color(tone,.55))
			for v in [0,w]: diamond(Vector2(v,h*.5),3.7,tone)
		"flag":
			var path:=PackedVector2Array([Vector2(9,0),Vector2(w-8,0),Vector2(w,h*.5),Vector2(w-9,h),Vector2(9,h),Vector2(0,h*.5)])
			tile(path,tone,Color(GOLD,.85 if lit else .52))
			if lit:
				line(Vector2(12,h-4),Vector2(w-12,h-4),Color(GOLD,.24),1.1)
				line(Vector2(12,4),Vector2(w-12,4),Color(GOLD,.24))
		"rank":
			var r:=w*.5-9
			draw_circle(center,r+7,Color("#090a0df5"),true,-1,true)
			draw_circle(center+Vector2(-4,-2),r-6,CLARET,true,-1,true)
			draw_circle(center+Vector2(1,2),r-7,INK,true,-1,true)
			circle(center,r+5,Color(GOLD,.8))
			circle(center,r-3,Color(GOLD,.52))
			ticks(center,r-1,60,Color(GOLD,.76))
			if value>.0: draw_arc(center,r-12,-PI*.5,-PI*.5+TAU*value,100,BLUE,3.2,true)
			for k in range(4): diamond(center+Vector2.from_angle(PI*.5*k)*(r+5),4.8,LIGHT)
		"orbit":
			var p:=center+Vector2.from_angle(time*.33-1.8)*(w*.5-4)
			draw_circle(p,7.3,Color(LIGHT,.14))
			star(p,10.4,LIGHT)
			draw_circle(p,2.5,Color.WHITE)
		"thread":
			for k in range(points.size()-1):
				var start:Vector2=points[k]
				var end:Vector2=points[k+1]
				var line_points:=PackedVector2Array()
				for n in range(25):
					var t:float=float(n)/24
					var p:=start.lerp(end,t)+Vector2(0,4*t*(1-t)*minf(24,absf(end.x-start.x)*.16))
					line_points.append(p)
					if n in [10,14]: draw_circle(p,1.6,GOLD)
				draw_polyline(line_points,Color(GOLD,.56),1.3,true)
				diamond(line_points[12],4.6,LIGHT,.71)
			for pos in points:
				diamond(pos,6,GOLD,.68)
				line(pos,pos+Vector2.DOWN*29,GOLD)
		"charm":
			var c:Color=ROLE[index]
			var mid:=w*.5
			# A lacquer ribbon with a pointed end, embroidered with its role colour.
			var path:=PackedVector2Array([Vector2(10,65),Vector2(mid,39),Vector2(w-10,65),Vector2(w-10,h-20),Vector2(mid,h),Vector2(10,h-20)])
			tile(path,Color("#100f12f6"),c.darkened(.53))
			var inset:=PackedVector2Array([Vector2(15,77),Vector2(15,h-24),Vector2(mid,h-5),Vector2(w-15,h-24),Vector2(w-15,77)])
			draw_polyline(inset,Color(c,.23),1,true)
			diamond(Vector2(mid,h-5),4.2,c)
			for k in [-1,1]:
				line(Vector2(mid+k*51,70),Vector2(mid+k*(mid-10),65),c)
				diamond(Vector2(mid+k*(mid-10),65),4.6,c)
			medallion(Vector2(mid,57),51)
		"ledger":
			var end:=w-6
			var path:=PackedVector2Array([Vector2(35,1),Vector2(end-14,1),Vector2(end,15),Vector2(end,h-1),Vector2(35,h-1),Vector2(4,h*.5)])
			tile(path,Color("#282021f5") if lit else Color("#111215ed"),Color(tone,.42 if lit else .23))
			line(Vector2(end-14,1),Vector2(end,15),Color(tone,.88),1.5)
			line(Vector2(48,h-1),Vector2(115,h-1),tone,1.45)
			diamond(Vector2(115,h-1),3.1,tone)
		"orbit_map":
			ellipse(center,Vector2(w*.5,h*.5),Color(GOLD,.73))
			ellipse(center,Vector2(w*.46,h*.456),Color(GOLD,.29))
			ellipse(center,Vector2(w*.54,h*.235),Color(BLUE,.26),-.34)
			for i in range(7):
				var p:Vector2=points[i]
				var axis:Vector2=(p-center).normalized()
				line(center+axis*114,p-axis*35,Color(GOLD,.65 if i==index else .28))
				diamond(center.lerp(p,.73),4.5,CLARET if i==index else GOLD)
		"planet":
			draw_circle(center,w*.5-1,INK,true,-1,true)
			circle(center,w*.5-2,GOLD,1.5)
			circle(center,w*.5-9,Color(GOLD,.58))
			ticks(center,w*.5-8,80,Color(GOLD,.6))
		"seal":
			var r:=w*.5-2
			draw_circle(center,r,CLARET if lit else Color("#171519"),true,-1,true)
			circle(center,r, LIGHT if lit else Color(GOLD,.79),1.1)
			circle(center,r-4,Color(LIGHT,.47))
		"corners":
			for i in range(4):
				var p:=Vector2(w if i%2 else 0,h if i>=2 else 0)
				var side:=Vector2.LEFT if i%2 else Vector2.RIGHT
				var vert:=Vector2.UP if i>=2 else Vector2.DOWN
				line(p,p+side*54,tone,1.5)
				line(p,p+vert*43,tone,1.5)
				var d:=p+side*7+vert*7
				line(d,d+side*18,tone)
				line(d,d+vert*13,tone)
				diamond(p,4,tone)
		"gauge":
			line(Vector2(0,h*.5),Vector2(w,h*.5),Color("#36363b"),3.2)
			line(Vector2(0,h*.5),Vector2(w*value,h*.5),tone,3.2)
			for k in range(1,5): line(Vector2(w*k/5,h*.2),Vector2(w*k/5,h*.8),Color(INK,.6))
			diamond(Vector2(w*value,h*.5),5,LIGHT)
		"needle":
			var n:=Vector2.from_angle(time*.21)
			line(center-n*87,center+n*87,Color(tone,.31))
			for k in [-1,1]: star(center+n*89*k,6,tone)
