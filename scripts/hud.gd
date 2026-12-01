class_name Hud
extends Control
## HUD tátil: analógico, botões de vários toques (um dedo por botão), área de arrasto para a câmera
## e modo de edição (arrastar, tamanho e opacidade de cada controle, salvo em user://hud_layout.cfg).
## Posições em frações da tela, então funciona em qualquer tamanho.

signal joystick_changed(v: Vector2)
signal button_changed(id: String, down: bool)
signal look_drag(rel: Vector2, dt: float, is_fire: bool)
signal config_requested

const LAYOUT_FILE := "user://hud_layout.cfg"
# id, x, y (frações da largura/altura), raio (fração da altura), rótulo
const BUTTONS := [
	["fire", 0.90, 0.80, 0.11, "ATIRAR"],
	["aim", 0.78, 0.84, 0.06, "MIRAR"],
	["jump", 0.80, 0.58, 0.06, "PULAR"],
	["crouch", 0.92, 0.60, 0.06, "AGACHAR"],
	["prone", 0.97, 0.47, 0.05, "DEITAR"],
	["sprint", 0.19, 0.60, 0.05, "CORRER"],
	["gel", 0.25, 0.80, 0.06, "MURO"],
	["janela", 0.36, 0.66, 0.05, "JANELA"],
	["reload", 0.66, 0.84, 0.06, "RECARGA"],
	["medkit", 0.66, 0.66, 0.05, "KIT"],
	["inhaler", 0.52, 0.66, 0.05, "INAL"],
	["swap", 0.60, 0.585, 0.05, "TROCA"],
	["sight", 0.58, 0.47, 0.05, "MIRA"],
	["freelook", 0.47, 0.84, 0.05, "OLHO"],
]
const JOY_X := 0.11
const JOY_Y := 0.80
const JOY_R := 0.10
const LOOK_X := 0.42
# painel do modo de edição: id, rótulo
const EDIT_PANEL := [["mais", "TAMANHO +"], ["menos", "TAMANHO -"], ["opa_mais", "OPAC +"], ["opa_menos", "OPAC -"], ["salvar", "SALVAR"], ["sair", "SAIR"]]

var player: Player
var squad: Array = []        # aliados (Ally) mostrados na lista do esquadrão
var edit_mode := false
var _layout := {}          # id -> {x, y, s, a}
var _sel := ""
var _grab := Vector2.ZERO
var _joy_index := -1
var _joy_vec := Vector2.ZERO
var _look_index := -1
var _drag_index := -1
var _pointer_button := {}  # índice do toque -> id do botão
var _last_t := {}          # índice do toque -> último instante (ms)
var _popups: Array = []


func _ready() -> void:
	_load_layout()


func set_squad(list: Array) -> void:
	squad = list


func bind(p: Player) -> void:
	player = p
	joystick_changed.connect(func(v: Vector2) -> void: p.move_vec = v)
	button_changed.connect(p.on_button)
	look_drag.connect(func(rel: Vector2, dt: float, is_fire: bool) -> void:
		if is_fire:
			p.on_fire_drag(rel, dt)
		else:
			p.on_look_drag(rel))
	p.damage_popup.connect(add_popup)


func set_edit(on: bool) -> void:
	edit_mode = on
	_sel = ""
	_pointer_button.clear()
	queue_redraw()


func add_popup(screen_pos: Vector2, text: String, color: Color) -> void:
	_popups.append({"pos": screen_pos, "text": text, "color": color, "t": 0.0})


func _process(delta: float) -> void:
	for p in _popups:
		p["t"] = float(p["t"]) + delta
	_popups = _popups.filter(func(p: Dictionary) -> bool: return float(p["t"]) < 0.9)
	queue_redraw()


# ---------- layout (posição, tamanho e opacidade) ----------

func _load_layout() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(LAYOUT_FILE) != OK:
		return
	for id in _ids():
		if cfg.has_section(id):
			_layout[id] = {
				"x": cfg.get_value(id, "x", 0.5), "y": cfg.get_value(id, "y", 0.5),
				"s": cfg.get_value(id, "s", 1.0), "a": cfg.get_value(id, "a", 1.0)}


