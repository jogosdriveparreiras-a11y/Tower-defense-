extends Control
## Interface nativa de Godot; o HTML hospeda apenas o canvas e o painel científico.
const E=preload("res://core/engine.gd")
const D=preload("res://core/data.gd")
const MapUI=preload("res://ui/battle_map.gd")
const SkillTile=preload("res://ui/skill_tile.gd")
const RELEASE="3.6.0"
const HERO_IDS=["krystal","liz","vikki","yuina","tenma","cory","matt","james"]
const APPROVED_PORTRAITS={"matt":preload("res://assets/portraits/matt.webp"),"james":preload("res://assets/portraits/james.webp"),"tenma":preload("res://assets/portraits/tenma.webp"),"cory":preload("res://assets/portraits/cory.webp"),"krystal":preload("res://assets/portraits/krystal.webp"),"liz":preload("res://assets/portraits/liz.webp"),"vikki":preload("res://assets/portraits/vikki.webp"),"yuina":preload("res://assets/portraits/yuina.webp")}
const TYPES={"Físico":Color("#f0ad96"),"Energia":Color("#72e6ce"),"Místico":Color("#c8a6ff")}
const VOICES={"krystal":["Pode deixar comigo.","Pronta para agir."],"liz":["Meu arco solar está pronto.","O ritual foi preparado."],"vikki":["Deixa comigo!","Vamos nessa!"],"yuina":["Eu previ isso.","Eu sei o que fazer."],"tenma":["Eu cuido disso.","Telecinese pronta."],"cory":["É só apontar!","Pronto para saltar!"],"matt":["Fique atrás de mim.","Minha espada está pronta."],"james":["Vou segurar a linha.","O vento está comigo."]}
const TARGETS={"enemy":"Inimigo","ally":"Aliado (inclui si)","self":"Si","area":"Área do mapa"}
var g=E.new()
var selected=""
var deploying=""
var targeting=""
var sheet_open=false
var final_open=false
var tab="Combate"
var map_view
var hud
var initiative_bar
var initiative_label
var savings_button
var withdraw_button
var enemy_hint
var rescue_target=""
var instruction
var roster={}
var log_label
var dock
var dock_header
var dock_hp
var dock_passive
var dock_resource
var ritual_button
var dock_quote
var dock_portrait
var dock_skills
var scroll
var pages={}
var tabs={}
var modal
var modal_content
var modal_kind=""
var draft_cards
var seed_entry
var voice_player
var fx_players=[]
var music_player:AudioStreamPlayer
var music_enabled=true
var sound_unlocked=false
var music_volume=0.45
var fx_volume=0.65
var voice_volume=0.80
var last_sound={}
var last_wave=-1
var roster_open=true
var roster_panel
var deploy_toggle
var menu_panel
var notice_panel
var cancel_button
var skill_tiles={}
var skill_owner=""
var audio_cache={}
var voice_enabled=true
var sfx_enabled=true
var last_quote=""
var ready_before={}
var seen_event=0
var portraits:Texture2D
var ui_elapsed=0.0
var cutout_cache={}

func theme_box(color,border=Color("#365665"),radius=10):
	var style=StyleBoxFlat.new()
	style.bg_color=color
	style.border_color=border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left=9
	style.content_margin_right=9
	style.content_margin_top=7
	style.content_margin_bottom=7
	return style

func create_theme():
	var t=Theme.new()
	t.default_font_size=17
	t.default_font=ThemeDB.fallback_font
	t.set_color("font_color","Label",Color("#e6f0f4"))
	t.set_color("font_color","Button",Color("#e6f0f4"))
	t.set_color("font_disabled_color","Button",Color("#8395a0"))
	t.set_stylebox("normal","Button",theme_box(Color(0.035,0.09,0.13,0.92),Color("#45636e"),9))
	t.set_stylebox("hover","Button",theme_box(Color("#30596a"),Color("#5be0c7")))
	t.set_stylebox("pressed","Button",theme_box(Color("#265b56"),Color("#65e6bc")))
	t.set_stylebox("disabled","Button",theme_box(Color("#182a35"),Color("#2c4653")))
	t.set_stylebox("focus","Button",theme_box(Color("#274954"),Color("#78efd8")))
	t.set_stylebox("panel","PanelContainer",theme_box(Color(0.045,0.095,0.13,0.94),Color("#54717b"),10))
	t.set_constant("separation","VBoxContainer",8)
	t.set_constant("separation","HBoxContainer",8)
	t.set_constant("h_separation","GridContainer",7)
	t.set_constant("v_separation","GridContainer",7)
	return t

func label_text(text_value,size_value=18,color=Color("#e6f0f4"),wrap=true):
	var l=Label.new()
	l.text=text_value
	l.add_theme_color_override("font_color",color)
	l.add_theme_font_size_override("font_size",size_value)
	if wrap:
		l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return l

func btn(text_value,callback):
	var b=Button.new()
	b.text=text_value
	b.custom_minimum_size.y=48
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.pressed.connect(callback)
	return b

func vbox(parent):
	var v=VBoxContainer.new()
	v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(v)
	return v

func hbox(parent):
	var h=HBoxContainer.new()
	h.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(h)
	return h

func card(parent):
	var panel=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	return vbox(panel)

func atlas(hid):
	if APPROVED_PORTRAITS.has(hid):
		return APPROVED_PORTRAITS[hid]
	var a=AtlasTexture.new()
	a.atlas=portraits
	var i=HERO_IDS.find(hid)
	var tile=Vector2(portraits.get_width()/4.0,portraits.get_height()/2.0)
	a.region=Rect2(Vector2(i%4,floori(i/4.0))*tile,tile)
	return a

func portrait_button(hid,caption,callback,compact=false):
	var b=Button.new()
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size=Vector2(68,74) if compact else Vector2(110,143)
	b.text=""
	b.tooltip_text=D.HEROES[hid].name
	b.pressed.connect(callback)
	var box=VBoxContainer.new()
	if compact:box.add_theme_constant_override("separation",2)
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left=4 if compact else 7
	box.offset_top=4 if compact else 7
	box.offset_right=-4 if compact else -7
	box.offset_bottom=-4 if compact else -7
	b.add_child(box)
	var image=TextureRect.new()
	image.texture=atlas(hid)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size=Vector2(34,34) if compact else Vector2(60,91)
	image.size_flags_vertical=Control.SIZE_EXPAND_FILL
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(image)
	var l=label_text(caption,11 if compact else 15,Color("#e9f6f5"),false)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(l)
	return [b,l,image]

