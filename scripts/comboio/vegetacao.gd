class_name ComboioVegetacao
extends Node3D
## Vegetação do Comboio Fantasma. Árvores realistas (Searsia lucida, Poly Haven, CC0): cada árvore é um nó com o modelo
## (LOD automático do Godot), um tronco com colisão de cilindro (que cai quando o personagem ou o carro encosta) e folhas
## que balançam com o vento. Arbustos (modelos CC0, reais), pedras e
## troncos caídos ficam num único MultiMeshInstance3D por tipo (uma chamada de desenho por tipo), sem colisão. As árvores
## se juntam em manchas de floresta (ruído próprio). Nada nasce na cidade, nas bases, no leito do rio nem na faixa da
## passagem coberta.

const G = preload("res://scripts/comboio/terreno_gerador.gd")
const CIDADE := Vector2(330.0, 300.0)   # igual a ComboioCidade.CENTRO (o teste confere)
const PASSO := 3.5                      # célula de amostragem (m)
const CENA_ARVORE := "res://assets/vegetacao/arvores_realistas/searsia_lucida_arvores.gltf"
const SHADER_VENTO := "res://shaders/vento_folhas.gdshader"
const TEXTURA_FOLHAS := "res://assets/vegetacao/arvores_realistas/textures/searsia_lucida_diff_1k.jpg"
const MASCARA_FOLHAS := "res://assets/vegetacao/arvores_realistas/textures/searsia_lucida_alpha_1k.png"
# Três variantes do recorte do modelo (ordem e, f, g). No modelo têm de 0,7 a 1,0 m de altura; a escala leva a cerca de
# 5 m. TRIANGULOS_VARIANTE é a soma de todas as superfícies de cada uma (LOD0).
const ESCALA_VARIANTE := [5.0, 6.5, 6.3]
const TRIANGULOS_VARIANTE := [27701, 7232, 6302]
const FATOR_MADEIRA := 1.5              # o tronco e os galhos ficam 1,5x mais grossos em XZ; a altura não muda
const RAIO_TRONCO := 0.24               # m, colisão do tronco (0,16 m vezes FATOR_MADEIRA)
const ALTURA_TRONCO := 2.6              # m, colisão do tronco, a partir do chão
const FRACAO_DENSIDADE := 0.35          # as realistas são ~35% da densidade das antigas (829), ~235 no total
const ARBUSTOS := [
	"res://assets/vegetacao/arbustos_cc0/shrub_02_cc0.glb",
	"res://assets/vegetacao/arbustos_cc0/shrub_03_cc0.glb",
	"res://assets/vegetacao/arbustos_cc0/wild_rooibos_bush_cc0.glb",
]

var posicoes_arvores := PackedVector3Array()
var contagem: Dictionary = {}
## Uma raiz por árvore realista (com o modelo e o tronco) e os triângulos de cada uma, para o corte por qualidade.
var arvores: Array[Node3D] = []
var triangulos_arvore: Array[int] = []

## centros que a vegetação não ocupa (as trincheiras): raio de 9 m em torno de cada um
var evitar := PackedVector2Array()
var _rng := RandomNumberGenerator.new()
var _arv_t: Array[Transform3D] = []
var _arv_v: Array[int] = []
var _arv_s: Array[float] = []
var _arb_t: Array[Transform3D] = []
var _arb_v: Array[int] = []
var _malhas_arbusto := {}      # variante -> malha do modelo CC0 (carregada uma vez)
var _malhas_madeira := {}       # variante -> malha com a madeira mais grossa (feita uma vez)
var _pedra_t: Array[Transform3D] = []
var _pedra_c: Array[Color] = []
var _tora_t: Array[Transform3D] = []
var _tora_c: Array[Color] = []
var _modelos_reais := false


## modelos_reais: Médio e Ultra. Pedras e toras não viram esferas e cilindros; ficam só as posições (pedras() e toras()),
## e o gramado (ComboioGramado) põe rochas e tocos CC0 nelas. O sorteio é o mesmo nos dois casos.
func construir(terreno: ComboioTerreno, semente: int = 77, modelos_reais: bool = false) -> void:
	_rng.seed = semente
	_modelos_reais = modelos_reais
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
			if not area_livre(x, z, g):
				continue
			var h: float = terreno.altura_em(x, z)
			var gx: float = terreno.altura_em(x + 1.0, z) - h
			var gz: float = terreno.altura_em(x, z + 1.0) - h
			var inclinacao: float = sqrt(gx * gx + gz * gz)
			var mancha: float = smoothstep(-0.15, 0.35, floresta.get_noise_2d(x, z))
			if inclinacao < 0.5 and _rng.randf() < (0.02 + 0.33 * mancha) * FRACAO_DENSIDADE:
				_arvore(x, h, z)
			if inclinacao < 0.6 and _rng.randf() < 0.06:
				_arbusto(x, h, z)
			if (inclinacao > 0.3 or h > 30.0) and _rng.randf() < 0.03:
				_pedra(x, h, z)
			if inclinacao < 0.5 and mancha > 0.6 and _rng.randf() < 0.01:
				_tora(x, h, z)
	_montar()