func _save_layout() -> void:
	var cfg := ConfigFile.new()
	for id in _layout:
		var o: Dictionary = _layout[id]
		cfg.set_value(id, "x", o["x"])
		cfg.set_value(id, "y", o["y"])
		cfg.set_value(id, "s", o["s"])
		cfg.set_value(id, "a", o["a"])
	cfg.save(LAYOUT_FILE)


func _ids() -> Array:
	var ids := ["joystick"]
	for row in BUTTONS:
		ids.append(row[0])
	return ids


func _entry(id: String) -> Dictionary:
	if not _layout.has(id):
		var d := _default_entry(id)
		_layout[id] = d
	return _layout[id]


func _default_entry(id: String) -> Dictionary:
	if id == "joystick":
		return {"x": JOY_X, "y": JOY_Y, "s": 1.0, "a": 1.0}
	for row in BUTTONS:
		if row[0] == id:
			return {"x": row[1], "y": row[2], "s": 1.0, "a": 1.0}
	return {"x": 0.5, "y": 0.5, "s": 1.0, "a": 1.0}


func _center(id: String, size: Vector2) -> Vector2:
	var o := _entry(id)
	return Vector2(float(o["x"]) * size.x, float(o["y"]) * size.y)


func _radius(id: String, size: Vector2) -> float:
	var base := JOY_R
	if id != "joystick":
		for row in BUTTONS:
			if row[0] == id:
				base = float(row[3])
	return base * size.y * float(_entry(id)["s"])


func _alpha(id: String) -> float:
	return float(_entry(id)["a"])


func _config_rect(size: Vector2) -> Rect2:
	return Rect2(size.x * 0.86, size.y * 0.12, size.x * 0.12, size.y * 0.06)


func _panel_rects(size: Vector2) -> Array:
	var out := []
	for i in EDIT_PANEL.size():
		out.append(Rect2(size.x * (0.14 + i * 0.115), size.y * 0.05, size.x * 0.11, size.y * 0.07))
	return out


func _panel_action(id: String) -> void:
	match id:
		"mais": _change_scale(0.1)
		"menos": _change_scale(-0.1)
		"opa_mais": _change_alpha(0.1)
		"opa_menos": _change_alpha(-0.1)
		"salvar": _save_layout()
		"sair":
			_save_layout()
			edit_mode = false
			_sel = ""
	queue_redraw()


func _change_scale(d: float) -> void:
	if _sel == "":
		return
	var o := _entry(_sel)
	o["s"] = clampf(float(o["s"]) + d, 0.5, 1.8)


func _change_alpha(d: float) -> void:
	if _sel == "":
		return
	var o := _entry(_sel)
	o["a"] = clampf(float(o["a"]) + d, 0.15, 1.0)


# ---------- toque ----------