# Runtime compositing: preserve the approved portrait textures. Remove only
# background-colored pixels connected to an image edge in the contextual view.
func cutout(hid):
	if cutout_cache.has(hid):return cutout_cache[hid]
	var image=atlas(hid).get_image()
	image.convert(Image.FORMAT_RGBA8)
	var w=image.get_width()
	var h=image.get_height()
	var left=image.get_pixel(0,0)
	var right=image.get_pixel(w-1,0)
	var visited=PackedByteArray()
	visited.resize(w*h)
	var queue=PackedInt32Array()
	for x in range(w):
		queue.append(x)
		queue.append((h-1)*w+x)
	for y in range(h):
		queue.append(y*w)
		queue.append(y*w+w-1)
	# Dark fabric on these portraits shares the backdrop hue. Protect its
	# interior using the approved portrait's silhouette, not a regenerated image.
	var protected=PackedVector2Array()
	match hid:
		"james":protected=PackedVector2Array([Vector2(41,190),Vector2(58,157),Vector2(78,140),Vector2(94,121),Vector2(143,123),Vector2(185,147),Vector2(201,181),Vector2(209,245),Vector2(215,299),Vector2(62,299),Vector2(56,250)])
		"matt":protected=PackedVector2Array([Vector2(5,299),Vector2(4,224),Vector2(19,192),Vector2(53,163),Vector2(96,137),Vector2(116,105),Vector2(151,125),Vector2(201,96),Vector2(231,133),Vector2(247,154),Vector2(274,170),Vector2(289,197),Vector2(299,237),Vector2(299,299)])
		"tenma":protected=PackedVector2Array([Vector2(20,299),Vector2(21,227),Vector2(24,182),Vector2(48,153),Vector2(84,126),Vector2(119,117),Vector2(119,104),Vector2(167,113),Vector2(204,110),Vector2(207,91),Vector2(250,70),Vector2(277,59),Vector2(287,69),Vector2(264,77),Vector2(226,96),Vector2(215,112),Vector2(246,108),Vector2(282,100),Vector2(296,105),Vector2(296,119),Vector2(264,124),Vector2(242,129),Vector2(276,146),Vector2(294,161),Vector2(284,160),Vector2(253,145),Vector2(237,143),Vector2(226,165),Vector2(244,185),Vector2(258,210),Vector2(266,299)])
	var cursor=0
	while cursor<queue.size():
		var at=queue[cursor]
		cursor+=1
		if visited[at]!=0:continue
		visited[at]=1
		var x=at%w
		var y=floori(float(at)/w)
		if not protected.is_empty() and Geometry2D.is_point_in_polygon(Vector2(x,y),protected):continue
		var c=image.get_pixel(x,y)
		var dist=minf(Vector3(c.r-left.r,c.g-left.g,c.b-left.b).length(),Vector3(c.r-right.r,c.g-right.g,c.b-right.b).length())
		if dist>0.15 or c.b-c.r<0.018:continue
		image.set_pixel(x,y,Color(c.r,c.g,c.b,0.0))
		if x>0:queue.append(at-1)
		if x<w-1:queue.append(at+1)
		if y>0:queue.append(at-w)
		if y<h-1:queue.append(at+w)
	cutout_cache[hid]=ImageTexture.create_from_image(image)
	return cutout_cache[hid]

