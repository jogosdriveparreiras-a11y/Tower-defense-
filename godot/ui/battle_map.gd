extends Control
## Renderiza unidades, rotas, marcadores, alcance e efeitos, mantendo lógica no motor.
signal slot_pressed(sid)
signal enemy_pressed(eid)
signal area_pressed(p)
const E=preload("res://core/engine.gd")
const HERO_IDS=["krystal","liz","vikki","yuina","tenma","cory","matt","james"]
const TYPES={"Físico":Color("#f09c81"),"Energia":Color("#6de8d4"),"Místico":Color("#c6a1ff")}
var g
var selected=""
var targeting=""
var deploying=""
var seen=0
var pops=[]
var hops={}
var ready_before={}
var visual_points={}
var map_tex:Texture2D
var sprites:Texture2D
var zangoes:Texture2D

func _ready():
	mouse_filter=Control.MOUSE_FILTER_STOP
	map_tex=load("res://assets/mapa1.jpg")
	sprites=load("res://assets/sprites.webp")
	zangoes=load("res://assets/zangoes.webp")
	resized.connect(_size_changed)

func _size_changed():
	custom_minimum_size.y=round(size.x*0.75)
	queue_redraw()

func pos_xy(x,y):
	return Vector2(x*size.x/100.0,(75-y)*size.y/75.0)

func unit_pos(unit):
	return pos_xy(unit.x,unit.y)

func _process(delta):
	if g==null:
		return
	for e in g.enemies:
		var p=Vector2(e.x,e.y)
		visual_points[e.id]=visual_points.get(e.id,p).lerp(p,min(1.0,delta*5))
	for key in visual_points.keys():
		if not g.enemies.any(func(e):return e.id==key):
			visual_points.erase(key)
	for pop in pops:
		pop.age+=delta
	pops=pops.filter(func(pop):return pop.age<0.85)
	for key in hops.keys():
		hops[key]=max(0.0,hops[key]-delta)
	queue_redraw()

func update_battle():
	for ev in g.events:
		if ev.id<=seen:
			continue
		seen=ev.id
		if ev.kind in ["hit","cast"]:
			var attacker=ev.get("attacker",ev.get("hero"))
			if attacker!=null:
				hops[attacker]=0.38
		if ev.kind in ["hit","status"]:
			var text=ev.get("label","")
			var color=Color("#6dffb7")
			if ev.kind=="hit":
				text="Bloqueado" if ev.damage==0 else "−%d%s"%[ev.damage,"!" if ev.critical else ""]
				color=Color("#fff2b0") if ev.critical else (Color("#ff8079") if ev.effectiveness>1 else Color("#aacfe7"))
			pops.append({"x":ev.x,"y":ev.y,"text":text,"color":color,"age":0.0,"kind":ev.kind,"effect":ev.get("effect","impact")})
	for h in g.heroes.values():
		var ready=g.ready_hero(h)
		if ready and not ready_before.get(h.id,false):
			hops[h.id]=0.65
		ready_before[h.id]=ready
	queue_redraw()

func clear_effects():
	seen=0
	pops=[]
	hops={}
	ready_before={}
	visual_points={}

func atlas_draw(texture,index,where,extent):
	if texture==null:
		return
	var tile=Vector2(texture.get_width()/4.0,texture.get_height()/2.0)
	var source=Rect2(Vector2(index%4,index/4 if index>=4 else 0).floor()*tile,tile)
	# explicit integer row (atlas has four columns, two rows)
	source.position.y=floori(index/4.0)*tile.y
	draw_texture_rect_region(texture,Rect2(where-extent/2,extent),source)

