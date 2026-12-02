extends "res://scripts/main.gd"
## Mapa estilo Dust 2 com layout próprio (inspirado no mapa, sem geometria ou texturas do original).
## A geometria vem de assets/mapas/dust2/dust2.glb (tools/dust2/construir_glb.py, a partir de grade.txt e zonas.txt).
## Os materiais são shaders procedurais, sem texturas baixadas: o chão mistura grama, terra, concreto e piso rachado
## em degradê (shaders/mapa/chao.gdshader, com o mapa de pesos zonas_chao.png); as paredes e o túnel usam
## shaders/mapa/superficie.gdshader.

const MAPA := preload("res://assets/mapas/dust2/dust2.glb")
const SUPERFICIE := preload("res://shaders/mapa/superficie.gdshader")
const CHAO := preload("res://shaders/mapa/chao.gdshader")
const PESOS_CHAO := preload("res://assets/mapas/dust2/zonas_chao.png")
## Spawn dos Terroristas (sudoeste) e dos Contra-Terroristas (nordeste), em metros.
const SPAWN_T := Vector3(-39.0, 0.0, 37.0)
const SPAWN_CT := Vector3(29.0, 0.0, -44.0)
## Área coberta pelo mapa de pesos do chão, em metros (origem no canto noroeste).
const CHAO_ORIGEM := Vector2(-60.0, -50.0)
const CHAO_TAMANHO := Vector2(120.0, 100.0)
## Texturas do chão, uma por camada do mapa de pesos (R, G, B, A): cores, escala (m por ciclo) e relevo.
const CAMADAS_CHAO := [
	{"cor_a": Color(0.11, 0.19, 0.07), "cor_b": Color(0.2, 0.28, 0.1), "escala": 1.4, "relevo": 0.8},          # grama
	{"cor_a": Color(0.27, 0.21, 0.14), "cor_b": Color(0.4, 0.31, 0.21), "escala": 1.5, "relevo": 1.0},         # terra
	{"cor_a": Color(0.4, 0.4, 0.39), "cor_b": Color(0.52, 0.52, 0.5), "escala": 2.0, "relevo": 0.6},           # concreto
	{"cor_a": Color(0.5, 0.48, 0.44), "cor_b": Color(0.6, 0.58, 0.53), "escala": 2.5, "relevo": 1.1},          # piso rachado
]
## Material de cada parte que não é chão (nome do objeto no .glb): modo do shader, cores e escala.
const MATERIAIS := {
	"piso_subterraneo": {"modo": 2, "cor_a": Color(0.24, 0.24, 0.23), "cor_b": Color(0.33, 0.32, 0.3), "escala": 2.0, "relevo": 0.8},
	"parede_azulejo": {"modo": 4, "cor_a": Color(0.8, 0.84, 0.86), "cor_b": Color(0.55, 0.57, 0.55), "escala": 0.6, "relevo": 0.6},
	"parede_concreto": {"modo": 2, "cor_a": Color(0.46, 0.45, 0.43), "cor_b": Color(0.58, 0.57, 0.54), "escala": 2.0, "relevo": 0.9},
	"parede_enfeitada": {"modo": 2, "cor_a": Color(0.63, 0.57, 0.47), "cor_b": Color(0.73, 0.67, 0.57), "escala": 2.0, "relevo": 1.0},
	"enfeites": {"modo": 2, "cor_a": Color(0.5, 0.45, 0.4), "cor_b": Color(0.6, 0.55, 0.5), "escala": 1.2, "relevo": 1.2},
	"solo_subterraneo": {"modo": 6, "cor_a": Color(0.27, 0.2, 0.13), "cor_b": Color(0.4, 0.3, 0.2), "escala": 1.5, "relevo": 1.0},
	"teto_subterraneo": {"modo": 6, "cor_a": Color(0.27, 0.2, 0.13), "cor_b": Color(0.4, 0.3, 0.2), "escala": 1.5, "relevo": 1.0},
	"caixas": {"modo": 5, "cor_a": Color(0.45, 0.3, 0.16), "cor_b": Color(0.6, 0.44, 0.26), "escala": 1.0, "relevo": 0.7},
	"pilares": {"modo": 2, "cor_a": Color(0.5, 0.48, 0.45), "cor_b": Color(0.6, 0.58, 0.55), "escala": 2.0, "relevo": 0.7},
}


func _posicao_inicial() -> Vector3:
	return SPAWN_T


func _build_field() -> void:
	var mapa := MAPA.instantiate() as Node3D
	mapa.name = "Mapa"
	add_child(mapa)
	for mi in _malhas(mapa):
		mi.material_override = _material_chao() if mi.name == "chao" else _material(mi.name)
		mi.create_trimesh_collision()     # colisão estática com o formato exato de cada parte
	# arsenal perto do spawn T (a estante é o único jeito de escolher armas no mapa)
	var estante := Prateleira.new()
	estante.name = "Prateleira"
	add_child(estante)
	estante.expor(WeaponConfig.catalogo(), ScopeConfig.catalogo())
	estante.position = Vector3(-46.0, 0.0, 44.0)
	_place_pickup("helmet", 2, Vector3(-36.0, 0.0, 42.0))
	_place_pickup("vest", 2, Vector3(-34.0, 0.0, 40.0))


func _malhas(no: Node) -> Array:
	var lista: Array = []
	if no is MeshInstance3D:
		lista.append(no)
	for filho in no.get_children():
		lista.append_array(_malhas(filho))
	return lista


## Chão: grama, terra, concreto e piso rachado, com degradê entre eles pelo mapa de pesos.
func _material_chao() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CHAO
	mat.set_shader_parameter("pesos", PESOS_CHAO)
	mat.set_shader_parameter("origem", CHAO_ORIGEM)
	mat.set_shader_parameter("tamanho", CHAO_TAMANHO)
	for k in CAMADAS_CHAO.size():
		var c: Dictionary = CAMADAS_CHAO[k]
		mat.set_shader_parameter("cor_a%d" % k, c["cor_a"])
		mat.set_shader_parameter("cor_b%d" % k, c["cor_b"])
		mat.set_shader_parameter("escala%d" % k, float(c["escala"]))
		mat.set_shader_parameter("relevo%d" % k, float(c["relevo"]))
	return mat


## Material das demais partes: o shader de superfície com o modo e as cores da tabela (partes sem entrada: concreto).
func _material(parte: String) -> ShaderMaterial:
	var p: Dictionary = MATERIAIS.get(parte, MATERIAIS["parede_concreto"])
	var mat := ShaderMaterial.new()
	mat.shader = SUPERFICIE
	mat.set_shader_parameter("modo", int(p["modo"]))
	mat.set_shader_parameter("cor_a", p["cor_a"])
	mat.set_shader_parameter("cor_b", p["cor_b"])
	mat.set_shader_parameter("escala", float(p["escala"]))
	mat.set_shader_parameter("relevo", float(p["relevo"]))
	return mat
