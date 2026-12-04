class_name ComboioGramado
extends Node3D
## Gramado, rochas e tocos CC0 do Comboio Fantasma (Médio e Ultra). Os tufos nascem onde o solo é de grama (peso de
## grama do splatmap >= 0,45) e as rochas nas montanhas (peso de rocha >= 0,6). As pedras e as toras que a vegetação
## sorteia viram rochas e tocos CC0 nos mesmos pontos, e os cilindros e esferas do Baixo somem daqui.
## Cada setor de 64 m tem um MultiMeshInstance3D por modelo, com origem no centro do setor: o motor corta o que está fora
## da tela, e o alcance (visibility_range_end) tira o gramado de longe. Baixo não monta nada aqui.

const PASSO := 2.0                 # m, célula de sorteio
const PESO_GRAMA := 0.45
const PESO_ROCHA := 0.6
const ENCOSTA_MAX := 0.8           # inclinação (m por m) acima da qual não nasce grama
## Modelos CC0 (Poly Haven), na ordem dos ids: 0-1 grama, 2-4 rochas, 5 toco. A escala leva o modelo a 0,3-2,5 m.
const MODELOS := [
	{"arquivo": "res://assets/terreno_cc0/modelos/grama_01_cc0.glb", "escala": 0.45, "nome": "Grama1"},
	{"arquivo": "res://assets/terreno_cc0/modelos/grama_02_cc0.glb", "escala": 1.4, "nome": "Grama2"},
	{"arquivo": "res://assets/terreno_cc0/modelos/rocha_07_cc0.glb", "escala": 3.8, "nome": "Rocha7"},
	{"arquivo": "res://assets/terreno_cc0/modelos/rocha_09_cc0.glb", "escala": 8.0, "nome": "Rocha9"},
	{"arquivo": "res://assets/terreno_cc0/modelos/rocha_stone_01_cc0.glb", "escala": 8.0, "nome": "RochaStone"},
	{"arquivo": "res://assets/terreno_cc0/modelos/toco_01_cc0.glb", "escala": 0.5, "nome": "Toco"},
]
const ID_GRAMA := [0, 1]
const ID_ROCHA := [2, 3, 4]
const ID_TOCO := 5

## Contagem do que foi montado (o teste confere): tufos, rochas das montanhas, pedras e tocos.
var contagem := {"grama": 0, "rochas": 0, "pedras": 0, "tocos": 0}

var _rng := RandomNumberGenerator.new()
var _malhas := {}                  # id do modelo -> malha (carregada uma vez)