func _draw():
	if g==null or size.x<=0 or map_tex==null:
		return
	draw_texture_rect(map_tex,Rect2(Vector2.ZERO,size),false)
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.02,0.075,0.10,0.22))
	var font=ThemeDB.fallback_font
	var scale_factor=size.x/720.0
	for k in g.D.ROUTES:
		var points=PackedVector2Array()
		for p in g.D.ROUTES[k]:
			points.append(pos_xy(p[0],p[1]))
		draw_polyline(points,Color(0.025,0.09,0.09,0.42),15*scale_factor,true)
		draw_polyline(points,Color(0.9,0.85,0.65,0.47),2*scale_factor,true)
	if selected!="" and g.heroes.has(selected):
		var h=g.heroes[selected]
		if h.slot!=null:
			var reach=h.range
			if targeting!="":
				for m in h.moves:
					if m.id==targeting:
						reach=E.rank_skill(g.D.SKILLS[m.id],m.level).range
			draw_circle(unit_pos(h),reach*size.x/100.0,Color(0.15,0.95,0.8,0.09))
			draw_arc(unit_pos(h),reach*size.x/100.0,0,TAU,70,Color(0.25,0.95,0.8,0.65),2.0,true)
	# Fixed slot centers: the coordinates are in the same 100 x 75 map space.
	for s in g.slots.values():
		var p=unit_pos(s)
		if s.hero==null:
			draw_circle(p,24*scale_factor,Color(0.035,0.12,0.17,0.85))
			draw_arc(p,24*scale_factor,0,TAU,32,Color("#81dcca") if deploying!="" else Color("#b4dfd4"),2.7,true)
			draw_string(font,p+Vector2(-10,5)*scale_factor,s.id,HORIZONTAL_ALIGNMENT_CENTER,-1,15*scale_factor,Color.WHITE)
	# Enemy sprite depth order: lower Y on screen gets drawn later.
	var sorted_enemies=g.enemies.duplicate()
	sorted_enemies.sort_custom(func(a,b):return a.y>b.y)
	for e in sorted_enemies:
		var v=visual_points.get(e.id,Vector2(e.x,e.y))
		var p=pos_xy(v.x,v.y)
		var extent=Vector2(49,49)*scale_factor*(1.42 if e.kind=="boss" else 1.0)
		var hop=sin(hops.get(e.id,0.0)/0.38*PI)*8*scale_factor
		draw_circle(p,extent.x*0.26,Color(0,0,0,0.5))
		atlas_draw(zangoes,e.sprite,p-Vector2(0,hop),extent)
		var width=extent.x*0.74
		draw_rect(Rect2(p+Vector2(-width/2,-extent.y*0.53),Vector2(width,5*scale_factor)),Color("#17202c"))
		draw_rect(Rect2(p+Vector2(-width/2,-extent.y*0.53),Vector2(width*e.hp/float(e.hp_max),5*scale_factor)),Color("#fb727c"))
		draw_circle(p+Vector2(extent.x*0.33,-extent.y*0.38),3.6*scale_factor,TYPES.get(e.type,Color.WHITE))
		if e.stun>g.tick:
			draw_arc(p,extent.x*0.37,0,TAU,35,Color("#fcf0a7"),2,true)
	for h in g.active():
		var p=unit_pos(h)
		var hop=sin(hops.get(h.id,0.0)/0.65*PI)*14*scale_factor
		var tint=Color(h.color)
		draw_circle(p,25*scale_factor,Color(0.025,0.08,0.1,0.75))
		draw_arc(p,25*scale_factor,0,TAU,40,tint,3,true)
		if h.id==selected:
			draw_arc(p,29*scale_factor,0,TAU,40,Color.WHITE,2.5,true)
		atlas_draw(sprites,HERO_IDS.find(h.id),p-Vector2(0,hop),Vector2(65,65)*scale_factor)
		var width=52*scale_factor
		draw_rect(Rect2(p+Vector2(-width/2,30*scale_factor),Vector2(width,6*scale_factor)),Color("#162529"))
		draw_rect(Rect2(p+Vector2(-width/2,30*scale_factor),Vector2(width*h.hp/float(h.hp_max),6*scale_factor)),Color("#5bea88"))
		var label=h.name+" · "+str(g.count_blocked(h))+"/4"
		draw_string(font,p+Vector2(-42,49)*scale_factor,label,HORIZONTAL_ALIGNMENT_CENTER,84*scale_factor,13*scale_factor,Color.WHITE)
		if g.ready_hero(h):
			draw_circle(p+Vector2(22,-28)*scale_factor,8*scale_factor,Color(0.1,1,0.4,0.3))
			draw_circle(p+Vector2(22,-28)*scale_factor,5*scale_factor,Color("#80ff9d"))
		if g.disabled(h):
			draw_circle(p+Vector2(-22,-27)*scale_factor,5*scale_factor,Color("#ffcb65"))
	for pop in pops:
		var p=pos_xy(pop.x,pop.y)
		var opacity=clamp(1.0-pop.age/0.85,0.0,1.0)
		if pop.kind=="hit" and pop.age<0.36:
			var radius=(10+pop.age*60)*scale_factor
			var c=Color("#ffdf93") if pop.effect=="slash" else (Color("#78ffdc") if pop.effect=="energy" else Color("#cf9aff") if pop.effect=="mystic" else Color("#ffd4ae"))
			c.a=1.0-pop.age/0.36
			draw_arc(p,radius,0.2,5.6,32,c,5*scale_factor,true)
		var text_pos=p+Vector2(-62,-36-pop.age*38)*scale_factor
		var c=pop.color
		c.a=opacity
		draw_string_outline(font,text_pos,pop.text,HORIZONTAL_ALIGNMENT_CENTER,124*scale_factor,16*scale_factor,3,Color(0.02,0.04,0.08,opacity))
		draw_string(font,text_pos,pop.text,HORIZONTAL_ALIGNMENT_CENTER,124*scale_factor,16*scale_factor,c)

func _gui_input(event):
	if g==null:
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var click=event.position
		var p=[round(click.x/size.x*100.0*100)/100.0,round((1-click.y/size.y)*75.0*100)/100.0]
		var reach=25*size.x/720.0
		var h=g.heroes.get(selected)
		var target_kind=""
		if h!=null and targeting!="":
			target_kind=g.D.SKILLS[targeting].target
		if target_kind=="area":
			area_pressed.emit(p)
		elif target_kind=="enemy":
			var closest=null
			var best=reach*1.7
			for e in g.enemies:
				var v=visual_points.get(e.id,Vector2(e.x,e.y))
				var distance=click.distance_to(pos_xy(v.x,v.y))
				if distance<best:
					best=distance
					closest=e
			if closest!=null:
				enemy_pressed.emit(closest.id)
			else:
				area_pressed.emit(p)
		else:
			var closest=null
			var best=reach*1.5
			for s in g.slots.values():
				var distance=click.distance_to(unit_pos(s))
				if distance<best:
					best=distance
					closest=s
			if closest!=null:
				slot_pressed.emit(closest.id)
			else:
				area_pressed.emit(p)
		accept_event()
