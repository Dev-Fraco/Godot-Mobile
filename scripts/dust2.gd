extends "res://scripts/main.gd"
## Mapa estilo Dust 2 com layout próprio (inspirado no mapa, sem geometria ou texturas do original).
## A geometria vem de assets/mapas/dust2/dust2.glb (tools/dust2/construir_glb.py). A grade, as zonas, os nomes das
## áreas, as bases, as luminárias e as placas vêm de scripts/dust2_dados.gd (gerado por tools/dust2/desenho.py).
## Os materiais são shaders procedurais, sem texturas baixadas: o chão mistura grama, terra, concreto e piso rachado
## em degradê (chao.gdshader); paredes, túnel e tijolo usam superficie.gdshader. A grama é um MultiMesh de lâminas
## (grama.gdshader) que se dobra com a pisada. As pegadas ficam num mapa de textura (rastro) que o chão e a grama leem.
## O minimapa do HUD desenha a grade com as cores das zonas, gira com a câmera e mostra o nome da área.

const MAPA := preload("res://assets/mapas/dust2/dust2.glb")
const SUPERFICIE := preload("res://shaders/mapa/superficie.gdshader")
const CHAO := preload("res://shaders/mapa/chao.gdshader")
const GRAMA := preload("res://shaders/mapa/grama.gdshader")
const PESOS_CHAO := preload("res://assets/mapas/dust2/zonas_chao.png")
const DADOS := preload("res://scripts/dust2_dados.gd")
## Área coberta pelo mapa de pesos do chão e pelo de pegadas, em metros (origem no canto noroeste).
const CHAO_ORIGEM := Vector2(-60.0, -50.0)
const CHAO_TAMANHO := Vector2(120.0, 100.0)
const TAM := 2.0                # metros por célula da grade
## Pegadas: mapa de 20 pixels por metro (1 pixel = 5 cm). Cada passo marca um pé, alternando os lados.
const PX_PEGADA := 20.0
const PASSO_S := 0.36           # intervalo entre um pé e o outro
const PE_LATERAL := 0.11        # distância de cada pé ao centro do corpo
const PASSO_MIN := 1.2          # velocidade (m/s) abaixo da qual não há pegada
const LAMINAS := 15000          # número de lâminas de grama
const LOD_M := 60.0             # companheiros e inimigos mais longe que isso param de processar (economia no celular)
## Companheiros de equipe (8x8): sete paradas dentro da Base A. Não seguem o jogador (não têm colisão e andariam por paredes).
const COMPANHEIROS := [Vector3(-44.0, 0.0, 28.0), Vector3(-42.0, 0.0, 31.0), Vector3(-44.0, 0.0, 35.0),
		Vector3(-38.0, 0.0, 27.0), Vector3(-36.0, 0.0, 30.0), Vector3(-36.0, 0.0, 35.0), Vector3(-38.0, 0.0, 38.0)]
## Equipe adversária (8x8): oito bots parados dentro da Base B. São alvos (recebem tiro) e não atiram.
const INIMIGOS := [Vector3(36.0, 0.0, -26.0), Vector3(38.0, 0.0, -28.0), Vector3(42.0, 0.0, -26.0), Vector3(44.0, 0.0, -30.0),
		Vector3(40.0, 0.0, -34.0), Vector3(36.0, 0.0, -36.0), Vector3(44.0, 0.0, -36.0), Vector3(42.0, 0.0, -40.0)]
