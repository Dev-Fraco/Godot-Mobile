class_name ComboioVegetacao
extends Node3D
## Vegetação do Comboio Fantasma: árvores (tronco e copa), arbustos, pedras e troncos caídos, cada tipo num único
## MultiMeshInstance3D (uma chamada de desenho por tipo). Árvores e arbustos são só decoração, sem colisão. As árvores
## se juntam em manchas de floresta (ruído próprio). Nada nasce na cidade, nas bases, no leito do rio nem na faixa da
## passagem coberta.

const G = preload("res://scripts/comboio/terreno_gerador.gd")
const CIDADE := Vector2(330.0, 300.0)   # igual a ComboioCidade.CENTRO (o teste confere)
const PASSO := 3.5                      # célula de amostragem (m)

var posicoes_arvores := PackedVector3Array()
var contagem: Dictionary = {}

var _rng := RandomNumberGenerator.new()
var _tronco_t: Array[Transform3D] = []
var _tronco_c: Array[Color] = []
var _copa_t: Array[Transform3D] = []
var _copa_c: Array[Color] = []
var _arb_t: Array[Transform3D] = []
var _arb_c: Array[Color] = []
var _pedra_t: Array[Transform3D] = []
var _pedra_c: Array[Color] = []
var _tora_t: Array[Transform3D] = []
var _tora_c: Array[Color] = []


func construir(terreno: ComboioTerreno, semente: int = 77) -> void:
	_rng.seed = semente
	var floresta := FastNoiseLite.new()
	floresta.seed = semente
	floresta.frequency = 1.0 / 110.0
	floresta.fractal_octaves = 3
	var g: ComboioTerrenoGerador = terreno.gerador
	var n: int = int(G.TAM / PASSO)
	for ix in n:
		for iz in n:
			var x: float = (float(ix) + _rng.randf()) * PASSO
			var z: float = (float(iz) + _rng.randf()) * PASSO
			if not _area_livre(x, z, g):
				continue
			var h: float = terreno.altura_em(x, z)
			var gx: float = terreno.altura_em(x + 1.0, z) - h
			var gz: float = terreno.altura_em(x, z + 1.0) - h
			var inclinacao: float = sqrt(gx * gx + gz * gz)
			var mancha: float = smoothstep(-0.15, 0.35, floresta.get_noise_2d(x, z))
			if inclinacao < 0.5 and _rng.randf() < 0.02 + 0.33 * mancha:
				_arvore(x, h, z)
			if inclinacao < 0.6 and _rng.randf() < 0.06:
				_arbusto(x, h, z)
			if (inclinacao > 0.3 or h > 30.0) and _rng.randf() < 0.03:
				_pedra(x, h, z)
			if inclinacao < 0.5 and mancha > 0.6 and _rng.randf() < 0.01:
				_tora(x, h, z)
	_montar()


func _area_livre(x: float, z: float, g: ComboioTerrenoGerador) -> bool:
	if x < 4.0 or z < 4.0 or x > G.TAM - 4.0 or z > G.TAM - 4.0:
		return false
	var p := Vector2(x, z)
	if p.distance_to(CIDADE) < 46.0:
		return false
	if p.distance_to(G.BASE_A) < 48.0 or p.distance_to(G.BASE_B) < 48.0:
		return false
	if g.fator_rio(x, z) > 0.05:
		return false
	if absf(z - G.TUNEL_Z) < 9.0 and x > 110.0 and x < 230.0:
		return false
	# nada de árvore no acostamento da estrada (o traçado da estrada é ComboioEstrada.PONTOS)
	if ComboioEstrada.perto(p, ComboioEstrada.METADE_LARGURA + ComboioEstrada.ACOSTAMENTO + 4.0):
		return false
	return true


