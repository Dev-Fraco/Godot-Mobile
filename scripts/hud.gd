class_name Hud
extends Control
## HUD tátil: analógico, botões de vários toques (um dedo por botão) e área de arrasto para a câmera.
## Posições em frações da tela (1280x720 de referência), então funciona em qualquer tamanho.
## Modo de edição (arrastar e redimensionar) ainda não foi feito: ver README.

signal joystick_changed(v: Vector2)
signal button_changed(id: String, down: bool)
signal look_drag(rel: Vector2, dt: float, is_fire: bool)

# id, x, y (frações da largura/altura), raio (fração da altura), rótulo
const BUTTONS := [
	["fire", 0.90, 0.80, 0.11, "ATIRAR"],
	["aim", 0.78, 0.84, 0.06, "MIRAR"],
	["jump", 0.80, 0.58, 0.06, "PULAR"],
	["crouch", 0.91, 0.66, 0.05, "AGACHAR"],
	["prone", 0.97, 0.47, 0.05, "DEITAR"],
	["sprint", 0.19, 0.60, 0.05, "CORRER"],
	["gel", 0.25, 0.80, 0.06, "GEL"],
	["reload", 0.66, 0.84, 0.05, "RECARGA"],
	["medkit", 0.66, 0.66, 0.05, "KIT"],
	["sight", 0.58, 0.47, 0.05, "MIRA"],
	["freelook", 0.47, 0.84, 0.05, "OLHO"],
]
const JOY_X := 0.11
const JOY_Y := 0.80
const JOY_R := 0.10
const LOOK_X := 0.42

var player: Player
var _joy_index := -1
var _joy_vec := Vector2.ZERO
var _look_index := -1
var _pointer_button := {}   # índice do toque -> id do botão
var _last_t := {}           # índice do toque -> último instante (ms)
var _popups: Array = []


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


func add_popup(screen_pos: Vector2, text: String, color: Color) -> void:
	_popups.append({"pos": screen_pos, "text": text, "color": color, "t": 0.0})


func _process(delta: float) -> void:
	for p in _popups:
		p["t"] = float(p["t"]) + delta
	_popups = _popups.filter(func(p: Dictionary) -> bool: return float(p["t"]) < 0.9)
	queue_redraw()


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
	if _joy_index == -1 and pos.distance_to(Vector2(JOY_X * size.x, JOY_Y * size.y)) <= JOY_R * size.y * 1.4:
		_joy_index = idx
		_set_joy(pos, size)
		return
	for b in BUTTONS:
		var c := Vector2(float(b[1]) * size.x, float(b[2]) * size.y)
		if pos.distance_to(c) <= float(b[3]) * size.y:
			_pointer_button[idx] = b[0]
			button_changed.emit(b[0], true)
			return
	if _look_index == -1 and pos.x >= LOOK_X * size.x:
		_look_index = idx


func _release(idx: int) -> void:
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
	if idx == _joy_index:
		_set_joy(pos, size)
	elif _pointer_button.get(idx, "") == "fire":
		look_drag.emit(rel, dt, true)
	elif idx == _look_index:
		look_drag.emit(rel, dt, false)


func _set_joy(pos: Vector2, size: Vector2) -> void:
	var c := Vector2(JOY_X * size.x, JOY_Y * size.y)
	var r := JOY_R * size.y
	var v := (pos - c) / r
	if v.length() > 1.0:
		v = v.normalized()
	# y positivo = frente (a tela tem y para baixo)
	_joy_vec = Vector2(v.x, -v.y)
	joystick_changed.emit(_joy_vec)


func _draw() -> void:
	var size := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var white := Color(1, 1, 1, 0.55)
	# analógico
	var jc := Vector2(JOY_X * size.x, JOY_Y * size.y)
	var jr := JOY_R * size.y
	draw_circle(jc, jr, Color(1, 1, 1, 0.12))
	draw_arc(jc, jr, 0.0, TAU, 48, white, 3.0)
	draw_circle(jc + Vector2(_joy_vec.x, -_joy_vec.y) * jr * 0.5, jr * 0.45, Color(1, 1, 1, 0.35))
	# botões
	for b in BUTTONS:
		var c := Vector2(float(b[1]) * size.x, float(b[2]) * size.y)
		var r := float(b[3]) * size.y
		var pressed: bool = _pointer_button.values().has(b[0])
		draw_circle(c, r, Color(1, 0.8, 0.1, 0.45) if pressed else Color(1, 1, 1, 0.14))
		draw_arc(c, r, 0.0, TAU, 40, white, 2.5)
		draw_string(font, c + Vector2(-r, 6), str(b[4]), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 15, Color(1, 1, 1, 0.9))
	if player == null:
		return
	# mira
	var center := size * 0.5
	var col := Color(1, 0.15, 0.15) if player.locked else Color(1, 1, 1, 0.9)
	draw_line(center + Vector2(-14, 0), center + Vector2(-5, 0), col, 2.0)
	draw_line(center + Vector2(5, 0), center + Vector2(14, 0), col, 2.0)
	draw_line(center + Vector2(0, -14), center + Vector2(0, -5), col, 2.0)
	draw_line(center + Vector2(0, 5), center + Vector2(0, 14), col, 2.0)
	# barras de HP e EP
	var bw := 360.0
	var bx := size.x * 0.5 - bw * 0.5
	draw_rect(Rect2(bx, size.y - 58, bw, 18), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(bx, size.y - 58, bw * clampf(player.hp / Player.MAX_HP, 0.0, 1.0), 18), Color(0.25, 0.85, 0.3))
	draw_rect(Rect2(bx, size.y - 80, bw, 12), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(bx, size.y - 80, bw * clampf(player.ep / Player.MAX_HP, 0.0, 1.0), 12), Color(0.3, 0.7, 1.0))
	draw_string(font, Vector2(bx, size.y - 62), "HP %d   EP %d" % [int(player.hp), int(player.ep)], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	# munição (canto superior direito)
	var ammo := "PENTE %d / RESERVA %d" % [player.mag, player.reserve]
	if player.reloading:
		ammo = "RECARREGANDO..."
	draw_string(font, Vector2(20, 40), ammo, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 40, 20, Color.WHITE)
	# estado (canto superior esquerdo)
	var sight_name: String = Player.SIGHT_NAMES[player.sight_index] if player.aim_on else "sem mira"
	var lines := ["Postura: %s" % ["em pé", "agachado", "deitado"][player.posture_state],
		"Mira: %s" % sight_name, "Kit médico: %d" % player.medkits]
	for i in lines.size():
		draw_string(font, Vector2(20, 40 + i * 22), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	# kit médico em andamento
	if player.medkit_t > 0.0:
		var f := clampf(player.medkit_t / Player.MEDKIT_TIME, 0.0, 1.0)
		draw_rect(Rect2(center.x - 100, center.y + 60, 200 * f, 10), Color(0.4, 1, 0.5))
		draw_arc(Vector2(center.x, center.y + 60), 0.0, 0.0, 0.0, 1, Color.TRANSPARENT)
	# textos de dano
	for p in _popups:
		var pos: Vector2 = p["pos"] + Vector2(0, -float(p["t"]) * 60.0)
		var a := clampf(1.0 - float(p["t"]) / 0.9, 0.0, 1.0)
		var c2: Color = p["color"]
		draw_string(font, pos, str(p["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 26, Color(c2.r, c2.g, c2.b, a))
