extends RefCounted

const INK=Color("#07101b")
const PANEL=Color("#0c1c2bef")
const CARD=Color("#142b3c")
const LINE=Color("#2b4858")
const TEXT=Color("#f5f5ee")
const MUTED=Color("#a3bbca")
const AQUA=Color("#6fe9e2")
const GOLD=Color("#f1cf8a")
const RED=Color("#ff968d")
const ROLES=[Color("#f3c373"),Color("#63dfac"),Color("#c5a5ff"),Color("#ff9972"),Color("#88d9ff")]
const BODY=preload("res://ui/Barlow-Medium.ttf")
const BOLD=preload("res://ui/Barlow-SemiBold.ttf")
const NUMBER=preload("res://ui/BarlowCondensed-SemiBold.ttf")
const DISPLAY=preload("res://ui/Cinzel.ttf")
const ICONS=preload("res://ui/glyphs.svg")
const BADGE=preload("res://ui/icon.svg")
const CITADEL=preload("res://ui/citadel.webp")
const FACES=preload("res://ui/roles.webp")
const GLYPHS=["house","users-round","user-search","graduation-cap","chart-no-axes-combined","route","trophy","history","save","play","zap","chevron-right","chevron-left","plus","trash-2","copy","check","settings-2","sparkles","shield","tower-control","crown","coins","clock-3","calendar-days","camera","pause","fast-forward","arrow-left","x","refresh-cw","book-open","compass","focus","layers","chart-column","arrow-up-right","search"]
static var textures:Dictionary={}
static var titles:Dictionary={}

static func title(spacing:int=1)->Font:
	if not titles.has(spacing):
		var face=FontVariation.new()
		face.base_font=DISPLAY
		face.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("wght"):670}
		face.spacing_glyph=spacing
		titles[spacing]=face
	return titles[spacing]

static func icon(key:String)->Texture2D:
	if not textures.has(key):
		var index=GLYPHS.find(key)
		if index<0: return null
		var cell=AtlasTexture.new()
		cell.atlas=ICONS
		cell.region=Rect2(index*26,0,26,26)
		cell.filter_clip=true
		textures[key]=cell
	return textures[key]

static func box(fill:Color=PANEL,border:Color=LINE,radius:int=4,x:int=14,y:int=9)->StyleBoxFlat:
	var s=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=border
	s.set_border_width_all(1 if border.a>0 else 0)
	s.set_corner_radius_all(radius)
	s.content_margin_left=x
	s.content_margin_right=x
	s.content_margin_top=y
	s.content_margin_bottom=y
	return s

static func action(b:Button, glyph:String="", primary:bool=false):
	if not glyph.is_empty():
		b.icon=icon(glyph)
		b.add_theme_constant_override("icon_max_width",21)
		b.add_theme_constant_override("h_separation",7)
	if primary:
		for state in ["normal","hover","pressed","hover_pressed"]:
			var fill=GOLD if state=="normal" else (Color("#ffe4ac") if state=="hover" else Color("#d3ad6d"))
			var s=box(fill,Color("#ffe6b0"),3,13,7)
			s.border_width_bottom=2
			b.add_theme_stylebox_override(state,s)
		for state in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color","font_focus_color","icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]:
			b.add_theme_color_override(state,INK)

static func tab(b:Button,selected:bool):
	var idle=box(Color("#173345cc") if selected else Color.TRANSPARENT,Color.TRANSPARENT,0,6,6)
	idle.border_color=GOLD
	idle.border_width_bottom=3 if selected else 0
	b.add_theme_stylebox_override("normal",idle)
	b.add_theme_stylebox_override("hover",box(Color("#20394ae6"),Color.TRANSPARENT,0,6,6))
	b.add_theme_color_override("font_color",GOLD if selected else MUTED)
	b.add_theme_color_override("icon_normal_color",GOLD if selected else MUTED)
	b.add_theme_font_size_override("font_size",18)

