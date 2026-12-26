extends Button
## Ícone circular + anel de recarga; renderizado pelo próprio Godot.
var title_text=""
var symbol=""
var stars=0
var fraction=0.0
var detail=""
var tint=Color("#5bdcc9")
var active_target=false

func _ready():
	custom_minimum_size=Vector2(60,70)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tooltip_text=title_text
	focus_mode=Control.FOCUS_NONE

func _draw():
	var f=ThemeDB.fallback_font
	var c=Vector2(size.x/2,19)
	draw_circle(c,15,Color("#203a47"))
	draw_arc(c,15,-PI/2,TAU-PI/2,50,Color("#3b5967"),4,true)
	draw_arc(c,15,-PI/2,-PI/2+TAU*max(0.001,fraction),50,tint if not disabled else tint.darkened(.45),4,true)
	draw_string(f,Vector2(0,25),symbol,HORIZONTAL_ALIGNMENT_CENTER,size.x,18,Color.WHITE if not disabled else Color("#a2b2bd"))
	var name_size=10
	if title_text.length()>14:
		name_size=9
	draw_string(f,Vector2(2,40),short_text(f,title_text,name_size,size.x-4),HORIZONTAL_ALIGNMENT_CENTER,size.x-4,name_size,Color("#eaf8f8"))
	var star_text="★".repeat(stars)
	draw_string(f,Vector2(0,53),star_text,HORIZONTAL_ALIGNMENT_CENTER,size.x,11,Color("#ffd67e"))
	draw_string(f,Vector2(2,65),short_text(f,detail,10,size.x-4),HORIZONTAL_ALIGNMENT_CENTER,size.x-4,10,Color("#89e6c9") if not disabled else Color("#9cabb5"))
	if active_target:
		draw_rect(Rect2(Vector2(2,2),size-Vector2(4,4)),Color("#ffda7d"),false,2)

func short_text(font,value,font_size,width):
	if font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x<=width:
		return value
	var part=value
	while part.length()>1 and font.get_string_size(part+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:
		part=part.left(part.length()-1)
	return part+"…"
