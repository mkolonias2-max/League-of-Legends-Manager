extends RefCounted

# A separate theme for the club. Match scenes still own their original theme.
const S=preload("res://ui/skin.gd")
const Mark=preload("res://atlas/marks.gd")
const INK=Mark.INK
const GOLD=Mark.GOLD
const BLUE=Mark.BLUE
const ROLE=Mark.ROLE
const LIGHT=Mark.LIGHT
const RED=Color("#ce897b")
const TEXT=Color("#d9d4c9")
const MUTED=Color("#aaa59e")
const CARD=Color("#19191d")
const LINE=Color("#524b4b")
const PAPER=Color("#5d2429")
const CLARET=Mark.CLARET
const SEA=Mark.SEA
const MASKS=Mark.MASKS
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT

static func mark(parent:Node,kind:String,x:float,y:float,w:float,h:float,colour:Color=GOLD,i:int=0,on:bool=false,n:float=0.0,pts:Array=[]):
	var shape=Mark.new()
	shape.shape=kind
	shape.tone=colour
	shape.index=i
	shape.lit=on
	shape.value=n
	shape.points=pts
	shape.size=Vector2(w,h)
	S.pos(parent,shape,x,y,w,h)
	return shape

static func words(parent:Node,message:String,x:float,y:float,w:float,h:float,pt:int=20,ink:Color=TEXT,face:Font=S.BOLD,align:int=HORIZONTAL_ALIGNMENT_LEFT)->Label:
	var t=S.text_at(parent,message,x,y,w,h,pt,ink,face,align)
	# Cinzel's small caps and the condensed numerals have different metrics.
	var real:int=t.get_theme_font_size("font_size")
	while real>14 and face.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,real).x>w-1:
		real-=1
	t.add_theme_font_size_override("font_size",real)
	return t

static func cap(parent:Node,message:String,x:float,y:float,w:float,h:float=26,ink:Color=GOLD,align:int=HORIZONTAL_ALIGNMENT_LEFT,size:int=17):
	return words(parent,message.to_upper(),x,y,w,h,size,ink,S.NUMBER,align)

static func art(parent:Node,tex:Texture2D,source:Rect2,x:float,y:float,w:float,h:float,hue:Color=Color.WHITE):
	var slice=AtlasTexture.new()
	slice.atlas=tex
	slice.region=source
	slice.filter_clip=true
	return S.picture(parent,slice,x,y,w,h,hue)

static func totem(parent:Node,i:int,x:float,y:float,w:float,h:float):
	var span:=float(MASKS.get_width())/5.0
	var width:float=minf(span-4.0,float(MASKS.get_height())*w/h)
	var height:float=width*h/w
	return art(parent,MASKS,Rect2(span*(float(i)+.5)-width*.5,(MASKS.get_height()-height)*.34,width,height),x,y,w,h)

static func strip(parent:Node,x:float,y:float,w:float,h:float,c:Color):
	return S.panel_at(parent,x,y,w,h,c,Color.TRANSPARENT,0)

static func make_theme()->Theme:
	var t=S.game_theme()
	for type in ["Button","OptionButton"]:
		t.set_stylebox("normal",type,S.box(Color("#17171b"),Color("#796754"),2,12,8))
		t.set_stylebox("hover",type,S.box(Color("#2a2424"),GOLD,2,12,8))
		t.set_stylebox("pressed",type,S.box(Color("#3d2c2d"),BLUE,2,12,8))
		t.set_stylebox("disabled",type,S.box(Color("#111114"),Color("#302c2c"),2,12,8))
		# Godot scales skew by the height of the control. Keep the tips within
		# four pixels of the hit area, including while a menu is open.
		for state in ["normal","pressed","hover","disabled"]:
			t.get_stylebox(state,type).skew=Vector2(-.14,0)
		t.set_color("font_color",type,TEXT)
		t.set_color("font_focus_color",type,TEXT)
		t.set_color("font_hover_color",type,LIGHT)
	t.set_stylebox("panel","PopupMenu",S.box(INK,GOLD,1,16,14))
	t.set_stylebox("hover","PopupMenu",S.box(Color("#2f2525"),GOLD))
	t.set_color("font_color","PopupMenu",TEXT)
	t.set_color("font_hover_color","PopupMenu",LIGHT)
	t.set_color("font_color","Label",TEXT)
	t.set_stylebox("scroll","VScrollBar",S.box(Color("#1b1a1e"),Color.TRANSPARENT,2,3,1))
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		t.set_stylebox(state,"VScrollBar",S.box(GOLD,Color.TRANSPARENT,0,3,6))
	return t