static func game_theme()->Theme:
	var t=Theme.new()
	t.default_font=BODY
	t.default_font_size=19
	t.set_color("font_color","Label",TEXT)
	for type in ["Button","OptionButton"]:
		t.set_font("font",type,BOLD)
		t.set_font_size("font_size",type,19)
		t.set_constant("h_separation",type,7)
		for state in ["font_color","font_focus_color","icon_normal_color"]: t.set_color(state,type,TEXT)
		for state in ["font_hover_color","icon_hover_color","icon_focus_color","font_pressed_color"]: t.set_color(state,type,GOLD)
		t.set_stylebox("normal",type,box(CARD,Color("#365468"),4,12,7))
		t.set_stylebox("hover",type,box(Color("#224759"),Color("#63b7c0"),4,12,7))
		t.set_stylebox("pressed",type,box(Color("#125463"),AQUA,4,12,7))
		t.set_stylebox("disabled",type,box(Color("#142432"),Color("#223748"),4,12,7))
		t.set_stylebox("focus",type,StyleBoxEmpty.new())
	t.set_stylebox("panel","PanelContainer",box())
	t.set_stylebox("panel","PopupMenu",box(INK,LINE))
	t.set_stylebox("hover","PopupMenu",box(CARD,LINE))
	t.set_font_size("font_size","PopupMenu",20)
	t.set_constant("v_separation","PopupMenu",15)
	t.set_stylebox("background","ProgressBar",box(Color("#233b4a"),Color.TRANSPARENT,2,0,0))
	t.set_stylebox("fill","ProgressBar",box(AQUA,Color.TRANSPARENT,2,0,0))
	t.set_stylebox("separator","HSeparator",box(LINE,Color.TRANSPARENT,0,0,0))
	t.set_stylebox("separator","VSeparator",box(LINE,Color.TRANSPARENT,0,0,0))
	return t

static func pos(parent:Node,node:Control,x:float,y:float,w:float,h:float)->Control:
	parent.add_child(node)
	node.position=Vector2(x,y)
	node.size=Vector2(w,h)
	return node

static func text_at(parent:Node,value:String,x:float,y:float,w:float,h:float,pt:int,shade:Color=TEXT,face:Font=BOLD,align:int=HORIZONTAL_ALIGNMENT_LEFT)->Label:
	var l=Label.new()
	l.text=value
	var min_pt:int=maxi(16,pt-6)
	while pt>min_pt and face.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x > w-2:
		pt-=1
	l.add_theme_font_override("font",face)
	l.add_theme_font_size_override("font_size",pt)
	l.add_theme_color_override("font_color",shade)
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text=true
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pos(parent,l,x,y,w,h)
	return l

static func panel_at(parent:Node,x:float,y:float,w:float,h:float,fill:Color=PANEL,border:Color=LINE,radius:int=5)->Panel:
	var p=Panel.new()
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel",box(fill,border,radius,0,0))
	pos(parent,p,x,y,w,h)
	return p

static func touch(parent:Node,value:String,action_fn:Callable,x:float,y:float,w:float,h:float,glyph:String="",primary:bool=false)->Button:
	var b=Button.new()
	b.text=value
	b.pressed.connect(action_fn)
	action(b,glyph,primary)
	pos(parent,b,x,y,w,h)
	return b

static func picture(parent:Node,tex:Texture2D,x:float,y:float,w:float,h:float,tone:Color=Color.WHITE)->TextureRect:
	var rect=TextureRect.new()
	rect.texture=tex
	rect.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode=TextureRect.STRETCH_SCALE
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect.modulate=tone
	pos(parent,rect,x,y,w,h)
	return rect

static func role_art(parent:Node,role:int,x:float,y:float,w:float,h:float)->TextureRect:
	var crop=AtlasTexture.new()
	crop.atlas=FACES
	var sw:float=FACES.get_width()/5.0
	var sh:float=FACES.get_height()
	var width:float=minf(sw-5,sh*w/h)
	var height:float=minf(sh,width*h/w)
	crop.region=Rect2(roundf(sw*(role+0.5)-width/2),maxf(0,(sh-height)*(.245 if w>h*1.5 else .32)),width,height)
	crop.filter_clip=true
	return picture(parent,crop,x,y,w,h)

static func fade(parent:Node,x:float,y:float,w:float,h:float,a:Color,b:Color,vertical:bool=true):
	var grad=Gradient.new()
	grad.colors=PackedColorArray([a,b])
	var tex=GradientTexture2D.new()
	tex.width=2 if vertical else 128
	tex.height=128 if vertical else 2
	tex.fill_to=Vector2.DOWN if vertical else Vector2.RIGHT
	tex.gradient=grad
	return picture(parent,tex,x,y,w,h)

static func team_color(tag:String)->Color:
	var known={"T1":"#ff6269","GEN":"#f2cc78","HLE":"#ff9755","G2":"#d6e6f4","BLG":"#63caff","FNC":"#ff9541","C9":"#4be1fc","TL":"#8ca9ff","DK":"#6cdecb","TES":"#ffa474"}
	if known.has(tag): return Color(known[tag])
	var hue:float=float(absi(tag.hash()*131)%360)/360
	return Color.from_hsv(hue,0.44,1)
