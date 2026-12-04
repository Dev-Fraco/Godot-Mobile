class_name ComboioTerrenoGerador
extends RefCounted
## Relevo e materiais do mapa Comboio Fantasma. O mapa tem 8 x 8 setores de 64 m (512 m no total). Montanhas nas bordas,
## colinas, um vale com rio no meio e platôs planos nas bases A e B. Tudo é procedural (FastNoiseLite): nenhum asset
## de terceiros. As texturas de solo são tileáveis (ruído 4D sobre um toro), em formato PBR: albedo + altura, e normal
## + rugosidade (o formato que o HTerrain usa).

const RES := 513                 # 2^9 + 1: resolução exigida pelo HTerrain
const SETORES := 8               # grade 8 x 8
const TAM_SETOR := 64.0          # metros por setor
const TAM := 512.0               # metros do mapa (SETORES * TAM_SETOR)
const SLOTS := 4                 # 0 grama, 1 rocha, 2 terra e cascalho, 3 asfalto e solo escuro
const TEX_TAM := 128             # pixels por textura de solo (tileável)
const ALTURA_BASE := 14.0        # altura das bases planas (m)
const RAIO_BASE := 42.0          # raio do platô de cada base (m)
const BASE_A := Vector2(96.0, 96.0)
const BASE_B := Vector2(416.0, 416.0)
const RIO_PROFUNDIDADE := 7.0    # quanto o leito do rio fica abaixo do terreno (m)
const CORES := [Color(0.30, 0.44, 0.20), Color(0.44, 0.42, 0.39), Color(0.46, 0.36, 0.25), Color(0.24, 0.24, 0.25)]
const RUGOSIDADE := [0.85, 0.7, 0.9, 0.6]
const ALTURA_CIDADE := 22.0      # plataforma plana da cidade (m)
const CIDADE_CENTRO := Vector2(330.0, 300.0)
const CIDADE_RAIO := 60.0        # plana até ~51 m do centro e suave até 60 m
const TUNEL_Z := 220.0           # eixo da passagem coberta (z)
const TUNEL_PISO := 10.0         # piso da passagem (m)
const TUNEL_TETO := 12.5         # base do teto da passagem (m): altura livre de 2,5 m
const TUNEL_TETO_X0 := 136.0     # o teto cobre de x = 136 a 204 (onde o piso já está em 10 m)
const TUNEL_TETO_X1 := 204.0

var _base: FastNoiseLite
var _montanha: FastNoiseLite
var _colina: FastNoiseLite
var _solo: FastNoiseLite
var _grao: FastNoiseLite
var _fissura: FastNoiseLite


func _init(semente: int = 1234) -> void:
	_base = _ruido(semente, 1.0 / 180.0, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 4, FastNoiseLite.FRACTAL_FBM)
	_montanha = _ruido(semente + 1, 1.0 / 90.0, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 3, FastNoiseLite.FRACTAL_RIDGED)
	_colina = _ruido(semente + 2, 1.0 / 60.0, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 3, FastNoiseLite.FRACTAL_FBM)
	_solo = _ruido(semente + 3, 1.0 / 40.0, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 3, FastNoiseLite.FRACTAL_FBM)
	_grao = _ruido(semente + 4, 1.0, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 3, FastNoiseLite.FRACTAL_FBM)
	_fissura = _ruido(semente + 5, 1.0, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 4, FastNoiseLite.FRACTAL_RIDGED)


static func _ruido(semente: int, freq: float, tipo: int, oitavas: int, fractal: int) -> FastNoiseLite:
	var r := FastNoiseLite.new()
	r.seed = semente
	r.frequency = freq
	r.noise_type = tipo
	r.fractal_octaves = oitavas
	r.fractal_type = fractal
	return r


## Setor (coluna, linha) de 0 a 7 que contém o ponto (x, z).
static func setor_de(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(int(floor(x / TAM_SETOR)), 0, SETORES - 1), clampi(int(floor(z / TAM_SETOR)), 0, SETORES - 1))


## Altura do terreno em metros, no ponto (x, z) do mapa.
func altura(x: float, z: float) -> float:
	var u: float = x / TAM
	var v: float = z / TAM
	var borda: float = minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
	var montanha: float = smoothstep(0.24, 0.02, borda)   # 1 na borda, 0 no interior
	var h: float = ALTURA_BASE + 8.0 * _base.get_noise_2d(x, z)
	h += 5.0 * _colina.get_noise_2d(x, z) * (1.0 - montanha)
	var cumes: float = (_montanha.get_noise_2d(x, z) + 1.0) * 0.5   # 0..1
	h += montanha * (18.0 + 55.0 * cumes)
	h -= RIO_PROFUNDIDADE * _leito(x, z)
	h = lerpf(h, ALTURA_BASE, _plato(x, z))
	h = lerpf(h, ALTURA_BASE, _faixa_tunel(x, z))
	# estrada A-B: pista nivelada na altura das bases, talude limitado ao lado. Vem antes da cidade e da trincheira, que prevalecem.
	h = ComboioEstrada.limitar_relevo(h, Vector2(x, z))
	h = lerpf(h, ALTURA_CIDADE, _cidade(x, z))
	h = lerpf(h, _piso_tunel(x), _trincheira(x, z))
	return maxf(h, 0.5)