func _input(event: InputEvent) -> void:
	var size := get_viewport_rect().size
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			_press(e.index, e.position, size)
		else:
			_release(e.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_drag(d.index, d.position, d.relative, size)


func _press(idx: int, pos: Vector2, size: Vector2) -> void:
	_last_t[idx] = Time.get_ticks_msec()
	if edit_mode:
		_press_edit(idx, pos, size)
		return
	if _config_rect(size).has_point(pos):
		config_requested.emit()
		return
	if _joy_index == -1 and pos.distance_to(_center("joystick", size)) <= _radius("joystick", size) * 1.4:
		_joy_index = idx
		_set_joy(pos, size)
		return
	for b in BUTTONS:
		if not _button_visible(b[0]):
			continue
		if pos.distance_to(_center(b[0], size)) <= _radius(b[0], size):
			_pointer_button[idx] = b[0]
			button_changed.emit(b[0], true)
			return
	if _look_index == -1 and pos.x >= LOOK_X * size.x:
		_look_index = idx


func _press_edit(idx: int, pos: Vector2, size: Vector2) -> void:
	var rects := _panel_rects(size)
	for i in rects.size():
		if (rects[i] as Rect2).has_point(pos):
			_panel_action(EDIT_PANEL[i][0])
			return
	var ids := _ids()
	for id in ids:
		if pos.distance_to(_center(id, size)) <= _radius(id, size):
			_sel = id
			_grab = pos - _center(id, size)
			_drag_index = idx
			queue_redraw()
			return


func _release(idx: int) -> void:
	if idx == _drag_index:
		_drag_index = -1
	if edit_mode:
		_last_t.erase(idx)
		return
	if idx == _joy_index:
		_joy_index = -1
		_joy_vec = Vector2.ZERO
		joystick_changed.emit(Vector2.ZERO)
	if _pointer_button.has(idx):
		var id: String = _pointer_button[idx]
		_pointer_button.erase(idx)
		button_changed.emit(id, false)
	if idx == _look_index:
		_look_index = -1
	_last_t.erase(idx)


func _drag(idx: int, pos: Vector2, rel: Vector2, size: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var dt := maxf(0.001, (now - int(_last_t.get(idx, now))) / 1000.0)
	_last_t[idx] = now
	if edit_mode:
		if idx == _drag_index and _sel != "":
			var c := pos - _grab
			var o := _entry(_sel)
			o["x"] = clampf(c.x / size.x, 0.02, 0.98)
			o["y"] = clampf(c.y / size.y, 0.02, 0.98)
		return
	if idx == _joy_index:
		_set_joy(pos, size)
	elif _pointer_button.get(idx, "") == "fire":
		look_drag.emit(rel, dt, true)
	elif idx == _look_index:
		look_drag.emit(rel, dt, false)


func _set_joy(pos: Vector2, size: Vector2) -> void:
	var c := _center("joystick", size)
	var r := _radius("joystick", size)
	var v := (pos - c) / r
	if v.length() > 1.0:
		v = v.normalized()
	# y positivo = frente (a tela tem y para baixo)
	_joy_vec = Vector2(v.x, -v.y)
	joystick_changed.emit(_joy_vec)


# ---------- desenho ----------

func _draw() -> void:
	var size := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var white := Color(1, 1, 1, 0.55)
	# analógico
	var jc := _center("joystick", size)
	var jr := _radius("joystick", size)
	var ja := _alpha("joystick")
	draw_circle(jc, jr, Color(0.1, 0.25, 0.27, 0.45 * ja))
	draw_arc(jc, jr, 0.0, TAU, 48, Color(0.3, 0.9, 0.85, 0.7 * ja), 3.0)
	draw_circle(jc + Vector2(_joy_vec.x, -_joy_vec.y) * jr * 0.5, jr * 0.45, Color(0.3, 0.9, 0.85, 0.5 * ja))
	# botões
	for b in BUTTONS:
		var id: String = b[0]
		var c := _center(id, size)
		var r := _radius(id, size)
		var a := _alpha(id)
		if not _button_visible(id):
			continue
		var pressed: bool = _pointer_button.values().has(id)
		# botão: retângulo arredondado azul-petróleo; apertado fica âmbar (o toque continua no círculo de raio r)
		if id == "aim":
			_draw_aim_button(c, r, a, pressed)
			continue
		draw_style_box(_button_style(pressed, a), Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)))
		var label := str(b[4])
		if id == "fire" and player != null and player.knocked:
			label = "AJUDA"       # sem aliados por perto, ninguém responde
		draw_string(font, c + Vector2(-r, 6), label, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 15, Color(0.92, 1, 0.98, 0.95 * a))
	# marcação do que está selecionado no modo de edição
	if edit_mode and _sel != "":
		var sc := _center(_sel, size)
		draw_arc(sc, _radius(_sel, size) + 6.0, 0.0, TAU, 48, Color(1, 0.9, 0.2), 3.0)
	if edit_mode:
		_draw_edit_panel(size, font)
	elif _config_rect(size).size.x > 0.0:
		var cr := _config_rect(size)
		draw_rect(cr, Color(1, 1, 1, 0.14))
		draw_string(font, cr.position + Vector2(0, cr.size.y * 0.65), "CONFIG", HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 15, Color.WHITE)
	if player == null:
		return
	_draw_player_state(size, font)


## Estilo dos botões: fundo azul-petróleo translúcido, borda clara; apertado vira âmbar.
## Na mira (primeira pessoa) só ficam MIRAR e ATIRAR; os outros botões somem.
func _button_visible(id: String) -> bool:
	if player != null and player.cam_rig != null and player.cam_rig.first_person:
		return id == "aim" or id == "fire"
	return true


