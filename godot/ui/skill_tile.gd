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
	custom_minimum_size=Vector2(105,109)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tooltip_text=title_text
	focus_mode=Control.FOCUS_NONE

func _draw():
	var f=ThemeDB.fallback_font
	var c=Vector2(size.x/2,31)
	draw_circle(c,25,Color("#203a47"))
	draw_arc(c,25,-PI/2,TAU-PI/2,50,Color("#3b5967"),5,true)
	draw_arc(c,25,-PI/2,-PI/2+TAU*max(0.001,fraction),50,tint if not disabled else tint.darkened(.45),5,true)
	draw_string(f,Vector2(0,39),symbol,HORIZONTAL_ALIGNMENT_CENTER,size.x,26,Color.WHITE if not disabled else Color("#a2b2bd"))
	var name_size=13
	if title_text.length()>19:
		name_size=11
	draw_string(f,Vector2(3,72),title_text,HORIZONTAL_ALIGNMENT_CENTER,size.x-6,name_size,Color("#eaf8f8"))
	var star_text="★".repeat(stars)
	draw_string(f,Vector2(0,89),star_text,HORIZONTAL_ALIGNMENT_CENTER,size.x,13,Color("#ffd67e"))
	draw_string(f,Vector2(0,103),detail,HORIZONTAL_ALIGNMENT_CENTER,size.x,11,Color("#89e6c9") if not disabled else Color("#9cabb5"))
	if active_target:
		draw_rect(Rect2(Vector2(2,2),size-Vector2(4,4)),Color("#ffda7d"),false,2)