const RAIO_MINIMAPA := 40.0     # metros do centro do minimapa até a borda
const PX_MINIMAPA := 4          # pixels por célula no mapa do minimapa (uma célula = 2 m)
## Texturas do chão, uma por camada do mapa de pesos (R, G, B, A): cores, escala (m por ciclo) e relevo.
const CAMADAS_CHAO := [
	{"cor_a": Color(0.11, 0.19, 0.07), "cor_b": Color(0.2, 0.28, 0.1), "escala": 1.4, "relevo": 0.8},          # grama
	{"cor_a": Color(0.27, 0.21, 0.14), "cor_b": Color(0.4, 0.31, 0.21), "escala": 1.5, "relevo": 1.0},         # terra
	{"cor_a": Color(0.4, 0.4, 0.39), "cor_b": Color(0.52, 0.52, 0.5), "escala": 2.0, "relevo": 0.6},           # concreto
	{"cor_a": Color(0.5, 0.48, 0.44), "cor_b": Color(0.6, 0.58, 0.53), "escala": 2.5, "relevo": 1.1},          # piso rachado
]
## Material de cada parte que não é chão (nome do objeto no .glb): modo do shader, cores e escala.
const MATERIAIS := {
	"piso_subterraneo": {"modo": 8, "cor_a": Color(0.03, 0.03, 0.035), "cor_b": Color(0.07, 0.07, 0.075), "escala": 1.5, "relevo": 0.6},
	"teto_subterraneo": {"modo": 8, "cor_a": Color(0.03, 0.03, 0.035), "cor_b": Color(0.07, 0.07, 0.075), "escala": 1.5, "relevo": 0.6},
	"solo_subterraneo": {"modo": 8, "cor_a": Color(0.03, 0.03, 0.035), "cor_b": Color(0.07, 0.07, 0.075), "escala": 1.5, "relevo": 0.6},
	"parede_tunel": {"modo": 8, "cor_a": Color(0.03, 0.03, 0.035), "cor_b": Color(0.07, 0.07, 0.075), "escala": 1.5, "relevo": 0.6},
	"parede_azulejo": {"modo": 4, "cor_a": Color(0.8, 0.84, 0.86), "cor_b": Color(0.55, 0.57, 0.55), "escala": 0.6, "relevo": 0.6},
	"parede_concreto": {"modo": 2, "cor_a": Color(0.46, 0.45, 0.43), "cor_b": Color(0.58, 0.57, 0.54), "escala": 2.0, "relevo": 0.9},
	"parede_enfeitada": {"modo": 2, "cor_a": Color(0.63, 0.57, 0.47), "cor_b": Color(0.73, 0.67, 0.57), "escala": 2.0, "relevo": 1.0},
	"parede_tijolo": {"modo": 7, "cor_a": Color(0.5, 0.22, 0.16), "cor_b": Color(0.62, 0.3, 0.2), "escala": 1.0, "relevo": 0.4},
	"parede_baixa": {"modo": 2, "cor_a": Color(0.5, 0.48, 0.45), "cor_b": Color(0.6, 0.58, 0.55), "escala": 2.0, "relevo": 0.9},
	"portal": {"modo": 2, "cor_a": Color(0.42, 0.4, 0.38), "cor_b": Color(0.52, 0.5, 0.47), "escala": 2.0, "relevo": 0.9},
	"enfeites": {"modo": 2, "cor_a": Color(0.5, 0.45, 0.4), "cor_b": Color(0.6, 0.55, 0.5), "escala": 1.2, "relevo": 1.2},
	"pilares": {"modo": 2, "cor_a": Color(0.5, 0.48, 0.45), "cor_b": Color(0.6, 0.58, 0.55), "escala": 2.0, "relevo": 0.7},
}
## Cores do minimapa por zona (chão e parede) e das bases.
const CORES_CHAO := {"G": Color(0.28, 0.45, 0.2), "D": Color(0.45, 0.34, 0.22), "C": Color(0.58, 0.58, 0.56),
	"R": Color(0.5, 0.5, 0.46), "V": Color(0.52, 0.52, 0.54), "Q": Color(0.58, 0.58, 0.56), "U": Color(0.07, 0.07, 0.08)}
const CORES_PAREDE := {"K": Color(0.22, 0.22, 0.24), "T": Color(0.86, 0.88, 0.9), "E": Color(0.7, 0.6, 0.45),
	"B": Color(0.6, 0.28, 0.2), "L": Color(0.45, 0.45, 0.46), "P": Color(0.05, 0.05, 0.06)}
