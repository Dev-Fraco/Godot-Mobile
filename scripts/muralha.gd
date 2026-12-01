class_name Muralha
extends Node3D
## Muralha em U (estilo gelo do Free Fire), implantada na frente do jogador. As pontas se curvam para o jogador
## (+Z local). O centro é reto e tem uma janela com duas portinholas, que abrem para dentro (-Z).
##  - Janela fechada: a portinhola bloqueia tiro, câmera e movimento.
##  - Janela aberta: o tiro passa pelo vão; o peitoril (0 a SILL) continua sólido, então ninguém passa por baixo.
## Modo prévia (ghost): só visual, sem colisão, com cor verde (pode implantar) ou vermelha (não pode).

const WIDTH := 6.0          # ponta a ponta
const DEPTH := 1.6          # quanto as pontas avançam para o jogador
const HEIGHT := 3.2
const WINDOW_W := 2.2
const SILL := 0.9
const LINTEL := 2.5
const THICK := 0.45
const SEG := 0.25           # comprimento de cada segmento da curva
const LEAF_T := 0.12
const OPEN_TIME := 0.6
const LEAF_DELAY := 0.15    # a direita espera um pouco depois da esquerda
const RISE_TIME := 0.45
const INTERACT_RANGE := 4.5
const MIN_DIST := 2.2       # as pontas têm 1,6 m: mais perto que isso batem no próprio jogador
const MAX_DIST := 30.0      # alcance para colocar: mira em qualquer canto (até 30 m)
const LAYER := 16           # mesma camada do gel: tiro, câmera e movimento já a consideram
const RAMPA_INCLINACAO := 80.0   # graus: a face da rampa ao lado da janela
const RAMPA_ALTURA := 1.2
const RAMPA_LARGURA := 0.4       # ao longo da parede, colada na lateral da janela
const HP_MAX := 700.0       # vida de cada muralha: cada tiro tira o dano da arma; em zero, ela quebra
const TEXTURA_PEDRA := preload("res://assets/textures/pedra_medieval.png")

signal destruida(muralha: Muralha)

var ghost := false
var _visuals: Node3D
var _leaves: Array = []     # Node3D (pivôs das portinholas), na ordem esquerda, direita
var _leaf_tweens: Array = [null, null]
var _pieces: Array = []     # [{shape: BoxShape3D, xf: Transform3D}] para checar o lugar livre
var _ghost_mats: Array = []
var _open := false
var hp := HP_MAX


## Deslocamento do U no ponto s (-WIDTH/2 .. +WIDTH/2): reto no centro, curvo nas pontas.
static func offset(s: float) -> float:
	var half := WIDTH / 2.0
	var win := WINDOW_W / 2.0
	var a := absf(s)
	if a <= win:
		return 0.0
	var t := (a - win) / (half - win)
	return DEPTH * t * t


## Distância (no plano) em que a muralha aparece. Sem parede à frente: a máxima. Com parede: a distância até ela,
## limitada entre MIN_DIST e MAX_DIST. Olhando para baixo, a parede fica perto (a mínima).
static func placement_distance(has_hit: bool, flat_hit: float) -> float:
	if not has_hit:
		return MAX_DIST
	return clampf(flat_hit, MIN_DIST, MAX_DIST)


## Rotação em Y que faz o +Z local (as pontas) apontar para o jogador, que está em -fwd.
static func yaw_facing_player(fwd: Vector3) -> float:
	return atan2(-fwd.x, -fwd.z)


func setup(is_ghost: bool) -> void:
	ghost = is_ghost
	_visuals = Node3D.new()
	add_child(_visuals)
	var half := WIDTH / 2.0
	var win := WINDOW_W / 2.0
	var n := int(round(WIDTH / SEG))
	for i in n:
		var s0 := -half + float(i) * WIDTH / float(n)
		var s1 := s0 + WIDTH / float(n)
		var p0 := Vector3(s0, 0.0, offset(s0))
		var p1 := Vector3(s1, 0.0, offset(s1))
		var d := p1 - p0
		var length := d.length()
		var mid := (p0 + p1) / 2.0
		var yaw := atan2(-d.z, d.x)       # rotação em Y que leva o eixo X do bloco para a direção do segmento
		if absf((s0 + s1) / 2.0) < win:
			_add_piece(mid, yaw, length, 0.0, SILL)            # peitoril (sólido)
			_add_piece(mid, yaw, length, LINTEL, HEIGHT)       # verga
		else:
			_add_piece(mid, yaw, length, 0.0, HEIGHT)
			if i % 2 == 0:
				_add_merlon(mid, yaw)
	for side in [-1.0, 1.0]:
		_add_tower(Vector3(side * half, 0.0, DEPTH))
	for side in [-1.0, 1.0]:
		_add_leaf(Vector3(side * win, SILL, 0.0), side)
	_add_rampa()
	set_valid(true)


