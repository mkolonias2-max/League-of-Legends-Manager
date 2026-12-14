extends Control
# The management pages use a paper atlas. All marks are drawn in canvas coordinates
# so the illuminated parts and their corresponding touch areas stay aligned.
const SEA=preload("res://atlas/sea.webp")
const MASKS=preload("res://atlas/masks.webp")
const GOLD=Color("#efbd6c")
const LIGHT=Color("#ffe6a9")
const BLUE=Color("#68dfd3")
const INK=Color("#04122c")
const ORANGE=Color("#fa5d32")
const LINE=Color("#777057")
const TWILIGHT=Color("#112b45")
const ROLE=[Color("#ffb443"),Color("#43d6a4"),Color("#d49cff"),Color("#ff7556"),Color("#66e9ee")]
const STOPS=[Vector2(49,135),Vector2(39,199),Vector2(55,263),Vector2(34,327),Vector2(51,391),Vector2(41,455),Vector2(58,519),Vector2(41,583)]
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
	set_process(shape in ["lights","orbit","needle"])
	if shape=="lights":
		var r=RandomNumberGenerator.new()
		r.seed=86007
		for i in range(60):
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
		uv.append(Vector2((index+.5)/5.0,.407)+d*(img.x/5.0-6)/2.0/img)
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
		"lights":
			for s in stars:
				var p=Vector2(s.x+3*sin(time*.27+s.z),s.y+5*sin(time*.21+s.x))
				var f:float=(1+sin(s.y+time*s.z))*.46
				if s.z>1.82:
					star(p,s.z*(1+f*2),Color(LIGHT,.39+.54*f))
				else: draw_circle(p,s.z*.64,Color(LIGHT,.13+.74*f))
		"compass":
			var r:=w*.423
			draw_circle(center,r*.97,Color("#081833"),true,-1,true)
			circle(center,r,GOLD,1.06)
			circle(center,.85*r,Color(GOLD,.68))
			ticks(center,r*.68,32,Color(GOLD,.75),PI/16)
			for i in range(8):
				var u:=Vector2.from_angle(PI*i*.25)
				var d:=u.orthogonal()
				var tip:=center+u*r*(1.135 if i%2==0 else .662)
				var shoulder:=d*r*.145
				tile(PackedVector2Array([center,tip,center+shoulder]),LIGHT,clear)
				tile(PackedVector2Array([center,tip,center-shoulder]),ORANGE if i%2==0 else GOLD.darkened(.29),clear)
			draw_circle(center,r*.224,INK)
			draw_circle(center,r*.137,ORANGE)
		"route":
			# A navigable constellation. The active point is a small eclipse.
			var path:=PackedVector2Array([Vector2(49,84)])
			for stop in STOPS: path.append(stop)
			path.append(Vector2(49,641))
			draw_polyline(path,Color("#b28a52c9"),1.15,true)
			for j in range(8):
				var at:Vector2=STOPS[j]
				var active:bool=j==index
				if active:
					draw_circle(at,23,Color("#1b2737"),true,-1,true)
					circle(at,22,GOLD,1.1)
					draw_circle(at,18.3,ORANGE,true,-1,true)
					line(at+Vector2(31,21),Vector2(184,at.y+21),GOLD)
					diamond(Vector2(184,at.y+21),3,GOLD)
				else:
					draw_circle(at,16.9,INK,true,-1,true)
					circle(at,16.5,Color("#997850"),1.02)
				if j<7: star(at.lerp(STOPS[j+1],.5),4,GOLD)
			star(path[0],6,LIGHT)
			star(path[-1],6,LIGHT)
			draw_arc(Vector2(-1381,355),1583,-.23,.23,80,Color(GOLD,.52),1.2,true)
			draw_arc(Vector2(-1376,355),1583,-.23,.23,80,Color(GOLD,.21),1,true)
		"rule":
			line(Vector2(0,h*.5),Vector2(w,h*.5),Color(tone,.55))
			for v in [0,w]: diamond(Vector2(v,h*.5),3.7,tone)
		"flag":
			var path:=PackedVector2Array([Vector2(9,0),Vector2(w-8,0),Vector2(w,h*.5),Vector2(w-9,h),Vector2(9,h),Vector2(0,h*.5)])
			tile(path,tone,LIGHT if lit else Color(GOLD,.75))
			if lit:
				line(Vector2(12,h-4),Vector2(w-12,h-4),Color(INK,.31),1.1)
				line(Vector2(12,4),Vector2(w-12,4),Color(INK,.31))
		"rank":
			var r:=w*.5-9
			draw_circle(center,r+7,Color("#04122cf5"),true,-1,true)
			draw_circle(center+Vector2(-4,-2),r-6,ORANGE,true,-1,true)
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
				draw_polyline(line_points,Color(GOLD,.77),1.3,true)
				diamond(line_points[12],4.6,LIGHT,.71)
			for pos in points:
				diamond(pos,6,GOLD,.68)
				line(pos,pos+Vector2.DOWN*29,GOLD)
		"charm":
			var c:Color=ROLE[index]
			var mid:=w*.5
			# A lacquer ribbon with a pointed end, embroidered with its role colour.
			var path:=PackedVector2Array([Vector2(10,65),Vector2(mid,39),Vector2(w-10,65),Vector2(w-10,h-20),Vector2(mid,h),Vector2(10,h-20)])
			tile(path,Color("#071831f6"),c.darkened(.37))
			var inset:=PackedVector2Array([Vector2(15,77),Vector2(15,h-24),Vector2(mid,h-5),Vector2(w-15,h-24),Vector2(w-15,77)])
			draw_polyline(inset,Color(c,.35),1,true)
			diamond(Vector2(mid,h-5),4.2,c)
			for k in [-1,1]:
				line(Vector2(mid+k*51,70),Vector2(mid+k*(mid-10),65),c)
				diamond(Vector2(mid+k*(mid-10),65),4.6,c)
			medallion(Vector2(mid,57),51)
		"ledger":
			var end:=w-6
			var path:=PackedVector2Array([Vector2(35,1),Vector2(end-14,1),Vector2(end,15),Vector2(end,h-1),Vector2(35,h-1),Vector2(4,h*.5)])
			tile(path,Color("#103046f5") if lit else Color("#081a31ed"),Color(tone,.42 if lit else .23))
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
				diamond(center.lerp(p,.73),4.5,ORANGE if i==index else GOLD)
		"planet":
			draw_circle(center,w*.5-1,INK,true,-1,true)
			circle(center,w*.5-2,GOLD,1.5)
			circle(center,w*.5-9,Color(GOLD,.58))
			ticks(center,w*.5-8,80,Color(GOLD,.6))
		"seal":
			var r:=w*.5-2
			draw_circle(center,r,ORANGE if lit else Color("#0c213b"),true,-1,true)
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
			line(Vector2(0,h*.5),Vector2(w,h*.5),Color("#405467"),3.2)
			line(Vector2(0,h*.5),Vector2(w*value,h*.5),tone,3.2)
			for k in range(1,5): line(Vector2(w*k/5,h*.2),Vector2(w*k/5,h*.8),Color(INK,.6))
			diamond(Vector2(w*value,h*.5),5,LIGHT)
		"needle":
			var n:=Vector2.from_angle(time*.21)
			line(center-n*87,center+n*87,Color(tone,.31))
			for k in [-1,1]: star(center+n*89*k,6,tone)