const CORES_BASE := {"Base A": Color(0.3, 0.6, 1.0), "Base B": Color(1.0, 0.6, 0.25)}

var _jogador: Player = null
var _rastro_img: Image
var _rastro_tex: ImageTexture
var _grama_mat: ShaderMaterial
var _mapa_tex: ImageTexture
var _mapa_tex_sub: ImageTexture     # mapa do subterrâneo (túnel e rampas claros), usado quando o jogador está embaixo
var _passo_t := 0.0
var _pe_esquerdo := true
var _lod_t := 0.0


func _posicao_inicial() -> Vector3:
	return DADOS.BASES[0]


func _build_field() -> void:
	var mapa := MAPA.instantiate() as Node3D
	mapa.name = "Mapa"
	add_child(mapa)
	add_to_group("mapa_grade")       # o HUD desenha o minimapa com este nó
	_rastro_img = Image.create(int(CHAO_TAMANHO.x * PX_PEGADA), int(CHAO_TAMANHO.y * PX_PEGADA), false, Image.FORMAT_R8)
	_rastro_tex = ImageTexture.create_from_image(_rastro_img)
	for mi in _malhas(mapa):
		mi.material_override = _material_chao() if mi.name == "chao" else _material(mi.name)
		mi.create_trimesh_collision()     # colisão estática com o formato exato de cada parte
	_monta_grama()
	_monta_luzes(mapa)
	_monta_placas(mapa)
	_monta_objetivos(mapa)
	_monta_identidade(mapa)
	_monta_minimapa()
	# arsenal dentro da Base A (a estante é o único jeito de escolher armas no mapa)
	var estante := Prateleira.new()
	estante.name = "Prateleira"
	add_child(estante)
	estante.expor(WeaponConfig.catalogo(), ScopeConfig.catalogo())
	estante.position = Vector3(-46.5, 0.0, 26.0)
	_place_pickup("helmet", 2, Vector3(-42.0, 0.0, 34.0))
	_place_pickup("vest", 2, Vector3(-40.0, 0.0, 34.0))
	_monta_equipes()


func _physics_process(delta: float) -> void:
	var jog := _acha_jogador()
	if jog == null:
		return
	# rede de segurança: quem cai para fora do mapa volta à Base A
	if jog.global_position.y < -12.0:
		jog.global_position = DADOS.BASES[0] + Vector3(0.0, 0.5, 0.0)
		jog.velocity = Vector3.ZERO
		return
	_pegadas(jog, delta)
	_ajusta_processamento(jog, delta)
	if _grama_mat != null:
		_grama_mat.set_shader_parameter("jogador", jog.global_position)


func _acha_jogador() -> Player:
	if _jogador == null or not is_instance_valid(_jogador):
		for c in get_children():
			if c is Player:
				_jogador = c as Player
				_jogador.renascimentos = DADOS.BASES.duplicate()   # as duas bases de renascer
				for a in get_tree().get_nodes_in_group("allies"):
					(a as Ally).bind(_jogador)                     # companheiros de equipe conhecem o jogador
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


## Luminárias no teto do túnel: uma caixa emissiva e uma luz quente por ponto (DADOS.LUZES).
func _monta_luzes(mapa: Node3D) -> void:
	var caixa := BoxMesh.new()
	caixa.size = Vector3(0.6, 0.08, 0.3)
	var lente := StandardMaterial3D.new()
	lente.albedo_color = Color(0.12, 0.12, 0.12)
	lente.emission_enabled = true
	lente.emission = Color(1.0, 0.92, 0.75)
	lente.emission_energy_multiplier = 2.5
	for p in DADOS.LUZES:
		var no := Node3D.new()
		no.position = p
		mapa.add_child(no)
		var corpo := MeshInstance3D.new()
		corpo.mesh = caixa
		corpo.material_override = lente
		corpo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no.add_child(corpo)
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.85, 0.6)
		luz.light_energy = 1.4
		luz.omni_range = 9.0
		luz.shadow_enabled = false
		luz.position = Vector3(0.0, -0.1, 0.0)
		no.add_child(luz)


