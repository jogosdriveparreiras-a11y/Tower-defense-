extends Control
## Renderiza unidades, rotas, marcadores, alcance e efeitos, mantendo lógica no motor.
signal slot_pressed(sid)
signal enemy_pressed(eid)
signal area_pressed(p)
signal sword_pressed(mid)
const E=preload("res://core/engine.gd")
const D=preload("res://core/data.gd")
const HERO_IDS=["krystal","liz","vikki","yuina","tenma","cory","matt","james"]
const TYPES={"Físico":Color("#f09c81"),"Energia":Color("#6de8d4"),"Místico":Color("#c6a1ff")}
var g
var selected=""
var targeting=""
var deploying=""
var inspected_enemy=-1
var animation_clock=0.0
var seen=0
var pops=[]
var attack_fx=[]
var hops={}
var ready_before={}
var visual_points={}
var map_tex:Texture2D
var sprites:Texture2D
var zangoes:Texture2D
const WORLD_SIZE=Vector2(960,720)
var camera_scale=1.0
var camera_offset=Vector2.ZERO
var touches={}
var drag_start=Vector2.ZERO
var gesture_dragged=false
var mouse_down=false
var last_touch_ms=-1000

func reset_camera():
	camera_scale=maxf(size.x/WORLD_SIZE.x,size.y/WORLD_SIZE.y)
	camera_offset=(size-WORLD_SIZE*camera_scale)/2
	clamp_camera()

func clamp_camera():
	var extent=WORLD_SIZE*camera_scale
	for axis in range(2):
		camera_offset[axis]=(size[axis]-extent[axis])/2 if extent[axis]<=size[axis] else clampf(camera_offset[axis],size[axis]-extent[axis],0)
	queue_redraw()

func zoom_at(old_point,new_point,ratio):
	var world_point=(old_point-camera_offset)/camera_scale
	camera_scale=clampf(camera_scale*ratio,minf(size.x/WORLD_SIZE.x,size.y/WORLD_SIZE.y),3.2*maxf(size.x/WORLD_SIZE.x,size.y/WORLD_SIZE.y))
	camera_offset=new_point-world_point*camera_scale
	clamp_camera()

func pan_by(delta):
	camera_offset+=delta
	clamp_camera()


func _ready():
	mouse_filter=Control.MOUSE_FILTER_STOP
	map_tex=load("res://assets/mapa1.jpg")
	sprites=load("res://assets/sprites.webp")
	zangoes=load("res://assets/zangoes.webp")
	resized.connect(_size_changed)
	reset_camera()

func _size_changed():
	reset_camera()

func pos_xy(x,y):
	return Vector2(x*WORLD_SIZE.x/100.0,(75-y)*WORLD_SIZE.y/75.0)

func unit_pos(unit):
	return pos_xy(unit.x,unit.y)

func _process(delta):
	if g==null:
		return
	animation_clock+=delta
	for e in g.enemies:
		var p=Vector2(e.x,e.y)
		visual_points[e.id]=visual_points.get(e.id,p).lerp(p,1.0-exp(-delta*12.0))
	for key in visual_points.keys():
		if not g.enemies.any(func(e):return e.id==key):
			visual_points.erase(key)
	for pop in pops:
		pop.age+=delta
	pops=pops.filter(func(pop):return pop.age<0.85)
	for fx in attack_fx:
		fx.age+=delta
	attack_fx=attack_fx.filter(func(fx):return fx.age<fx.travel+0.45)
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
		var delay=0.0
		if ev.kind=="hit" or ev.kind=="cast":
			delay=emit_attack_fx(ev)
		if ev.kind in ["hit","status"]:
			var text=ev.get("label","")
			var color=Color("#6dffb7")
			if ev.kind=="hit":
				var defense=ev.get("defense","")
				if defense in ["dodge","teleport"]:
					text="Esquiva" if defense=="dodge" else "Esquiva (TP)"
				elif defense=="block":
					text="Bloqueio · −%.1f"%ev.damage
				else:
					text="Barreira" if ev.damage==0 else "−%.1f%s"%[ev.damage,"!" if ev.critical else ""]
				color=Color("#9ff9df") if defense in ["dodge","teleport","block"] else (Color("#fff2b0") if ev.critical else (Color("#ff8079") if ev.effectiveness>1 else Color("#aacfe7")))
			pops.append({"x":ev.x,"y":ev.y,"text":text,"color":color,"age":-delay,"kind":ev.kind,"effect":ev.get("effect","impact")})
	for h in g.heroes.values():
		var ready=g.ready_hero(h)
		if ready and not ready_before.get(h.id,false):
			hops[h.id]=0.65
		ready_before[h.id]=ready
	queue_redraw()