func _ready() -> void:
	if not ghost:
		_visuals.scale = Vector3(1.0, 0.02, 1.0)
		var t := create_tween()
		t.tween_property(_visuals, "scale", Vector3.ONE, RISE_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _add_piece(mid: Vector3, yaw: float, length: float, y0: float, y1: float) -> void:
	var size := Vector3(length, y1 - y0, THICK)
	var pos := Vector3(mid.x, (y0 + y1) / 2.0, mid.z)
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	_visuals.add_child(_mesh(size, xf))
	_pieces.append({"shape": _box(size), "xf": xf})
	if not ghost:
		_add_body(xf, size, self)


## Rampa de 80° encostada na parede, ao lado da janela (lado direito, do lado de fora, em -Z).
## Perfil em triângulo: a base vai do pé da rampa (fora) até a parede; a face sobe a 80° até a altura RAMPA_ALTURA.
func _add_rampa() -> void:
	var h := RAMPA_ALTURA
	var r := h / tan(deg_to_rad(RAMPA_INCLINACAO))      # quanto a base avança para fora
	var x0 := WINDOW_W / 2.0
	var x1 := x0 + RAMPA_LARGURA
	var a := [Vector3(x0, 0.0, -r), Vector3(x0, 0.0, 0.0), Vector3(x0, h, 0.0)]
	var b := [Vector3(x1, 0.0, -r), Vector3(x1, 0.0, 0.0), Vector3(x1, h, 0.0)]
	var faces := [[a[0], a[1], b[1], b[0]], [a[1], a[2], b[2], b[1]], [a[0], a[2], b[2], b[0]]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in faces:
		for tri in [[f[0], f[1], f[2]], [f[0], f[2], f[3]]]:
			for v in [tri[2], tri[1], tri[0]]:        # ordem horária vista de fora (a face aparece de fora)
				st.add_vertex(v)
	for v in [a[2], a[1], a[0]]:
		st.add_vertex(v)
	for v in [b[0], b[1], b[2]]:
		st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _stone()
	_visuals.add_child(mi)
	if not ghost:
		var pontos := PackedVector3Array(a + b)
		var forma := ConvexPolygonShape3D.new()
		forma.points = pontos
		var corpo := StaticBody3D.new()
		corpo.collision_layer = LAYER
		corpo.collision_mask = 0
		corpo.set_meta("muralha", self)
		var cs := CollisionShape3D.new()
		cs.shape = forma
		corpo.add_child(cs)
		add_child(corpo)


func _add_merlon(mid: Vector3, yaw: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, HEIGHT + 0.2, mid.z))
	_visuals.add_child(_mesh(Vector3(0.3, 0.4, 0.5), xf))


func _add_tower(pos: Vector3) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.55
	c.bottom_radius = 0.55
	c.height = HEIGHT + 0.4
	m.mesh = c
	m.material_override = _stone()
	m.position = Vector3(pos.x, (HEIGHT + 0.4) / 2.0, pos.z)
	_visuals.add_child(m)


## Portinhola: pivô na dobradiça (na base da janela). A folha é um bloco que começa no pivô e vai até o centro.
func _add_leaf(hinge: Vector3, side: float) -> void:
	var pivot := Node3D.new()
	pivot.position = hinge
	add_child(pivot)
	var w := WINDOW_W / 2.0
	var h := LINTEL - SILL
	var size := Vector3(w, h, LEAF_T)
	var local := Transform3D(Basis(), Vector3(-side * w / 2.0, h / 2.0, 0.0))
	var mi := _mesh(size, local, _wood())
	pivot.add_child(mi)
	if not ghost:
		_add_body(local, size, pivot)
	_leaves.append(pivot)


func _add_body(xf: Transform3D, size: Vector3, parent: Node3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 0
	body.set_meta("muralha", self)
	body.transform = xf
	var cs := CollisionShape3D.new()
	cs.shape = _box(size)
	body.add_child(cs)
	parent.add_child(body)


func _mesh(size: Vector3, xf: Transform3D, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.transform = xf
	mi.material_override = mat if mat != null else _stone()
	return mi


func _box(size: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = size
	return b


func _stone() -> StandardMaterial3D:
	# pedra medieval em blocos: textura projetada no mundo (funciona em qualquer face e em torres)
	var m := StandardMaterial3D.new()
	m.albedo_texture = TEXTURA_PEDRA
	m.albedo_color = Color(1.0, 1.0, 1.0)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.6, 0.6)
	m.roughness = 0.9
	if ghost:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ghost_mats.append(m)
	return m


func _wood() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.42, 0.27, 0.14)
	m.roughness = 0.85
	if ghost:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ghost_mats.append(m)
	return m


## Prévia: verde se pode implantar, vermelha se não.
func set_valid(ok: bool) -> void:
	for m in _ghost_mats:
		var mat := m as StandardMaterial3D
		mat.albedo_color = Color(0.3, 0.9, 0.4, 0.45) if ok else Color(0.9, 0.3, 0.3, 0.45)


## Tiro na muralha: tira vida. Com a vida no zero, a muralha quebra (perde a colisão e some).
func take_damage(dmg: float) -> void:
	if ghost or hp <= 0.0:
		return
	hp -= dmg
	if hp <= 0.0:
		_quebrar()


func _quebrar() -> void:
	destruida.emit(self)
	for b in find_children("*", "StaticBody3D", true, false):
		(b as StaticBody3D).collision_layer = 0   # o tiro e o jogador passam a atravessar os restos
	var t := create_tween()
	t.tween_property(_visuals, "scale", Vector3(1.0, 0.02, 1.0), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(queue_free)


## Abre a janela se estiver fechada; fecha se estiver aberta. As duas portinholas abrem de forma independente.
func toggle_window() -> void:
	_open = not _open
	for k in 2:
		var pivot := _leaves[k] as Node3D
		var side := -1.0 if k == 0 else 1.0
		var target := -side * PI / 2.0 if _open else 0.0
		if _leaf_tweens[k] != null and _leaf_tweens[k].is_valid():
			_leaf_tweens[k].kill()
		var t := create_tween()
		if k == 1:
			t.tween_interval(LEAF_DELAY)
		t.tween_property(pivot, "rotation:y", target, OPEN_TIME)
		_leaf_tweens[k] = t


func window_open() -> bool:
	return _open


## Blocos de colisão no espaço do mundo para uma posição candidata (para checar se cabe).
func collision_pieces(target: Transform3D) -> Array:
	var out: Array = []
	for p in _pieces:
		out.append({"shape": p["shape"], "xf": target * (p["xf"] as Transform3D)})
	return out
