extends Control

# x: left/right English; y: screw/follow. The visible marker is the strike point.
signal spin_changed(value:Vector2)
var selected_spin=Vector2.ZERO
var dragging=false
const TIP_LIMIT=0.82

func _ready():
	mouse_filter=Control.MOUSE_FILTER_STOP
	custom_minimum_size=Vector2(144,144)
	resized.connect(queue_redraw)
	queue_redraw()

func ball_radius()->float:
	return maxf(1.0,minf(size.x,size.y)*0.46)

func set_spin(value:Vector2):
	selected_spin=value.limit_length(1.0)
	queue_redraw()
	spin_changed.emit(selected_spin)

func select_point(point:Vector2):
	var offset=(point-size*0.5)/(ball_radius()*TIP_LIMIT)
	set_spin(Vector2(offset.x,-offset.y))

func _draw():
	var center=size*0.5
	var radius=ball_radius()
	draw_circle(center,radius+2.0,Color("d4b77a"),true,-1.0,true)
	draw_circle(center,radius,Color("e9ebe5"),true,-1.0,true)
	# Subtle shading with a bright upper-left highlight.
	for i in range(12):
		var ratio=float(i)/12.0
		draw_circle(center+Vector2(-0.15,-0.18)*radius*ratio,radius*(1.0-ratio*0.7),Color("e9ebe5").lerp(Color.WHITE,ratio),true,-1.0,true)
	draw_arc(center,radius*TIP_LIMIT,0.0,TAU,72,Color("aeb8b2"),1.0,true)
	draw_line(center-Vector2(radius*TIP_LIMIT,0),center+Vector2(radius*TIP_LIMIT,0),Color("a4ada8"),1.0,true)
	draw_line(center-Vector2(0,radius*TIP_LIMIT),center+Vector2(0,radius*TIP_LIMIT),Color("a4ada8"),1.0,true)
	var marker=center+Vector2(selected_spin.x,-selected_spin.y)*radius*TIP_LIMIT
	draw_circle(marker,10.0,Color("b12a32"),true,-1.0,true)
	draw_arc(marker,10.0,0.0,TAU,32,Color("ffffff"),2.0,true)
	draw_circle(marker,2.0,Color.WHITE)

func _gui_input(event:InputEvent):
	if event is InputEventScreenTouch:
		if event.pressed:
			dragging=true
			select_point(event.position)
		else: dragging=false
		accept_event()
	elif event is InputEventScreenDrag:
		if dragging: select_point(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		dragging=event.pressed
		if dragging: select_point(event.position)
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		select_point(event.position)
		accept_event()