func transparent_button(b):
	for state in ["normal","hover","pressed","disabled","focus"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.focus_mode=Control.FOCUS_NONE

# The map itself retains the original 100 x 75 coordinate system, including all hit tests.
# The map covers the canvas; controls float above it.
func pin(node,ax,ay,l,t,r,b):
	node.anchor_left=ax
	node.anchor_right=ax
	node.anchor_top=ay
	node.anchor_bottom=ay
	node.offset_left=l
	node.offset_top=t
	node.offset_right=r
	node.offset_bottom=b
	node.grow_horizontal=Control.GROW_DIRECTION_BEGIN if ax==1.0 else Control.GROW_DIRECTION_END
	node.grow_vertical=Control.GROW_DIRECTION_BEGIN if ay==1.0 else Control.GROW_DIRECTION_END

func floating_panel(parent=null):
	if parent==null:parent=self
	var panel=PanelContainer.new()
	var style=theme_box(Color(0.035,0.075,0.105,0.90),Color("#597581"),10)
	style.shadow_color=Color(0,0,0,0.4)
	style.shadow_size=5
	style.shadow_offset=Vector2(0,3)
	panel.add_theme_stylebox_override("panel",style)
	parent.add_child(panel)
	return panel

func compact_button(text_value,callback):
	var b=btn(text_value,callback)
	b.custom_minimum_size.y=44
	b.add_theme_font_size_override("font_size",14)
	return b

func _ready():
	theme=create_theme()
	portraits=load("res://assets/portraits.webp")
	setup_audio()
	var terrain=TextureRect.new()
	terrain.texture=load("res://assets/mapa1.jpg")
	terrain.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	terrain.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	terrain.modulate=Color(0.26,0.36,0.39)
	terrain.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(terrain)
	terrain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	build_combat()
	# Compact status plate, outside the playable center.
	var status=floating_panel()
	pin(status,0,0,10,10,312,10)
	var status_col=vbox(status)
	status_col.add_theme_constant_override("separation",4)
	hud=label_text("",15,Color("#f3f8f6"),false)
	status_col.add_child(hud)
	initiative_label=label_text("",13,Color("#f5d789"),false)
	status_col.add_child(initiative_label)
	initiative_bar=ProgressBar.new()
	initiative_bar.max_value=100
	initiative_bar.custom_minimum_size.y=11
	initiative_bar.show_percentage=false
	initiative_bar.add_theme_stylebox_override("background",theme_box(Color("#233543"),Color("#47606c"),4))
	initiative_bar.add_theme_stylebox_override("fill",theme_box(Color("#e4bc5e"),Color("#ffe29a"),4))
	status_col.add_child(initiative_bar)
	savings_button=compact_button("Poupar básicos",toggle_savings)
	savings_button.custom_minimum_size.y=36
	savings_button.tooltip_text="Suspende ataques básicos para acumular Iniciativa; manobras manuais continuam disponíveis."
	var headrow=hbox(status_col)
	savings_button.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	headrow.add_child(savings_button)
	var zoom_reset=compact_button("Mapa",map_view.reset_camera)
	zoom_reset.custom_minimum_size.y=36
	zoom_reset.tooltip_text="Restaurar zoom e posição do mapa"
	headrow.add_child(zoom_reset)
	# Secondary views are overlays. They do not pause the simulation.
	menu_panel=floating_panel()
	var menu_col=vbox(menu_panel)
	var menu_header=hbox(menu_col)
	menu_header.add_child(label_text("Gakko Chikara TD · "+RELEASE,20,Color("#9ff2dc"),false))
	var menu_close=compact_button("Voltar ao combate",tab_selected.bind("Combate"))
	menu_close.size_flags_horizontal=Control.SIZE_SHRINK_END
	menu_header.add_child(menu_close)
	scroll=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	menu_col.add_child(scroll)
	var body=vbox(scroll)
	for name in ["Elenco","Config"]:
		pages[name]=vbox(body)
	build_roster()
	build_config()
	# Transparent contextual portrait; learned maneuvers directly underneath.
	dock=VBoxContainer.new()
	dock.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(dock)
	pin(dock,1,1,-10,-10,-10,-10)
	dock.add_theme_constant_override("separation",3)
	var top=HBoxContainer.new()
	top.mouse_filter=Control.MOUSE_FILTER_IGNORE
	top.alignment=BoxContainer.ALIGNMENT_END
	dock.add_child(top)
	var details=VBoxContainer.new()
	details.mouse_filter=Control.MOUSE_FILTER_IGNORE
	details.alignment=BoxContainer.ALIGNMENT_END
	details.add_theme_constant_override("separation",2)
	top.add_child(details)
	dock_header=label_text("",16,Color.WHITE,false)
	dock_hp=label_text("",13,Color("#a4efad"),false)
	dock_resource=label_text("",12,Color("#ffe0a2"),false)
	for line in [dock_header,dock_hp,dock_resource]:
		line.add_theme_color_override("font_outline_color",Color("#08121c"))
		line.add_theme_constant_override("outline_size",7)
		details.add_child(line)
	withdraw_button=compact_button("Retirar · 10 I",withdraw_selected)
	withdraw_button.custom_minimum_size.y=35
	details.add_child(withdraw_button)
	var close=compact_button("×",close_dock)
	close.custom_minimum_size=Vector2(42,35)
	close.size_flags_horizontal=Control.SIZE_SHRINK_END
	details.add_child(close)
	dock_portrait=Button.new()
	transparent_button(dock_portrait)
	dock_portrait.custom_minimum_size=Vector2(146,146)
	dock_portrait.expand_icon=true
	dock_portrait.pressed.connect(func():show_sheet(selected))
	dock_portrait.tooltip_text="Abrir ficha e pausar"
	top.add_child(dock_portrait)
	dock_passive=label_text("",12,Color("#a8d5d9"))
	dock_passive.visible=false
	dock.add_child(dock_passive)
	dock_quote=label_text("",12,Color("#e5d5af"))
	dock_quote.add_theme_color_override("font_outline_color",Color("#08121c"))
	dock_quote.add_theme_constant_override("outline_size",6)
	dock_quote.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	dock_quote.max_lines_visible=1
	dock_quote.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	dock.add_child(dock_quote)
	ritual_button=compact_button("Acelerar",tap_ritual)
	dock.add_child(ritual_button)
	dock_skills=HBoxContainer.new()
	dock_skills.alignment=BoxContainer.ALIGNMENT_END
	dock_skills.mouse_filter=Control.MOUSE_FILTER_IGNORE
	dock_skills.add_theme_constant_override("separation",4)
	dock.add_child(dock_skills)
	# The top-right menu remains reachable in either secondary view.
	var tools_row=HBoxContainer.new()
	tools_row.add_theme_constant_override("separation",5)
	add_child(tools_row)
	pin(tools_row,1,0,-315,10,-10,54)
	for item in [["Elenco","Elenco"],["DRAGO","Balanceamento"],["Config","Config"]]:
		var b=compact_button(item[0],tab_selected.bind(item[1]))
		tools_row.add_child(b)
		tabs[item[1]]=b
	var fullscreen=compact_button("⛶",toggle_fullscreen)
	fullscreen.custom_minimum_size.x=48
	fullscreen.tooltip_text="Tela cheia"
	tools_row.add_child(fullscreen)
	# Menu must cover the battlefield controls, but not the top navigation.
	move_child(menu_panel,tools_row.get_index()-1)
	resized.connect(fit_content)
	fit_content()
	tab_selected("Combate")
	refresh()
	if OS.has_feature("web"):
		call_parent("gakkoReady",RELEASE)
	if "--ui-smoke" in OS.get_cmdline_user_args():
		call_deferred("smoke")

func fit_content():
	if not is_instance_valid(map_view):
		return
	map_view.position=Vector2.ZERO
	map_view.size=size
	if is_instance_valid(menu_panel):
		var width=minf(size.x-36,740)
		menu_panel.position=Vector2((size.x-width)/2,66)
		menu_panel.size=Vector2(width,maxf(220,size.y-80))
	if is_instance_valid(notice_panel):
		var width=minf(390,maxf(220,size.x-600))
		notice_panel.anchor_left=0.5
		notice_panel.anchor_right=0.5
		notice_panel.anchor_top=1
		notice_panel.anchor_bottom=1
		notice_panel.offset_left=-width/2
		notice_panel.offset_right=width/2
		notice_panel.offset_top=-109
		notice_panel.offset_bottom=-109
		notice_panel.grow_vertical=Control.GROW_DIRECTION_BEGIN

func build_combat():
	map_view=MapUI.new()
	map_view.g=g
	add_child(map_view)
	map_view.slot_pressed.connect(on_slot)
	map_view.enemy_pressed.connect(on_enemy)
	map_view.area_pressed.connect(on_area)
	map_view.sword_pressed.connect(on_sword)
	notice_panel=floating_panel()
	var info=vbox(notice_panel)
	info.add_theme_constant_override("separation",3)
	instruction=label_text("",15,Color("#c0f9e8"))
	instruction.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	info.add_child(instruction)
	enemy_hint=label_text("",12,Color("#ffcf86"))
	info.add_child(enemy_hint)
	log_label=label_text("",12,Color("#c2d5db"))
	log_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	info.add_child(log_label)
	cancel_button=compact_button("Cancelar alvo",cancel_selection)
	info.add_child(cancel_button)
	# Deployment palette floats at the left thumb. It collapses after placing a character.
	deploy_toggle=compact_button("Implantar · 20 I",toggle_roster)
	add_child(deploy_toggle)
	pin(deploy_toggle,0,1,10,-56,166,-10)
	roster_panel=floating_panel()
	pin(roster_panel,0.5,1,-340,-63,340,-63)
	var rv=vbox(roster_panel)
	rv.add_theme_constant_override("separation",4)
	var grid=GridContainer.new()
	grid.columns=8
	grid.add_theme_constant_override("h_separation",4)
	grid.add_theme_constant_override("v_separation",4)
	rv.add_child(grid)
	for hid in HERO_IDS:
		var row=portrait_button(hid,D.HEROES[hid].name,select_deploy.bind(hid),true)
		grid.add_child(row[0])
		roster[hid]=row

func toggle_roster():
	roster_open=not roster_open
	if roster_open:
		selected=""
		targeting=""
		deploying=""
	refresh()

func toggle_fullscreen():
	if OS.has_feature("web"):
		call_parent("gakkoFullscreen","")
	else:
		var mode=DisplayServer.window_get_mode()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

func build_roster():
	var page=pages.Elenco
	page.add_child(label_text("Elenco",25))
	page.add_child(label_text("Posturas geram EXP e Iniciativa. Cada nível desbloqueia ou aprimora manobras até 5★; os atributos base permanecem fixos.",16,Color("#a8c5cf")))
	var grid=GridContainer.new()
	grid.columns=4
	page.add_child(grid)
	for hid in HERO_IDS:
		var row=portrait_button(hid,D.HEROES[hid].name,show_sheet.bind(hid))
		grid.add_child(row[0])
		var panel=card(page)
		var h=D.HEROES[hid]
		panel.add_child(label_text(h.name+" · "+h.role,20,TYPES[h.type]))
		panel.add_child(label_text("PV %s · Impacto %s · Armadura %s · Poder %s · Escudo %s · Velocidade %s"%[h.hp,h.impact,h.armor,h.power,h.ward,h.speed],16))
		panel.add_child(label_text("Postura: "+h.posture+" — "+h.posture_desc+" · Iniciativa: "+posture_text(hid),15,Color("#a3c0ca")))

func build_config():
	var p=card(pages.Config)
	p.add_child(label_text("Configuração",25))
	p.add_child(label_text("Semente da partida",17))
	seed_entry=LineEdit.new()
	seed_entry.text=str(g.seed_value)
	seed_entry.placeholder_text="42"
	seed_entry.custom_minimum_size.y=48
	p.add_child(seed_entry)
	p.add_child(btn("Nova partida",restart))
	audio_option(p,"Música",music_enabled,music_volume,"music")
	audio_option(p,"Efeitos sonoros",sfx_enabled,fx_volume,"fx")
	audio_option(p,"Vozes",voice_enabled,voice_volume,"voice")
	p.add_child(label_text("Iniciativa: 0,5/s e bônus maiores de Posturas. Todos os ataques custam Iniciativa. Recursos individuais não reiniciam na reserva. Implantar 20, retirar 10; máximo de 4 heróis. Os mortos não voltam; retirar preserva PV e recargas. Preparações podem ser interrompidas. O relógio só pausa em fichas e cartas.",16,Color("#a8c5cf")))

func setup_audio():
	var config=ConfigFile.new()
	if config.load("user://audio.cfg")==OK:
		music_enabled=config.get_value("audio","music_enabled",true)
		sfx_enabled=config.get_value("audio","fx_enabled",true)
		voice_enabled=config.get_value("audio","voice_enabled",true)
		music_volume=clampf(config.get_value("audio","music_volume",0.45),0,1)
		fx_volume=clampf(config.get_value("audio","fx_volume",0.65),0,1)
		voice_volume=clampf(config.get_value("audio","voice_volume",0.8),0,1)
	music_player=AudioStreamPlayer.new()
	add_child(music_player)
	var stream=load("res://assets/music/battle.ogg")
	stream.loop=true
	music_player.stream=stream
	voice_player=AudioStreamPlayer.new()
	add_child(voice_player)
	for i in range(6):
		var player=AudioStreamPlayer.new()
		add_child(player)
		fx_players.append(player)
	apply_audio()

func save_audio():
	var c=ConfigFile.new()
	for entry in [["music_enabled",music_enabled],["fx_enabled",sfx_enabled],["voice_enabled",voice_enabled],["music_volume",music_volume],["fx_volume",fx_volume],["voice_volume",voice_volume]]:
		c.set_value("audio",entry[0],entry[1])
	c.save("user://audio.cfg")

func audio_db(value,headroom=0.0):
	return linear_to_db(maxf(value,0.0001))+headroom

func apply_audio():
	music_player.volume_db=audio_db(music_volume,-3)
	voice_player.volume_db=audio_db(voice_volume)
	for player in fx_players:
		player.volume_db=audio_db(fx_volume,-7)
	if music_enabled and sound_unlocked:
		if not music_player.playing:
			music_player.play()
	else:
		music_player.stop()
	if not sfx_enabled:
		for player in fx_players:player.stop()
	if not voice_enabled:voice_player.stop()

func _input(event):
	# Browsers allow audio only after the first deliberate touch/click.
	if not sound_unlocked and ((event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed) or (event is InputEventKey and event.pressed)):
		sound_unlocked=true
		apply_audio()

func audio_option(parent,title,enabled,value,kind):
	var row=hbox(parent)
	var toggle=CheckButton.new()
	toggle.text=title
	toggle.button_pressed=enabled
	toggle.custom_minimum_size=Vector2(175,44)
	row.add_child(toggle)
	var slider=HSlider.new()
	slider.min_value=0
	slider.max_value=1
	slider.step=0.05
	slider.value=value
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y=44
	row.add_child(slider)
	toggle.toggled.connect(func(on):
		match kind:
			"music":music_enabled=on
			"fx":sfx_enabled=on
			"voice":voice_enabled=on
		apply_audio()
		save_audio())
	slider.value_changed.connect(func(amount):
		match kind:
			"music":music_volume=amount
			"fx":fx_volume=amount
			"voice":voice_volume=amount
		apply_audio()
		save_audio())

func play_sfx(name):
	if not sfx_enabled or not sound_unlocked:
		return
	var now=Time.get_ticks_msec()
	if now-int(last_sound.get(name,-1000))<120:
		return
	var stream=audio_cache.get(name)
	if stream==null:
		var path="res://assets/fx/"+name+".mp3"
		if not ResourceLoader.exists(path):
			return
		stream=load(path)
		audio_cache[name]=stream
	for player in fx_players:
		if not player.playing:
			player.stream=stream
			player.play()
			last_sound[name]=now
			return

func tab_selected(name):
	if name=="Balanceamento":
		if OS.has_feature("web"):
			call_parent("gakkoShowBalance","")
		else:
			OS.shell_open("https://gakko-chikara-td.vercel.app/?balance=1")
		return
	tab=name
	menu_panel.visible=name!="Combate"
	for k in pages:
		pages[k].visible=k==name
	for k in tabs:
		tabs[k].modulate=Color("#72e6ce") if k==name else Color.WHITE
	scroll.scroll_vertical=0
	refresh()

func call_parent(method,payload):
	if not OS.has_feature("web"):
		return
	var window=JavaScriptBridge.get_interface("window")
	if window!=null:
		var parent_window=window.parent
		if parent_window!=null:
			match method:
				"gakkoCapture":parent_window.gakkoCapture(payload)
				"gakkoAbandon":parent_window.gakkoAbandon()
				"gakkoShowBalance":parent_window.gakkoShowBalance()
				"gakkoReady":parent_window.gakkoReady(payload)
				"gakkoFullscreen":parent_window.gakkoFullscreen()

func capture():
	if OS.has_feature("web") and not g.drago_waves.is_empty():
		call_parent("gakkoCapture",JSON.stringify({"seed":g.seed_value,"tick":g.tick,"elapsedSeconds":g.elapsed,"estado":g.estado,"drago":g.drago()},"",false,true))

func after_change():
	capture()
	play_events()
	map_view.update_battle()
	refresh()

func _process(delta):
	if "--ui-smoke" in OS.get_cmdline_user_args():
		return
	if g.estado=="EM_ONDA" and not sheet_open:
		# Actual frame delta drives simulation. Cap only an extraordinary suspended-browser jump.
		if g.advance(minf(delta,0.25)):
			after_change()

func advance_for_test(seconds):
	if g.estado=="EM_ONDA" and not sheet_open:
		if g.advance(seconds):
			after_change()

func posture_text(hid):
	var names={"hit":"acerto","kill":"abate","hurt":"dano recebido","block":"bloqueio","spawn":"entrada inimiga","prevent":"Premonição","protect":"dano absorvido","control":"controle","interrupt":"interrupção","trap":"armadilha ativada","support":"suporte","evade":"esquiva","rescue":"resgate","ritual":"ritual concluído"}
	var parts=[]
	for key in D.POSTURE_BONUS[hid]:
		parts.append("%s +%.2f I"%[names[key],D.POSTURE_BONUS[hid][key]])
	return ", ".join(PackedStringArray(parts))

func resource_text(h):
	match h.id:
		"krystal": return "Munição %d/%d · sem recarga durante a run"%[h.ammo,D.AMMO_MAX]
		"liz": return "Magia %.1f/%.0f · Ritual recupera Magia"%[h.magic,D.MAGIC_MAX]
		"vikki": return "Shin %.1f/%.0f · +1/s"%[h.shin,D.SHIN_MAX]
		"james": return "Shin %.1f/%.0f · +1/s fora de Fôlego"%[h.shin,D.SHIN_MAX]
		"cory","yuina":
			var left=maxf(0,h.strain_until-g.elapsed)
			return "Estresse %d · %.1f s · Próximo uso: −%.0f%% PV"%[h.strain_level,left,g.next_strain_percent(h)] if left>0 else "Estresse 0 · Uso seguro"
		"tenma": return "Barreiras destruídas: recebe dano excedente das barreiras próprias."
		"matt": return ("Espadas no chão: "+", ".join(PackedStringArray(h.dropped_swords.keys())) if not h.dropped_swords.is_empty() else "Espadas disponíveis")
	return ""

func defense_text(unit):
	return "Esquiva %.1f%% · Bloqueio %.1f%%"%[g.defense_chance(unit,"dodge"),g.defense_chance(unit,"block")]

func state_label(unit,name):
	if name=="Veneno":
		return "Veneno · próximo pulso %.1f%% PV · até purificação"%g.dot_percent(unit,name)
	return name+" · "+D.STATUS_DESC.get(name,"")+" · %.1f s"%maxf(0,unit.negative[name]-g.elapsed)

func skill_resource_text(sk):
	var resource=sk.get("resource","")
	var label={"ammo":"balas","shin":"Shin","magic":"Magia"}.get(resource,"")
	var value=(" · %d %s"%[sk.resource_cost,label]) if resource!="" else ""
	if sk.get("strain",false):
		value+=" · Estresse: 8 s de descanso; repetição: 2%, 4%, 8%... dos PV e +1 s a cada nível"
	if sk.get("sword",false):
		value+=" · Espada recuperável"
	if sk.get("burn_chance",0)>0:
		value+=" · %.0f%% Queimadura (%.1f s)"%[sk.burn_chance,sk.burn_duration]
	if sk.get("poison_chance",0)>0:
		value+=" · %.0f%% Veneno progressivo"%sk.poison_chance
	if sk.get("ignore_dodge",false):
		value+=" · Ignora Esquiva"
	if sk.get("ignore_block",false):
		value+=" · Ignora Bloqueio"
	if sk.get("cleanse_dot",false):
		value+=" · Purifica Queimadura e Veneno"
	return value

func tap_ritual():
	if (selected=="james" and g.breath_tap()) or (selected=="liz" and g.ritual_tap()):
		after_change()

func on_sword(mid):
	if selected=="matt" and targeting=="" and g.retrieve_sword(mid):
		after_change()

func toggle_savings():
	g.hold_basics=not g.hold_basics
	refresh()

func withdraw_selected():
	if selected!="" and g.withdraw_hero(selected):
		close_dock()
		after_change()

func select_deploy(hid):
	if g.heroes[hid].slot!=null:
		selected=hid
		deploying=""
		targeting=""
		rescue_target=""
		roster_open=false
		say(hid,0)
		refresh()
		return
	if not g.slots.values().any(func(s):return g.can_deploy(hid,s.id)):
		return
	deploying=hid
	roster_open=false
	rescue_target=""
	selected=""
	targeting=""
	refresh()

func close_dock():
	rescue_target=""
	selected=""
	targeting=""
	refresh()

func cancel_selection():
	rescue_target=""
	deploying=""
	targeting=""
	refresh()

func on_slot(sid):
	if sheet_open or g.estado not in ["PREP","EM_ONDA"]:
		return
	var s=g.slots[sid]
	if targeting!="":
		if targeting=="evacuate":
			if rescue_target!="":
				if s.hero==null:
					use_target([rescue_target,sid])
				return
			if s.hero!=null:
				var move=g.heroes[selected].moves.filter(func(m):return m.id==targeting)
				if not move.is_empty() and g.valid_target(g.heroes[selected],move[0],s.hero)!=null:
					rescue_target=s.hero
					refresh()
				return
		var target_kind=D.SKILLS[targeting].target
		if target_kind in ["ally","self"] and s.hero!=null:
			use_target(s.hero)
		else:
			instruction.text="Selecione o alvo indicado na manobra."
		return
	if s.hero!=null:
		selected=s.hero
		roster_open=false
		deploying=""
		say(selected,0)
		refresh()
	elif deploying!="":
		var hid=deploying
		if g.place_hero(sid,hid):
			selected=hid
			deploying=""
			roster_open=false
			play_sfx("deploy")
			say(hid,0)
			after_change()
		else:
			instruction.text="Implantação indisponível."
	else:
		instruction.text="Escolha um herói e toque em uma plataforma livre."

func on_enemy(eid):
	if targeting!="" and D.SKILLS[targeting].target=="enemy":
		use_target(eid)
	else:
		map_view.inspected_enemy=eid
		refresh()

func on_area(p):
	if targeting!="" and D.SKILLS[targeting].target=="area":
		use_target(p)
	elif targeting!="":
		instruction.text="Escolha um alvo válido ao alcance."
	elif deploying=="":
		map_view.inspected_enemy=-1
		close_dock()

func choose_move(mid):
	if selected=="":
		return
	if mid in ["ritual","breath"]:
		if g.heroes[selected].channel.get("mode","")==mid:
			tap_ritual()
		elif g.cast(selected,mid,selected):
			targeting=""
			after_change()
		return
	targeting=mid
	rescue_target=""
	deploying=""
	refresh()

func use_target(target):
	if g.cast(selected,targeting,target):
		targeting=""
		rescue_target=""
		after_change()
	else:
		instruction.text="Alvo inválido ou fora do alcance. Escolha outro."

func say(hid,which):
	if hid=="" or not VOICES.has(hid):
		return
	last_quote=D.HEROES[hid].name+": “"+VOICES[hid][which]+"”"
	if voice_enabled:
		var path="res://assets/voices/%s-%d.mp3"%[hid,which]
		if ResourceLoader.exists(path):
			voice_player.stream=load(path)
			voice_player.play()

func play_events():
	if g.estado=="EM_ONDA" and g.onda_idx!=last_wave:
		last_wave=g.onda_idx
		play_sfx("wave")
	for h in g.heroes.values():
		var ready=g.ready_hero(h)
		if ready and not ready_before.get(h.id,false):
			say(h.id,1)
		ready_before[h.id]=ready
	for ev in g.events:
		if ev.id<=seen_event:
			continue
		seen_event=ev.id
		var profile=MapUI.FX_PROFILES.get(ev.get("skill",""),ev.get("effect","impact"))
		var fx={
			"bullet":"gun","heavy_bullet":"gun","arrow":"bow","solar_arrow":"bow",
			"shuriken":"shuriken","fireball":"fire","fire_dome":"fire",
			"wind":"wind","wind_blade":"wind","wind_dome":"wind",
			"red_slash":"slash","dark_slash":"slash","life_slash":"slash",
			"fist":"impact","kick":"impact","throw":"impact","grapple":"impact",
			"psychic":"energy","energy_bolt":"energy","electric":"energy",
			"rune":"mystic","curse":"mystic","time_rune":"mystic","teleport":"mystic",
			"heal":"mystic","buff":"mystic","shield":"shield","trap":"impact","shockwave":"impact"
		}.get(profile,ev.get("effect","impact"))
		if ev.kind=="hit":
			var defense=ev.get("defense","")
			if defense in ["dodge","teleport"]:fx="dodge"
			elif defense=="block":fx="shield"
			play_sfx(fx)
		elif ev.kind=="cast":
			var move=D.SKILLS.get(ev.get("skill",""),{})
			if move.get("kind","") in ["heal","shield","buff","dome"] or move.get("target","")=="area":
				play_sfx(fx)
		elif ev.kind=="status" and ev.get("label","")=="Premonição":
			play_sfx("mystic")

func free_children(node):
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func refresh():
	if hud==null or dock==null:
		return
	hud.text="♥ %d  ·  ONDA %d/5  ·  %02d:%02d  ·  %d/4"%[g.vidas,g.onda_idx+1,floori(g.elapsed/60.0),floori(g.elapsed)%60,g.active().size()]
	initiative_bar.value=g.initiative
	initiative_label.text="INI %.1f/100 · %d/8 vivos"%[g.initiative,8-g.tactics.deaths]
	savings_button.text="Básicos: suspensos" if g.hold_basics else "Poupar básicos"
	savings_button.modulate=Color("#f7d38a") if g.hold_basics else Color.WHITE
	if selected!="" and g.heroes[selected].slot==null:
		close_dock()
		return
	if targeting!="" and selected!="":
		var m= g.heroes[selected].moves.filter(func(x):return x.id==targeting)
		if m.is_empty() or not g.is_ready(g.heroes[selected],m[0]):
			targeting=""
			rescue_target=""
	if deploying!="" and (g.heroes[deploying].slot!=null or g.heroes[deploying].fallen):
		deploying=""
	map_view.selected=selected
	map_view.deploying=deploying
	map_view.targeting=targeting
	map_view.queue_redraw()
	if targeting!="":
		var s=D.SKILLS[targeting]
		instruction.text="%s · Toque em %s ao alcance."%[s.name,TARGETS[s.target].to_lower()] if rescue_target=="" else "Resgate: escolha uma plataforma livre."
	elif deploying!="":
		instruction.text=D.HEROES[deploying].name+" · toque em um slot livre."
	elif g.estado=="PREP":
		instruction.text="Escolha um herói e toque em uma plataforma."
	else:
		instruction.text="Toque na espada caída para recuperá-la." if selected=="matt" and not g.heroes.matt.dropped_swords.is_empty() else ""
	instruction.visible=instruction.text!=""
	cancel_button.visible=targeting!="" or deploying!=""
	var inspected=g.enemies.filter(func(e):return e.id==map_view.inspected_enemy)
	enemy_hint.text=""
	if not inspected.is_empty():
		var e=inspected[0]
		enemy_hint.text=e.name+" · "+("Preparando "+e.intent.label+" (%.1f s)"%maxf(0,e.intent.end-g.elapsed) if not e.intent.is_empty() else "Em avanço")
		enemy_hint.text+=" · PV %.1f/%d · "%[e.hp,e.hp_max]+defense_text(e)
		var states=[]
		for name in e.dots:
			states.append(state_label(e,name))
		if e.armor_until>g.elapsed:states.append("Blindagem: −50% dano")
		if e.control_at>g.elapsed and e.stun<=g.elapsed:states.append("Resiste a controle")
		if e.stun>g.elapsed:states.append("Atordoado")
		if e.slow>g.elapsed:states.append("Lento")
		if e.weaken_until>g.elapsed:states.append("Enfraquecido")
		if e.bleed_until>g.elapsed:states.append("Ferido")
		if e.kind=="drone":states.append("Voo: ignora armadilhas de chão")
		if e.kind in ["construct","elite","boss"]:states.append("Resiste a deslocamento")
		if not states.is_empty():enemy_hint.text+=" · "+", ".join(PackedStringArray(states))
	for hid in HERO_IDS:
		var h=g.heroes[hid]
		var available=g.slots.values().any(func(s):return g.can_deploy(hid,s.id))
		roster[hid][0].disabled=not available and h.slot==null
		roster[hid][0].modulate=Color("#77ffdc") if deploying==hid or selected==hid else Color.WHITE
		roster[hid][2].modulate=Color(0.35,0.35,0.39) if (h.slot==null and not available) or (h.slot!=null and not g.ready_hero(h)) else Color.WHITE
		var status="MORTO" if h.fallen else ("Em campo" if h.slot!=null else ("%d PV"%h.hp))

		roster[hid][1].text="%s\n%s"%[h.name,status]
	log_label.text="%d abates · %d fugas"%[g.total_abates,g.total_fugas]
	enemy_hint.visible=enemy_hint.text!=""
	notice_panel.visible=tab=="Combate" and (instruction.visible or enemy_hint.visible)
	log_label.visible=false
	deploy_toggle.visible=tab=="Combate"
	roster_panel.visible=roster_open and tab=="Combate" and deploying==""
	deploy_toggle.text="Fechar elenco" if roster_panel.visible else "Implantar · 20 I"
	deploy_toggle.modulate=Color("#8befca") if g.initiative>=D.DEPLOY_COST and g.active().size()<D.MAX_ACTIVE else Color.WHITE
	dock.visible=selected!="" and tab=="Combate"
	if dock.visible:
		var h=g.heroes[selected]
		dock_header.text=h.name+" · "+str(h.level)
		dock_header.add_theme_color_override("font_color",TYPES[h.type])
		dock_hp.text="PV %.0f/%d"%[h.hp,h.hp_max]
		dock_resource.text=compact_resource(h)
		var channel_mode=h.channel.get("mode","")
		ritual_button.visible=channel_mode in ["ritual","breath"]
		ritual_button.text="Acelerar Fôlego" if channel_mode=="breath" else "Acelerar ritual + Magia"
		ritual_button.disabled=not ritual_button.visible or g.elapsed+0.000001<h.channel.get("tap_at",0) or (channel_mode=="ritual" and h.magic>=D.MAGIC_MAX)
		dock_passive.text=D.PASSIVES[h.passive][0]+" · "+g.passive_note(h)+" · "+defense_text(h)+(" · "+", ".join(PackedStringArray(h.negative.keys())) if not h.negative.is_empty() else "")
		dock_quote.text=last_quote if last_quote.begins_with(h.name+":") else ""
		if not h.intent.is_empty():
			dock_quote.text="Preparando %s · %.1f s"%[h.intent.label,maxf(0,h.intent.end-g.elapsed)]
		elif not h.channel.is_empty():
			dock_quote.text="Canalizando %s · %.1f s"%[h.channel.label,maxf(0,h.channel.end-g.elapsed)]
		elif not h.retrieval.is_empty():
			dock_quote.text="Recuperando espada · %.1f s"%maxf(0,h.retrieval.end-g.elapsed)
		if not h.negative.is_empty():
			dock_quote.text+=" · "+", ".join(PackedStringArray(h.negative.keys()))
		withdraw_button.disabled=g.initiative<D.WITHDRAW_COST or g.estado!="EM_ONDA"
		dock_portrait.icon=cutout(h.id)
		dock_portrait.modulate=Color(0.42,0.42,0.48) if not h.moves.is_empty() and not g.ready_hero(h) else Color.WHITE
		dock_quote.visible=dock_quote.text!=""
		var mids=[h.basic_id]
		for move in h.moves:mids.append(move.id)
		if skill_owner!=h.id or skill_tiles.keys()!=mids:
			free_children(dock_skills)
			skill_tiles={}
			skill_owner=h.id
		add_skill_tile(h,h.basic_id,h.basic_level,h.basic_at,false,true)
		for move in h.moves:
			add_skill_tile(h,move.id,move.level,move.ready_at,g.is_ready(h,move),false)
	if g.estado=="DRAFT" and not sheet_open and modal_kind!="draft":
		show_draft()
	elif g.estado in ["VITORIA","DERROTA"] and not final_open and not sheet_open:
		show_final()

func add_skill_tile(h,mid,level,ready_at,available,automatic):
	var sk=E.rank_skill(D.SKILLS[mid],max(1,level))
	var b=skill_tiles.get(mid)
	if b==null:
		b=SkillTile.new()
		b.custom_minimum_size=Vector2(75,70)
		b.pressed.connect(choose_move.bind(mid))
		skill_tiles[mid]=b
		dock_skills.add_child(b)
	b.title_text=sk.name
	b.symbol=sk.icon
	b.stars=level
	var remaining=max(0,ready_at-g.elapsed)
	b.fraction=clamp(1.0-remaining/float(E.cooldown(sk.cd,E.effective_stat(h,"speed"))),0,1) if level>0 else 0
	b.tint=TYPES[sk.type]
	b.detail="%.1f I · %s"%[sk.cost,"Auto" if automatic else ("Bloq." if level==0 else ("Pronta" if available else ("Impedida" if g.disabled(h) or not h.channel.is_empty() else ("%.1fs"%remaining if remaining>0 else "Aguarde"))))]
	if not h.intent.is_empty() and h.intent.skill==mid:
		b.fraction=clampf((g.elapsed-h.intent.start)/(h.intent.end-h.intent.start),0,1)
		b.detail="%.1f I · %.1fs"%[sk.cost,maxf(0,h.intent.end-g.elapsed)]
	var reason=g.action_block_reason(h,sk,mid,automatic)
	if sk.has("resource") and level>0 and reason=="" and (h.intent.is_empty() or h.intent.skill!=mid):
		var abbreviation={"ammo":"B","magic":"M","shin":"S"}[sk.resource]
		b.detail="%.1fI/%d%s · %s"%[sk.cost,sk.resource_cost,abbreviation,"Auto" if automatic else ("Pronta" if available else ("%.1fs"%remaining if remaining>0 else "Aguarde"))]
	if level>0 and reason!="" and (h.intent.is_empty() or h.intent.skill!=mid):
		b.detail="%.1f I · %s"%[sk.cost,reason]
	var tapping=mid in ["ritual","breath"] and h.channel.get("mode","")==mid
	if tapping:
		b.detail=("Toque: +%.1f M"%h.channel.tap_magic) if mid=="ritual" else ("Toque: −%.1fs"%minf(D.BREATH_TAP_SECONDS,h.channel.duration-h.channel.progress))
		b.fraction=clampf((g.elapsed-h.channel.start)/(h.channel.end-h.channel.start),0,1)
	b.disabled=automatic or (not available and not tapping) or (tapping and g.elapsed+0.000001<h.channel.tap_at)
	b.active_target=mid==targeting
	b.tooltip_text=sk.name+" · "+sk.type+"/"+sk.category+" · Potência "+str(sk.power)+" · %.1f I · %.1f s de preparo · "%[sk.cost,sk.windup]+str(sk.desc)+skill_resource_text(sk)
	b.queue_redraw()

func compact_resource(h):
	match h.id:
		"krystal":return "Balas %d/%d"%[h.ammo,D.AMMO_MAX]
		"liz":return "Magia %.0f/%.0f"%[h.magic,D.MAGIC_MAX]
		"vikki","james":return "Shin %.0f/%.0f"%[h.shin,D.SHIN_MAX]
		"cory","yuina":return "Estresse %d · %.1fs"%[h.strain_level,maxf(0,h.strain_until-g.elapsed)]
		"matt":return "Espadas no chão: %d"%h.dropped_swords.size()
		"tenma":return "Barreira %.0f"%h.shield
	return ""

func remove_modal():
	if is_instance_valid(modal):
		remove_child(modal)
		modal.queue_free()
	modal=null
	modal_kind=""

func open_modal(kind,heading,closable=true):
	remove_modal()
	modal_kind=kind
	modal=ColorRect.new()
	modal.color=Color(0.015,0.035,0.06,0.94)
	add_child(modal)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.mouse_filter=Control.MOUSE_FILTER_STOP
	var margin=MarginContainer.new()
	modal.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,18)
	var panel=PanelContainer.new()
	margin.add_child(panel)
	if kind=="draft":
		panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var col=vbox(panel)
	var row=hbox(col)
	row.add_child(label_text(heading,24,Color("#f1f7f6")))
	if closable:
		var close=btn("Fechar / Retomar",close_sheet)
		close.size_flags_horizontal=Control.SIZE_SHRINK_END
		row.add_child(close)
	var sc=ScrollContainer.new()
	sc.size_flags_vertical=Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	modal_content=vbox(sc)