## Pode nascer vegetação aqui? (borda do mapa, trincheiras, cidade, bases, rio, passagem, acostamento da estrada).
## Público: o gramado e as rochas usam as mesmas regras.
func area_livre(x: float, z: float, g: ComboioTerrenoGerador) -> bool:
	if x < 4.0 or z < 4.0 or x > G.TAM - 4.0 or z > G.TAM - 4.0:
		return false
	var p := Vector2(x, z)
	for c in evitar:
		if p.distance_to(c) < 9.0:
			return false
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
	var variante: int = _rng.randi_range(0, ESCALA_VARIANTE.size() - 1)
	var s: float = _rng.randf_range(0.85, 1.15)
	_arv_t.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(x, h, z)))
	_arv_v.append(variante)
	_arv_s.append(float(ESCALA_VARIANTE[variante]) * s)
	posicoes_arvores.append(Vector3(x, h, z))


func _arbusto(x: float, h: float, z: float) -> void:
	var s: float = _rng.randf_range(0.9, 1.3)
	var base := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s))
	_arb_t.append(Transform3D(base, Vector3(x, h, z)))
	_arb_v.append(_rng.randi_range(0, ARBUSTOS.size() - 1))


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
	_montar_arbustos()
	if not _modelos_reais:
		_multimesh(m_pedra, _pedra_t, _pedra_c, _material(Color(0.44, 0.42, 0.39), 0.95), "Pedras")
		_multimesh(m_tora, _tora_t, _tora_c, _material(Color(0.33, 0.23, 0.14), 0.9), "Toras")
	_montar_arvores()


## Posições das pedras e das toras sorteadas. O Baixo as desenha como esferas e cilindros; Médio e Ultra as usam para
## pôr rochas e tocos CC0 (ComboioGramado).
func pedras() -> Array[Transform3D]:
	return _pedra_t


func toras() -> Array[Transform3D]:
	return _tora_t


## Arbustos reais: um MultiMeshInstance3D por modelo, com a malha e o material do próprio arquivo.
func _montar_arbustos() -> void:
	for v in ARBUSTOS.size():
		var transformacoes: Array[Transform3D] = []
		var cores: Array[Color] = []
		for i in _arb_t.size():
			if _arb_v[i] == v:
				transformacoes.append(_arb_t[i])
				cores.append(Color.WHITE)
		if transformacoes.is_empty():
			continue
		_multimesh(_malha_arbusto(v), transformacoes, cores, null, "Arbustos%d" % v)
	contagem["Arbustos"] = _arb_t.size()


## Malha do arbusto v: o arquivo tem uma malha só, com o material e a textura dele. Carregada uma vez.
func _malha_arbusto(v: int) -> Mesh:
	if not _malhas_arbusto.has(v):
		var todo := (load(ARBUSTOS[v]) as PackedScene).instantiate()
		var achadas := todo.find_children("*", "MeshInstance3D", true, false)
		_malhas_arbusto[v] = (achadas[0] as MeshInstance3D).mesh
		todo.free()
	return _malhas_arbusto[v]


func _montar_arvores() -> void:
	contagem["Arvores"] = _arv_t.size()
	if _arv_t.is_empty():
		return
	var cena := load(CENA_ARVORE) as PackedScene
	var folhas := _material_folhas()
	var grupo := Node3D.new()
	grupo.name = "Arvores"
	add_child(grupo)
	for k in _arv_t.size():
		var v: int = _arv_v[k]
		var modelo := _instanciar_variante(cena, v)
		modelo.name = "Modelo"
		modelo.mesh = _malha_madeira(v, modelo.mesh)
		modelo.scale = Vector3.ONE * _arv_s[k]
		# folhas e galhos recebem o vento; o tronco mantém o material importado
		for s in modelo.mesh.get_surface_count():
			var mat: Material = modelo.get_active_material(s)
			if mat != null and (mat.resource_name.ends_with("_leaves") or mat.resource_name.ends_with("_twigs")):
				modelo.set_surface_override_material(s, folhas)
		var arvore := Node3D.new()
		arvore.name = "Arvore%d" % k
		arvore.transform = _arv_t[k]
		arvore.add_child(modelo)
		arvore.set_meta("escala", _arv_s[k])
		var corpo := StaticBody3D.new()
		corpo.name = "Tronco"
		var forma := CollisionShape3D.new()
		var cilindro := CylinderShape3D.new()
		cilindro.radius = RAIO_TRONCO
		cilindro.height = ALTURA_TRONCO
		forma.shape = cilindro
		forma.position = Vector3(0.0, ALTURA_TRONCO * 0.5, 0.0)
		corpo.add_child(forma)
		arvore.add_child(corpo)
		# área de toque: quem encosta no tronco (personagem ou carro) abre caminho, e a árvore cai
		var toque := Area3D.new()
		toque.name = "Toque"
		toque.collision_mask = 1 | 2   # 1: carro e o resto; 2: o personagem (camada 2, como em player.gd)
		var forma_toque := CollisionShape3D.new()
		var cilindro_toque := CylinderShape3D.new()
		cilindro_toque.radius = RAIO_TRONCO + 0.3
		cilindro_toque.height = ALTURA_TRONCO
		forma_toque.shape = cilindro_toque
		forma_toque.position = forma.position
		toque.add_child(forma_toque)
		toque.body_entered.connect(_ao_tocar.bind(arvore))
		arvore.add_child(toque)
		grupo.add_child(arvore)
		arvores.append(arvore)
		triangulos_arvore.append(int(TRIANGULOS_VARIANTE[v]))