func clear_effects():
	seen=0
	inspected_enemy=-1
	pops=[]
	attack_fx=[]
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
	draw_set_transform(camera_offset,0,Vector2.ONE*camera_scale)
	draw_texture_rect(map_tex,Rect2(Vector2.ZERO,WORLD_SIZE),false)
	draw_rect(Rect2(Vector2.ZERO,WORLD_SIZE),Color(0.02,0.075,0.10,0.22))
	var font=ThemeDB.fallback_font
	var scale_factor=WORLD_SIZE.x/720.0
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
			draw_circle(unit_pos(h),reach*WORLD_SIZE.x/100.0,Color(0.15,0.95,0.8,0.09))
			draw_arc(unit_pos(h),reach*WORLD_SIZE.x/100.0,0,TAU,70,Color(0.25,0.95,0.8,0.65),2.0,true)
	# Fixed slot centers: the coordinates are in the same 100 x 75 map space.
	for s in g.slots.values():
		var p=unit_pos(s)
		if s.hero==null:
			draw_circle(p,24*scale_factor,Color(0.035,0.12,0.17,0.85))
			draw_arc(p,24*scale_factor,0,TAU,32,Color("#81dcca") if deploying!="" else Color("#b4dfd4"),2.7,true)
			draw_string(font,p+Vector2(-10,5)*scale_factor,s.id,HORIZONTAL_ALIGNMENT_CENTER,-1,15*scale_factor,Color.WHITE)
	# Persistent armed zones, distinct from one-shot attack effects.
	for trap in g.traps:
		var p=unit_pos(trap)
		var radius=trap.radius*WORLD_SIZE.x/100.0
		draw_circle(p,radius,Color(1,0.72,0.18,0.10))
		draw_arc(p,radius,animation_clock,animation_clock+TAU*0.84,44,Color("#f1c55c"),2,true)
		draw_string(font,p+Vector2(-30,4)*scale_factor,"ARM. %.0fs"%(trap.until-g.elapsed),HORIZONTAL_ALIGNMENT_CENTER,60*scale_factor,12*scale_factor,Color("#ffe3a2"))
	# Each fallen sword has its own visible, selectable map position.
	var matt=g.heroes.matt
	if not matt.fallen:
		for mid in matt.dropped_swords:
			if not matt.retrieval.is_empty() and matt.retrieval.mid==mid and matt.retrieval.progress>=matt.retrieval.half:
				continue
			var p=unit_pos(matt.dropped_swords[mid])
			draw_circle(p,15*scale_factor,Color(0.13,0.12,0.16,0.86))
			draw_arc(p,15*scale_factor,animation_clock*2,animation_clock*2+PI*1.6,28,Color("#ffc989"),2,true)
			var axis=Vector2(0.65,-0.76)*scale_factor
			var cross=axis.orthogonal()
			draw_line(p-axis*9,p+axis*13,Color("#efb5bd"),4*scale_factor,true)
			draw_line(p-axis*5-cross*5,p-axis*5+cross*5,Color("#d3b46e"),3*scale_factor,true)
			draw_string_outline(font,p+Vector2(-35,25)*scale_factor,g.D.SKILLS[mid].name,HORIZONTAL_ALIGNMENT_CENTER,70*scale_factor,10*scale_factor,2,Color("#151820"))
			draw_string(font,p+Vector2(-35,25)*scale_factor,g.D.SKILLS[mid].name,HORIZONTAL_ALIGNMENT_CENTER,70*scale_factor,10*scale_factor,Color("#ffe3ae"))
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
		if g.has_status(e,"Queimadura"):
			draw_arc(p,extent.x*0.48,animation_clock*4,animation_clock*4+PI,30,Color("#ff763a"),3,true)
		if g.has_status(e,"Veneno"):
			draw_arc(p,extent.x*0.52,-animation_clock*3,-animation_clock*3+PI,30,Color("#bb75ff"),3,true)
		if e.slow>g.elapsed:
			draw_arc(p,extent.x*0.40,0,PI,22,Color("#90d4ff"),2,true)
		if e.weaken_until>g.elapsed:
			draw_circle(p+Vector2(-extent.x*0.32,-extent.y*0.38),3.6*scale_factor,Color("#c4a3ff"))
		if e.stun>g.elapsed or e.grapple_owner!=null:
			draw_arc(p,extent.x*0.37,0,TAU,35,Color("#fcf0a7"),2,true)
		if e.armor_until>g.elapsed:
			draw_arc(p,extent.x*0.47,0,TAU,35,Color("#77c9ff"),3,true)
		if e.rush_until>g.elapsed:
			draw_arc(p,extent.x*0.42,animation_clock*4,animation_clock*4+PI,35,Color("#f9da61"),3,true)
		if e.id==inspected_enemy:
			draw_arc(p,extent.x*0.54,0,TAU,35,Color.WHITE,2,true)
		if not e.intent.is_empty():
			draw_intent(e.intent,p,extent.x*0.55,scale_factor,true)
			if e.intent.mode!="basic" and e.intent.target!=null and g.heroes.has(e.intent.target):
				var target=g.heroes[e.intent.target]
				if target.slot!=null:
					draw_dashed_line(p,unit_pos(target),Color(1,0.42,0.24,0.75),2*scale_factor,8*scale_factor)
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
		if not h.negative.is_empty():
			draw_circle(p+Vector2(-22,-27)*scale_factor,5*scale_factor,Color("#ffcb65"))
		if g.has_status(h,"Queimadura"):
			draw_arc(p,35*scale_factor,animation_clock*4,animation_clock*4+PI,30,Color("#ff763a"),3,true)
		if g.has_status(h,"Veneno"):
			draw_arc(p,39*scale_factor,-animation_clock*3,-animation_clock*3+PI,30,Color("#bb75ff"),3,true)
		if h.strain_until>g.elapsed:
			var stress_color=Color("#ffc35c") if h.strain_level<=2 else Color("#ff6258")
			draw_arc(p,34*scale_factor,-PI/2,-PI/2+TAU*clampf((h.strain_until-g.elapsed)/(D.STRAIN_WINDOW+h.strain_level-1),0,1),32,stress_color,2,true)
			draw_string(font,p+Vector2(-39,-36)*scale_factor,"E%d"%h.strain_level,HORIZONTAL_ALIGNMENT_CENTER,25*scale_factor,12*scale_factor,stress_color)
		if h.shield>0:
			draw_arc(p,31*scale_factor,0,TAU,40,Color("#6ce5ff"),2,true)
		if not h.intent.is_empty():
			draw_intent(h.intent,p,35*scale_factor,scale_factor,false)
		elif not h.channel.is_empty():
			draw_intent(h.channel,p,35*scale_factor,scale_factor,false)
		elif not h.retrieval.is_empty():
			draw_intent(h.retrieval,p,35*scale_factor,scale_factor,false)
	for fx in attack_fx:
		draw_attack_fx(fx,scale_factor)
	for pop in pops:
		if pop.age<0:
			continue
		var p=pos_xy(pop.x,pop.y)
		var opacity=clamp(1.0-pop.age/0.85,0.0,1.0)
		var text_pos=p+Vector2(-62,-36-pop.age*38)*scale_factor
		var c=pop.color
		c.a=opacity
		draw_string_outline(font,text_pos,pop.text,HORIZONTAL_ALIGNMENT_CENTER,124*scale_factor,16*scale_factor,3,Color(0.02,0.04,0.08,opacity))
		draw_string(font,text_pos,pop.text,HORIZONTAL_ALIGNMENT_CENTER,124*scale_factor,16*scale_factor,c)