func show_sheet(hid):
	if hid=="" or not g.heroes.has(hid):
		return
	sheet_open=true
	rescue_target=""
	targeting=""
	var h=g.heroes[hid]
	open_modal("sheet","FICHA · COMBATE PAUSADO")
	var row=hbox(modal_content)
	var pic=TextureRect.new()
	pic.texture=atlas(hid)
	pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size=Vector2(135,135)
	row.add_child(pic)
	var bio=vbox(row)
	bio.add_child(label_text(h.name,30,TYPES[h.type]))
	bio.add_child(label_text(h.role+" · "+h.type+" · Nv. "+str(h.level),18))
	bio.add_child(label_text("Postura: "+h.posture+" — "+h.posture_desc+" · "+posture_text(hid),16,Color("#b1d1d4")))
	bio.add_child(label_text(resource_text(h),16,Color("#f7d58b")))
	for state in h.negative:
		bio.add_child(label_text(state_label(h,state),15))
	var stats=GridContainer.new()
	stats.columns=3
	modal_content.add_child(stats)
	for row_data in [["PV","%.1f/%d"%[h.hp,h.hp_max]],["Nível",str(h.level)],["Impacto",str(E.effective_stat(h,"impact"))],["Armadura",str(E.effective_stat(h,"armor"))],["Poder",str(E.effective_stat(h,"power"))],["Escudo",str(E.effective_stat(h,"ward"))],["Velocidade",str(E.effective_stat(h,"speed"))],["Pontos base","500"],["EXP","MAX" if h.level>=D.MAX_LEVEL else "%d/%d"%[h.xp,g.threshold(h)]],["Retenção",str(g.count_blocked(h))+"/4"],["Esquiva","%.1f%% / %.1f%%"%[g.defense_chance(h,"dodge"),g.defense_chance(h,"dodge",true)]],["Bloqueio","%.1f%% / %.1f%%"%[g.defense_chance(h,"block"),g.defense_chance(h,"block",true)]],["Barreira","%.1f"%h.shield],["Estado","Morto" if h.fallen else ("Em campo" if h.slot!=null else "Reserva")]]:
		var cell=card(stats)
		var val=label_text(row_data[1],22,Color("#eaf9f7"))
		val.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(val)
		var lab=label_text(row_data[0],14,Color("#a3bfc8"))
		lab.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(lab)
	modal_content.add_child(label_text("Esquiva e Bloqueio: chance atual / base. Cada defesa bem-sucedida reduz ambas à metade por 1 s; Bloqueio corta 2/3 do dano, não os efeitos.",14,Color("#a3bfc8")))
	var panel=card(modal_content)
	panel.add_child(label_text("Aprimoramento · "+D.PASSIVES[h.passive][0],22,Color("#f1d48e")))
	panel.add_child(label_text(D.PASSIVES[h.passive][1],17))
	panel.add_child(label_text(g.passive_note(h),16,Color("#6be7c4")))
	modal_content.add_child(label_text("Manobras",24))
	modal_content.add_child(label_text("Potência 0 = sem dano. Suporte usa potência como valor fixo. Recarga real = base × 100 / Velocidade (mínimo 1 s).",15,Color("#a3bfc8")))
	skill_sheet(h,h.basic_id,h.basic_level,true)
	for mid in h.skills:
		var rank=0
		for m in h.moves:
			if m.id==mid:rank=m.level
		skill_sheet(h,mid,rank,false)
	modal_content.add_child(label_text("Evolução",22))
	modal_content.add_child(label_text("Nv. 5–12. Cartas desbloqueiam manobras ou aprimoram até 5★. Os atributos base não crescem. Impacto usa Impacto/Armadura; Poder usa Poder/Escudo. Físico > Místico > Energia > Físico. Afinidade ×1,25; eficácia ×1,5 ou ×0,5.",17,Color("#bcdbdf")))

