extends Control
## Interface nativa de Godot; o HTML hospeda apenas o canvas e o painel científico.
const E=preload("res://core/engine.gd")
const D=preload("res://core/data.gd")
const MapUI=preload("res://ui/battle_map.gd")
const SkillTile=preload("res://ui/skill_tile.gd")
const RELEASE="3.5.0"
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
var main_stack
var scroll
var pages={}
var tabs={}
var modal
var modal_content
var modal_kind=""
var draft_cards
var seed_entry
var voice_player
var fx_player
var voice_enabled=true
var sfx_enabled=true
var last_fx=0
var last_quote=""
var ready_before={}
var seen_event=0
var portraits:Texture2D
var ui_elapsed=0.0
var frame_margin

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
	t.default_font_size=18
	t.default_font=ThemeDB.fallback_font
	t.set_color("font_color","Label",Color("#e6f0f4"))
	t.set_color("font_color","Button",Color("#e6f0f4"))
	t.set_color("font_disabled_color","Button",Color("#8395a0"))
	t.set_stylebox("normal","Button",theme_box(Color("#203c49")))
	t.set_stylebox("hover","Button",theme_box(Color("#30596a"),Color("#5be0c7")))
	t.set_stylebox("pressed","Button",theme_box(Color("#265b56"),Color("#65e6bc")))
	t.set_stylebox("disabled","Button",theme_box(Color("#182a35"),Color("#2c4653")))
	t.set_stylebox("focus","Button",theme_box(Color("#274954"),Color("#78efd8")))
	t.set_stylebox("panel","PanelContainer",theme_box(Color("#142833")))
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

func portrait_button(hid,caption,callback):
	var b=Button.new()
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size=Vector2(110,143)
	b.text=""
	b.tooltip_text=D.HEROES[hid].name
	b.pressed.connect(callback)
	var box=VBoxContainer.new()
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left=7
	box.offset_top=7
	box.offset_right=-7
	box.offset_bottom=-7
	b.add_child(box)
	var image=TextureRect.new()
	image.texture=atlas(hid)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size=Vector2(60,91)
	image.size_flags_vertical=Control.SIZE_EXPAND_FILL
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(image)
	var l=label_text(caption,15,Color("#e9f6f5"),false)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(l)
	return [b,l,image]

func _ready():
	theme=create_theme()
	portraits=load("res://assets/portraits.webp")
	voice_player=AudioStreamPlayer.new()
	add_child(voice_player)
	fx_player=AudioStreamPlayer.new()
	fx_player.volume_db=-10
	add_child(fx_player)
	var background=ColorRect.new()
	background.color=Color("#0c1722")
	background.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer=MarginContainer.new()
	frame_margin=outer
	add_child(outer)
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(fit_content)
	fit_content()
	for side in ["left","right","top","bottom"]:
		outer.add_theme_constant_override("margin_"+side,12)
	main_stack=VBoxContainer.new()
	main_stack.add_theme_constant_override("separation",9)
	outer.add_child(main_stack)
	var title_row=hbox(main_stack)
	var titles=vbox(title_row)
	titles.add_child(label_text("GAKKO CHIKARA TD",25,Color("#e9faf7"),false))
	titles.add_child(label_text("Defesa tática · "+RELEASE+" · Godot",14,Color("#84b5bb"),false))
	hud=label_text("",17,Color("#c6f5ee"),false)
	hud.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	hud.size_flags_horizontal=Control.SIZE_SHRINK_END
	title_row.add_child(hud)
	var economy=hbox(main_stack)
	var meter=vbox(economy)
	initiative_label=label_text("Iniciativa",17,Color("#f5d789"))
	meter.add_child(initiative_label)
	initiative_bar=ProgressBar.new()
	initiative_bar.max_value=100
	initiative_bar.custom_minimum_size.y=18
	initiative_bar.show_percentage=false
	initiative_bar.add_theme_stylebox_override("background",theme_box(Color("#233543"),Color("#47606c"),5))
	initiative_bar.add_theme_stylebox_override("fill",theme_box(Color("#e4bc5e"),Color("#ffe29a"),5))
	meter.add_child(initiative_bar)
	savings_button=btn("Poupar básicos",toggle_savings)
	savings_button.size_flags_horizontal=Control.SIZE_SHRINK_END
	savings_button.tooltip_text="Suspende todos os ataques básicos para acumular Iniciativa. As manobras manuais continuam disponíveis."
	economy.add_child(savings_button)
	var tab_row=hbox(main_stack)
	for name in ["Combate","Elenco","Balanceamento","Config"]:
		var b=btn(name,tab_selected.bind(name))
		b.add_theme_font_size_override("font_size",17)
		tab_row.add_child(b)
		tabs[name]=b
	scroll=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	main_stack.add_child(scroll)
	var body=vbox(scroll)
	for name in ["Combate","Elenco","Config"]:
		pages[name]=vbox(body)
	build_combat()
	build_roster()
	build_config()
	dock=PanelContainer.new()
	dock.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	main_stack.add_child(dock)
	var dv=vbox(dock)
	var dr=hbox(dv)
	var details=vbox(dr)
	dock_header=label_text("",21)
	details.add_child(dock_header)
	dock_hp=label_text("",15,Color("#93efab"))
	details.add_child(dock_hp)
	dock_resource=label_text("",15,Color("#f7d58b"))
	details.add_child(dock_resource)
	ritual_button=btn("Acelerar ritual + Magia",tap_ritual)
	details.add_child(ritual_button)
	dock_passive=label_text("",14,Color("#a8d5d9"))
	details.add_child(dock_passive)
	dock_quote=label_text("",14,Color("#e5d5af"))
	details.add_child(dock_quote)
	withdraw_button=btn("Retirar · 10 I",withdraw_selected)
	details.add_child(withdraw_button)
	var close=btn("×",close_dock)
	close.size_flags_horizontal=Control.SIZE_SHRINK_END
	close.custom_minimum_size=Vector2(44,44)
	dr.add_child(close)
	dock_portrait=Button.new()
	dock_portrait.custom_minimum_size=Vector2(90,90)
	dock_portrait.expand_icon=true
	dock_portrait.pressed.connect(func():show_sheet(selected))
	dock_portrait.tooltip_text="Abrir ficha e pausar"
	dr.add_child(dock_portrait)
	dock_skills=GridContainer.new()
	dock_skills.columns=5
	dv.add_child(dock_skills)
	tab_selected("Combate")
	refresh()
	if OS.has_feature("web"):
		call_parent("gakkoReady",RELEASE)
	# Test mode exercises local scene in headless environment without sending telemetry.
	if "--ui-smoke" in OS.get_cmdline_user_args():
		call_deferred("smoke")