## Placas com o nome do lugar (texto sempre de frente para a câmera).
func _monta_placas(mapa: Node3D) -> void:
	for p in DADOS.PLACAS:
		var t := Label3D.new()
		t.text = p[0]
		t.pixel_size = 0.012
		t.font_size = 72
		t.outline_size = 10
		t.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		t.position = p[1]
		mapa.add_child(t)


## Identidade dos objetivos A e B (as duas bases): a letra pintada no chão, a entrada principal na cor do time (faixa
## translúcida no chão) e uma placa com o nome exato da subárea acima da entrada. Só decoração: nada disso tem colisão.
func _monta_objetivos(mapa: Node3D) -> void:
	for i in DADOS.MARCAS_ENTRADA.size():
		var marca: Array = DADOS.MARCAS_ENTRADA[i]
		var base: String = marca[0]
		var sub: String = marca[1]
		var cels: Array = marca[2]
		var cor: Color = CORES_BASE[base]
		var letra := base.substr(base.length() - 1, 1)     # "A" ou "B"
		var letra_no_chao := Label3D.new()
		letra_no_chao.name = "objetivo_letra_" + letra
		letra_no_chao.text = letra
		letra_no_chao.font_size = 200
		letra_no_chao.pixel_size = 0.01
		letra_no_chao.outline_size = 16
		letra_no_chao.rotation_degrees = Vector3(-90.0, 0.0, 0.0)     # deitada no chão, legível de cima
		letra_no_chao.position = DADOS.BASES[i] + Vector3(0.0, 0.03, 0.0)
		mapa.add_child(letra_no_chao)
		var malha := PlaneMesh.new()
		malha.size = Vector2(TAM, TAM)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malha
		mm.instance_count = cels.size()
		var soma := Vector2.ZERO
		for k in cels.size():
			var cel: Array = cels[k]
			var x := CHAO_ORIGEM.x + TAM * (int(cel[0]) + 0.5)
			var z := CHAO_ORIGEM.y + TAM * (int(cel[1]) + 0.5)
			mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(x, 0.02, z)))
			soma += Vector2(x, z)
		var faixa := MultiMeshInstance3D.new()
		faixa.name = "objetivo_entrada_" + letra
		faixa.multimesh = mm
		var tinta := StandardMaterial3D.new()
		tinta.albedo_color = Color(cor.r, cor.g, cor.b, 0.4)
		tinta.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tinta.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tinta.cull_mode = BaseMaterial3D.CULL_DISABLED
		faixa.material_override = tinta
		faixa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mapa.add_child(faixa)
		var centro := soma / float(cels.size())
		var partes: PackedStringArray = sub.split(" · ")      # "Base A · Entrada Principal" -> duas linhas
		var placa := Label3D.new()
		placa.name = "objetivo_placa_" + letra
		placa.text = "\n".join(partes)
		placa.font_size = 44
		placa.pixel_size = 0.012
		placa.outline_size = 10
		placa.modulate = cor
		placa.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		placa.position = Vector3(centro.x, 3.0, centro.y)
		mapa.add_child(placa)


## Identidade das bases (decoração, sem colisão): faixa da cor do time no rodapé das paredes de azulejo que dão para o
## chão da base, janelas com moldura, uma porta de madeira por base e uma luz da cor do time no centro de cada base.
const CORES_LUZ_BASE := {"Base A": Color(0.8, 0.9, 1.0), "Base B": Color(1.0, 0.8, 0.55)}