## Monta o gramado e as rochas do nível. vegetacao dá as áreas livres e as pedras e toras sorteadas.
func construir(terreno: ComboioTerreno, nivel: int, vegetacao: ComboioVegetacao, semente: int = 91) -> void:
	var cfg := ComboioQualidade.config(nivel)
	if cfg.grama_densidade <= 0.0 and cfg.rocha_densidade <= 0.0 and not cfg.modelos_reais:
		return
	_rng.seed = semente
	var g: ComboioTerrenoGerador = terreno.gerador
	var baldes := {}               # Vector3i(setor x, setor z, id do modelo) -> Array[Transform3D] (mundo)
	var n := int(ComboioTerrenoGerador.TAM / PASSO)
	var densidade_grama: float = cfg.grama_densidade * PASSO * PASSO
	var densidade_rocha: float = cfg.rocha_densidade * PASSO * PASSO
	for ix in n:
		for iz in n:
			var x: float = (float(ix) + _rng.randf()) * PASSO
			var z: float = (float(iz) + _rng.randf()) * PASSO
			if not vegetacao.area_livre(x, z, g):
				continue
			var peso := terreno.pesos_em(x, z)
			var h: float = terreno.altura_em(x, z)
			var gx: float = terreno.altura_em(x + 1.0, z) - h
			var gz: float = terreno.altura_em(x, z + 1.0) - h
			var encosta: float = sqrt(gx * gx + gz * gz)
			var setor := ComboioTerrenoGerador.setor_de(x, z)
			if peso.r >= PESO_GRAMA and encosta < ENCOSTA_MAX and _rng.randf() < densidade_grama * peso.r:
				var id: int = ID_GRAMA[_rng.randi_range(0, ID_GRAMA.size() - 1)]
				_guardar(baldes, setor, id, _transformacao(Vector3(x, h - 0.02, z), MODELOS[id].escala))
				contagem.grama += 1
			if peso.g >= PESO_ROCHA and _rng.randf() < densidade_rocha * peso.g:
				var rid: int = ID_ROCHA[_rng.randi_range(0, ID_ROCHA.size() - 1)]
				var escala: float = MODELOS[rid].escala * _rng.randf_range(1.2, 2.5)
				_guardar(baldes, setor, rid, _transformacao(Vector3(x, h - 0.25 * escala, z), escala))
				contagem.rochas += 1
	if cfg.modelos_reais:
		# pedras da vegetação viram rochas CC0; toras viram tocos CC0 (em pé, não cilindros deitados)
		for t in vegetacao.pedras():
			var p: Vector3 = t.origin
			var h: float = terreno.altura_em(p.x, p.z)
			var rid: int = ID_ROCHA[_rng.randi_range(0, ID_ROCHA.size() - 1)]
			var escala: float = MODELOS[rid].escala * _rng.randf_range(0.8, 1.4)
			_guardar(baldes, ComboioTerrenoGerador.setor_de(p.x, p.z), rid,
				_transformacao(Vector3(p.x, h - 0.2 * escala, p.z), escala))
			contagem.pedras += 1
		for t in vegetacao.toras():
			var p: Vector3 = t.origin
			var h: float = terreno.altura_em(p.x, p.z)
			var escala: float = MODELOS[ID_TOCO].escala * _rng.randf_range(0.9, 1.2)
			_guardar(baldes, ComboioTerrenoGerador.setor_de(p.x, p.z), ID_TOCO, _transformacao(Vector3(p.x, h, p.z), escala))
			contagem.tocos += 1
	for chave in baldes:
		_montar_setor(chave, baldes[chave], cfg)


## Uma transformação sorteada: giro em torno de Y e escala uniforme, com ruído de tamanho.
func _transformacao(origem: Vector3, escala: float) -> Transform3D:
	var s: float = escala * _rng.randf_range(0.8, 1.25)
	return Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), origem)


func _guardar(baldes: Dictionary, setor: Vector2i, id: int, t: Transform3D) -> void:
	var chave := Vector3i(setor.x, setor.y, id)
	if not baldes.has(chave):
		baldes[chave] = []
	(baldes[chave] as Array).append(t)


## Um MultiMeshInstance3D por setor e modelo. As transformações ficam em relação ao centro do setor.
func _montar_setor(chave: Vector3i, transformacoes: Array, cfg: Dictionary) -> void:
	var id: int = chave.z
	var centro := Vector3((chave.x + 0.5) * ComboioTerrenoGerador.TAM_SETOR, 0.0, (chave.y + 0.5) * ComboioTerrenoGerador.TAM_SETOR)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _malha(id)
	mm.instance_count = transformacoes.size()
	for i in transformacoes.size():
		var t: Transform3D = transformacoes[i]
		t.origin -= centro
		mm.set_instance_transform(i, t)
	var no := MultiMeshInstance3D.new()
	no.name = "%s_%d_%d" % [MODELOS[id].nome, chave.x, chave.y]
	no.multimesh = mm
	no.position = centro
	if id in ID_GRAMA:
		no.visibility_range_end = cfg.grama_alcance
		no.visibility_range_end_margin = 4.0
	else:
		no.visibility_range_end = cfg.rocha_alcance
		no.visibility_range_end_margin = 10.0
	add_child(no)


## Malha do modelo: o GLB tem uma malha só (com o material e a textura dele). Carregada uma vez.
func _malha(id: int) -> Mesh:
	if not _malhas.has(id):
		var todo := (load(MODELOS[id].arquivo) as PackedScene).instantiate()
		var achadas := todo.find_children("*", "MeshInstance3D", true, false)
		_malhas[id] = (achadas[0] as MeshInstance3D).mesh
		todo.free()
	return _malhas[id]
