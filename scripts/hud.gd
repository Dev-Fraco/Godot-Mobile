class_name Hud
extends Control
## HUD tátil: analógico, botões de vários toques (um dedo por botão), área de arrasto para a câmera
## e modo de edição (arrastar, tamanho e opacidade de cada controle, salvo em user://hud_layout.cfg).
## Posições em frações da tela, então funciona em qualquer tamanho.

signal joystick_changed(v: Vector2)
signal button_changed(id: String, down: bool)
signal look_drag(rel: Vector2, dt: float, is_fire: bool)
signal config_requested
signal joystick_tocado                 # o dedo encostou no analógico (cancela a corrida)

const LAYOUT_FILE := "user://hud_layout_v2.cfg"
const ART_DIR := "res://assets/hud/"   # arte dos botões (um PNG por id; sem PNG, desenha o disco com rótulo)
## Fotos das miras com zoom, pela ampliação (índice em Player.SIGHT_NAMES): arquivo, tamanho da foto em pixels,
## centro da lente na foto (retículo = onde a bala vai) e raio médio da lente, em pixels da foto.
const MIRAS := {
	2: {"png": "res://assets/hud/mira_2x.png", "tam": Vector2(1536, 1024), "centro": Vector2(768.0, 456.4), "raio": 330.0},   # 2x
	3: {"png": "res://assets/hud/mira_4x.png", "tam": Vector2(1312, 1199), "centro": Vector2(656.0, 572.0), "raio": 372.0},   # 4x
	4: {"png": "res://assets/hud/mira_8x.png", "tam": Vector2(1536, 1024), "centro": Vector2(765.0, 438.0), "raio": 340.0},   # 8x (sniper)
}
## Mira vermelha (ponto vermelho): a foto de 1024 px de largura, o ponto dela (px) e a largura da mira na tela.
const TEXTURA_PONTO := preload("res://assets/hud/mira_ponto.png")
const PONTO_ANCORA := Vector2(512.5, 264.6)
const PONTO_LARGURA_TELA := 0.45
var _texturas_mira := {}
var _vista_zoom: SubViewport   # vista do mundo com o zoom da mira com foto (ativa só mirando com foto)
var _cam_zoom: Camera3D        # câmera dessa vista: copia a câmera do jogador, com o campo de visão da ampliação
var _zoom_fov := 70.0          # campo de visão suavizado da câmera de zoom
# id, x, y (frações da largura/altura), raio (fração da altura), rótulo
# Layout de referência: ícones superiores, armas à direita, coluna da esquerda, mirar/pular/agachar/deitar à direita, atirar embaixo.
# Os rótulos são textos próprios; os ícones da imagem não são usados.
const BUTTONS := [
	["config", 0.256, 0.212, 0.048, "AJUSTES"],
	["som", 0.325, 0.212, 0.048, "SOM"],
	["mic", 0.395, 0.212, 0.048, "MIC"],
	["chat", 0.462, 0.212, 0.048, "CHAT"],
	["ping", 0.531, 0.212, 0.048, "PING"],
	["pet", 0.599, 0.212, 0.048, "PET"],
	["emoji", 0.667, 0.212, 0.048, "EMOJI"],
	["arma1", 0.768, 0.278, 0.05, "RIFLE"],
	["arma2", 0.853, 0.278, 0.05, "PISTOLA"],
	["arma3", 0.937, 0.278, 0.05, "PUNHO"],
	["mochila", 0.053, 0.452, 0.077, "MOCHILA"],
	["medkit", 0.053, 0.616, 0.074, "KIT"],
	["granada", 0.048, 0.781, 0.069, "GRANADA"],
	["sprint", 0.205, 0.499, 0.115, "CORRER"],
	["aim", 0.5455, 0.423, 0.094, "MIRAR"],
	["jump", 0.792, 0.484, 0.106, "PULAR"],
	["caixa", 0.437, 0.441, 0.080, "CAIXA"],
	["itens", 0.661, 0.436, 0.080, "ITENS"],
	["gel", 0.355, 0.632, 0.090, "MURO"],
	["janela", 0.5455, 0.606, 0.066, "JANELA"],
	["crouch", 0.681, 0.638, 0.096, "AGACHAR"],
	["reload", 0.586, 0.771, 0.080, "RECARGA"],
	["prone", 0.701, 0.850, 0.090, "DEITAR"],
	["fire", 0.870, 0.771, 0.175, "ATIRAR"],
	# TIRO: atira como o ATIRAR, mas o arrasto não mexe na câmera e o toque não liga o ímã da mira
	["tiro", 0.93, 0.52, 0.09, "TIRO"],
	["inhaler", 0.42, 0.80, 0.05, "INAL"],
	["freelook", 0.42, 0.92, 0.045, "OLHO"],
	["estante", 0.30, 0.36, 0.06, "ARSENAL"],
	# Comboio Fantasma: só aparecem quando a tela do Comboio pede (ver so_botoes)
	["drone", 0.32, 0.30, 0.055, "DRONE"],
	["pegar", 0.40, 0.30, 0.055, "PEGAR"],
	["instalar", 0.48, 0.30, 0.055, "INSTALAR"],
	["entrar", 0.56, 0.30, 0.055, "ENTRAR"],
]
const BOTOES_DO_COMBIO := ["pegar", "instalar", "entrar", "drone"]
const JOY_X := 0.182
const JOY_Y := 0.797
const JOY_R := 0.154
const LOOK_X := 0.42
# painel do modo de edição: id, rótulo
const EDIT_PANEL := [["mais", "TAMANHO +"], ["menos", "TAMANHO -"], ["opa_mais", "OPAC +"], ["opa_menos", "OPAC -"], ["salvar", "SALVAR"], ["sair", "SAIR"]]

