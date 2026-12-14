extends Node3D
# The two pit guardians have distinct silhouettes and rigs.
const Geo=preload("res://combat/sculpt.gd")
const GOLD=Color("#ffcc7c")
const IVORY=Color("#fff1c8")
const NIGHT=Color("#16203a")
var dragon:bool
var core:Node3D
var face:Node3D
var jaw:Node3D
var muzzle:Node3D
var wings:Array=[]
var tendrils:Array=[]

func at(parent:Node3D,p:Vector3)->Node3D:
	var pivot=Node3D.new()
	parent.add_child(pivot)
	pivot.position=p
	return pivot

func build(kind:String):
	dragon=kind=="dragon"
	core=at(self,Vector3.ZERO)
	if dragon: wyvern()
	else: leviathan()

func wyvern():
	var hide:=Color("#ae4027")
	var dark:=Color("#601f28")
	var copper:=Color("#ef792d")
	var chest=Geo.new()
	chest.body(Vector3(0,1.22,-.23),Vector3(.854,.812,1.12),hide,10)
	chest.join(Vector3(0,1.34,.04),Vector3(0,2.52,.68),.655,.36,hide)
	for i in range(5):
		var p:=Vector3(0,1.12+.25*i,.536+.146*i)
		chest.join(p,p+Vector3(0,.27,.15),.409-.036*i,.359-.032*i,GOLD,7,.55)
		chest.join(p+Vector3(0,.07,-1.23),p+Vector3(0,.58,-1.46),.22,0,copper,5)
	var prev=Vector3(0,1.05,-.62)
	for i in range(9):
		var next=Vector3(-.2-i*.265,.72-i*.038,-1.2-.84*sin(i*.58))
		chest.join(prev,next,.445-.046*i,.4-.046*i,hide if i%2 else dark)
		prev=next
	for k in [-1,1]:
		for z in [-.79,.65]:
			var knee:=Vector3(.82*k,.584,z)
			var foot:=Vector3(.93*k,.169,z+.267)
			chest.join(Vector3(.515*k,1.22,z-.19),knee,.369,.223,hide)
			chest.join(knee,foot,.233,.158,dark)
			chest.body(foot,Vector3(.257,.14,.338),hide)
			for i in [-1,0,1]:
				chest.join(foot+Vector3(i*.153,0,.237),foot+Vector3(i*.24,-.137,.499),.095,0,IVORY,5)
		var wing=at(core,Vector3(k*.514,1.753,-.408))
		wings.append(wing)
		var sail=Geo.new()
		var hook:=Vector3(k*1.52,1.59,-.76)
		var contour:=[Vector3.ZERO,Vector3(k*.866,-.43,-1.347),Vector3(k*1.929,-.17,-1.472),Vector3(k*2.88,.18,-1.137),Vector3(k*3.59,.88,-.578)]
		for i in range(contour.size()):
			sail.join(hook,contour[i],.14 if i==0 else .094,.107 if i==0 else .014,copper,6)
			if not i: continue
			var notch:Vector3=contour[i-1].lerp(contour[i],.54)+Vector3(0,.26,.116)
			sail.tri(hook,contour[i-1],notch,Color("#d64821"))
			sail.tri(hook,notch,contour[i],Color("#f46a24"))
			sail.join(hook,notch,.046,.008,GOLD,5)
		sail.join(hook,hook+Vector3(.224*k,.396,.083),.13,0,IVORY,6)
		sail.finish(wing)
	chest.finish(core)
	face=at(core,Vector3(0,2.647,.778))
	var skull=Geo.new()
	skull.body(Vector3.ZERO,Vector3(.569,.452,.599),hide)
	skull.body(Vector3(0,-.093,.501),Vector3(.433,.241,.494),copper)
	skull.gem(Vector3(0,.242,.294),Vector3(.185,.282,.374),GOLD)
	var eyes=Geo.new()
	for k in [-1,1]:
		skull.join(Vector3(.349*k,.196,.035),Vector3(.586*k,.568,-.312),.173,.088,GOLD,6)
		skull.join(Vector3(.586*k,.568,-.312),Vector3(.649*k,.798,-.682),.09,0,IVORY)
		skull.join(Vector3(.373*k,.021,.12),Vector3(.963*k,.225,-.375),.204,0,dark,5)
		skull.join(Vector3(.171*k,.156,.53),Vector3(.674*k,.318,.04),.12,.025,GOLD)
		skull.gem(Vector3(.247*k,.09,.838),Vector3(.102,.07,.092),NIGHT)
		eyes.gem(Vector3(.351*k,.046,.459),Vector3(.127,.079,.12),Color("#fff990"))
		for i in range(3):
			var tooth:=Vector3(k*.29,-.265,.47+i*.18)
			skull.join(tooth,tooth+Vector3.DOWN*(.152 if i==2 else .119),.065,0,IVORY,5)
	eyes.finish(face,true)
	skull.finish(face)
	jaw=at(face,Vector3(0,-.293,.106))
	var lower=Geo.new()
	lower.body(Vector3(0,-.071,.39),Vector3(.339,.121,.459),dark)
	lower.body(Vector3(0,.015,.43),Vector3(.291,.057,.414),Color("#ff7c22"))
	lower.finish(jaw)
	muzzle=at(face,Vector3(0,-.345,.941))