static func blank(parent:Node,call:Callable,x:float,y:float,w:float,h:float,title:String="")->Button:
	var b=Button.new()
	b.text=title
	b.flat=true
	b.clip_text=true
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["font_color","font_pressed_color","font_hover_color","font_disabled_color","font_focus_color"]:
		b.add_theme_color_override(state,Color.TRANSPARENT)
	b.pressed.connect(call)
	b.mouse_entered.connect(func(): b.modulate=Color(1.07,1.06,1.04))
	b.mouse_exited.connect(func(): b.modulate=Color.WHITE)
	b.button_down.connect(func(): b.modulate=Color(.84,.9,1.0))
	b.button_up.connect(func(): b.modulate=Color.WHITE)
	S.pos(parent,b,x,y,w,h)
	return b

static func button(parent:Node,title:String,action:Callable,x:float,y:float,w:float,h:float,glyph:String="",primary:bool=false,soft:bool=false)->Button:
	var b:=blank(parent,action,x,y,w,h,title)
	var ink:=Color("#eadcc4") if primary else (BLUE if soft else TEXT)
	if not soft: mark(b,"flag",0,0,w,h,PAPER if primary else Color("#19171a"),0,primary)
	var space:=27 if not glyph.is_empty() else 0
	var font_size:=20 if h>48 else 18
	while font_size>15 and S.BOLD.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>w-23-space:
		font_size-=1
	var width:float=S.BOLD.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	if space:
		S.picture(b,S.icon(glyph),maxf(10,(w-width-space)*.5),h*.5-10,20,20,ink if primary else GOLD)
	var label=words(b,title,10+space,0,w-20-space,h,font_size,ink,S.BOLD,CENTER)
	label.name="Caption"
	return b

static func disable(b:Button,locked:bool):
	b.disabled=locked
	if locked:
		b.self_modulate=Color(.85,.85,.85,.5)
		for c in b.get_children(): c.modulate=Color(.74,.79,.87,.61)

static func select(parent:Node,options:Array,initial:int,callback:Callable,x:float,y:float,w:float,h:float)->OptionButton:
	var o:=OptionButton.new()
	o.fit_to_longest_item=false
	o.clip_text=true
	o.add_theme_font_size_override("font_size",18)
	for option in options: o.add_item(str(option))
	o.selected=clampi(initial,0,maxi(0,options.size()-1))
	o.item_selected.connect(callback)
	S.pos(parent,o,x,y,w,h)
	return o

static func club_color(tag:String)->Color:
	# Keep club identities legible, with a much narrower range of saturation.
	var c:=S.team_color(tag)
	return Color.from_hsv(c.h,minf(c.s*.53,.37),.77)

static func crest(parent:Node,tag:String,x:float,y:float,extent:float):
	var emblem=preload("res://ui/crest.gd").place(parent,tag,x,y,extent)
	emblem.tone=club_color(tag)
	emblem.modulate=Color(.92,.9,.86)
	return emblem

static func sky(parent:Node,mode:String):
	strip(parent,0,0,1280,720,INK)
	# The active illustration is framed by shadows. No filters affect text or controls.
	if mode=="Saves":
		S.picture(parent,SEA,-122,112,850,478,Color(.86,.85,.85))
		S.fade(parent,465,110,265,484,Color(INK,0),INK,false)
		S.fade(parent,0,455,732,137,Color(INK,0),INK)
		S.fade(parent,0,111,730,60,INK,Color(INK,0))
		mark(parent,"rain",0,121,590,406)
	elif mode=="Overview":
		S.picture(parent,SEA,522,62,772,435,Color(.83,.82,.83))
		S.fade(parent,521,61,170,439,INK,Color(INK,0),false)
		S.fade(parent,520,61,760,29,INK,Color(INK,0))
		S.fade(parent,517,326,763,174,Color(INK,0),INK)
		mark(parent,"rain",565,72,715,348)
	else:
		S.picture(parent,SEA,230,65,1128,635,Color(.85,.83,.8,.16))
		S.fade(parent,229,64,233,639,INK,Color(INK,0),false)
		S.fade(parent,228,64,1052,81,INK,Color(INK,0))
		S.fade(parent,226,431,1054,272,Color(INK,0),INK)
	art(parent,SEA,Rect2(0,751,1672,190),0,574,1280,146,Color(1,.95,.9,.43))
	S.fade(parent,0,573,1280,92,INK,Color(INK,0))