var player: Player
var squad: Array = []        # não usado para o desenho: o esquadrão vem do grupo "allies" (compatibilidade com set_squad)
var _radar := RadarModel.new()
var _mapa: Node = null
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
var _art := {}             # id -> Texture2D (ou null, se não há PNG)
var bloqueado := false     # painel por cima do HUD (arsenal) aberto: ignora toques
var _tatica := Tatica.new()    # marcas do PING: aparecem no radar e no esquadrão por 10 s
var _ping_aberto := false      # menu do PING aberto: toque numa região marca, toque fora fecha
var _ping_tipo := "ATACAR"     # tipo escolhido no menu
var _so_estes: Array = []      # se não vazio, só estes botões aparecem (tela do Comboio Fantasma)
const PING_COR := {"ATACAR": Color(1, 0.35, 0.3), "DEFENDER": Color(0.35, 0.65, 1.0), "CUIDADO": Color(1, 0.85, 0.3), "REAGRUPAR": Color(0.45, 1, 0.55)}


func _ready() -> void:
	_load_layout()
	process_priority = 100         # depois da câmera do jogador (que se move no processo), para a vista de zoom acompanhar
	_vista_zoom = SubViewport.new()
	_vista_zoom.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vista_zoom)
	_cam_zoom = Camera3D.new()
	_cam_zoom.current = true
	_vista_zoom.add_child(_cam_zoom)


func set_squad(list: Array) -> void:
	squad = list


## Mostra só os botões de `ids` (o Comboio Fantasma usa isso enquanto o jogador anda a pé). Lista vazia volta ao normal.
func so_botoes(ids: Array) -> void:
	_so_estes = ids.duplicate()
	queue_redraw()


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
	p.parede_atingida.connect(add_popup_parede)
	joystick_tocado.connect(func() -> void: p.cancelar_corrida())


func set_edit(on: bool) -> void:
	edit_mode = on
	_sel = ""
	_pointer_button.clear()
	queue_redraw()


func add_popup(screen_pos: Vector2, text: String, is_head: bool) -> void:
	_popups.append({"pos": screen_pos, "text": text, "head": is_head, "t": 0.0})


## Dano na parede de proteção: número azul.
func add_popup_parede(screen_pos: Vector2, text: String) -> void:
	_popups.append({"pos": screen_pos, "text": text, "head": false, "t": 0.0, "azul": true})


func _process(delta: float) -> void:
	for p in _popups:
		p["t"] = float(p["t"]) + delta
	_popups = _popups.filter(func(p: Dictionary) -> bool: return float(p["t"]) < 0.9)
	_atualiza_zoom(delta)
	_tatica.atualiza(Time.get_ticks_msec() / 1000.0)
	if player != null and player.cam_rig != null:
		_radar.atualiza(delta, player, player.cam_rig.camera, get_tree(), player.get_world_3d().direct_space_state)
	queue_redraw()


func _mapa_grade() -> Node:
	if _mapa == null or not is_instance_valid(_mapa):
		_mapa = get_tree().get_first_node_in_group("mapa_grade")
	return _mapa