## Madeira mais grossa: uma malha por variante, com o tronco e os galhos FATOR_MADEIRA vezes mais largos em XZ.
## Folhas e galhos finos (materiais _leaves e _twigs) não mudam.
func _malha_madeira(v: int, original: Mesh) -> Mesh:
	if not _malhas_madeira.has(v):
		_malhas_madeira[v] = _madeira_grossa(original, FATOR_MADEIRA)
	return _malhas_madeira[v]


static func _madeira_grossa(original: Mesh, fator: float) -> Mesh:
	var nova := ArrayMesh.new()
	for s in original.get_surface_count():
		var arrays := original.surface_get_arrays(s)
		var mat: Material = original.surface_get_material(s)
		var folha := mat != null and (mat.resource_name.ends_with("_leaves") or mat.resource_name.ends_with("_twigs"))
		if not folha:
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for i in vertices.size():
				vertices[i] = Vector3(vertices[i].x * fator, vertices[i].y, vertices[i].z * fator)
			arrays[Mesh.ARRAY_VERTEX] = vertices
		nova.add_surface_from_arrays(original.surface_get_primitive_type(s), arrays)
		nova.surface_set_material(s, mat)
	return nova


## Derruba a árvore: ela tomba para longe de quem encostou e some. Enquanto cai, o tronco não bloqueia mais.
func derrubar(arvore: Node3D, de: Vector3 = Vector3.ZERO) -> void:
	if arvore.has_meta("caida"):
		return
	arvore.set_meta("caida", true)
	for filho in (arvore.get_node("Tronco") as StaticBody3D).get_children():
		if filho is CollisionShape3D:
			(filho as CollisionShape3D).set_deferred("disabled", true)
	(arvore.get_node("Toque") as Area3D).set_deferred("monitoring", false)
	var modelo := arvore.get_node("Modelo") as Node3D
	var escala: float = arvore.get_meta("escala")
	var para_longe := arvore.global_position - de
	para_longe.y = 0.0
	# eixo horizontal, perpendicular a para_longe: girar em torno dele leva a copa para longe de quem encostou
	var eixo := Vector3.UP.cross(para_longe).normalized() if para_longe.length() > 0.01 else Vector3.RIGHT
	var tombo := arvore.create_tween()
	tombo.tween_method(func(a: float) -> void: modelo.basis = Basis(eixo, a).scaled(Vector3.ONE * escala),
		0.0, PI * 0.5, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tombo.tween_interval(1.2)
	tombo.tween_callback(func() -> void: arvore.visible = false)


## Encostou no tronco: o personagem e o carro derrubam a árvore. O drone e as peças não.
func _ao_tocar(corpo: Node3D, arvore: Node3D) -> void:
	if corpo is ComboioVeiculo or corpo is CharacterBody3D:
		derrubar(arvore, corpo.global_position)


## Instancia o recorte (as três variantes estão no mesmo arquivo) e fica só com a malha da variante v.
static func _instanciar_variante(cena: PackedScene, v: int) -> MeshInstance3D:
	var todo := cena.instantiate() as Node3D
	var escolhido := todo.get_child(v) as MeshInstance3D
	todo.remove_child(escolhido)
	escolhido.owner = null
	todo.free()
	return escolhido


func _material_folhas() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER_VENTO) as Shader
	mat.set_shader_parameter("textura_cor", load(TEXTURA_FOLHAS))
	mat.set_shader_parameter("mascara_folha", load(MASCARA_FOLHAS))
	return mat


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
