class_name ComboioCidade
extends Node3D
## Cidade abandonada do Comboio Fantasma: prédios de um andar com interior, porta, escada externa que leva ao telhado,
## parede quebrada em alguns prédios e caixas dentro. Tudo é geometria própria (caixas com colisão), sem asset de
## terceiros. Os prédios ficam na plataforma plana do ComboioTerrenoGerador (ALTURA_CIDADE).

const CENTRO := Vector2(330.0, 300.0)   # igual a ComboioTerrenoGerador.CIDADE_CENTRO (o teste confere)
const ALTURA := 22.0                    # piso dos prédios, igual a ComboioTerrenoGerador.ALTURA_CIDADE (o teste confere)
const PASSO := 16.0                     # distância entre lotes (m); as ruas ficam entre eles
const RAIO_LOTES := 34.0                # só lotes dentro da plataforma plana
const ALTURA_TETO := 3.4                # altura do telhado (m): 17 degraus de 0,2 m
const ESP_TETO := 0.3
const ESP_PAREDE := 0.3
const DEGRAUS := 17
const DEGRAU_ALTURA := 0.2
const DEGRAU_PROF := 0.3
const PORTA_LARG := 1.8
const PORTA_ALT := 2.4
const ALTURA_PARAPEITO := 0.8

## Cada prédio: raiz (Node3D), w, d, hw, hd, ruina e z_topo (centro do último degrau, em coordenadas locais).
var predios: Array = []

var _rng := RandomNumberGenerator.new()
var _m_parede: StandardMaterial3D
var _m_teto: StandardMaterial3D
var _m_madeira: StandardMaterial3D
var _m_janela: StandardMaterial3D
var _m_metal: StandardMaterial3D


func construir(semente: int = 2024) -> void:
	_rng.seed = semente
	_criar_materiais()
	for i in range(-2, 3):
		for j in range(-2, 3):
			var c: Vector2 = CENTRO + Vector2(float(i), float(j)) * PASSO
			if c.distance_to(CENTRO) > RAIO_LOTES:
				continue
			if _rng.randf() < 0.2:
				continue  # lote vazio: terreno baldio
			_predio(c, _rng.randf_range(9.0, 11.5), _rng.randf_range(8.5, 10.0))