func draw_intent(i,p,r,s,is_enemy):
	var color=Color("#ffb56b") if is_enemy else Color("#68e7fa")
	var progress=clampf((g.elapsed-i.start)/maxf(0.01,i.end-i.start),0,1)
	var angle=animation_clock*5.0
	draw_arc(p,r,angle,angle+PI*1.25,32,Color(color.r,color.g,color.b,0.5+0.3*sin(animation_clock*6)),2.5*s,true)
	var width=54*s
	var origin=p+Vector2(-width/2,-r-12*s)
	draw_rect(Rect2(origin,Vector2(width,6*s)),Color("#19212a"))
	draw_rect(Rect2(origin,Vector2(width*progress,6*s)),color)
	var mode=i.get("mode","")
	var symbol={"repair":"+","armor":"◇","heavy":"!","charge":"»","interrupt":"⚡","formation":"↑","basic":"·"}.get(mode,"◷")
	var font=ThemeDB.fallback_font
	draw_string_outline(font,p+Vector2(-18,-r-16*s),symbol,HORIZONTAL_ALIGNMENT_CENTER,36,17*s,3,Color("#111b25"))
	draw_string(font,p+Vector2(-18,-r-16*s),symbol,HORIZONTAL_ALIGNMENT_CENTER,36,17*s,color)