func skill_sheet(h,mid,level,automatic):
	var sk=D.SKILLS[mid]
	var panel=card(modal_content)
	panel.add_child(label_text(sk.icon+"  "+sk.name,21,TYPES[sk.type]))
	panel.add_child(label_text("%s / %s · %s · Alvo: %s"%[sk.type,sk.category,"Ataque básico automático" if automatic else ("Manual · bloqueada" if level==0 else "Manual"),TARGETS[sk.target]],15,Color("#b7d3d9")))
	for i in range(5):
		var rank=sk.ranks[i]
		var description=rank.desc
		if rank.radius>0 and not "raio" in description:
			description+=" · Raio "+str(rank.radius)
		var text_row="%d★%s  Potência %d · Recarga %d→%.1f s · Alcance %s · %.1f I · Preparo %.1f s\n%s"%[i+1," (atual)" if level==i+1 else "",rank.power,rank.cd,E.cooldown(rank.cd,E.effective_stat(h,"speed")),rank.range,rank.cost,rank.windup,description+skill_resource_text(rank)]
		panel.add_child(label_text(text_row,16,Color("#83f0ce") if level==i+1 else Color("#d7e4e7")))

func close_sheet():
	sheet_open=false
	remove_modal()
	refresh()

func ignore_card_input(node):
	if node is Control:node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():ignore_card_input(child)

