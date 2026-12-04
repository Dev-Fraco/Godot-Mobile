class_name ComboioReplay
extends Node3D
## Replay da explosão de um drone: mostra os últimos JANELA_S segundos de voo antes da detonação (o drone, o jogador e os
## bots, como estavam em cada quadro gravado), em câmera lenta, com a câmera girando em volta do ponto da explosão. No fim
## do voo, a explosão. Enquanto roda, a árvore do jogo fica pausada e os corpos reais ficam escondidos: é só visual, não
## mexe na partida. Ao terminar, emite concluiu (quem chamou volta a câmera e mostra os corpos de novo).

signal concluiu

const JANELA_S := 2.0          # s de voo mostrados antes da explosão
const RITMO := 0.5             # velocidade do replay (0,5 = metade da velocidade real)
const DEPOIS_S := 1.2          # s de explosão depois do impacto, em tempo real
const RAIO_CAMERA := 7.0       # m da câmera até o ponto da explosão
const ALTURA_CAMERA := 3.0     # m
const ARCO := 2.2              # rad que a câmera gira durante o replay

var _quadros: Array = []       # dicionários gravados: t (s), drone, jogador, bots [{pos, vivo}]
var _rodando := false
var _limpar_ao_fim := false    # limpar() chamado durante o replay: o voo só é apagado quando ele acaba
var _t := 0.0                  # tempo decorrido do replay, em s reais
var _voo := 0.0                # s reais da parte do voo (o que foi gravado, em câmera lenta)
var _t_inicio := 0.0           # tempo gravado do primeiro quadro mostrado
var _centro := Vector3.ZERO
var _raio := 3.0
var _vivos_no_impacto: Array = []
var _impacto_feito := false
var _cena: Array = []          # nós criados para o replay agora (apagados ao terminar)
var _marcadores_bots: Array = []
var _drone_mk: MeshInstance3D
var _jogador_mk: MeshInstance3D
var _rastro: MeshInstance3D
var _camera: Camera3D
var _camada: CanvasLayer


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Guarda um quadro da partida. Só os últimos JANELA_S segundos ficam.
func gravar(quadro: Dictionary) -> void:
	_quadros.append(quadro)
	var limite: float = float(quadro["t"]) - JANELA_S
	while _quadros.size() > 1 and float((_quadros[0] as Dictionary)["t"]) < limite:
		_quadros.pop_front()


## Apaga o voo gravado (ao lançar um drone novo). Se um replay está rodando, ele ainda usa o voo: o apagamento espera o fim.
func limpar() -> void:
	if _rodando:
		_limpar_ao_fim = true
		return
	_quadros.clear()


func quadros() -> int:
	return _quadros.size()


func rodando() -> bool:
	return _rodando


## Quantos nós o replay tem agora (marcadores, câmera, legenda). Zero fora do replay.
func marcadores() -> int:
	return _cena.size()


## Começa o replay da detonação em centro. vivos_agora: quem está vivo depois da explosão, um por bot. Pausa a árvore até
## acabar. Devolve false se não há voo gravado suficiente (menos de dois quadros) ou se já está rodando.
func tocar(centro: Vector3, raio: float, vivos_agora: Array) -> bool:
	if _rodando or _quadros.size() < 2:
		return false
	var t0 := float((_quadros[0] as Dictionary)["t"])
	var t1 := float((_quadros[_quadros.size() - 1] as Dictionary)["t"])
	_centro = centro
	_raio = raio
	_vivos_no_impacto = vivos_agora
	_t_inicio = t0
	_voo = maxf(t1 - t0, 0.001) / RITMO
	_t = 0.0
	_impacto_feito = false
	_montar_cena()
	_rodando = true
	get_tree().paused = true
	return true


func _process(delta: float) -> void:
	if not _rodando:
		return
	_t += delta
	var ts := _t_inicio + minf(_t, _voo) * RITMO
	_posicionar(ts)
	if _t >= _voo and not _impacto_feito:
		_impacto_feito = true
		_impacto()
	var total := _voo + DEPOIS_S
	var ang := -PI * 0.5 + ARCO * clampf(_t / total, 0.0, 1.0)
	_camera.global_position = _centro + Vector3(cos(ang) * RAIO_CAMERA, ALTURA_CAMERA, sin(ang) * RAIO_CAMERA)
	_camera.look_at(_centro + Vector3.UP * 0.8, Vector3.UP)
	if _t >= total:
		_terminar()