func fit_content():
	var pad=max(0.0,(size.x-920.0)/2.0)
	frame_margin.offset_left=pad
	frame_margin.offset_right=-pad

func build_combat():
	var page=pages.Combate
	map_view=MapUI.new()
	map_view.g=g
	map_view.custom_minimum_size=Vector2(0,520)
	map_view.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	map_view.slot_pressed.connect(on_slot)
	map_view.enemy_pressed.connect(on_enemy)
	map_view.area_pressed.connect(on_area)
	map_view.sword_pressed.connect(on_sword)
	page.add_child(map_view)
	var panel=card(page)
	instruction=label_text("",17,Color("#9cf2dc"))
	panel.add_child(instruction)
	enemy_hint=label_text("",14,Color("#ffcf86"))
	panel.add_child(enemy_hint)
	var cancel=btn("Cancelar seleção",cancel_selection)
	panel.add_child(cancel)
	var roster_panel=card(page)
	roster_panel.add_child(label_text("Implantar · 20 I",20))
	var grid=GridContainer.new()
	grid.columns=4
	roster_panel.add_child(grid)
	for hid in HERO_IDS:
		var row=portrait_button(hid,D.HEROES[hid].name,select_deploy.bind(hid))
		grid.add_child(row[0])
		roster[hid]=row
	var event_panel=card(page)
	event_panel.add_child(label_text("Eventos",20))
	log_label=label_text("0 abatidos · 0 fugas",14,Color("#a6c5ca"))
	event_panel.add_child(log_label)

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
	var vb=CheckButton.new()
	vb.text="Vozes"
	vb.button_pressed=true
	vb.toggled.connect(func(enabled):voice_enabled=enabled; if_not_voice(enabled))
	p.add_child(vb)
	var sb=CheckButton.new()
	sb.text="Efeitos sonoros"
	sb.button_pressed=true
	sb.toggled.connect(func(enabled):sfx_enabled=enabled)
	p.add_child(sb)
	p.add_child(label_text("Iniciativa: 0,5/s e bônus maiores de Posturas. Todos os ataques custam Iniciativa. Recursos individuais não reiniciam na reserva. Implantar 20, retirar 10; máximo de 4 heróis. Os mortos não voltam; retirar preserva PV e recargas. Preparações podem ser interrompidas. O relógio só pausa em fichas e cartas.",16,Color("#a8c5cf")))

func if_not_voice(enabled):
	if not enabled:
		voice_player.stop()

