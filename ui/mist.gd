extends Control
const S=preload("res://ui/skin.gd")
var particles:Array=[]
var clock:=0.0

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var rng=RandomNumberGenerator.new()
	rng.seed=739
	for i in range(38):
		particles.append(Vector4(rng.randf_range(70,535),rng.randf_range(0,680),rng.randf_range(4,21),rng.randf_range(0.65,1.8)))

func _process(delta):
	clock+=delta
	queue_redraw()

func _draw():
	for p in particles:
		var pt=Vector2(p.x+sin(p.y+clock*.5)*8,fposmod(p.y-p.z*clock,680.0))
		var intensity:float=(sin(p.x+clock*1.6)+1.2)*.32
		draw_circle(pt,p.w*2.7,Color(S.AQUA,intensity*.15))
		draw_circle(pt,p.w,Color(S.GOLD if p.z<12 else S.AQUA,intensity))