func leviathan():
	var skin:=Color("#493384")
	var fin:=Color("#9161c9")
	var glow:=Color("#68ffe2")
	var shell=Geo.new()
	shell.join(Vector3(0,0,-.47),Vector3(0,1.674,0),1.297,.881,skin,11)
	for i in range(4):
		shell.join(Vector3(0,.25+i*.272,.195),Vector3(0,.5+i*.272,.278),1.04-.04*i,.955-.05*i,fin,9,.80)
	shell.finish(core)
	face=at(core,Vector3(0,2.304,.164))
	var skull=Geo.new()
	skull.body(Vector3.ZERO,Vector3(1.194,1.14,1.034),skin,11)
	var lens=Geo.new()
	skull.gem(Vector3(0,.25,.985),Vector3(.805,.66,.28),NIGHT,10)
	lens.gem(Vector3(0,.239,1.088),Vector3(.556,.467,.274),glow,10)
	lens.gem(Vector3(0,.253,1.254),Vector3(.169,.382,.15),NIGHT,8)
	lens.gem(Vector3(-.094,.364,1.35),Vector3(.074,.096,.06),Color.WHITE,6)
	for k in [-1,1]:
		for i in range(3):
			var base=Vector3(.34*k+i*.29*k,.72-i*.25,.176)
			skull.join(base,base+Vector3(k*(.304+.342*i),.918-.173*i,-.41),.386,0,fin,5)
			var p:=Vector3(k*(.52+i*.074),.866-.303*i,.815)
			skull.gem(p,Vector3(.184,.164,.13),NIGHT,6)
			lens.gem(p+Vector3(0,0,.051),Vector3(.115,.098,.125),glow,6)
		skull.join(Vector3(.88*k,-.234,.535),Vector3(.45*k,-1.322,1.33),.23,0,IVORY)
	lens.finish(face,true)
	skull.finish(face)
	jaw=at(face,Vector3(0,-.566,.536))
	var lower=Geo.new()
	lower.gem(Vector3(0,-.074,.133),Vector3(.852,.47,.552),NIGHT)
	for i in range(9):
		var tooth=Vector3((i-4)*.123,.133,.45-.01*absf(float(i-4)))
		lower.join(tooth,tooth+Vector3(0,-.285,.139),.09,0,IVORY,5)
	lower.finish(jaw)
	muzzle=at(face,Vector3(0,.278,1.41))
	for k in [-1,1]:
		for j in range(3):
			var chain:Array=[]
			var parent=at(core,Vector3(k*.666,.372,-1.34+1.23*j))
			for i in range(5):
				var root=at(parent,Vector3.ZERO if i==0 else Vector3(.433*k,.19,0))
				var flesh=Geo.new()
				var tip:=Vector3(.433*k,.19,0)
				flesh.join(Vector3.ZERO,tip,.344-.062*i,.289-.066*i,skin if i%2==0 else fin)
				flesh.gem(Vector3(.158*k,.079,.31-.051*i),Vector3(.105,.103,.071),glow,6)
				if i==4: flesh.join(tip,tip*1.8,.115,0,glow)
				flesh.finish(root)
				chain.append(root)
				parent=root
			tendrils.append(chain)

func pose(t:float,action:float,hit:float,down:float):
	visible=down<1
	core.position.y=.065*sin(2.38*t)-hit*.107-smoothstep(0,.96,down)*3.76
	face.rotation.y=.36*sin(t*1.287)
	face.rotation.x=.096*cos(t*3)+.299*action-.173*hit
	jaw.rotation.x=.152+.094*cos(t*2.8)+action*.54
	for i in range(wings.size()):
		wings[i].rotation.z=(1 if i else -1)*(.151*sin(t*3.11)-.15+.087*action)
	for j in range(tendrils.size()):
		for i in range(5):
			var bone=tendrils[j][i]
			bone.rotation.z=(1 if j>=3 else -1)*(.247*sin(t*2.45+j*2-i*.527)+.14- .19*(j%3))
			bone.rotation.y=.195*sin(t*1.13+j*.77-i*.36)
