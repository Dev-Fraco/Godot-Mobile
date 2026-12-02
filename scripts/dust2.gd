extends "res://scripts/main.gd"
## Mapa estilo Dust 2 com layout próprio (inspirado no mapa, sem geometria ou texturas do original).
## A geometria vem de assets/mapas/dust2/dust2.glb (tools/dust2/construir_glb.py, a partir de grade.txt e zonas.txt).
## Os materiais são shaders procedurais, sem texturas baixadas: o chão mistura grama, terra, concreto e piso rachado
## em degradê (shaders/mapa/chao.gdshader, com o mapa de pesos zonas_chao.png); as paredes e o túnel usam
## shaders/mapa/superficie.gdshader (inclusive o tijolo). A grama é um MultiMesh de lâminas (grama.gdshader) que se
## dobra com a pisada. As pegadas ficam num mapa de textura (rastro) que o chão e a grama leem.

const MAPA := preload("res://assets/mapas/dust2/dust2.glb")
const SUPERFICIE := preload("res://shaders/mapa/superficie.gdshader")
const CHAO := preload("res://shaders/mapa/chao.gdshader")
const GRAMA := preload("res://shaders/mapa/grama.gdshader")
const PESOS_CHAO := preload("res://assets/mapas/dust2/zonas_chao.png")
## Spawn dos Terroristas (sudoeste) e dos Contra-Terroristas (nordeste), em metros.
const SPAWN_T := Vector3(-39.0, 0.0, 37.0)
const SPAWN_CT := Vector3(29.0, 0.0, -44.0)
## Área coberta pelo mapa de pesos do chão e pelo de pegadas, em metros (origem no canto noroeste).
const CHAO_ORIGEM := Vector2(-60.0, -50.0)
const CHAO_TAMANHO := Vector2(120.0, 100.0)
## Pegadas: mapa de 20 pixels por metro (1 pixel = 5 cm). Cada passo marca um pé, alternando os lados.
const PX_PEGADA := 20.0
const PASSO_S := 0.36          # intervalo entre um pé e o outro
const PE_LATERAL := 0.11       # distância de cada pé ao centro do corpo
const PASSO_MIN := 1.2         # velocidade (m/s) abaixo da qual não há pegada
const LAMINAS := 15000         # número de lâminas de grama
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
	"parede_tijolo": {"modo": 7, "cor_a": Color(0.5, 0.22, 0.16), "cor_b": Color(0.62, 0.3, 0.2), "escala": 1.0, "relevo": 0.4},
	"parede_baixa": {"modo": 2, "cor_a": Color(0.5, 0.48, 0.45), "cor_b": Color(0.6, 0.58, 0.55), "escala": 2.0, "relevo": 0.9},
	"parede_curva": {"modo": 2, "cor_a": Color(0.55, 0.52, 0.47), "cor_b": Color(0.66, 0.62, 0.56), "escala": 2.0, "relevo": 0.9},
	"portal": {"modo": 2, "cor_a": Color(0.42, 0.4, 0.38), "cor_b": Color(0.52, 0.5, 0.47), "escala": 2.0, "relevo": 0.9},
	"enfeites": {"modo": 2, "cor_a": Color(0.5, 0.45, 0.4), "cor_b": Color(0.6, 0.55, 0.5), "escala": 1.2, "relevo": 1.2},
	"solo_subterraneo": {"modo": 6, "cor_a": Color(0.27, 0.2, 0.13), "cor_b": Color(0.4, 0.3, 0.2), "escala": 1.5, "relevo": 1.0},
	"teto_subterraneo": {"modo": 6, "cor_a": Color(0.27, 0.2, 0.13), "cor_b": Color(0.4, 0.3, 0.2), "escala": 1.5, "relevo": 1.0},
	"pilares": {"modo": 2, "cor_a": Color(0.5, 0.48, 0.45), "cor_b": Color(0.6, 0.58, 0.55), "escala": 2.0, "relevo": 0.7},
}