func tab_selected(name):
	if name=="Balanceamento":
		if OS.has_feature("web"):
			call_parent("gakkoShowBalance","")
		else:
			OS.shell_open("https://gakko-chikara-td.vercel.app/?balance=1")
		return
	tab=name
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
	if not g.slots.values().any(func(s):return g.can_deploy(hid,s.id)):
		return
	deploying=hid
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
		deploying=""
		say(selected,0)
		refresh()
	elif deploying!="":
		var hid=deploying
		if g.place_hero(sid,hid):
			selected=hid
			deploying=""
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
	for h in g.heroes.values():
		var ready=g.ready_hero(h)
		if ready and not ready_before.get(h.id,false):
			say(h.id,1)
		ready_before[h.id]=ready
	for ev in g.events:
		if ev.id<=seen_event:
			continue
		seen_event=ev.id
		if ev.kind=="hit" and sfx_enabled and Time.get_ticks_msec()-last_fx>=150:
			var path="res://assets/fx/"+ev.get("effect","impact")+".mp3"
			if ResourceLoader.exists(path):
				fx_player.stream=load(path)
				fx_player.play()
				last_fx=Time.get_ticks_msec()

func free_children(node):
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func refresh():
	if hud==null or dock==null:
		return
	hud.text="%d vidas · Onda %d/5\n%02d:%02d · %d/4 heróis"%[g.vidas,g.onda_idx+1,floori(g.elapsed/60.0),floori(g.elapsed)%60,g.active().size()]
	initiative_bar.value=g.initiative
	initiative_label.text="Iniciativa %.1f/100  ·  %d/8 vivos"%[g.initiative,8-g.tactics.deaths]
	savings_button.text="Básicos: OFF" if g.hold_basics else "Poupar básicos"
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
		instruction.text="Escolha um herói e toque em um slot para começar."
	else:
		instruction.text="Toque na espada caída para recuperá-la." if selected=="matt" and not g.heroes.matt.dropped_swords.is_empty() else "Toque no sprite para selecionar manobras. Retrato: ficha."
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
		roster[hid][0].disabled=not available
		roster[hid][0].modulate=Color("#77ffdc") if deploying==hid else Color.WHITE
		roster[hid][2].modulate=Color(0.35,0.35,0.39) if h.slot==null and not available else Color.WHITE
		var status="MORTO" if h.fallen else ("Em campo" if h.slot!=null else ("Res. %dPV"%h.hp))
		if not h.fallen:
			if hid=="krystal":status+=" · %dB"%h.ammo
			elif hid=="liz":status+=" · %.0fM"%h.magic
			elif hid in ["vikki","james"]:status+=" · %.0fS"%h.shin
		roster[hid][1].text="%s\n%s"%[h.name,status]
	log_label.text="%d abatidos · %d fugas\n"%[g.total_abates,g.total_fugas]+"\n".join(PackedStringArray(g.log_events.slice(max(0,g.log_events.size()-5))))
	dock.visible=selected!="" and tab=="Combate"
	if dock.visible:
		var h=g.heroes[selected]
		dock_header.text=h.name+" · Nv. "+str(h.level)+" · "+h.type
		dock_header.add_theme_color_override("font_color",TYPES[h.type])
		dock_hp.text="PV %.1f/%d  ·  Barreira %.1f  ·  Retidos %d/4"%[h.hp,h.hp_max,h.shield,g.count_blocked(h)]
		dock_resource.text=resource_text(h)
		var channel_mode=h.channel.get("mode","")
		ritual_button.visible=channel_mode in ["ritual","breath"]
		ritual_button.text="Acelerar Fôlego" if channel_mode=="breath" else "Acelerar ritual + Magia"
		ritual_button.disabled=not ritual_button.visible or g.elapsed+0.000001<h.channel.get("tap_at",0) or (channel_mode=="ritual" and h.magic>=D.MAGIC_MAX)
		dock_passive.text=D.PASSIVES[h.passive][0]+" · "+g.passive_note(h)+" · "+defense_text(h)+(" · "+", ".join(PackedStringArray(h.negative.keys())) if not h.negative.is_empty() else "")
		dock_quote.text=last_quote
		if not h.intent.is_empty():
			dock_quote.text="Preparando %s · %.1f s"%[h.intent.label,maxf(0,h.intent.end-g.elapsed)]
		elif not h.channel.is_empty():
			dock_quote.text="Canalizando %s · %.1f s"%[h.channel.label,maxf(0,h.channel.end-g.elapsed)]
		elif not h.retrieval.is_empty():
			dock_quote.text="Recuperando espada · %.1f s"%maxf(0,h.retrieval.end-g.elapsed)
		if not h.negative.is_empty():
			dock_quote.text+=" · "+", ".join(PackedStringArray(h.negative.keys()))
		withdraw_button.disabled=g.initiative<D.WITHDRAW_COST or g.estado!="EM_ONDA"
		dock_portrait.icon=atlas(h.id)
		dock_portrait.modulate=Color(0.42,0.42,0.48) if not g.ready_hero(h) else Color.WHITE
		free_children(dock_skills)
		add_skill_tile(h,h.basic_id,h.basic_level,h.basic_at,false,true)
		for move in h.moves:
			add_skill_tile(h,move.id,move.level,move.ready_at,g.is_ready(h,move),false)
		for mid in h.skills:
			if not h.moves.any(func(m):return m.id==mid):
				add_skill_tile(h,mid,0,0,false,false)
	if g.estado=="DRAFT" and not sheet_open and modal_kind!="draft":
		show_draft()
	elif g.estado in ["VITORIA","DERROTA"] and not final_open and not sheet_open:
		show_final()