## Esquadrão: uma barra de vida por companheiro, em linha, sob o status. Cabe em tela vertical e horizontal.
func _draw_esquadrao(size: Vector2, font: Font) -> void:
	var aliados := get_tree().get_nodes_in_group("allies")
	var x0 := size.x * 0.25
	var y := size.y * 0.15
	for i in aliados.size():
		var a := aliados[i] as Ally
		if a == null:
			continue
		var x := x0 + i * 46.0
		var vivo := a.hp > 0.0
		draw_string(font, Vector2(x, y), "A%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.6, 1, 0.7))
		draw_rect(Rect2(x, y + 4.0, 40.0, 6.0), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(x, y + 4.0, 40.0 * clampf(a.hp / Ally.MAX_HP, 0.0, 1.0), 6.0),
			Color(0.4, 1, 0.5) if vivo else Color(0.6, 0.6, 0.6))


## Pontos do radar (RadarModel). Quem está em outro nível vira anel com seta: ▲ acima, ▼ abaixo.
func _draw_pontos_radar(c: Vector2, r: float, yaw: float, origem: Vector3, nivel_jog: int) -> void:
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var escala := r / RadarModel.ALCANCE_M
	for p in _radar.pontos:
		var pos: Vector3 = p["pos"]
		var d := Vector2(pos.x - origem.x, pos.z - origem.z)
		var m := Vector2(d.dot(right), d.dot(fwd)) * escala
		var ponto := c + Vector2(m.x, -m.y)
		var cor: Color
		if p["tipo"] == "aliado":
			cor = Color(0.4, 1, 0.5) if p["vivo"] else Color(0.6, 0.6, 0.6)
		else:
			cor = Color(1, 0.3, 0.3, 1.0 - 0.6 * float(p["idade"]) / RadarModel.MEMORIA_S)
		var nivel: int = p["nivel"]
		if nivel == nivel_jog:
			draw_circle(ponto, 3.5, cor)
		else:
			draw_arc(ponto, 5.0, 0.0, TAU, 12, cor, 1.5)
			if nivel > nivel_jog:
				draw_colored_polygon(PackedVector2Array([ponto + Vector2(0, -9), ponto + Vector2(-4, -4), ponto + Vector2(4, -4)]), cor)
			else:
				draw_colored_polygon(PackedVector2Array([ponto + Vector2(0, 9), ponto + Vector2(-4, 4), ponto + Vector2(4, 4)]), cor)


func _draw_marcas_objetivo(c: Vector2, r: float, yaw: float, origem: Vector3, mapa: Node, font: Font) -> void:
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var escala := r / RadarModel.ALCANCE_M
	for m in mapa.marcas_radar():
		var pos: Vector3 = m["pos"]
		var d := Vector2(pos.x - origem.x, pos.z - origem.z)
		var v := Vector2(d.dot(right), d.dot(fwd)) * escala
		var ponto := c + Vector2(v.x, -v.y)
		var lim := r - 9.0
		if ponto.distance_to(c) > lim:
			ponto = c + (ponto - c).normalized() * lim
		draw_circle(ponto, 9.0, Color(0, 0, 0, 0.6))
		draw_string(font, ponto + Vector2(-9.0, 5.0), m["letra"], HORIZONTAL_ALIGNMENT_CENTER, 18.0, 14, m["cor"])


## Menu de PING: tipo em cima (um fica escolhido), região embaixo. Os mesmos retângulos servem para desenhar e para o toque.
func _ping_rects(size: Vector2) -> Dictionary:
	var painel := Rect2(size.x * 0.28, size.y * 0.22, size.x * 0.44, size.y * 0.42)
	var pad := painel.size.x * 0.03
	var lt := (painel.size.x - pad * 5.0) / 4.0
	var tipos := []
	for i in Tatica.TIPOS.size():
		tipos.append(Rect2(painel.position.x + pad + i * (lt + pad), painel.position.y + 40.0, lt, 34.0))
	var lr := (painel.size.x - pad * 4.0) / 3.0
	var regioes := []
	for i in Tatica.REGIOES.size():
		regioes.append(Rect2(painel.position.x + pad + (i % 3) * (lr + pad), painel.position.y + 104.0 + floorf(i / 3.0) * 44.0, lr, 36.0))
	return {"painel": painel, "tipos": tipos, "regioes": regioes}


func _ping_toque(pos: Vector2, size: Vector2) -> void:
	var r := _ping_rects(size)
	for i in Tatica.TIPOS.size():
		if (r["tipos"][i] as Rect2).has_point(pos):
			_ping_tipo = Tatica.TIPOS[i]
			return
	for i in Tatica.REGIOES.size():
		if (r["regioes"][i] as Rect2).has_point(pos):
			_marca_ping(Tatica.REGIOES[i])
			_ping_aberto = false
			return
	if not (r["painel"] as Rect2).has_point(pos):
		_ping_aberto = false


## Marca a região escolhida: "AQUI" é o lugar onde o jogador está; as outras usam o centro da região no mapa.
func _marca_ping(id: String) -> void:
	var mapa := _mapa_grade()
	if player == null or mapa == null:
		return
	var nome := ""
	var pos := player.global_position
	if id == "AQUI":
		nome = mapa.nome_do_lugar(pos)
	else:
		nome = id
		pos = mapa.centro_da_regiao(id)
	_tatica.marcar(_ping_tipo, nome, pos, Time.get_ticks_msec() / 1000.0)


func _draw_ping_menu(size: Vector2, font: Font) -> void:
	var r := _ping_rects(size)
	var painel: Rect2 = r["painel"]
	draw_rect(painel, Color(0.05, 0.06, 0.08, 0.92))
	draw_rect(painel, Color(1, 0.8, 0.3, 0.9), false, 2.0)
	draw_string(font, painel.position + Vector2(16.0, 27.0), "PING: escolha o tipo e a região (a marca dura 10 s)",
		HORIZONTAL_ALIGNMENT_LEFT, painel.size.x - 32.0, 15, Color(1, 0.9, 0.5))
	for i in Tatica.TIPOS.size():
		var t: String = Tatica.TIPOS[i]
		var rect: Rect2 = r["tipos"][i]
		var sel := t == _ping_tipo
		draw_rect(rect, PING_COR[t] if sel else Color(0.16, 0.17, 0.2))
		draw_string(font, rect.position + Vector2(0.0, rect.size.y * 0.68), t, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 14,
			Color(0.05, 0.05, 0.05) if sel else Color.WHITE)
	for i in Tatica.REGIOES.size():
		var rect: Rect2 = r["regioes"][i]
		var id: String = Tatica.REGIOES[i]
		draw_rect(rect, Color(0.16, 0.17, 0.2))
		draw_rect(rect, Color(1, 1, 1, 0.3), false, 1.0)
		draw_string(font, rect.position + Vector2(0.0, rect.size.y * 0.68), "Onde estou" if id == "AQUI" else id,
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 14, Color.WHITE)


## Marcas de PING no radar: losango com a inicial do tipo, na cor do tipo; some aos poucos nos últimos 3 s.
## Fora do alcance do radar, fica na borda, na direção da marca.
func _draw_marcas_taticas(c: Vector2, r: float, yaw: float, origem: Vector3, font: Font) -> void:
	var agora := Time.get_ticks_msec() / 1000.0
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var escala := r / RadarModel.ALCANCE_M
	for m in _tatica.ativas(agora):
		var pos: Vector3 = m["pos"]
		var d := Vector2(pos.x - origem.x, pos.z - origem.z)
		var v := Vector2(d.dot(right), d.dot(fwd)) * escala
		var ponto := c + Vector2(v.x, -v.y)
		if ponto.distance_to(c) > r - 9.0:
			ponto = c + (ponto - c).normalized() * (r - 9.0)
		var tipo: String = m["tipo"]
		var cor: Color = PING_COR[tipo]
		cor.a = clampf(Tatica.restante(m, agora) / 3.0, 0.35, 1.0)
		draw_colored_polygon(PackedVector2Array([ponto + Vector2(0, -9), ponto + Vector2(9, 0), ponto + Vector2(0, 9), ponto + Vector2(-9, 0)]), cor)
		draw_string(font, ponto + Vector2(-5.0, 4.0), tipo.substr(0, 1), HORIZONTAL_ALIGNMENT_CENTER, 10.0, 11, Color(0.05, 0.05, 0.05))


## Marcas ativas no esquadrão: uma faixa sob as barras, com tipo, região e os segundos que faltam.
func _draw_marcas_esquadrao(size: Vector2, font: Font) -> void:
	var agora := Time.get_ticks_msec() / 1000.0
	var x := size.x * 0.25
	var y := size.y * 0.15 + 24.0
	for m in _tatica.ativas(agora):
		var tipo: String = m["tipo"]
		var texto := "%s · %s · %ds" % [tipo, m["regiao"], ceili(Tatica.restante(m, agora))]
		var largura := font.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0
		draw_rect(Rect2(x, y - 12.0, largura, 17.0), Color(0, 0, 0, 0.55))
		draw_string(font, Vector2(x + 6.0, y), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, PING_COR[tipo])
		x += largura + 8.0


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

## Painel por cima do HUD (arsenal): enquanto ele está aberto o HUD ignora toques.
## Ao abrir, solta o que estava apertado (tiro, analógico, olhar) para nada ficar preso.
func set_bloqueado(on: bool) -> void:
	bloqueado = on
	if not on:
		return
	for idx in _pointer_button.keys():
		button_changed.emit(str(_pointer_button[idx]), false)
	_pointer_button.clear()
	_joy_index = -1
	_joy_vec = Vector2.ZERO
	joystick_changed.emit(Vector2.ZERO)
	_look_index = -1
	_drag_index = -1


func _input(event: InputEvent) -> void:
	if bloqueado:
		return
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
	if _ping_aberto:
		_ping_toque(pos, size)
		return
	if _joy_index == -1 and pos.distance_to(_center("joystick", size)) <= _radius("joystick", size) * 1.4:
		_joy_index = idx
		joystick_tocado.emit()
		_set_joy(pos, size)
		return
	for b in BUTTONS:
		if not _button_visible(b[0]):
			continue
		var hit := _slot_rect(b[0], size).has_point(pos) if b[0].begins_with("arma") else pos.distance_to(_center(b[0], size)) <= _radius(b[0], size)
		if hit:
			if b[0] == "config":
				config_requested.emit()
				return
			if b[0] == "ping":
				_ping_aberto = true
				_ping_tipo = "ATACAR"
				return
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
	# mira com foto (2x e 4x): a foto vai primeiro, por baixo do analógico e dos botões
	var foto := mira_com_foto()
	if foto >= 0:
		_draw_foto_mira(size, foto)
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
		if id.begins_with("arma"):
			continue                  # os slots de arma fazem parte da imagem do painel (desenhada em _draw_weapon_panel)
		var selected := false     # os slots de arma são desenhados no painel (ver _draw_weapon_panel)
		var pressed: bool = _pointer_button.values().has(id) or selected
		var tex := _art_tex(id)
		if tex != null:
			# arte do botão: amarela quando apertado ou selecionado
			var tint := Color(1.0, 0.82, 0.45, a) if pressed else Color(1, 1, 1, a)
			if not id.begins_with("arma") and id != "gel":
				draw_circle(c, r, Color(0.08, 0.1, 0.11, 0.9 * a))   # fundo escuro opaco: a arma e a pasta não deixam ver o cenário
			draw_texture_rect(tex, Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, tint)
			_draw_live_count(id, c, r, font)
			if id == "fire" and player != null and player.knocked:
				draw_string(font, c + Vector2(-r, r + 22), "AJUDA", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 18, Color.WHITE)
			continue
		# botão: retângulo arredondado azul-petróleo; apertado fica âmbar (o toque continua no círculo de raio r)
		if id == "aim":
			_draw_aim_button(c, r, a, pressed)
			continue
		_draw_round(c, r, pressed, a)
		var label := str(b[4])
		if (id == "fire" or id == "tiro") and player != null and player.knocked:
			label = "AJUDA"       # sem aliados por perto, ninguém responde
		var fs := 15 if r >= 60.0 else 12
		draw_string(font, c + Vector2(-r, fs * 0.4), label, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(0.92, 1, 0.98, 0.95 * a))
	# marcação do que está selecionado no modo de edição
	if edit_mode and _sel != "":
		var sc := _center(_sel, size)
		draw_arc(sc, _radius(_sel, size) + 6.0, 0.0, TAU, 48, Color(1, 0.9, 0.2), 3.0)
	if edit_mode:
		_draw_edit_panel(size, font)
	if _ping_aberto:
		_draw_ping_menu(size, font)
	if player == null:
		return
	_draw_player_state(size, font)


## Estilo dos botões: fundo azul-petróleo translúcido, borda clara; apertado vira âmbar.
## Na mira (primeira pessoa) só ficam MIRAR e ATIRAR; os outros botões somem.
func _button_visible(id: String) -> bool:
	if not _so_estes.is_empty():
		return _so_estes.has(id)
	if BOTOES_DO_COMBIO.has(id):
		return false
	# espingarda (sem mira): o botão MIRAR não aparece
	if id == "aim" and player != null and not player.arma_pode_mirar():
		return false
	if player != null and player.cam_rig != null and player.cam_rig.first_person:
		return id == "aim" or id == "fire" or id == "tiro" or id.begins_with("arma")
	if id == "estante":
		return player != null and player.estante_proxima() != null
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


## Mira vermelha (primeira pessoa, em todas as armas que têm mira): a foto assets/hud/mira_ponto.png, com o ponto
## vermelho dela no centro da tela (onde a bala vai). Fica um pouco avermelhada quando travada no alvo.
func _draw_scope(center: Vector2, size: Vector2) -> void:
	var tex := TEXTURA_PONTO
	var escala := size.x * PONTO_LARGURA_TELA / float(tex.get_width())
	var cor := Color(1.0, 0.6, 0.6) if player.locked else Color.WHITE
	draw_texture_rect(tex, Rect2(center - PONTO_ANCORA * escala, tex.get_size() * escala), false, cor)


## Índice da ampliação com foto (2x ou 4x) quando mirando nela; -1 quando não há foto.
func mira_com_foto() -> int:
	if player == null or player.cam_rig == null or not player.cam_rig.first_person:
		return -1
	return player.sight_index if MIRAS.has(player.sight_index) else -1


## Retângulo da foto de uma mira na tela. A altura da foto vai de uma ponta à outra da tela: a base da mira
## encaixa na borda de baixo, e o centro da lente (retículo) cai no centro da tela, onde a bala vai.
static func mira_layout(tela: Vector2, tam: Vector2, centro: Vector2) -> Rect2:
	var s := tela.y / (2.0 * (tam.y - centro.y))
	return Rect2(tela * 0.5 - centro * s, tam * s)


## Raio da lente na tela (pixels), com o mesmo layout de mira_layout.
static func mira_raio_tela(tela: Vector2, tam: Vector2, centro: Vector2, raio: float) -> float:
	return raio * tela.y / (2.0 * (tam.y - centro.y))


## Mira com foto: o zoom aparece só dentro da lente (um disco com a vista de zoom, por baixo da foto). A foto
## é transparente fora da lente, então por fora da lente o jogo aparece sem zoom. Os botões vêm depois, por cima.
func _draw_foto_mira(size: Vector2, ampliacao: int) -> void:
	var m: Dictionary = MIRAS[ampliacao]
	var tam: Vector2 = m["tam"]
	var centro: Vector2 = m["centro"]
	var meio := size * 0.5
	var raio := mira_raio_tela(size, tam, centro, float(m["raio"]))
	# a vista de zoom é um quadrado da altura da tela, centrado: o disco recorta o centro dele
	var origem_zoom := Vector2(meio.x - size.y * 0.5, 0.0)
	var pontos := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cores := PackedColorArray()
	for i in 96:
		var a := TAU * float(i) / 96.0
		var p := meio + Vector2(cos(a), sin(a)) * raio
		pontos.append(p)
		uvs.append((p - origem_zoom) / size.y)
		cores.append(Color.WHITE)
	draw_polygon(pontos, cores, uvs, _vista_zoom.get_texture())
	var tex := _textura_mira(ampliacao)
	if tex == null:
		_draw_scope(meio, size)            # sem a foto, desenha a mira antiga
		return
	draw_texture_rect(tex, mira_layout(size, tam, centro), false)


## Vista de zoom (só mirando com foto): a câmera de zoom fica na mesma posição e direção da câmera do jogador,
## com o campo de visão da ampliação. A câmera do jogador fica sem zoom: o zoom só aparece dentro da lente.
func _atualiza_zoom(delta: float) -> void:
	var foto := mira_com_foto()
	if foto < 0 or player == null or player.cam_rig == null or player.cam_rig.camera == null:
		_vista_zoom.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var cam := player.cam_rig.camera
	var lado := maxi(64, int(round(get_viewport_rect().size.y * 0.75)))
	if _vista_zoom.size != Vector2i(lado, lado):
		_vista_zoom.size = Vector2i(lado, lado)
	_vista_zoom.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_cam_zoom.global_transform = cam.global_transform
	_cam_zoom.cull_mask = cam.cull_mask
	_cam_zoom.near = cam.near
	_cam_zoom.far = cam.far
	_zoom_fov = lerpf(_zoom_fov, Player.SIGHT_FOV[foto], clampf(delta * 12.0, 0.0, 1.0))
	_cam_zoom.fov = _zoom_fov


## Textura da foto de cada ampliação (carregada uma vez); null se o arquivo não existe.
func _textura_mira(ampliacao: int) -> Texture2D:
	if not _texturas_mira.has(ampliacao):
		var p: String = MIRAS[ampliacao]["png"]
		_texturas_mira[ampliacao] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	return _texturas_mira[ampliacao]


## Arte do botão (PNG em assets/hud), ou null se não existe.
func _art_tex(id: String) -> Texture2D:
	if not _art.has(id):
		var p := ART_DIR + id + ".png"
		_art[id] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	return _art[id]


## Contagem real de kits, desenhada sobre a arte (a arte não traz número).
func _draw_live_count(id: String, c: Vector2, r: float, font: Font) -> void:
	if player == null or id != "medkit":
		return
	draw_string(font, c + Vector2(r * 0.55, r * 0.8), str(player.medkits), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)


## Botão redondo: disco translúcido com borda clara; apertado (ou selecionado) fica âmbar.
func _draw_round(c: Vector2, r: float, pressed: bool, a: float) -> void:
	draw_circle(c, r, Color(1.0, 0.7, 0.2, 0.55 * a) if pressed else Color(0.1, 0.25, 0.27, 0.55 * a))
	draw_arc(c, r - 1.5, 0.0, TAU, 48, Color(1.0, 0.85, 0.4, 0.9 * a) if pressed else Color(0.3, 0.9, 0.85, 0.6 * a), 3.0)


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
	if player.cam_rig.first_person and mira_com_foto() < 0:
		_draw_scope(center, size)            # com foto (2x e 4x), a foto desenhada antes faz o papel da mira
	else:
		var col := Color(1, 0.15, 0.15) if player.locked else Color(1, 1, 1, 0.9)
		draw_line(center + Vector2(-14, 0), center + Vector2(-5, 0), col, 2.0)
		draw_line(center + Vector2(5, 0), center + Vector2(14, 0), col, 2.0)
		draw_line(center + Vector2(0, -14), center + Vector2(0, -5), col, 2.0)
		draw_line(center + Vector2(0, 5), center + Vector2(0, 14), col, 2.0)
	_draw_compass(size, font)
	_draw_weapon_panel(size, font)
	_draw_bars(size, font)
	# status (uma linha, abaixo da bússola)
	var status := "Postura: %s   Mira: %s   Kit: %d   Inalador: %d" % [
		["em pé", "agachado", "deitado"][player.posture_state],
		Player.SIGHT_NAMES[player.sight_index] if player.aim_on else "sem mira",
		player.medkits, player.inhalers]
	draw_string(font, Vector2(size.x * 0.25, size.y * 0.125), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	_draw_esquadrao(size, font)
	_draw_marcas_esquadrao(size, font)
	if player.medkit_t > 0.0:
		var f := clampf(player.medkit_t / Player.MEDKIT_TIME, 0.0, 1.0)
		draw_rect(Rect2(center.x - 100, center.y + 60, 200 * f, 10), Color(0.4, 1, 0.5))
	_draw_minimap(size, font)
	for p in _popups:
		var pos: Vector2 = p["pos"] + Vector2(0, -float(p["t"]) * 60.0)
		var a := clampf(1.0 - float(p["t"]) / 0.9, 0.0, 1.0)
		if bool(p.get("azul", false)):
			_draw_dano_azul(str(p["text"]), pos, a, font)
		else:
			_draw_number(str(p["text"]), pos, bool(p["head"]), a, size)


## Bússola no topo: rumo da câmera, marcas a cada 15 graus (N, L, S, O nos pontos cardeais).
func _draw_compass(size: Vector2, font: Font) -> void:
	var cx := size.x * 0.46
	var cy := size.y * 0.045
	var hw := size.x * 0.24
	var heading := fposmod(-rad_to_deg(player.cam_rig.yaw), 360.0)
	draw_rect(Rect2(cx - hw, cy - 22, hw * 2.0, 44), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(cx - hw, cy - 22, hw * 2.0, 44), Color(1, 0.7, 0.2, 0.9), false, 2.0)
	for deg in range(0, 360, 15):
		var diff := wrapf(float(deg) - heading, -180.0, 180.0)
		if absf(diff) > 60.0:
			continue
		var x := cx + diff / 60.0 * hw
		var lbl := str(deg)
		match deg:
			0: lbl = "N"
			90: lbl = "L"
			180: lbl = "S"
			270: lbl = "O"
		draw_string(font, Vector2(x - 25, cy + 6), lbl, HORIZONTAL_ALIGNMENT_CENTER, 50, 14, Color(1, 0.92, 0.7))
		draw_line(Vector2(x, cy - 22), Vector2(x, cy - 12), Color(1, 0.7, 0.2), 2.0)
	draw_line(Vector2(cx, cy - 26), Vector2(cx - 7, cy - 36), Color(1, 0.85, 0.3), 3.0)
	draw_line(Vector2(cx, cy - 26), Vector2(cx + 7, cy - 36), Color(1, 0.85, 0.3), 3.0)


## Painel das armas (canto superior direito): a imagem de referência inteira, sem alterações.
## Os slots de arma tocam nos retângulos das caixas da imagem (ver _slot_rect).
func _draw_weapon_panel(size: Vector2, font: Font) -> void:
	var tex := _art_tex("hud_armas")
	if tex != null:
		draw_texture_rect(tex, _weapon_block(size), false)
	if player == null:
		return
	# A arte traz a moldura, a munição e a barra. Topo: a arma da mão (ou PUNHO). Embaixo: os três slots.
	# Coordenadas em pixels da imagem (1774 de largura) convertidas pela escala k.
	var blk := _weapon_block(size)
	var k := blk.size.x / 1774.0
	var escuro := Color(0.03, 0.03, 0.03, 1.0)
	draw_rect(Rect2(blk.position + Vector2(80, 60) * k, Vector2(1600, 420) * k), escuro)
	var wp := player.weapon as WeaponConfig
	var sem := player.sem_arma()
	var am: Array = player.ammo_da_mao()
	var nome := wp.weapon_name.to_upper()
	if not sem and wp.mira_atual >= 2:
		var zoom: int = [2, 4, 8][clampi(wp.mira_atual - 2, 0, 2)]
		nome += "  MIRA %dx" % zoom      # a mira montada aparece junto do nome da arma
	_draw_texto_ajustado(font, nome, blk.position + Vector2(120, 135) * k, 1500.0 * k, int(blk.size.y * 0.1), Color(1, 0.9, 0.3))
	if not sem and wp.icon != null:
		_draw_fit(wp.icon, Rect2(blk.position + Vector2(820, 170) * k, Vector2(800, 225) * k))
	var linha := "SEM ARMA" if sem else ("RECARREGANDO" if player.reloading else "%d/%d" % [int(am[0]), int(am[1])])
	_draw_texto_ajustado(font, linha, blk.position + Vector2(120, 400) * k, 700.0 * k, int(210.0 * k), Color.WHITE)
	var frac := 0.0 if sem else clampf(float(am[0]) / float(maxi(1, wp.magazine)), 0.0, 1.0)
	var barra := Rect2(blk.position + Vector2(295, 432) * k, Vector2(1375, 46) * k)
	draw_rect(barra, Color(0.15, 0.13, 0.05))
	draw_rect(Rect2(barra.position, Vector2(barra.size.x * frac, barra.size.y)), Color(1, 0.8, 0.2))
	# os três slots: esquerda (arma), meio (arma), direita (pistola); vazio fica escuro; o PUNHO aparece como texto
	for s2 in [["arma1", 0], ["arma2", 1], ["arma3", 2]]:
		var r := _slot_rect(s2[0], size)
		var miolo := r.grow(-r.size.x * 0.07)
		draw_rect(miolo, escuro)
		var item := player.weapons[s2[1]] as WeaponConfig
		if item == null:
			continue
		if item.punho:
			_draw_texto_ajustado(font, "PUNHO", miolo.position + Vector2(miolo.size.x * 0.1, miolo.size.y * 0.6), miolo.size.x * 0.8, int(miolo.size.y * 0.3), Color(1, 0.9, 0.3))
		elif item.icon != null:
			_draw_fit(item.icon, miolo.grow(-miolo.size.x * 0.12))


## Texto que diminui até caber na largura dada.
func _draw_texto_ajustado(font: Font, texto: String, pos: Vector2, largura: float, fs: int, cor: Color) -> void:
	var f := maxi(6, fs)
	while f > 6 and font.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x > largura:
		f -= 1
	draw_string(font, pos, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, f, cor)


## Retângulo do bloco de armas na tela (canto superior direito); a altura segue a proporção da imagem (1774x887).
func _weapon_block(size: Vector2) -> Rect2:
	var w := size.x * 0.278
	return Rect2(size.x * 0.712, size.y * 0.042, w, w * 887.0 / 1774.0)


## Caixa de cada slot de arma (RIFLE, PISTOLA, PUNHO) na tela, pelas coordenadas da imagem.
func _slot_rect(id: String, size: Vector2) -> Rect2:
	var blk := _weapon_block(size)
	var boxes := {
		"arma1": Rect2(0.048, 0.61, 0.307, 0.36),
		"arma2": Rect2(0.364, 0.61, 0.290, 0.36),
		"arma3": Rect2(0.662, 0.61, 0.296, 0.36),
	}
	var f: Rect2 = boxes.get(id, Rect2())
	return Rect2(blk.position + Vector2(f.position.x * blk.size.x, f.position.y * blk.size.y), Vector2(f.size.x * blk.size.x, f.size.y * blk.size.y))


## Desenha a textura inteira dentro da caixa, mantendo a proporção e centralizada.
func _draw_fit(tex: Texture2D, box: Rect2) -> void:
	var sz := tex.get_size()
	var k := minf(box.size.x / sz.x, box.size.y / sz.y)
	var s2 := sz * k
	draw_texture_rect(tex, Rect2(box.position + (box.size - s2) * 0.5, s2), false)


## Barras de vida (HP) e energia (EP) embaixo, ao centro; capacete e colete em texto ao lado.
func _draw_bars(size: Vector2, font: Font) -> void:
	var bx := size.x * 0.46
	var bw := size.x * 0.18
	var hy := size.y * 0.885
	var ey := size.y * 0.915
	draw_string(font, Vector2(bx, hy - 6), "HP %d / %d" % [int(player.hp), int(Player.MAX_HP)], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	draw_rect(Rect2(bx, hy, bw, 16), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(bx, hy, bw * clampf(player.hp / Player.MAX_HP, 0.0, 1.0), 16), Color(0.92, 0.92, 0.92))
	draw_rect(Rect2(bx, ey, bw, 10), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(bx, ey, bw * clampf(player.ep / Player.MAX_HP, 0.0, 1.0), 10), Color(1, 0.8, 0.2))
	draw_string(font, Vector2(bx + bw + 18, hy + 12), "Capacete nível %d (%d)   Colete nível %d (%d)" % [
		player.helmet, int(player.helmet_dur), player.vest, int(player.vest_dur)],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.85, 0.4))


## Dano em azul (parede): texto com sombra, para não se confundir com o dano dos alvos.
func _draw_dano_azul(text: String, c: Vector2, a: float, font: Font) -> void:
	draw_string(font, c + Vector2(-100, 2), text, HORIZONTAL_ALIGNMENT_CENTER, 200, 34, Color(0, 0, 0, 0.7 * a))
	draw_string(font, c + Vector2(-102, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 200, 34, Color(0.3, 0.7, 1.0, a))


## Número de dano com a arte: cada dígito é um PNG (assets/hud/dano). Amarelo no corpo, vermelho na cabeça.
func _draw_number(text: String, c: Vector2, head: bool, a: float, size: Vector2) -> void:
	var hd := size.y * 0.05
	var wd := hd * 220.0 / 300.0
	var gap := wd * 0.9
	var x0 := c.x - text.length() * gap * 0.5
	var prefix := "dano/vermelho_cabeca_" if head else "dano/amarelo_corpo_"
	for i in text.length():
		var ch := text.substr(i, 1)
		if not ch.is_valid_int():
			continue
		var tex := _art_tex(prefix + ch)
		if tex == null:
			continue
		draw_texture_rect(tex, Rect2(Vector2(x0 + i * gap, c.y - hd * 0.5), Vector2(wd, hd)), false, Color(1, 1, 1, a))


## Minimapa (canto superior esquerdo): o jogador no centro, a frente da câmera para cima; alvos em até 40 m.
func _draw_minimap(size: Vector2, font: Font) -> void:
	var c := Vector2(size.x * 0.10, size.y * 0.19)
	var r := size.y * 0.15
	draw_circle(c, r, Color(0, 0, 0, 0.45))
	# mapa do lugar (quando a cena tem um): desenhado dentro do círculo, girando com a câmera
	var mapa := _mapa_grade()
	if mapa != null:
		mapa.desenha_minimapa(self, c, r, player.cam_rig.yaw, player.global_position)
	draw_arc(c, r, 0.0, TAU, 40, Color(1, 1, 1, 0.5), 2.0)
	# inimigos só aparecem se vistos ou marcados pela equipe; companheiros sempre (RadarModel)
	_draw_pontos_radar(c, r, player.cam_rig.yaw, player.global_position, RadarModel.nivel_de(player.global_position))
	# objetivos A e B: letra na cor do time; fora do alcance, a letra fica na borda e aponta para a base
	if mapa != null:
		_draw_marcas_objetivo(c, r, player.cam_rig.yaw, player.global_position, mapa, font)
		_draw_marcas_taticas(c, r, player.cam_rig.yaw, player.global_position, font)
	# jogador: ponto e seta da frente
	draw_circle(c, 4.0, Color.WHITE)
	draw_line(c, c + Vector2(0, -r * 0.7), Color(1, 0.9, 0.3), 2.0)
	draw_string(font, c + Vector2(-r, r + 16), "MINIMAPA", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 12, Color(1, 1, 1, 0.8))
	if mapa != null:
		var lugar: String = mapa.nome_do_lugar(player.global_position)
		if lugar != "":
			# nível em texto e com fundo escuro atrás, para ler em chão claro
			var texto := "Você está em: " + lugar + ("  ·  subterrâneo" if RadarModel.nivel_de(player.global_position) < 0 else "")
			var largura := font.get_string_size(texto, HORIZONTAL_ALIGNMENT_CENTER, -1, 12).x
			var ancora := Vector2(c.x - largura * 0.5, c.y + r + 38.0)
			draw_rect(Rect2(ancora + Vector2(-6.0, -13.0), Vector2(largura + 12.0, 19.0)), Color(0, 0, 0, 0.6))
			draw_string(font, ancora, texto, HORIZONTAL_ALIGNMENT_CENTER, largura, 12, Color(1, 0.92, 0.6))