func _monta_identidade(mapa: Node3D) -> void:
	var raiz := Node3D.new()
	raiz.name = "identidade_bases"
	mapa.add_child(raiz)
	var vidro := StandardMaterial3D.new()
	vidro.albedo_color = Color(0.12, 0.2, 0.26)
	vidro.metallic = 0.3
	vidro.roughness = 0.15
	var moldura := StandardMaterial3D.new()
	moldura.albedo_color = Color(0.85, 0.86, 0.86)
	moldura.roughness = 0.6
	var madeira := StandardMaterial3D.new()
	madeira.albedo_color = Color(0.36, 0.22, 0.13)
	madeira.roughness = 0.7
	for t in DADOS.TRILHOS:
		var faixa := StandardMaterial3D.new()
		faixa.albedo_color = CORES_BASE[t[0]]
		faixa.roughness = 0.5
		_caixa_na_parede(raiz, Vector3(t[1], 0.95, t[2]), t[3], t[4], t[5], 0.14, 0.05, faixa)
	for j in DADOS.JANELAS:
		var centro := Vector3(j[1] + j[3] * 0.04, 1.9, j[2] + j[4] * 0.04)
		_caixa_na_parede(raiz, centro, j[3], j[4], 1.2, 1.1, 0.03, vidro)
		_moldura(raiz, centro, j[3], j[4], 1.5, 1.4, 0.1, moldura)
	for p in DADOS.PORTAS:
		var centro := Vector3(p[1] + p[3] * 0.04, 1.1, p[2] + p[4] * 0.04)
		_caixa_na_parede(raiz, centro, p[3], p[4], 1.0, 2.2, 0.08, madeira)
		_moldura(raiz, centro, p[3], p[4], 1.2, 2.35, 0.1, moldura)
	for i in DADOS.BASES.size():
		var base: String = DADOS.MARCAS_ENTRADA[i][0]
		var luz := OmniLight3D.new()
		luz.name = "identidade_luz_" + base.substr(base.length() - 1, 1)
		luz.light_color = CORES_LUZ_BASE[base]
		luz.light_energy = 1.0
		luz.omni_range = 12.0
		luz.shadow_enabled = false
		raiz.add_child(luz)
		luz.position = DADOS.BASES[i] + Vector3(0.0, 2.6, 0.0)


## Caixa plana sobre uma parede, sem colisão: largura ao longo da parede, altura e espessura para fora dela.
## A normal (nx, nz) aponta para o chão da base.
func _caixa_na_parede(pai: Node3D, pos: Vector3, nx: float, nz: float, largura: float, altura: float, espessura: float,
		mat: Material) -> void:
	var ao_longo_x := 1.0 if nz != 0.0 else 0.0
	var malha := BoxMesh.new()
	malha.size = Vector3(largura * ao_longo_x + espessura * (1.0 - ao_longo_x), altura,
		largura * (1.0 - ao_longo_x) + espessura * ao_longo_x)
	var caixa := MeshInstance3D.new()
	caixa.mesh = malha
	caixa.material_override = mat
	caixa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	caixa.position = pos
	pai.add_child(caixa)


## Moldura de quatro barras em volta de um vão (janela ou porta).
func _moldura(pai: Node3D, centro: Vector3, nx: float, nz: float, largura: float, altura: float, grossura: float,
		mat: Material) -> void:
	var ao_longo := Vector3(absf(nz), 0.0, absf(nx))
	for s in [-1.0, 1.0]:
		_caixa_na_parede(pai, centro + ao_longo * s * (largura - grossura) * 0.5, nx, nz, grossura, altura, grossura, mat)
		_caixa_na_parede(pai, centro + Vector3(0.0, s * (altura - grossura) * 0.5, 0.0), nx, nz, largura, grossura, grossura, mat)


## Ponto no centro de uma região pelo nome exato (AREAS): o meio do retângulo, na altura da região (túnel: embaixo).
## Vector3.ZERO se a região não existe.
func centro_da_regiao(nome: String) -> Vector3:
	for area in DADOS.AREAS:
		if area[0] == nome:
			var x := CHAO_ORIGEM.x + TAM * (float(area[1]) + float(area[3]) + 1.0) * 0.5
			var z := CHAO_ORIGEM.y + TAM * (float(area[2]) + float(area[4]) + 1.0) * 0.5
			return Vector3(x, -3.2 if bool(area[5]) else 0.0, z)
	return Vector3.ZERO