var _jogador: Player = null
var _rastro_img: Image
var _rastro_tex: ImageTexture
var _grama_mat: ShaderMaterial
var _passo_t := 0.0
var _pe_esquerdo := true


func _posicao_inicial() -> Vector3:
	return SPAWN_T


func _build_field() -> void:
	var mapa := MAPA.instantiate() as Node3D
	mapa.name = "Mapa"
	add_child(mapa)
	_rastro_img = Image.create(int(CHAO_TAMANHO.x * PX_PEGADA), int(CHAO_TAMANHO.y * PX_PEGADA), false, Image.FORMAT_R8)
	_rastro_tex = ImageTexture.create_from_image(_rastro_img)
	for mi in _malhas(mapa):
		mi.material_override = _material_chao() if mi.name == "chao" else _material(mi.name)
		mi.create_trimesh_collision()     # colisão estática com o formato exato de cada parte
	_monta_grama()
	# arsenal perto do spawn T (a estante é o único jeito de escolher armas no mapa)
	var estante := Prateleira.new()
	estante.name = "Prateleira"
	add_child(estante)
	estante.expor(WeaponConfig.catalogo(), ScopeConfig.catalogo())
	estante.position = Vector3(-46.0, 0.0, 44.0)
	# equipamentos fora da passagem da rampa (a entrada do túnel fica em z entre 42 e 44)
	_place_pickup("helmet", 2, Vector3(-42.0, 0.0, 34.0))
	_place_pickup("vest", 2, Vector3(-40.0, 0.0, 34.0))


func _physics_process(delta: float) -> void:
	var jog := _acha_jogador()
	if jog == null:
		return
	# rede de segurança: quem cai para fora do mapa volta ao spawn T
	if jog.global_position.y < -12.0:
		jog.global_position = SPAWN_T + Vector3(0.0, 0.5, 0.0)
		jog.velocity = Vector3.ZERO
		return
	_pegadas(jog, delta)
	if _grama_mat != null:
		_grama_mat.set_shader_parameter("jogador", jog.global_position)


func _acha_jogador() -> Player:
	if _jogador == null or not is_instance_valid(_jogador):
		for c in get_children():
			if c is Player:
				_jogador = c as Player
	return _jogador


func _malhas(no: Node) -> Array:
	var lista: Array = []
	if no is MeshInstance3D:
		lista.append(no)
	for filho in no.get_children():
		lista.append_array(_malhas(filho))
	return lista


## Chão: grama, terra, concreto e piso rachado, com degradê entre eles pelo mapa de pesos; e as pegadas por cima.
func _material_chao() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CHAO
	mat.set_shader_parameter("pesos", PESOS_CHAO)
	mat.set_shader_parameter("rastro", _rastro_tex)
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


## Grama em lâminas espetadas: nascem só onde o mapa de pesos diz grama (peso R acima de 0,6).
func _monta_grama() -> void:
	var pesos := PESOS_CHAO.get_image()
	if pesos.is_compressed():
		pesos.decompress()
	var lw := pesos.get_width()
	var lh := pesos.get_height()
	var candidatos := PackedInt32Array()
	for y in lh:
		for x in lw:
			if pesos.get_pixel(x, y).r > 0.6:
				candidatos.append(y * lw + x)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _malha_lamina()
	mm.custom_aabb = AABB(Vector3(CHAO_ORIGEM.x, -1.0, CHAO_ORIGEM.y), Vector3(CHAO_TAMANHO.x, 3.0, CHAO_TAMANHO.y))
	mm.instance_count = LAMINAS if candidatos.size() > 0 else 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in mm.instance_count:
		var c := candidatos[rng.randi() % candidatos.size()]
		var px := c % lw
		var py := c / lw
		var pos := Vector3(CHAO_ORIGEM.x + (px + rng.randf()) / lw * CHAO_TAMANHO.x, 0.0,
				CHAO_ORIGEM.y + (py + rng.randf()) / lh * CHAO_TAMANHO.y)
		var orient := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.04, rng.randf_range(0.22, 0.5), 0.04))
		mm.set_instance_transform(i, Transform3D(orient, pos))
	_grama_mat = ShaderMaterial.new()
	_grama_mat.shader = GRAMA
	_grama_mat.set_shader_parameter("rastro", _rastro_tex)
	_grama_mat.set_shader_parameter("origem", CHAO_ORIGEM)
	_grama_mat.set_shader_parameter("tamanho", CHAO_TAMANHO)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "grama"
	mmi.multimesh = mm
	mmi.material_override = _grama_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Uma lâmina: duas faixas cruzadas, afuniladas, 1 m de altura (a escala do tufo dá o tamanho real).