## Põe os marcadores e o rastro do drone no instante ts (tempo gravado), interpolando entre os dois quadros vizinhos.
func _posicionar(ts: float) -> void:
	var a: Dictionary = _quadros[0]
	var b: Dictionary = _quadros[_quadros.size() - 1]
	var k := 0.0
	for i in range(_quadros.size() - 1):
		var q0: Dictionary = _quadros[i]
		var q1: Dictionary = _quadros[i + 1]
		if ts <= float(q1["t"]):
			a = q0
			b = q1
			var dt := float(q1["t"]) - float(q0["t"])
			k = 0.0 if dt <= 0.0 else clampf((ts - float(q0["t"])) / dt, 0.0, 1.0)
			break
	var pos_drone: Vector3 = (a["drone"] as Vector3).lerp(b["drone"] as Vector3, k)
	if not _impacto_feito:
		_drone_mk.global_position = pos_drone
	_jogador_mk.global_position = (a["jogador"] as Vector3).lerp(b["jogador"] as Vector3, k)
	var ba: Array = a["bots"]
	var bb: Array = b["bots"]
	for i in mini(_marcadores_bots.size(), ba.size()):
		var da: Dictionary = ba[i]
		var db: Dictionary = bb[i]
		var mk := _marcadores_bots[i] as MeshInstance3D
		mk.global_position = (da["pos"] as Vector3).lerp(db["pos"] as Vector3, k)
		if _impacto_feito:
			mk.visible = bool(_vivos_no_impacto[i])
		else:
			mk.visible = bool(da["vivo"])
	var pontos := PackedVector3Array()
	for q in _quadros:
		var qd: Dictionary = q
		if float(qd["t"]) > ts:
			break
		pontos.append(qd["drone"])
	pontos.append(pos_drone)
	var im := _rastro.mesh as ImmediateMesh
	im.clear_surfaces()
	if pontos.size() >= 2:
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for p in pontos:
			im.surface_add_vertex(p)
		im.surface_end()


## O drone chega ao ponto: some, os bots que morreram somem, e a explosão acontece.
func _impacto() -> void:
	_drone_mk.visible = false
	for i in mini(_marcadores_bots.size(), _vivos_no_impacto.size()):
		(_marcadores_bots[i] as MeshInstance3D).visible = bool(_vivos_no_impacto[i])
	ComboioFxExplosao.criar(self, _centro, _raio)


func _terminar() -> void:
	_rodando = false
	get_tree().paused = false
	if _limpar_ao_fim:
		_quadros.clear()
		_limpar_ao_fim = false
	concluiu.emit()
	_limpar_cena()


func _montar_cena() -> void:
	_limpar_cena()
	var primeiro: Dictionary = _quadros[0]
	var n_bots := (primeiro["bots"] as Array).size()
	for i in n_bots:
		_marcadores_bots.append(_marcador(Color(0.9, 0.22, 0.15), _capsula()))
	_jogador_mk = _marcador(Color(0.3, 0.95, 0.4), _capsula())
	_drone_mk = _marcador(Color(0.35, 0.9, 1.0), _esfera())
	_rastro = MeshInstance3D.new()
	_rastro.mesh = ImmediateMesh.new()
	var mat_rastro := StandardMaterial3D.new()
	mat_rastro.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_rastro.albedo_color = Color(1.0, 0.75, 0.3)
	_rastro.material_override = mat_rastro
	_novo(_rastro)
	_camera = Camera3D.new()
	_camera.fov = 60.0
	_novo(_camera)
	_camera.make_current()
	_camada = CanvasLayer.new()
	_camada.layer = 20
	_novo(_camada)
	var rotulo := Label.new()
	rotulo.text = "REPLAY · câmera lenta"
	rotulo.position = Vector2(16.0, 16.0)
	rotulo.add_theme_font_size_override("font_size", 22)
	rotulo.add_theme_color_override("font_color", Color(1.0, 0.95, 0.7))
	_camada.add_child(rotulo)


func _limpar_cena() -> void:
	for n in _cena:
		(n as Node).queue_free()
	_cena.clear()
	_marcadores_bots.clear()


func _novo(n: Node) -> void:
	add_child(n)
	_cena.append(n)


func _marcador(cor: Color, malha: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = cor
	mi.material_override = mat
	_novo(mi)
	return mi


static func _capsula() -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = 0.35
	c.height = 1.7
	return c


static func _esfera() -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = 0.3
	s.height = 0.6
	return s