func show_draft():
	var h=g.heroes[g.draft_hero]
	remove_modal()
	modal_kind="draft"
	modal=ColorRect.new()
	modal.color=Color(0.015,0.035,0.06,0.78)
	add_child(modal)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.mouse_filter=Control.MOUSE_FILTER_STOP
	var center=CenterContainer.new()
	modal.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout=vbox(center)
	layout.alignment=BoxContainer.ALIGNMENT_CENTER
	var title=label_text(h.name+" · Escolha uma carta",23,Color("#e7f8f2"),false)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(title)
	var cards_row=hbox(layout)
	draft_cards=cards_row
	cards_row.alignment=BoxContainer.ALIGNMENT_CENTER
	cards_row.add_theme_constant_override("separation",14)
	for i in range(g.draft_opcoes.size()):
		var c=g.draft_opcoes[i]
		var level=1
		if c.kind=="melhoria":
			if c.man_id==h.basic_id:level=h.basic_level+1
			else:
				for m in h.moves:
					if m.id==c.man_id:level=m.level+1
		var r=E.rank_skill(D.SKILLS[c.man_id],level)
		var face=Button.new()
		face.custom_minimum_size=Vector2(222,345)
		face.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		face.focus_mode=Control.FOCUS_NONE
		face.pressed.connect(choose_card.bind(i))
		var float_style=theme_box(Color("#172d3d"),TYPES[r.type],14)
		float_style.set_border_width_all(2)
		float_style.shadow_color=Color(0,0,0,0.65)
		float_style.shadow_size=7
		face.add_theme_stylebox_override("normal",float_style)
		var hover=float_style.duplicate()
		hover.bg_color=Color("#2e4959")
		face.add_theme_stylebox_override("hover",hover)
		face.add_theme_stylebox_override("pressed",hover)
		cards_row.add_child(face)
		var panel=VBoxContainer.new()
		face.add_child(panel)
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel.offset_left=11
		panel.offset_right=-11
		panel.offset_top=10
		panel.offset_bottom=-10
		panel.add_theme_constant_override("separation",4)
		var portrait=TextureRect.new()
		portrait.texture=atlas(c.hero_id)
		portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size=Vector2(100,105)
		panel.add_child(portrait)
		var tag=label_text("%s · %s"%["NOVA" if c.kind=="nova" else "MELHORIA","★".repeat(level)],13,Color("#f3ce7c"),false)
		tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(tag)
		var nameplate=label_text(r.icon+" "+r.name,17,TYPES[r.type])
		nameplate.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(nameplate)
		panel.add_child(label_text("%s / %s\nPotência %d · Alcance %s\nRecarga %.1fs · Preparo %.1fs\n%.1f I · %s"%[r.type,r.category,r.power,r.range,E.cooldown(r.cd,E.effective_stat(h,"speed")),r.windup,r.cost,TARGETS[r.target]],13))
		var description=r.desc+skill_resource_text(r)+(" · Raio "+str(r.radius) if r.radius>0 else "")
		var desc=label_text(description,13)
		desc.max_lines_visible=4
		desc.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		panel.add_child(desc)
		face.tooltip_text=description
		ignore_card_input(panel)

