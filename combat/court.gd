extends Node3D
const Geo=preload("res://combat/sculpt.gd")
const SLATE=Color("#142b39")
const LINE=Color("#4a5861")
const TRIM=Color("#a58258")
const NIGHT=Color("#0c1a2a")
var lamps:Array=[]

func point(r:float,a:float,y:float=0)->Vector3:
	return Vector3(cos(a)*r,y,sin(a)*r)

func ring(g,r:float,width:float,y:float,c:Color,n:int=60,gap:float=.0):
	for j in range(n):
		var a:float=TAU*(j+gap)/n
		var b:float=TAU*(j+1-gap)/n
		g.quad(point(r,a,y),point(r+width,a,y),point(r+width,b,y),point(r,b,y),c)

func build():
	var rand=RandomNumberGenerator.new()
	rand.seed=48189
	var stone=Geo.new()
	var light=Geo.new()
	var garden=Geo.new()
	stone.join(Vector3(0,-1.534,0),Vector3(0,-.16,0),26,26,Color("#174158"),60)
	stone.join(Vector3(0,-.28,0),Vector3(0,-.033,0),9.67,9.67,NIGHT,64)
	for band in range(10):
		var count:int=12+band*6
		var tint:=SLATE if band%3!=0 else Color("#1c3440")
		for n in range(count):
			var angle:float=TAU*(n+band*.5)/count
			var a:float=angle+.002
			var b:float=angle+TAU/count-.002
			var inner:float=.958*band+.014
			var outer:float=.958*(band+1)-.012
			var tone:=tint.lightened(rand.randf_range(.0,.063))
			stone.quad(point(inner,a),point(outer,a),point(outer,b),point(inner,b),tone)
	for r in [.81,2.77,3.04,5.63,8.48,8.69,9.49]:
		ring(stone,r,.05,.009,TRIM if r not in [3.04,5.63] else LINE)
	for j in range(24):
		var a:float=TAU*j/24
		var tip:=point(3.84 if j%3==0 else 3.32,a,.014)
		stone.tri(point(3.06,a-.059,.014),tip,point(3.06,a+.059,.014),TRIM)
		stone.tri(point(3.02,a-.03,.018),tip,point(3.02,a+.03,.018),NIGHT)
		light.gem(point(8.69,a,.051),Vector3(.081,.069,.081),Color("#96eae6"),4)
		stone.quad(point(.012,a,.017),point(.87,a-.19,.016),point(2.6 if j%3==0 else 1.324,a,.016),point(.87,a+.19,.016),TRIM if j%3==0 else LINE)
	ring(light,2.906,.022,.031,Color("#80d0d5"),32,.12)
	ring(light,8.588,.022,.031,Color("#b7ad88"),48,.25)
	for k in range(23):
		var a:=PI*(1.0+k/22.0)
		var c:=point(10.214,a,0)
		var high:float=rand.randf_range(.43,1.138)
		stone.join(c-Vector3.UP*.43,c+Vector3.UP*high,.992,.828,NIGHT,6)
		stone.join(c+Vector3.UP*high,c+Vector3.UP*(high+.188),.783,.857,LINE,6)
		if k%3==2:
			var base:=c+Vector3.UP*(high+.12)
			stone.join(base,base+Vector3.UP*2.569,.641,.412,SLATE,7)
			for h in [.18,1.897,2.358]:
				stone.join(base+Vector3.UP*h,base+Vector3.UP*(h+.112),.59,.625,TRIM,7)
			stone.join(base+Vector3.UP*2.431,base+Vector3.UP*2.777,.619,.753,LINE,7)
			var pos:=base+Vector3(0,1.25,.515)
			lamps.append(pos)
			stone.gem(pos,Vector3(.343,.671,.24),TRIM,4)
			light.gem(pos+Vector3(0,0,.098),Vector3(.218,.498,.175),Color("#9fffe8"),4)
		for j in range(10):
			var p:=c+Vector3(rand.randf_range(-.923,.903),high,rand.randf_range(-.814,.834))
			var hue:=Color("#1c564a").lightened(rand.randf_range(.0,.16))
			garden.gem(p+Vector3.UP*.148,Vector3(.39,.515,.341),hue,5)
			if rand.randf()>.6:
				light.gem(p+Vector3.UP*.571,Vector3(.066,.123,.066),Color("#ffd599"),5)
	for i in range(115):
		var p:=Vector3(rand.randf_range(-17.0,17.0),-.349,rand.randf_range(-20.0,-9.6))
		if p.length()<10.2: continue
		var h:=rand.randf_range(1.03,5.96)
		var c:=Color("#112738").lerp(Color("#28635e"),rand.randf()*.584)
		for j in range(3):
			garden.join(p+Vector3.UP*h*j*.226,p+Vector3.UP*h*(.621+j*.217),h*(.296-.048*j),0,c.lightened(.026*j),6)
	for i in range(250):
		var a:float=rand.randf_range(0,TAU)
		var p:=point(rand.randf_range(9.73,15.46),a,-.142)
		light.join(p,p+Vector3.RIGHT*rand.randf_range(.13,.74),.017,.006,Color("#337c89"),4)
	stone.finish(self)
	garden.finish(self)
	light.finish(self,true)