func _gui_input(event):
	if g==null:
		return
	if event is InputEventScreenTouch:
		last_touch_ms=Time.get_ticks_msec()
		if event.pressed:
			touches[event.index]=event.position
			if touches.size()==1:
				drag_start=event.position
				gesture_dragged=false
			else:
				gesture_dragged=true
		elif touches.has(event.index):
			if touches.size()==1 and not gesture_dragged and not event.canceled:
				map_click(event.position)
			touches.erase(event.index)
		accept_event()
		return
	if event is InputEventScreenDrag:
		last_touch_ms=Time.get_ticks_msec()
		if touches.has(event.index):
			var old=touches[event.index]
			if touches.size()>=2:
				var other=touches[touches.keys().filter(func(k):return k!=event.index)[0]]
				zoom_at((old+other)/2,(event.position+other)/2,event.position.distance_to(other)/maxf(1,old.distance_to(other)))
				gesture_dragged=true
			elif gesture_dragged:
				pan_by(event.position-old)
			elif event.position.distance_to(drag_start)>7:
				gesture_dragged=true
				pan_by(event.position-drag_start)
			touches[event.index]=event.position
		accept_event()
		return
	if event is InputEventMagnifyGesture:
		zoom_at(event.position,event.position,event.factor)
		accept_event()
		return
	if event is InputEventMouseButton:
		if event.device==InputEvent.DEVICE_ID_EMULATION and Time.get_ticks_msec()-last_touch_ms<250:
			accept_event()
			return
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			zoom_at(event.position,event.position,1.18 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.18)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				mouse_down=true
				drag_start=event.position
				gesture_dragged=false
			elif mouse_down:
				mouse_down=false
				if not gesture_dragged:map_click(event.position)
		accept_event()
	elif event is InputEventMouseMotion and mouse_down:
		if gesture_dragged:
			pan_by(event.relative)
		elif event.position.distance_to(drag_start)>7:
			gesture_dragged=true
			pan_by(event.position-drag_start)
		accept_event()

func map_click(screen_point):
	var click=(screen_point-camera_offset)/camera_scale
	if not Rect2(Vector2.ZERO,WORLD_SIZE).has_point(click):return
	var p=[round(click.x/WORLD_SIZE.x*100.0*100)/100.0,round((1-click.y/WORLD_SIZE.y)*75.0*100)/100.0]
	var reach=maxf(25*WORLD_SIZE.x/720.0,22/camera_scale)
	var h=g.heroes.get(selected)
	if selected=="matt" and targeting=="" and deploying=="":
		var nearest=""
		var distance=reach*1.1
		for mid in g.heroes.matt.dropped_swords:
			var dd=click.distance_to(unit_pos(g.heroes.matt.dropped_swords[mid]))
			if dd<distance:
				distance=dd
				nearest=mid
		if nearest!="":
			sword_pressed.emit(nearest)
			return
	if targeting=="" and deploying=="" and not g.heroes.matt.retrieval.is_empty() and g.heroes.matt.slot!=null and click.distance_to(unit_pos(g.heroes.matt))<reach:
		slot_pressed.emit(g.heroes.matt.slot)
		return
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
			var enemy=null
			var distance=reach*1.55
			for e in g.enemies:
				var v=visual_points.get(e.id,Vector2(e.x,e.y))
				var d=click.distance_to(pos_xy(v.x,v.y))
				if d<distance:
					distance=d
					enemy=e
			if enemy!=null and targeting=="":
				enemy_pressed.emit(enemy.id)
			else:
				area_pressed.emit(p)