## Quanto o ponto está no leito do rio (1 no centro do leito, 0 longe dele).
func _leito(x: float, z: float) -> float:
	var centro: float = 256.0 + 40.0 * sin(z / 70.0)
	var dx: float = x - centro
	return exp(-dx * dx / (2.0 * 16.0 * 16.0))


## Quanto o ponto está num platô de base (1 dentro, 0 fora).
func _plato(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d: float = minf(p.distance_to(BASE_A), p.distance_to(BASE_B)) / RAIO_BASE
	return 1.0 - smoothstep(0.8, 1.6, d)


## Cidade: quanto o ponto está na plataforma plana da cidade (1 dentro, 0 fora).
func _cidade(x: float, z: float) -> float:
	var d: float = Vector2(x, z).distance_to(CIDADE_CENTRO) / CIDADE_RAIO
	return 1.0 - smoothstep(0.85, 1.3, d)


## Quanto o ponto está na faixa nivelada em volta da passagem (1 na faixa, 0 longe dela).
func _faixa_tunel(x: float, z: float) -> float:
	var fz: float = 1.0 - smoothstep(4.0, 8.0, absf(z - TUNEL_Z))
	var fx: float = smoothstep(116.0, 128.0, x) * (1.0 - smoothstep(216.0, 226.0, x))
	return fz * fx


## Quanto o ponto está na trincheira da passagem (1 no eixo, 0 fora da largura de 4 m).
func _trincheira(x: float, z: float) -> float:
	var fz: float = 1.0 - smoothstep(1.8, 2.2, absf(z - TUNEL_Z))
	var fx: float = smoothstep(126.0, 130.0, x) * (1.0 - smoothstep(210.0, 214.0, x))
	return fz * fx


## Piso da passagem ao longo de x: 14 m nas pontas, desce em rampa de 8 m até 10 m e sobe de volta.
func _piso_tunel(x: float) -> float:
	var entrada: float = clampf((x - 128.0) / 8.0, 0.0, 1.0)
	var saida: float = clampf((212.0 - x) / 8.0, 0.0, 1.0)
	return lerpf(ALTURA_BASE, TUNEL_PISO, minf(entrada, saida))


## Ruas da cidade: faixas de 5 m entre os lotes (grade de 16 m, a mesma de ComboioCidade.PASSO).
func _rua(x: float, z: float) -> float:
	var rx: float = 1.0 - smoothstep(1.5, 2.5, absf(fmod(x - CIDADE_CENTRO.x + 2000.0, 16.0) - 8.0))
	var rz: float = 1.0 - smoothstep(1.5, 2.5, absf(fmod(z - CIDADE_CENTRO.y + 2000.0, 16.0) - 8.0))
	return maxf(rx, rz) * _cidade(x, z)


## Leito do rio (1 no centro do leito). A vegetação usa isto para não nascer dentro d'água.
func fator_rio(x: float, z: float) -> float:
	return _leito(x, z)


## Cria os dados do HTerrain: altura (1 m por pixel) e splatmap com 4 materiais (pesos por canal RGBA).
func gerar_dados() -> HTerrainData:
	var dados := HTerrainData.new()
	dados.resize(RES)
	var alts := PackedFloat32Array()
	alts.resize(RES * RES)
	var img_h: Image = dados.get_image(HTerrainData.CHANNEL_HEIGHT)
	for py in RES:
		for px in RES:
			var h: float = altura(float(px), float(py))
			alts[py * RES + px] = h
			img_h.set_pixel(px, py, Color(h, 0.0, 0.0, 1.0))
	var img_s: Image = dados.get_image(HTerrainData.CHANNEL_SPLAT)
	for py in RES:
		for px in RES:
			img_s.set_pixel(px, py, _pesos_material(px, py, alts))
	dados.notify_full_change()
	return dados


## Pesos dos 4 materiais no pixel (px, py): rocha nas encostas e nos picos, asfalto nas bases, terra perto do rio e
## grama no resto. Os pesos somam 1.
func _pesos_material(px: int, py: int, alts: PackedFloat32Array) -> Color:
	var x0: int = clampi(px - 1, 0, RES - 1)
	var x1: int = clampi(px + 1, 0, RES - 1)
	var y0: int = clampi(py - 1, 0, RES - 1)
	var y1: int = clampi(py + 1, 0, RES - 1)
	var gx: float = (alts[py * RES + x1] - alts[py * RES + x0]) * 0.5
	var gz: float = (alts[y1 * RES + px] - alts[y0 * RES + px]) * 0.5
	var inclinacao: float = atan(sqrt(gx * gx + gz * gz))
	var h: float = alts[py * RES + px]
	var rocha: float = maxf(smoothstep(0.55, 0.9, inclinacao), smoothstep(48.0, 62.0, h))
	var asfalto: float = maxf(maxf(_plato(float(px), float(py)), maxf(_rua(float(px), float(py)), _trincheira(float(px), float(py)))), ComboioEstrada.peso_asfalto(Vector2(float(px), float(py)))) * (1.0 - rocha)
	var manchas: float = _solo.get_noise_2d(float(px), float(py)) * 0.5 + 0.5
	var terra: float = smoothstep(0.55, 0.75, manchas) * (1.0 - rocha) * (1.0 - asfalto) * 0.85 \
		+ _leito(float(px), float(py)) * (1.0 - rocha) * 0.6 * (1.0 - asfalto)
	terra = clampf(terra, 0.0, 1.0)
	var grama: float = maxf((1.0 - rocha) * (1.0 - asfalto) * (1.0 - terra), 0.0)
	var soma: float = grama + rocha + terra + asfalto
	if soma <= 0.0001:
		return Color(1.0, 0.0, 0.0, 0.0)
	return Color(grama / soma, rocha / soma, terra / soma, asfalto / soma)


## Conjunto de texturas PBR dos 4 materiais (albedo+altura e normal+rugosidade), tileável.
func texture_set() -> HTerrainTextureSet:
	var ts := HTerrainTextureSet.new()
	for i in SLOTS:
		ts.insert_slot(-1)
	for slot in SLOTS:
		var par: Array = _textura_solo(slot)
		ts.set_texture(slot, HTerrainTextureSet.TYPE_ALBEDO_BUMP, ImageTexture.create_from_image(par[0]))
		ts.set_texture(slot, HTerrainTextureSet.TYPE_NORMAL_ROUGHNESS, ImageTexture.create_from_image(par[1]))
	return ts


## Ruído tileável: amostra o ruído 3D sobre a superfície de um toro. Os dois eixos da textura são periódicos (a borda
## esquerda encaixa na direita, e a de cima na de baixo), porque o toro se repete sozinho nos dois ângulos. O FastNoiseLite
## do Godot não tem ruído 4D, então o toro é embutido em 3D.
func _ruido_toro(n: FastNoiseLite, x: int, y: int, escala: float) -> float:
	var a: float = TAU * float(x) / float(TEX_TAM)
	var b: float = TAU * float(y) / float(TEX_TAM)
	var raio_maior := 2.0
	var raio_menor := 1.0
	var r: float = raio_maior + raio_menor * cos(b)
	return n.get_noise_3d(r * cos(a) * escala, raio_menor * sin(b) * escala, r * sin(a) * escala)


## Retorna [albedo + altura (RGBA), normal + rugosidade (RGBA)] de um material.
func _textura_solo(slot: int) -> Array:
	var cor: Color = CORES[slot]
	var alb := Image.create(TEX_TAM, TEX_TAM, false, Image.FORMAT_RGBA8)
	var bump := PackedFloat32Array()
	bump.resize(TEX_TAM * TEX_TAM)
	var grao: Array[float] = []
	grao.resize(TEX_TAM * TEX_TAM)
	for y in TEX_TAM:
		for x in TEX_TAM:
			var i: int = y * TEX_TAM + x
			var g: float = _ruido_toro(_grao, x + slot * 17, y, 1.6) * 0.5 + 0.5
			var f: float = _ruido_toro(_fissura, x, y, 1.2)
			var escuro: float = 1.0
			if slot == 1 or slot == 3:
				escuro = 1.0 - 0.5 * smoothstep(0.55, 0.9, f)   # rachaduras
			var tom: float = 0.72 + 0.56 * g
			var c := Color(cor.r * tom * escuro, cor.g * tom * escuro, cor.b * tom * escuro, 1.0)
			bump[i] = clampf(0.5 + 0.35 * (g - 0.5) - 0.3 * smoothstep(0.55, 0.9, f), 0.0, 1.0)
			c.a = bump[i]
			alb.set_pixel(x, y, c)
	var nr := Image.create(TEX_TAM, TEX_TAM, false, Image.FORMAT_RGBA8)
	for y in TEX_TAM:
		for x in TEX_TAM:
			var xm: int = (x - 1 + TEX_TAM) % TEX_TAM
			var xp: int = (x + 1) % TEX_TAM
			var ym: int = (y - 1 + TEX_TAM) % TEX_TAM
			var yp: int = (y + 1) % TEX_TAM
			var dx: float = (bump[y * TEX_TAM + xp] - bump[y * TEX_TAM + xm]) * 4.0
			var dy: float = (bump[yp * TEX_TAM + x] - bump[ym * TEX_TAM + x]) * 4.0
			var normal := Vector3(-dx, -dy, 1.0).normalized()
			nr.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5, RUGOSIDADE[slot]))
	return [alb, nr]