## Marcas dos objetivos para o minimapa: letra e cor de cada base, com a posição no mundo.
func marcas_radar() -> Array:
	var out: Array = []
	for i in DADOS.MARCAS_ENTRADA.size():
		var base: String = DADOS.MARCAS_ENTRADA[i][0]
		out.append({"letra": base.substr(base.length() - 1, 1), "pos": DADOS.BASES[i], "cor": CORES_BASE[base]})
	return out


## Textura do minimapa: a grade colorida pelas zonas, com as bases pintadas de azul e laranja.
func _monta_minimapa() -> void:
	var linhas := DADOS.GRADE.size()
	var colunas := (DADOS.GRADE[0] as String).length()
	var img := Image.create(colunas * PX_MINIMAPA, linhas * PX_MINIMAPA, false, Image.FORMAT_RGB8)
	for r in linhas:
		for c in colunas:
			img.fill_rect(Rect2i(c * PX_MINIMAPA, r * PX_MINIMAPA, PX_MINIMAPA, PX_MINIMAPA), _cor_minimapa(c, r))
	for area in DADOS.AREAS:
		var nome: String = area[0]
		if bool(area[5]) or not CORES_BASE.has(nome):
			continue
		for r in range(int(area[2]), int(area[4]) + 1):
			for c in range(int(area[1]), int(area[3]) + 1):
				if (DADOS.GRADE[r] as String).substr(c, 1) != "#":
					img.fill_rect(Rect2i(c * PX_MINIMAPA, r * PX_MINIMAPA, PX_MINIMAPA, PX_MINIMAPA), CORES_BASE[nome])
	_mapa_tex = ImageTexture.create_from_image(img)
	_mapa_tex_sub = _monta_minimapa_sub()


## Mapa do subterrâneo: o túnel e as rampas claros, a superfície apagada. Mostra o que existe embaixo quando o jogador
## está no nível subterrâneo (y < -1), no mesmo recorte do minimapa de superfície.
func _monta_minimapa_sub() -> ImageTexture:
	var linhas := DADOS.GRADE.size()
	var colunas := (DADOS.GRADE[0] as String).length()
	var img := Image.create(colunas * PX_MINIMAPA, linhas * PX_MINIMAPA, false, Image.FORMAT_RGB8)
	for r in linhas:
		for c in colunas:
			var g: String = (DADOS.GRADE[r] as String).substr(c, 1)
			var z: String = (DADOS.ZONAS[r] as String).substr(c, 1)
			var cor := Color(0.12, 0.12, 0.13)                  # superfície: apagada
			if g == "#":
				cor = Color(0.04, 0.04, 0.05)                   # paredes e rocha
			elif z == "U" or z == "V":
				cor = Color(0.42, 0.42, 0.46)                   # túnel e rampas: o que existe embaixo
			img.fill_rect(Rect2i(c * PX_MINIMAPA, r * PX_MINIMAPA, PX_MINIMAPA, PX_MINIMAPA), cor)
	return ImageTexture.create_from_image(img)


func _cor_minimapa(c: int, r: int) -> Color:
	var g: String = (DADOS.GRADE[r] as String).substr(c, 1)
	var z: String = (DADOS.ZONAS[r] as String).substr(c, 1)
	if g == "#":
		return CORES_PAREDE.get(z, Color(0.2, 0.2, 0.22))
	if g == "p":
		return Color(0.35, 0.35, 0.37)
	return CORES_CHAO.get(z, Color(0.5, 0.5, 0.5))