# Each move chooses a distinct visual profile, independent of its damage category.
const FX_PROFILES={
	"pistol":"bullet","inferner":"heavy_bullet","trap":"trap","rescue":"shield",
	"arrow":"arrow","solar":"solar_arrow","paralysis":"rune","hercules":"buff","voodoo":"curse","ritual":"rune",
	"wrestle":"fist","swing":"throw","dome":"fire_dome","deathlock":"grapple","cannon":"fireball",
	"shuriken":"shuriken","venom":"shuriken","vision":"shield","premonition":"time_rune","rewind":"heal",
	"push":"psychic","forcefield":"shield","telekinesis":"psychic","crush":"shockwave",
	"kick":"kick","fuzilar":"energy_bolt","remote":"teleport","evacuate":"teleport",
	"slash":"slash","katana":"red_slash","repulsion":"dark_slash","life":"life_slash","drake":"red_slash",
	"palm":"wind","shear":"wind_blade","yin":"heal","hurricane":"wind_dome","breath":"wind_dome",
	"enemy_baton":"fist","enemy_whip":"electric","enemy_shot":"bullet","enemy_blade":"slash","enemy_cannon":"energy_bolt"}
const FX_PROJECTILES=["bullet","heavy_bullet","arrow","solar_arrow","shuriken","fireball","psychic","energy_bolt","wind","wind_blade","electric"]

func emit_attack_fx(ev):
	var skill=ev.get("skill","")
	var style=FX_PROFILES.get(skill,ev.get("effect","impact"))
	# An offensive manual produces hit events already, so only add cast-only support/area aura.
	if ev.kind=="cast":
		var move=g.D.SKILLS.get(skill,{})
		if move.get("kind","") not in ["heal","shield","buff","dome"] and move.get("target","")!="area":
			return 0.0
		if move.get("target","")=="area" and style not in ["trap","shockwave","time_rune","dark_slash","wind_blade"]:
			return 0.0
	var from=Vector2(ev.get("from_x",ev.x),ev.get("from_y",ev.y))
	var to=Vector2(ev.x,ev.y)
	var travel=0.0
	if style in FX_PROJECTILES:
		travel=clampf(from.distance_to(to)/95.0,0.12,0.45)
	attack_fx.append({"style":style,"from":from,"to":to,"age":0.0,"travel":travel,"critical":ev.get("critical",false)})
	return travel

func fx_color(style):
	if style in ["bullet","heavy_bullet","fist","kick","throw","grapple","trap"]:return Color("#ffe6aa")
	if style in ["arrow","solar_arrow","fireball","fire_dome"]:return Color("#ff9a40")
	if style in ["red_slash","life_slash","dark_slash"]:return Color("#f54c65") if style!="dark_slash" else Color("#b76bff")
	if style in ["psychic","curse","rune","time_rune","teleport"]:return Color("#c5a0ff")
	if style in ["heal","buff","shield","wind","wind_blade","wind_dome"]:return Color("#79ffd3")
	if style in ["slash","shuriken"]:return Color("#e3f5ff")
	return Color("#7df3ff")

func star_blade(at,r,angle,c):
	var points=PackedVector2Array()
	for n in range(8):
		var a=angle+n*TAU/8.0
		points.append(at+Vector2.from_angle(a)*r*(1.0 if n%2==0 else 0.35))
	draw_colored_polygon(points,c)