## MIRAR: círculo com ícone de mira; apertado (mirando) fica âmbar.
func _draw_aim_button(c: Vector2, r: float, a: float, pressed: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.7, 0.2, 0.6 * a) if pressed else Color(0.1, 0.25, 0.27, 0.6 * a)
	sb.border_color = Color(1.0, 0.85, 0.4, a) if pressed else Color(0.3, 0.9, 0.85, 0.8 * a)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(r))
	draw_style_box(sb, Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)))
	var ic := Color(1, 1, 1, 0.95 * a)
	var g := r * 0.5
	draw_arc(c, g, 0.0, TAU, 32, ic, 2.5)
	draw_line(c + Vector2(-r * 0.75, 0), c + Vector2(-g * 0.4, 0), ic, 2.5)
	draw_line(c + Vector2(r * 0.75, 0), c + Vector2(g * 0.4, 0), ic, 2.5)
	draw_line(c + Vector2(0, -r * 0.75), c + Vector2(0, -g * 0.4), ic, 2.5)
	draw_line(c + Vector2(0, r * 0.75), c + Vector2(0, g * 0.4), ic, 2.5)
	draw_circle(c, 2.5, ic)


## Mira na tela (primeira pessoa): anel, traços e ponto central; vermelho quando travada no alvo.
func _draw_scope(center: Vector2, size: Vector2) -> void:
	var ring := size.y * 0.30
	var ic := Color(1, 0.95, 0.9, 0.92)
	draw_arc(center, ring, 0.0, TAU, 96, Color(0, 0, 0, 0.55), 5.0)
	draw_arc(center, ring, 0.0, TAU, 96, ic, 2.0)
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		draw_line(center + d * (ring - 18.0), center + d * (ring + 18.0), ic, 2.0)
	draw_circle(center, 2.5, Color(1, 0.15, 0.15) if player.locked else ic)


func _button_style(pressed: bool, a: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.7, 0.2, 0.55 * a) if pressed else Color(0.1, 0.25, 0.27, 0.55 * a)
	sb.border_color = Color(1.0, 0.85, 0.4, 0.9 * a) if pressed else Color(0.3, 0.9, 0.85, 0.6 * a)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	return sb


func _draw_edit_panel(size: Vector2, font: Font) -> void:
	var rects := _panel_rects(size)
	for i in rects.size():
		var r: Rect2 = rects[i]
		draw_rect(r, Color(1, 1, 1, 0.2))
		draw_string(font, r.position + Vector2(0, r.size.y * 0.65), EDIT_PANEL[i][1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, Color.WHITE)
	var info := "EDITANDO HUD: toque e arraste um controle" if _sel == "" else "Selecionado: %s  tamanho %.1f  opacidade %.0f%%" % [_sel, float(_entry(_sel)["s"]), float(_entry(_sel)["a"]) * 100.0]
	draw_string(font, Vector2(size.x * 0.14, size.y * 0.04), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.9, 0.3))