func add_skill_tile(h,mid,level,ready_at,available,automatic):
	var sk=E.rank_skill(D.SKILLS[mid],max(1,level))
	var b=SkillTile.new()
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
	b.pressed.connect(choose_move.bind(mid))
	dock_skills.add_child(b)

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

func show_draft():
	var h=g.heroes[g.draft_hero]
	open_modal("draft",h.name+" · Postura "+h.posture,false)
	modal.color=Color(0.015,0.035,0.06,0.76)
	modal_content.add_child(label_text("Escolha uma carta para evoluir",22))
	modal_content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	modal_content.alignment=BoxContainer.ALIGNMENT_CENTER
	var cards_row=hbox(modal_content)
	draft_cards=cards_row
	cards_row.alignment=BoxContainer.ALIGNMENT_CENTER
	cards_row.add_theme_constant_override("separation",10)
	for i in range(g.draft_opcoes.size()):
		var c=g.draft_opcoes[i]
		var sk=D.SKILLS[c.man_id]
		var level=1
		if c.kind=="melhoria":
			if c.man_id==h.basic_id:level=h.basic_level+1
			else:
				for m in h.moves:
					if m.id==c.man_id:level=m.level+1
		var r=E.rank_skill(sk,level)
		var panel=card(cards_row)
		panel.get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL
		panel.get_parent().size_flags_vertical=Control.SIZE_FILL
		panel.get_parent().custom_minimum_size.x=168
		var float_style=theme_box(Color("#203549"),TYPES[r.type],13)
		float_style.set_border_width_all(2)
		float_style.shadow_color=Color(0,0,0,0.65)
		float_style.shadow_size=8
		float_style.shadow_offset=Vector2(0,4)
		panel.get_parent().add_theme_stylebox_override("panel",float_style)
		var portrait=TextureRect.new()
		portrait.texture=atlas(c.hero_id)
		portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size=Vector2(100,117)
		panel.add_child(portrait)
		var owner=label_text(D.HEROES[c.hero_id].name,15,Color("#e4e9eb"))
		owner.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(owner)
		panel.add_child(label_text(("%s · %d★"%["NOVA" if c.kind=="nova" else "MELHORIA",level]),15,Color("#f3ce7c")))
		panel.add_child(label_text(r.icon+" "+r.name,19,TYPES[r.type]))
		panel.add_child(label_text("%s / %s\nPotência %d\nRecarga %.1f s\nAlcance %s\nAlvo: %s\n%.1f I · Preparo %.1f s"%([r.type,r.category,r.power,E.cooldown(r.cd,E.effective_stat(h,"speed")),r.range,TARGETS[r.target],r.cost,r.windup]),15))
		var desc=label_text(r.desc+skill_resource_text(r)+(" · Raio "+str(r.radius) if r.radius>0 else ""),14)
		desc.size_flags_vertical=Control.SIZE_EXPAND_FILL
		panel.add_child(desc)
		panel.add_child(btn("Escolher",choose_card.bind(i)))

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
	map_view.clear_effects()
	remove_modal()
	tab_selected("Combate")

func smoke():
	select_deploy("yuina")
	on_slot("S3")
	await get_tree().process_frame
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
			assert(card_panel.get_child(0).get_child(0) is TextureRect)
		choose_card(0)
	var fly=map_view.emit_attack_fx({"kind":"hit","skill":"pistol","x":60,"y":55,"from_x":30,"from_y":35})
	var melee=map_view.emit_attack_fx({"kind":"hit","skill":"slash","x":50,"y":50,"from_x":48,"from_y":48})
	assert(fly>0 and melee==0)
	print("UI_SMOKE_OK seconds=",g.elapsed,"; cartas horizontais; projéteis")
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()