func choose_card(index):
	if g.choose_draft(index):
		remove_modal()
		after_change()

func show_final():
	final_open=true
	open_modal("end","Vitória" if g.estado=="VITORIA" else "Derrota",false)
	modal_content.add_child(label_text("Vidas %d/20 · Tempo %02d:%02d · Abates %d"%[g.vidas,floori(g.elapsed/60.0),floori(g.elapsed)%60,g.total_abates],23))
	if g.defeat_reason=="roster":
		modal_content.add_child(label_text("Os oito heróis caíram.",20,Color("#f7a69c")))
	modal_content.add_child(btn("Nova partida",restart))
	modal_content.add_child(btn("Balanceamento",func():tab_selected("Balanceamento")))

func restart():
	call_parent("gakkoAbandon","")
	var seed_value=int(seed_entry.text) if seed_entry.text.is_valid_int() else 42
	g.reset(seed_value)
	sheet_open=false
	final_open=false
	selected=""
	deploying=""
	targeting=""
	last_quote=""
	ready_before={}
	seen_event=0
	last_wave=-1
	roster_open=true
	map_view.clear_effects()
	remove_modal()
	tab_selected("Combate")

func smoke():
	await get_tree().process_frame
	assert(map_view.size.is_equal_approx(size))
	select_deploy("yuina")
	var point=map_view.unit_pos(g.slots.S3)*map_view.camera_scale+map_view.camera_offset
	var touch=InputEventScreenTouch.new()
	touch.position=point
	touch.pressed=true
	get_viewport().push_input(touch,true)
	touch=InputEventScreenTouch.new()
	touch.position=point
	touch.pressed=false
	get_viewport().push_input(touch,true)
	await get_tree().process_frame
	assert(g.heroes.yuina.slot=="S3" and dock_skills.get_child_count()==1)
	var original_scale=map_view.camera_scale
	var first=InputEventScreenTouch.new()
	first.pressed=true
	first.position=Vector2(400,250)
	get_viewport().push_input(first,true)
	var second=InputEventScreenTouch.new()
	second.index=1
	second.pressed=true
	second.position=Vector2(500,250)
	get_viewport().push_input(second,true)
	var drag=InputEventScreenDrag.new()
	drag.index=1
	drag.position=Vector2(560,250)
	drag.relative=Vector2(60,0)
	get_viewport().push_input(drag,true)
	assert(map_view.camera_scale>original_scale)
	for index in [0,1]:
		var release=InputEventScreenTouch.new()
		release.index=index
		release.position=Vector2(400,250) if index==0 else Vector2(560,250)
		get_viewport().push_input(release,true)
	assert(selected=="yuina")
	var prior_pan=map_view.camera_offset
	var press=InputEventScreenTouch.new()
	press.position=Vector2(400,230)
	press.pressed=true
	get_viewport().push_input(press,true)
	var move=InputEventScreenDrag.new()
	move.position=Vector2(440,250)
	move.relative=Vector2(40,20)
	get_viewport().push_input(move,true)
	var up=InputEventScreenTouch.new()
	up.position=move.position
	get_viewport().push_input(up,true)
	assert(map_view.camera_offset!=prior_pan and selected=="yuina")
	map_view.reset_camera()
	for hid in HERO_IDS:
		var pic=cutout(hid).get_image()
		assert(pic.get_pixel(0,0).a<0.01)
		assert(pic.get_pixel(pic.get_width()/2,pic.get_height()/2).a>0.99)
	advance_for_test(1.0)
	show_sheet("yuina")
	await get_tree().process_frame
	assert(sheet_open and modal_kind=="sheet")
	var previous=g.elapsed
	advance_for_test(1.0)
	assert(g.elapsed==previous)
	close_sheet()
	for i in range(30):
		if g.estado=="DRAFT":choose_card(0)
		else:advance_for_test(1.0)
	assert(g.heroes.yuina.slot!=null or g.heroes.yuina.fallen)
	if g.estado=="DRAFT":
		choose_card(0)
	var h=g.heroes.yuina
	if h.slot!=null:
		h.xp=g.threshold(h)
		g.maybe_draft()
		refresh()
		assert(modal_kind=="draft" and draft_cards.get_child_count()==g.draft_opcoes.size())
		assert(draft_cards is HBoxContainer)
		for card_panel in draft_cards.get_children():
			assert(card_panel is Button and card_panel.get_child(0).get_child(0) is TextureRect)
			assert(card_panel.get_child(0).mouse_filter==Control.MOUSE_FILTER_IGNORE)
		await get_tree().process_frame
		var face=draft_cards.get_child(0)
		assert(face.size.is_equal_approx(Vector2(222,345)))
		var pt=face.get_global_rect().get_center()
		var previous_choices=g.drago_choices.size()
		for pressed in [true,false]:
			var click=InputEventMouseButton.new()
			click.button_index=MOUSE_BUTTON_LEFT
			click.pressed=pressed
			click.position=pt
			click.global_position=pt
			get_viewport().push_input(click,true)
		assert(g.drago_choices.size()==previous_choices+1)
		assert(modal_kind!="draft" or g.draft_hero!=null)
	var fly=map_view.emit_attack_fx({"kind":"hit","skill":"pistol","x":60,"y":55,"from_x":30,"from_y":35})
	var melee=map_view.emit_attack_fx({"kind":"hit","skill":"slash","x":50,"y":50,"from_x":48,"from_y":48})
	assert(fly>0 and melee==0)
	print("UI_SMOKE_OK seconds=",g.elapsed,"; mapa integral; toque, pinça, pan, cartas clicáveis, retratos e projéteis")
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()