func _draw_player_state(size: Vector2, font: Font) -> void:
	var center := size * 0.5
	if player.knocked:
		draw_string(font, Vector2(0, center.y - 80), "NOCAUTEADO  %d s" % int(ceil(player.knock_time_left())),
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, Color(1, 0.4, 0.3))
	if player.cam_rig.first_person:
		_draw_scope(center, size)
	else:
		var col := Color(1, 0.15, 0.15) if player.locked else Color(1, 1, 1, 0.9)
		draw_line(center + Vector2(-14, 0), center + Vector2(-5, 0), col, 2.0)
		draw_line(center + Vector2(5, 0), center + Vector2(14, 0), col, 2.0)
		draw_line(center + Vector2(0, -14), center + Vector2(0, -5), col, 2.0)
		draw_line(center + Vector2(0, 5), center + Vector2(0, 14), col, 2.0)
	var bw := 360.0
	var bx := size.x * 0.5 - bw * 0.5
	draw_rect(Rect2(bx, size.y - 58, bw, 18), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(bx, size.y - 58, bw * clampf(player.hp / Player.MAX_HP, 0.0, 1.0), 18), Color(0.25, 0.85, 0.3))
	draw_rect(Rect2(bx, size.y - 80, bw, 12), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(bx, size.y - 80, bw * clampf(player.ep / Player.MAX_HP, 0.0, 1.0), 12), Color(0.3, 0.7, 1.0))
	draw_string(font, Vector2(bx, size.y - 62), "HP %d   EP %d" % [int(player.hp), int(player.ep)], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	# caixas de armas (canto superior direito): a da mão em destaque
	for i in player.weapons.size():
		var wp := player.weapons[i] as WeaponConfig
		var am: Array = player.ammo_of(i)
		var t := "%d  %s   %d / %d" % [i + 1, wp.weapon_name.to_upper(), int(am[0]), int(am[1])]
		if i == player.weapon_index and player.reloading:
			t = "%d  %s   RECARREGANDO" % [i + 1, wp.weapon_name.to_upper()]
		var wcol := Color(1, 0.9, 0.3) if i == player.weapon_index else Color(1, 1, 1, 0.6)
		draw_string(font, Vector2(20, 40 + i * 24), t, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 40, 18, wcol)
	var sight_name: String = Player.SIGHT_NAMES[player.sight_index] if player.aim_on else "sem mira"
	var lines := ["Postura: %s" % ["em pé", "agachado", "deitado"][player.posture_state],
		"Mira: %s" % sight_name, "Kit médico: %d   Inalador: %d" % [player.medkits, player.inhalers],
		"Capacete: nível %d (%d)   Colete: nível %d (%d)" % [player.helmet, int(player.helmet_dur), player.vest, int(player.vest_dur)]]
	for i in lines.size():
		draw_string(font, Vector2(20, 40 + i * 22), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	# lista do esquadrão (abaixo das armas, à direita)
	for i in squad.size():
		var a := squad[i] as Ally
		var sq := "Aliado %d: %s  %d / %d HP" % [i + 1, "vivo" if a.hp > 0.0 else "caído", int(a.hp), int(Ally.MAX_HP)]
		draw_string(font, Vector2(20, 84 + i * 20), sq, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 40, 15, Color(0.6, 1, 0.7))
	if player.medkit_t > 0.0:
		var f := clampf(player.medkit_t / Player.MEDKIT_TIME, 0.0, 1.0)
		draw_rect(Rect2(center.x - 100, center.y + 60, 200 * f, 10), Color(0.4, 1, 0.5))
	_draw_minimap(size, font)
	for p in _popups:
		var pos: Vector2 = p["pos"] + Vector2(0, -float(p["t"]) * 60.0)
		var a := clampf(1.0 - float(p["t"]) / 0.9, 0.0, 1.0)
		var c2: Color = p["color"]
		draw_string(font, pos, str(p["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 26, Color(c2.r, c2.g, c2.b, a))


## Minimapa (canto superior esquerdo): o jogador no centro, a frente da câmera para cima; alvos em até 40 m.
func _draw_minimap(size: Vector2, font: Font) -> void:
	var c := Vector2(size.x * 0.075, size.y * 0.27)
	var r := size.y * 0.11
	draw_circle(c, r, Color(0, 0, 0, 0.45))
	draw_arc(c, r, 0.0, TAU, 40, Color(1, 1, 1, 0.5), 2.0)
	var yaw: float = player.cam_rig.yaw
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var scale := r / 40.0
	for node in get_tree().get_nodes_in_group("targets"):
		var t := node as Node3D
		if t == null or not t.visible:
			continue
		var d := Vector2(t.global_position.x - player.global_position.x, t.global_position.z - player.global_position.z)
		if d.length() > 40.0:
			continue
		var m := Vector2(d.dot(right), d.dot(fwd)) * scale
		draw_circle(c + Vector2(m.x, -m.y), 3.5, Color(1, 0.3, 0.3))
	# aliados do esquadrão: verde se vivos, cinza se caídos
	for a in squad:
		var ally := a as Ally
		if ally == null:
			continue
		var d := Vector2(ally.global_position.x - player.global_position.x, ally.global_position.z - player.global_position.z)
		if d.length() > 40.0:
			continue
		var m := Vector2(d.dot(right), d.dot(fwd)) * scale
		var acol := Color(0.4, 1, 0.5) if ally.hp > 0.0 else Color(0.6, 0.6, 0.6)
		draw_circle(c + Vector2(m.x, -m.y), 3.5, acol)
	# jogador: ponto e seta da frente
	draw_circle(c, 4.0, Color.WHITE)
	draw_line(c, c + Vector2(0, -r * 0.7), Color(1, 0.9, 0.3), 2.0)
	draw_string(font, c + Vector2(-r, r + 16), "MINIMAPA", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 12, Color(1, 1, 1, 0.8))

