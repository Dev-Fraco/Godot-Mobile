class_name Prateleira
extends Node3D
## Estante de armazém (porta-paletes) montada por código: 4 níveis, 3 quadros com 2 vãos, travessas e diagonais.
## Origem = centro da base. Eixo X = profundidade (da parede para dentro do campo); eixo Z = largura (paralela à parede).
## Colisão de ambiente (camada 1): bloqueia a passagem e os tiros. Medidas em metros: 2,6 de largura, 0,9 de profundidade, 2,4 de altura.

const LARGURA := 2.6
const PROFUNDIDADE := 0.9
const ALTURA := 2.4
const NIVEIS := [0.25, 0.95, 1.65, 2.25]          # altura do topo de cada prateleira
const COR_MONTANTE := Color(0.36, 0.38, 0.42)
const COR_TRAVESSA := Color(0.5, 0.52, 0.56)
const COR_CHAPA := Color(0.42, 0.44, 0.48)
const COR_DIAGONAL := Color(0.45, 0.47, 0.5)

var _corpo: StaticBody3D


func _ready() -> void:
	add_to_group("estantes")
	_corpo = StaticBody3D.new()
	_corpo.name = "Corpo"
	_corpo.collision_layer = 1
	_corpo.collision_mask = 0
	add_child(_corpo)
	_monta()


func _monta() -> void:
	var hd := PROFUNDIDADE * 0.5
	var hw := LARGURA * 0.5
	var quadros := [-hw + 0.05, 0.0, hw - 0.05]      # três quadros em Z: duas baias
	# montantes: dois por quadro (frente e trás)
	for z in quadros:
		for x in [-hd + 0.05, hd - 0.05]:
			_bloco(Vector3(0.09, ALTURA, 0.09), Transform3D(Basis(), Vector3(x, ALTURA * 0.5, z)), COR_MONTANTE)
	# pés (base)
	for z in quadros:
		for x in [-hd + 0.05, hd - 0.05]:
			_bloco(Vector3(0.16, 0.03, 0.16), Transform3D(Basis(), Vector3(x, 0.015, z)), COR_MONTANTE)
	# chapas e travessas de cada nível
	for y in NIVEIS:
		_bloco(Vector3(PROFUNDIDADE - 0.02, 0.03, LARGURA - 0.02), Transform3D(Basis(), Vector3(0.0, y - 0.015, 0.0)), COR_CHAPA)
		for x in [-hd + 0.02, hd - 0.02]:
			_bloco(Vector3(0.05, 0.08, LARGURA), Transform3D(Basis(), Vector3(x, y - 0.055, 0.0)), COR_TRAVESSA)
	# diagonais em cada quadro, entre níveis consecutivos (alternando a direção)
	for z in quadros:
		for i in NIVEIS.size() - 1:
			var sentido := 1.0 if i % 2 == 0 else -1.0
			var a := Vector3(-hd * sentido + 0.05 * sentido, NIVEIS[i] + 0.05, z)
			var b := Vector3(hd * sentido - 0.05 * sentido, NIVEIS[i + 1] - 0.05, z)
			_barra(a, b, 0.035, COR_DIAGONAL)
	# diagonais também no primeiro vão do base (entre o chão e o primeiro nível)
	for z in quadros:
		_barra(Vector3(-hd + 0.05, 0.05, z), Vector3(hd - 0.05, NIVEIS[0] - 0.02, z), 0.035, COR_DIAGONAL)


## Barra inclinada de a até b (seção quadrada de espessura 'grossura').
func _barra(a: Vector3, b: Vector3, grossura: float, cor: Color) -> void:
	var meio := (a + b) * 0.5
	var comp := a.distance_to(b)
	var dir := (b - a).normalized()
	var base := Basis.looking_at(dir, Vector3.UP)
	_bloco(Vector3(grossura, grossura, comp), Transform3D(base, meio), cor)


## Um bloco: malha visível e colisão de caixa, no mesmo corpo de ambiente.
func _bloco(tamanho: Vector3, xf: Transform3D, cor: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tamanho
	mi.mesh = bm
	mi.transform = xf
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	mat.metallic = 0.35
	mat.roughness = 0.55
	mi.material_override = mat
	_corpo.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = tamanho
	cs.shape = bs
	cs.transform = xf
	_corpo.add_child(cs)


## Amostras: cada arma deitada sobre a chapa do seu nível, com o cano paralelo à parede (eixo Z) e a base na chapa.
## Ordem: a mesma de WeaponConfig.CATALOGO; NIVEL_DE_ARMA diz em qual prateleira cada uma fica.
const NIVEL_DE_ARMA := [0, 0, 0, 1, 1, 1, 2, 2, 3, 3]
var _expositor: Node3D


func expor(armas: Array, miras: Array = []) -> void:
	if _expositor != null:
		_expositor.queue_free()
	_expositor = Node3D.new()
	_expositor.name = "Amostras"
	add_child(_expositor)
	_expor_miras(miras)
	var quantos := [0, 0, 0, 0]
	for k in NIVEL_DE_ARMA:
		quantos[k] += 1
	var vez := [0, 0, 0, 0]
	for i in mini(armas.size(), NIVEL_DE_ARMA.size()):
		var cfg := armas[i] as WeaponConfig
		if cfg == null or cfg.model == null:
			continue
		var nivel: int = NIVEL_DE_ARMA[i]
		var fatia := LARGURA / float(quantos[nivel])
		var z: float = -LARGURA * 0.5 + fatia * (int(vez[nivel]) + 0.5)
		vez[nivel] += 1
		var slot := Node3D.new()
		slot.position = Vector3(0.0, NIVEIS[nivel], z)
		_expositor.add_child(slot)
		var arma := cfg.model.instantiate() as Node3D
		ShaderFX.aplicar_arma(arma, cfg.model.resource_path.get_file().get_basename())
		slot.add_child(arma)
		var caixa := WeaponConfig.caixa_no_espaco(arma, slot)
		arma.position = Vector3(-caixa.get_center().x, -caixa.position.y, -caixa.get_center().z)


## Miras (2x, 4x, 8x): fotos em pé, na frente da prateleira de baixo, uma ao lado da outra.
const MIRA_LARGURA := 0.42
func _expor_miras(miras: Array) -> void:
	if miras.is_empty():
		return
	var fatia := LARGURA / float(miras.size())
	for k in miras.size():
		var m := miras[k] as ScopeConfig
		if m == null or m.foto == null:
			continue
		var quad := MeshInstance3D.new()
		var malha := QuadMesh.new()
		malha.size = Vector2(MIRA_LARGURA, MIRA_LARGURA)
		quad.mesh = malha
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = m.foto
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		quad.material_override = mat
		quad.position = Vector3(0.22, NIVEIS[0] + MIRA_LARGURA * 0.5, -LARGURA * 0.5 + fatia * (k + 0.5))
		quad.rotation.y = PI * 0.5      # de frente para o campo (+X)
		_expositor.add_child(quad)