func _arvore(x: float, h: float, z: float) -> void:
	var s: float = _rng.randf_range(0.8, 1.35)
	var base := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s))
	_tronco_t.append(Transform3D(base, Vector3(x, h + 1.7 * s, z)))
	_tronco_c.append(Color.WHITE)
	_copa_t.append(Transform3D(base, Vector3(x, h + 4.4 * s, z)))
	var tom: float = _rng.randf_range(0.7, 1.05)
	_copa_c.append(Color(tom * 0.85, tom, tom * 0.7))
	posicoes_arvores.append(Vector3(x, h, z))


func _arbusto(x: float, h: float, z: float) -> void:
	var s: float = _rng.randf_range(0.8, 1.4)
	var base := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s))
	_arb_t.append(Transform3D(base, Vector3(x, h + 0.45 * s, z)))
	var tom: float = _rng.randf_range(0.75, 1.05)
	_arb_c.append(Color(tom * 0.9, tom, tom * 0.75))


func _pedra(x: float, h: float, z: float) -> void:
	var sx: float = _rng.randf_range(0.6, 1.4)
	var sy: float = sx * _rng.randf_range(0.5, 0.8)
	var sz: float = sx * _rng.randf_range(0.8, 1.1)
	var base := Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(sx, sy, sz))
	_pedra_t.append(Transform3D(base, Vector3(x, h + 0.2 * sx, z)))
	var tom: float = _rng.randf_range(0.8, 1.1)
	_pedra_c.append(Color(tom, tom, tom))


func _tora(x: float, h: float, z: float) -> void:
	var base := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5)
	_tora_t.append(Transform3D(base, Vector3(x, h + 0.3, z)))
	_tora_c.append(Color.WHITE)


func _montar() -> void:
	var m_tronco := CylinderMesh.new()
	m_tronco.top_radius = 0.22
	m_tronco.bottom_radius = 0.32
	m_tronco.height = 3.4
	m_tronco.radial_segments = 16
	m_tronco.rings = 2
	var m_copa := SphereMesh.new()
	m_copa.radius = 1.7
	m_copa.height = 3.0
	m_copa.radial_segments = 20
	m_copa.rings = 12
	var m_arb := SphereMesh.new()
	m_arb.radius = 0.8
	m_arb.height = 1.1
	m_arb.radial_segments = 16
	m_arb.rings = 8
	var m_pedra := SphereMesh.new()
	m_pedra.radius = 0.9
	m_pedra.height = 1.8
	m_pedra.radial_segments = 16
	m_pedra.rings = 10
	var m_tora := CylinderMesh.new()
	m_tora.top_radius = 0.3
	m_tora.bottom_radius = 0.3
	m_tora.height = 3.6
	m_tora.radial_segments = 14
	m_tora.rings = 1
	_multimesh(m_tronco, _tronco_t, _tronco_c, _material(Color(0.36, 0.25, 0.15), 0.9), "Troncos")
	_multimesh(m_copa, _copa_t, _copa_c, _material(Color(0.22, 0.42, 0.16), 0.85), "Copas")
	_multimesh(m_arb, _arb_t, _arb_c, _material(Color(0.2, 0.36, 0.14), 0.9), "Arbustos")
	_multimesh(m_pedra, _pedra_t, _pedra_c, _material(Color(0.44, 0.42, 0.39), 0.95), "Pedras")
	_multimesh(m_tora, _tora_t, _tora_c, _material(Color(0.33, 0.23, 0.14), 0.9), "Toras")


func _multimesh(malha: Mesh, transformacoes: Array[Transform3D], cores: Array[Color], mat: Material, nome: String) -> void:
	contagem[nome] = transformacoes.size()
	if transformacoes.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = malha
	mm.instance_count = transformacoes.size()
	for i in transformacoes.size():
		mm.set_instance_transform(i, transformacoes[i])
		mm.set_instance_color(i, cores[i])
	var no := MultiMeshInstance3D.new()
	no.name = nome
	no.multimesh = mm
	no.material_override = mat
	add_child(no)


static func _material(cor: Color, rugosidade: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = rugosidade
	m.vertex_color_use_as_albedo = true
	return m