func _predio(centro: Vector2, w: float, d: float) -> void:
	var raiz := Node3D.new()
	raiz.position = Vector3(centro.x, ALTURA, centro.y)
	add_child(raiz)
	var corpo := StaticBody3D.new()
	raiz.add_child(corpo)
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	var ruina: bool = _rng.randf() < 0.35
	var h_par: float = ALTURA_TETO - ESP_TETO     # altura das paredes, até a laje
	var c_par: float = h_par * 0.5
	var y_teto: float = ALTURA_TETO - ESP_TETO * 0.5
	var y_par: float = ALTURA_TETO + ALTURA_PARAPEITO * 0.5
	var m: Material = _m_parede

	# piso interno, 0,2 m acima do chão de fora
	_caixa(corpo, Vector3(0.0, 0.1, 0.0), Vector3(w - 2.0 * ESP_PAREDE, 0.2, d - 2.0 * ESP_PAREDE), _m_madeira)
	# paredes laterais inteiras
	_caixa(corpo, Vector3(-hw, c_par, 0.0), Vector3(ESP_PAREDE, h_par, d), m)
	_caixa(corpo, Vector3(hw, c_par, 0.0), Vector3(ESP_PAREDE, h_par, d), m)
	# parede do fundo; em ruínas a metade direita perde tudo menos a faixa de cima
	if ruina:
		_caixa(corpo, Vector3(-hw * 0.5, c_par, hd), Vector3(hw, h_par, ESP_PAREDE), m)
		_caixa(corpo, Vector3(hw * 0.5, (2.6 + h_par) * 0.5, hd), Vector3(hw, h_par - 2.6, ESP_PAREDE), m)
	else:
		_caixa(corpo, Vector3(0.0, c_par, hd), Vector3(w, h_par, ESP_PAREDE), m)
	# parede da frente com a porta e a verga em cima dela
	var meia_porta: float = PORTA_LARG * 0.5
	var lado: float = hw - meia_porta
	_caixa(corpo, Vector3(-(meia_porta + lado * 0.5), c_par, -hd), Vector3(lado, h_par, ESP_PAREDE), m)
	_caixa(corpo, Vector3(meia_porta + lado * 0.5, c_par, -hd), Vector3(lado, h_par, ESP_PAREDE), m)
	_caixa(corpo, Vector3(0.0, (PORTA_ALT + h_par) * 0.5, -hd), Vector3(PORTA_LARG, h_par - PORTA_ALT, ESP_PAREDE), m)
	# laje do teto (em ruínas falta o canto da frente à direita)
	if ruina:
		_caixa(corpo, Vector3(-hw * 0.5, y_teto, 0.0), Vector3(hw, ESP_TETO, d), _m_teto)
		_caixa(corpo, Vector3(hw * 0.5, y_teto, hd * 0.5), Vector3(hw, ESP_TETO, hd), _m_teto)
	else:
		_caixa(corpo, Vector3(0.0, y_teto, 0.0), Vector3(w, ESP_TETO, d), _m_teto)
	# escada externa, encostada na parede da direita, que sobe até o telhado
	var z_ini: float = -hd
	for i in DEGRAUS:
		var topo: float = float(i + 1) * DEGRAU_ALTURA
		var zc: float = z_ini + (float(i) + 0.5) * DEGRAU_PROF
		_caixa(corpo, Vector3(hw + 0.6, topo * 0.5, zc), Vector3(1.2, topo, DEGRAU_PROF), m)
	var z_topo: float = z_ini + (float(DEGRAUS) - 0.5) * DEGRAU_PROF
	# patamar no topo, na mesma altura do telhado
	_caixa(corpo, Vector3(hw + 0.75, ALTURA_TETO * 0.5, z_topo + 0.675), Vector3(1.5, ALTURA_TETO, 1.65), m)
	# parapeito do telhado, com a passagem junto ao topo da escada
	var gap_a: float = z_topo - 0.9
	var gap_b: float = z_topo + 0.9
	if ruina:
		_caixa(corpo, Vector3(-hw * 0.5, y_par, -hd), Vector3(hw, ALTURA_PARAPEITO, 0.15), _m_metal)
	else:
		_caixa(corpo, Vector3(0.0, y_par, -hd), Vector3(w, ALTURA_PARAPEITO, 0.15), _m_metal)
		_parapeito_lateral(corpo, hw, -hd, gap_a, y_par)
	_caixa(corpo, Vector3(0.0, y_par, hd), Vector3(w, ALTURA_PARAPEITO, 0.15), _m_metal)
	_caixa(corpo, Vector3(-hw, y_par, 0.0), Vector3(0.15, ALTURA_PARAPEITO, d), _m_metal)
	_parapeito_lateral(corpo, hw, gap_b, hd, y_par)
	# janelas (só visual, sem colisão)
	_visual(corpo, Vector3(-hw - 0.17, 1.8, -1.0), Vector3(0.04, 1.0, 1.2), _m_janela)
	_visual(corpo, Vector3(-hw - 0.17, 1.8, 1.5), Vector3(0.04, 1.0, 1.2), _m_janela)
	_visual(corpo, Vector3(hw + 0.17, 1.8, hd - 1.2), Vector3(0.04, 1.0, 1.2), _m_janela)
	_visual(corpo, Vector3(-hw * 0.5, 1.8, hd + 0.17), Vector3(1.2, 1.0, 0.04), _m_janela)
	# caixas dentro do prédio, longe da porta
	for k in 2:
		var px: float = _rng.randf_range(-hw + 1.2, hw - 1.2)
		var pz: float = _rng.randf_range(-hd + 2.5, hd - 1.0)
		_caixa(corpo, Vector3(px, 0.65, pz), Vector3(0.9, 0.9, 0.9), _m_madeira)
	predios.append({"raiz": raiz, "w": w, "d": d, "hw": hw, "hd": hd, "ruina": ruina, "z_topo": z_topo})


func _parapeito_lateral(corpo: StaticBody3D, x: float, z0: float, z1: float, y: float) -> void:
	if z1 - z0 < 0.05:
		return
	_caixa(corpo, Vector3(x, y, (z0 + z1) * 0.5), Vector3(0.15, ALTURA_PARAPEITO, z1 - z0), _m_metal)


## Caixa com visual e colisão, filha do corpo estático do prédio.
func _caixa(corpo: StaticBody3D, pos: Vector3, tam: Vector3, mat: Material) -> void:
	_visual(corpo, pos, tam, mat)
	var col := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tam
	col.shape = forma
	col.position = pos
	corpo.add_child(col)


func _visual(pai: Node3D, pos: Vector3, tam: Vector3, mat: Material) -> void:
	var no := MeshInstance3D.new()
	var malha := BoxMesh.new()
	malha.size = tam
	no.mesh = malha
	no.material_override = mat
	no.position = pos
	pai.add_child(no)


func _criar_materiais() -> void:
	_m_parede = _material(Color(0.52, 0.5, 0.46), 0.92, 0.0)
	_m_teto = _material(Color(0.3, 0.28, 0.26), 0.95, 0.0)
	_m_madeira = _material(Color(0.36, 0.25, 0.15), 0.8, 0.0)
	_m_janela = _material(Color(0.05, 0.08, 0.1), 0.25, 0.2)
	_m_metal = _material(Color(0.36, 0.37, 0.39), 0.5, 0.3)


static func _material(cor: Color, rugosidade: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = rugosidade
	m.metallic = metal
	return m