## VERTEX.y e UV.y vão de 0 (raiz) a 1 (ponta).
func _malha_lamina() -> ArrayMesh:
	var base := [Vector2(-0.5, 0.0), Vector2(0.5, 0.0), Vector2(-0.3, 0.5), Vector2(0.3, 0.5), Vector2(0.0, 1.0)]
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for k in 2:
		var ang := k * PI / 2.0
		for p in base:
			vertices.append(Vector3(p.x * cos(ang), p.y, p.x * sin(ang)))
			uvs.append(Vector2((p.x + 0.5), p.y))
		var o := k * 5
		indices.append_array(PackedInt32Array([o + 0, o + 1, o + 3, o + 0, o + 3, o + 2, o + 2, o + 3, o + 4]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vertices
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return malha


## Pegada: a cada passo (um pé, depois o outro) marca o chão sob o pé, se o jogador anda na superfície.
func _pegadas(jog: Player, delta: float) -> void:
	_passo_t -= delta
	var v := Vector2(jog.velocity.x, jog.velocity.z)
	if _passo_t > 0.0 or v.length() < PASSO_MIN or not jog.is_on_floor() or jog.global_position.y < -1.0:
		return
	_passo_t = PASSO_S
	var dir := v.normalized()
	var perp := Vector2(-dir.y, dir.x)
	var lado := PE_LATERAL if _pe_esquerdo else -PE_LATERAL
	_pe_esquerdo = not _pe_esquerdo
	var centro := Vector2(jog.global_position.x, jog.global_position.z)
	marcar_pegada(centro + perp * lado, dir)


## Carimba uma pegada (elipse de 0,28 m por 0,16 m, o eixo maior ao longo do passo) e manda o mapa para a GPU.
func marcar_pegada(pe: Vector2, dir: Vector2) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var centro := Vector2((pe.x - CHAO_ORIGEM.x) * PX_PEGADA, (pe.y - CHAO_ORIGEM.y) * PX_PEGADA)
	var r := 0.15 * PX_PEGADA
	var w := _rastro_img.get_width()
	var h := _rastro_img.get_height()
	for py in range(maxi(0, int(centro.y - r)), mini(h, int(centro.y + r) + 1)):
		for px in range(maxi(0, int(centro.x - r)), mini(w, int(centro.x + r) + 1)):
			var d := (Vector2(px + 0.5, py + 0.5) - centro) / PX_PEGADA
			var a := d.dot(dir) / 0.14
			var b := d.dot(perp) / 0.08
			var k := a * a + b * b
			if k < 1.0:
				var val := 1.0 - smoothstep(0.5, 1.0, k)
				var atual := _rastro_img.get_pixel(px, py).r
				_rastro_img.set_pixel(px, py, Color(maxf(atual, val), 0.0, 0.0, 1.0))
	_rastro_tex.update(_rastro_img)


func _place_pickup(kind: String, level: int, pos: Vector3) -> void:
	var p := ArmorPickup.new()
	p.kind = kind
	p.level = level
	p.position = pos
	add_child(p)
