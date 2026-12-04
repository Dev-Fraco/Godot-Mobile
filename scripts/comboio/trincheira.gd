class_name ComboioTrincheira
extends Node3D
## Trincheira do Comboio Fantasma: um anel de terra de 2 m de altura, com uma abertura de ~1 m para entrar, e um suporte
## de drone no meio. Quem está dentro fica coberto pelo anel. O controle de rádio sai da altura da cabeça (1,5 m), então
## o drone só enxerga o céu acima da borda: para o sinal voltar, ele tem de subir acima do anel.

const RAIO_INTERNO := 2.2                     # m, do centro até a parede por dentro
const ESPESSURA := 0.5                        # m, espessura da parede
const ALTURA_PAREDE := 2.0                    # m
const SEGMENTOS := 16                         # pedaços do anel; um fica de fora (a abertura)
const ALTURA_SUPORTE := 0.8                   # m, altura da plataforma do suporte
const ALTURA_DRONE_SOBRE_SUPORTE := 1.1       # m: o drone nasce acima do suporte, ainda dentro do anel
const RAIOS_BUSCA := [24.0, 32.0, 40.0]       # m do centro da base, onde procurar um lugar plano
const MARGEM_MAPA := 30.0                     # m, nenhuma trincheira nas bordas do mapa
const DISTANCIA_ENTRE := 14.0                 # m, entre duas trincheiras da mesma base
const TOLERANCIA_PLANO := 0.35                # m: a borda do anel não pode ficar mais alta ou baixa que o centro

var angulo_entrada := 0.0                     # rad, no plano XZ: para onde a abertura aponta


## Monta a trincheira no ponto `centro` (já na altura do terreno), com a abertura virada para o ângulo `para_onde`.
static func construir(centro: Vector3, para_onde: float) -> ComboioTrincheira:
	var t := ComboioTrincheira.new()
	t.name = "Trincheira"
	t.position = centro
	t.angulo_entrada = para_onde
	t._montar()
	return t


func _montar() -> void:
	var mat_terra := _material(Color(0.42, 0.36, 0.27), 1.0)
	var mat_piso := _material(Color(0.2, 0.17, 0.12), 1.0)
	var mat_suporte := _material(Color(0.3, 0.3, 0.32), 0.7)
	var r_meio := RAIO_INTERNO + ESPESSURA * 0.5
	var comprimento := TAU * r_meio / SEGMENTOS * 1.05
	var tamanho := Vector3(comprimento, ALTURA_PAREDE, ESPESSURA)
	for k in SEGMENTOS:
		var th := TAU * k / SEGMENTOS
		# o segmento que cai na direção da entrada fica de fora: é a abertura
		if absf(wrapf(th - angulo_entrada, -PI, PI)) < 0.2:
			continue
		var corpo := StaticBody3D.new()
		corpo.name = "Parede%d" % k
		# eixo X do segmento = tangente ao anel; a posição fica no raio médio da parede, com a base no chão
		corpo.transform = Transform3D(Basis(Vector3.UP, -(th + PI * 0.5)),
			Vector3(cos(th) * r_meio, ALTURA_PAREDE * 0.5, sin(th) * r_meio))
		_caixa(corpo, tamanho, mat_terra)
		add_child(corpo)
	# piso escuro dentro do anel
	var piso := MeshInstance3D.new()
	piso.name = "Piso"
	var disco := CylinderMesh.new()
	disco.top_radius = RAIO_INTERNO
	disco.bottom_radius = RAIO_INTERNO
	disco.height = 0.04
	disco.material = mat_piso
	piso.mesh = disco
	piso.position = Vector3(0.0, 0.02, 0.0)
	add_child(piso)
	# suporte de esconderijo: plataforma no meio, de onde o drone decola
	var suporte := Node3D.new()
	suporte.name = "suporte"
	suporte.position = Vector3(0.0, ALTURA_SUPORTE, 0.0)
	add_child(suporte)
	var plataforma := StaticBody3D.new()
	plataforma.name = "Plataforma"
	_caixa(plataforma, Vector3(1.0, 0.08, 1.0), mat_suporte)
	suporte.add_child(plataforma)


