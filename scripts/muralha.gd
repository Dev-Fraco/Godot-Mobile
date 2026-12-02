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
const FOLGA_EMPILHAR := 0.4 # cada muralha nova nasce a 0,40 m da mais próxima (podem ser empilhadas)
const LAYER := 16           # mesma camada do gel: tiro, câmera e movimento já a consideram
const RAMPA_INCLINACAO := 60.0   # graus: a face da rampa, dentro da curva (lado do jogador), ao lado da janela
const RAMPA_ALTURA := 1.2
const RAMPA_LARGURA := 0.4       # ao longo da parede, colada na lateral da janela
const HP_MAX := 700.0       # vida de cada muralha: cada tiro tira o dano da arma; em zero, ela quebra
const PEDACOS_TOTAL := 12  # quantos pedaços da parede saem (caindo) até ela quebrar de vez

signal destruida(muralha: Muralha)

var ghost := false
var _visuals: Node3D
var _leaves: Array = []     # Node3D (pivôs das portinholas), na ordem esquerda, direita
var _leaf_tweens: Array = [null, null]
var _pieces: Array = []     # [{shape: BoxShape3D, xf: Transform3D}] para checar o lugar livre
var _open := false
var hp := HP_MAX
var _dano_visual := 0.0      # fração de dano mostrada (anima até a fração real da vida)
var _blocos: Array = []      # pedaços da parede: {mesh, body}; cada um pode cair quando a parede perde vida
var _pedacos_saidos := 0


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
	ShaderFX.aplicar_dano(_visuals, 0.0)


func _ready() -> void:
	if not ghost:
		_visuals.scale = Vector3(1.0, 0.02, 1.0)
		var t := create_tween()
		t.tween_property(_visuals, "scale", Vector3.ONE, RISE_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _add_piece(mid: Vector3, yaw: float, length: float, y0: float, y1: float) -> void:
	var size := Vector3(length, y1 - y0, THICK)
	var pos := Vector3(mid.x, (y0 + y1) / 2.0, mid.z)
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	var mi := _mesh(size, xf)
	_visuals.add_child(mi)
	_pieces.append({"shape": _box(size), "xf": xf})
	var corpo: StaticBody3D = null
	if not ghost:
		corpo = _add_body(xf, size, self)
	_blocos.append({"mesh": mi, "body": corpo})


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
	mi.rotation.y = PI          # a rampa vai para o lado de dentro da curva (+Z), à esquerda da janela
	_visuals.add_child(mi)
	if not ghost:
		var pontos := PackedVector3Array(a + b)
		var forma := ConvexPolygonShape3D.new()
		forma.points = pontos
		var corpo := StaticBody3D.new()
		corpo.collision_layer = LAYER
		corpo.collision_mask = 0
		corpo.rotation.y = PI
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


func _add_body(xf: Transform3D, size: Vector3, parent: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 0
	body.set_meta("muralha", self)
	body.transform = xf
	var cs := CollisionShape3D.new()
	cs.shape = _box(size)
	body.add_child(cs)
	parent.add_child(body)
	return body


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


func _stone() -> ShaderMaterial:
	# pedra medieval: um shader compartilhado por todas as paredes (PBR, musgo, rachaduras e desgaste)
	return ShaderFX.fantasma_material() if ghost else ShaderFX.parede_material()


func _wood() -> Material:
	return ShaderFX.fantasma_material() if ghost else ShaderFX.madeira_material()


## Prévia: verde se pode implantar, vermelha se não (parâmetro de instância do shader da prévia).
func set_valid(ok: bool) -> void:
	ShaderFX.aplicar_valido(self, ok)


func take_damage(dmg: float) -> void:
	if ghost or hp <= 0.0:
		return
	hp -= dmg
	_animar_dano()
	_quebrar_pedacos()
	if hp <= 0.0:
		_quebrar()


## Pedaços saem da parede conforme ela perde vida: cada um cai e deixa um buraco, por onde se vê o outro lado.
func _quebrar_pedacos() -> void:
	var perdida := 1.0 - clampf(hp / HP_MAX, 0.0, 1.0)
	var alvo := int(floor(perdida * float(PEDACOS_TOTAL)))
	while _pedacos_saidos < alvo and not _blocos.is_empty():
		var i := randi() % _blocos.size()
		var b: Dictionary = _blocos[i]
		_blocos.remove_at(i)
		_pedacos_saidos += 1
		_soltar_pedaco(b)


func _soltar_pedaco(b: Dictionary) -> void:
	var mi := b["mesh"] as MeshInstance3D
	var corpo := b["body"] as StaticBody3D
	if corpo != null:
		corpo.queue_free()          # o pedaço deixa de bloquear tiro e passagem
	if not is_instance_valid(mi):
		return
	var caido := mi.duplicate() as MeshInstance3D
	get_parent().add_child(caido)
	caido.global_transform = mi.global_transform
	mi.queue_free()                 # o buraco na parede
	var fim := caido.global_position + Vector3(randf_range(-0.6, 0.6), -4.0, randf_range(-0.4, 0.4))
	var girar := caido.rotation + Vector3(randf_range(-1.5, 1.5), randf_range(-0.6, 0.6), randf_range(-1.5, 1.5))
	var t := caido.create_tween().set_parallel(true)
	t.tween_property(caido, "global_position", fim, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(caido, "rotation", girar, 1.1)
	get_tree().create_timer(1.2).timeout.connect(caido.queue_free)


## Desgaste visual acompanha a vida: a fração de dano sobe com um retorno suave (só visual).
func _animar_dano() -> void:
	var alvo := 1.0 - clampf(hp / HP_MAX, 0.0, 1.0)
	var t := create_tween()
	t.tween_method(_definir_dano_visual, _dano_visual, alvo, 0.3)


func _definir_dano_visual(v: float) -> void:
	_dano_visual = v
	ShaderFX.aplicar_dano(_visuals, v)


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
