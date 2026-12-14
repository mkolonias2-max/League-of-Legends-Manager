extends Control
const S=preload("res://ui/skin.gd")
var tag:String
var tone:Color
var pattern:int
var sigil:bool

static func place(parent:Node,letters:String,x:float,y:float,extent:float,ornament:bool=false):
	var em=load("res://ui/crest.gd").new()
	em.tag=letters
	em.tone=S.team_color(letters)
	em.pattern=absi(letters.hash())%6
	em.sigil=ornament
	em.mouse_filter=Control.MOUSE_FILTER_IGNORE
	S.pos(parent,em,x,y,extent,extent)
	return em

func poly(points:Array,color:Color):
	var verts=PackedVector2Array()
	for i in range(0,points.size(),2):
		verts.append(Vector2(points[i],points[i+1]))
	draw_colored_polygon(verts,color)
	verts.append(verts[0])
	draw_polyline(verts,color,1.0,true)

func _draw():
	draw_set_transform(Vector2.ZERO,0,size/100.0)
	if sigil:
		var col=S.GOLD
		for s in [-1,1]:
			for i in range(3):
				var u=50+s*(20-4*i)
				poly([u,43+10*i,u+s*(28-5*i),30+14*i,u+s*(19-5*i),46+12*i,u,52+10*i],col.darkened(i*.13))
		poly([50,4,70,44,50,96,30,44],col)
		poly([50,12,65,44,50,84,35,44],S.INK)
		poly([50,22,61,44,50,73,39,44],S.AQUA)
		poly([50,22,50,48,39,44],Color.WHITE)
		poly([50,48,61,44,50,73],Color("#0b8994"))
		return
	var edge=[50,4,91,16,86,64,75,78,50,97,25,78,14,64,9,16]
	if pattern%2==1: edge=[50,3,95,28,95,64,50,96,5,64,5,28]
	if pattern%3==2: edge=[50,0,97,36,83,74,50,98,17,74,3,36]
	poly(edge,tone)
	draw_set_transform(size*.045,0,size*.0091)
	poly(edge,tone.darkened(.78))
	poly([50,8,86,29,79,67,50,90],tone.darkened(.65))
	if pattern%2==0:
		poly([26,23,41,26,50,13,59,26,74,23,67,33,33,33],tone)
	else:
		poly([31,29,50,14,69,29,50,24],tone)
	poly([38,73,50,77,62,73,50,86],tone)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var pt=roundi(size.x*(.31 if tag.length()<=3 else .235))
	draw_string(S.NUMBER,Vector2(0,size.y*.635),tag,HORIZONTAL_ALIGNMENT_CENTER,size.x,pt,S.TEXT)