## Desenha o mapa dentro do círculo do minimapa (o HUD chama, durante o próprio desenho).
## Gira com a câmera: a frente do jogador fica para cima; a borda do círculo está a RAIO_MINIMAPA metros.
func desenha_minimapa(canvas: CanvasItem, c: Vector2, r: float, yaw: float, pos: Vector3) -> void:
	if _mapa_tex == null:
		return
	var escala := r / RAIO_MINIMAPA
	var frente := Vector2(-sin(yaw), -cos(yaw))
	var direita := Vector2(cos(yaw), -sin(yaw))
	var jog := Vector2(pos.x, pos.z)
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cores := PackedColorArray()
	var n := 48
	for i in n:
		var a := TAU * i / n
		var s := Vector2(cos(a), sin(a)) * r
		var m := jog + direita * (s.x / escala) + frente * (-s.y / escala)
		pts.append(c + s)
		uvs.append(Vector2((m.x - CHAO_ORIGEM.x) / CHAO_TAMANHO.x, (m.y - CHAO_ORIGEM.y) / CHAO_TAMANHO.y))
		cores.append(Color.WHITE)
	# embaixo (y < -1), o minimapa mostra o túnel; na superfície, a grade colorida
	var tex := _mapa_tex_sub if pos.y < -1.0 and _mapa_tex_sub != null else _mapa_tex
	canvas.draw_polygon(pts, cores, uvs, tex)


## Nome exato do lugar onde está a posição: a subárea (com o site ou a praça, ex.: "Praça Central · Saída Oeste") ou a
## região. Consulta direta na grade de nomes gerada (uma célula, um nome: não há sobreposição). Abaixo da superfície
## (y < -1) lê a grade do túnel. "" fora da grade.
func nome_do_lugar(pos: Vector3) -> String:
	var c := int(floor((pos.x - CHAO_ORIGEM.x) / TAM))
	var r := int(floor((pos.z - CHAO_ORIGEM.y) / TAM))
	if r < 0 or r >= DADOS.CELULAS_SUP.size() or c < 0 or c >= DADOS.CELULAS_SUP[0].size():
		return ""
	var grade: Array = DADOS.CELULAS_SUB if pos.y < -1.0 else DADOS.CELULAS_SUP
	return DADOS.NOMES[int(grade[r][c])]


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


## Monta as duas equipes do 8x8: companheiros paradas na Base A e a equipe adversária paralisada na Base B.
func _monta_equipes() -> void:
	for p in COMPANHEIROS:
		var a := Ally.new()
		a.parado = true
		a.position = p
		add_child(a)
	for p in INIMIGOS:
		var d := Dummy.new()
		d.imortal = false     # adversário: perde vida e cai; reaparece depois de alguns segundos
		d.position = p
		add_child(d)


## Processamento só perto do jogador: companheiros longe param de processar (a posição continua no radar).
## Adversários (alvos) não param: desligar o nó desliga também os corpos de colisão, e o tiro de longe não acertava.
## Só o boneco articulado (AnimCharacter), que é o caro, para de animar a mais de LOD_M.
func _ajusta_processamento(jog: Player, delta: float) -> void:
	_lod_t -= delta
	if _lod_t > 0.0:
		return
	_lod_t = 0.5
	for n in get_tree().get_nodes_in_group("allies"):
		var no := n as Node3D
		if no != null:
			no.process_mode = Node.PROCESS_MODE_DISABLED if no.global_position.distance_to(jog.global_position) > LOD_M \
				else Node.PROCESS_MODE_INHERIT
	for n in get_tree().get_nodes_in_group("targets"):
		var alvo := n as Node3D
		if alvo == null:
			continue
		var longe := alvo.global_position.distance_to(jog.global_position) > LOD_M
		for filho in alvo.get_children():
			if filho is AnimCharacter:
				(filho as Node).process_mode = Node.PROCESS_MODE_DISABLED if longe else Node.PROCESS_MODE_INHERIT


func _place_pickup(kind: String, level: int, pos: Vector3) -> void:
	var p := ArmorPickup.new()
	p.kind = kind
	p.level = level
	p.position = pos
	add_child(p)