## Caixa sólida: o colisor tem de ser filho direto do corpo (senão a física não o vê).
static func _caixa(corpo: StaticBody3D, tamanho: Vector3, mat: Material) -> void:
	var colisao := CollisionShape3D.new()
	var caixa_colisao := BoxShape3D.new()
	caixa_colisao.size = tamanho
	colisao.shape = caixa_colisao
	var malha := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = tamanho
	caixa.material = mat
	malha.mesh = caixa
	corpo.add_child(colisao)
	corpo.add_child(malha)


static func _material(cor: Color, rugosidade: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = rugosidade
	return m


## Verdadeiro se o ponto (no mundo) está dentro do anel, na horizontal.
func contem(ponto: Vector3) -> bool:
	var local := to_local(ponto)
	return Vector2(local.x, local.z).length() < RAIO_INTERNO


## Onde o drone nasce quando é lançado daqui (no mundo).
func ponto_de_lancamento() -> Vector3:
	return get_node("suporte").global_position + Vector3.UP * ALTURA_DRONE_SOBRE_SUPORTE


## Escolhe os lugares das trincheiras: `por_base` por base, planos, longe da cidade, da estrada, do rio e do túnel, e
## espaçados entre si. Devolve posições no plano (x, z) e o ângulo para onde a abertura aponta (para a base).
static func escolher_locais(terreno: ComboioTerreno, por_base: int = 2) -> Array:
	var g: ComboioTerrenoGerador = terreno.gerador
	var locais := []
	for time in ComboioPartida.TIMES:
		var base: Vector2 = ComboioPartida.base_do_time(time)
		var escolhidos: Array[Vector2] = []
		for raio in RAIOS_BUSCA:
			for k in 8:
				if escolhidos.size() >= por_base:
					break
				var a := TAU * k / 8.0
				var p: Vector2 = base + Vector2(cos(a), sin(a)) * float(raio)
				if _local_livre(p, terreno, g, escolhidos):
					escolhidos.append(p)
		for p in escolhidos:
			locais.append({"centro": p, "para_onde": atan2(base.y - p.y, base.x - p.x)})
	return locais


static func _local_livre(p: Vector2, terreno: ComboioTerreno, g: ComboioTerrenoGerador, escolhidos: Array[Vector2]) -> bool:
	if p.x < MARGEM_MAPA or p.y < MARGEM_MAPA or p.x > ComboioTerrenoGerador.TAM - MARGEM_MAPA \
			or p.y > ComboioTerrenoGerador.TAM - MARGEM_MAPA:
		return false
	if p.distance_to(ComboioCidade.CENTRO) < 90.0:
		return false
	if g.fator_rio(p.x, p.y) > 0.02:
		return false
	if absf(p.y - ComboioTerrenoGerador.TUNEL_Z) < 15.0 and p.x > 100.0 and p.x < 240.0:
		return false
	# fora do asfalto, com folga para o anel (raio externo ~2,7 m). Não usa o acostamento de 30 m: a estrada nasce
	# no centro de cada base, e essa regra deixaria as duas bases inteiras proibidas.
	if ComboioEstrada.perto(p, ComboioEstrada.METADE_LARGURA + 10.0):
		return false
	for q in escolhidos:
		if q.distance_to(p) < DISTANCIA_ENTRE:
			return false
	# plano: a borda do anel (um pouco além da parede) na mesma altura do centro
	var h0 := terreno.altura_em(p.x, p.y)
	for k in 8:
		var a := TAU * k / 8.0
		var r := RAIO_INTERNO + ESPESSURA + 0.3
		var h := terreno.altura_em(p.x + cos(a) * r, p.y + sin(a) * r)
		if absf(h - h0) > TOLERANCIA_PLANO:
			return false
	return true