func draw_attack_fx(fx,s):
	var a=pos_xy(fx.from.x,fx.from.y)
	var b=pos_xy(fx.to.x,fx.to.y)
	var style=fx.style
	var c=fx_color(style)
	var dir=(b-a).normalized()
	if dir.length_squared()<0.01:dir=Vector2.RIGHT
	var normal=dir.orthogonal()
	if fx.travel>0 and fx.age<fx.travel:
		var t=clampf(fx.age/fx.travel,0.0,1.0)
		var p=a.lerp(b,t)
		if style in ["bullet","heavy_bullet"]:
			draw_line(p-dir*minf(36*s,p.distance_to(a)),p,c,4*s,true)
			draw_circle(p,3*s,Color.WHITE)
			if t<0.18:star_blade(a,12*s,t*7,c)
		elif style in ["arrow","solar_arrow"]:
			draw_line(p-dir*23*s,p,c,3*s,true)
			draw_colored_polygon(PackedVector2Array([p+dir*6*s,p-dir*3*s+normal*5*s,p-dir*3*s-normal*5*s]),Color.WHITE)
			if style=="solar_arrow":draw_circle(p,8*s,Color(1.0,0.65,0.1,0.3))
		elif style=="shuriken":
			star_blade(p,10*s,fx.age*35,c)
			draw_circle(p,2*s,Color("#2e526c"))
		elif style=="electric":
			var bolt=PackedVector2Array()
			for i in range(7):
				bolt.append(a.lerp(p,i/6.0)+normal*sin(i*13.0+fx.age*70)*6*s*sin(i*PI/6))
			draw_polyline(bolt,c,3*s,true)
		elif style in ["wind","wind_blade"]:
			draw_arc(p,11*s,dir.angle()-1.1,dir.angle()+1.1,20,c,4*s,true)
			draw_arc(p-dir*8*s,8*s,dir.angle()-0.9,dir.angle()+0.9,16,Color(0.7,1,0.94,0.45),2*s,true)
		else:
			draw_line(a.lerp(b,maxf(0,t-0.35)),p,Color(c.r,c.g,c.b,0.38),6*s,true)
			draw_circle(p,(11 if style=="fireball" else 7)*s,Color(c.r,c.g,c.b,0.3))
			draw_circle(p,5*s,c)
			draw_circle(p,2*s,Color.WHITE)
		return
	var t=clampf((fx.age-fx.travel)/0.45,0.0,1.0)
	c.a=1.0-t
	if style in ["slash","red_slash","dark_slash","life_slash","wind_blade"]:
		var angle=dir.angle()
		var r=(13+t*18)*s
		draw_arc(b,r,angle-1.8+t*2.4,angle+1.0+t*2.4,32,c,6*s,true)
		draw_arc(b,r-5*s,angle-1.7+t*2.4,angle+0.8+t*2.4,28,Color(1,1,1,1-t),2*s,true)
	elif style in ["fireball","fire_dome"]:
		var radius=(12+t*(35 if style=="fire_dome" else 20))*s
		draw_circle(b,radius,Color(1,0.25,0.06,(1-t)*0.2))
		for i in range(8):
			var v=Vector2.from_angle(i*TAU/8+0.4*t)
			draw_circle(b+v*radius,5*s*(1-t)+2*s,c)
		draw_arc(b,radius,0,TAU,40,c,3*s,true)
	elif style in ["heal","buff","shield"]:
		var center=b+Vector2(0,-10*s)
		draw_circle(center,19*s,Color(c.r,c.g,c.b,0.16*(1-t)))
		draw_arc(center,(15+10*t)*s,0,TAU,40,c,3*s,true)
		if style=="heal":
			draw_line(center-Vector2(6,0)*s,center+Vector2(6,0)*s,c,3*s,true)
			draw_line(center-Vector2(0,6)*s,center+Vector2(0,6)*s,c,3*s,true)
		else:
			for i in range(3):draw_arc(center,(9+5*i)*s,0,TAU,20,c,1*s,true)
	elif style in ["rune","curse","time_rune","teleport","psychic"]:
		var r=(10+t*23)*s
		draw_arc(b,r,0,TAU,36,c,2*s,true)
		for i in range(6):
			var v=Vector2.from_angle(i*TAU/6+t)
			draw_line(b+v*r*0.55,b+v*r,c,2*s,true)
		if style=="teleport":
			draw_arc(a,r,0,TAU,36,c,3*s,true)
	elif style in ["throw","grapple","kick","fist","trap","shockwave","wind_dome"]:
		var r=(6+t*(35 if style in ["shockwave","wind_dome"] else 23))*s
		draw_arc(b,r,0,TAU,30,c,3*s,true)
		for i in range(7):
			var v=Vector2.from_angle(i*TAU/7)
			draw_line(b+v*r*0.6,b+v*r*1.25,c,2*s,true)
	else:
		star_blade(b,(5+15*t)*s,t*5,c)
		draw_arc(b,(8+14*t)*s,0,TAU,24,c,2*s,true)
