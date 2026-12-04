class_name ComboioNavegacaoPe
extends RefCounted
## Caminho a pé dos bots do Comboio Fantasma. O mapa (512 m) vira uma grade de células de CELULA metros. Uma célula é livre se
## não é rio, se o terreno é plano o bastante e se uma esfera de teste, na altura de um homem, não bate em nenhum obstáculo
## de física (prédio, árvore, parede, trincheira). Carros e peças soltas não contam: são excluídos da consulta.
## A grade é montada aos poucos (construir_passo), para não travar o celular. Depois, caminho() faz A* com diagonal que não
## corta quina e suaviza o resultado com linhas retas livres. Tudo em XZ; a altura vem do terreno (ComboioTerreno).

const CELULA := 4.0
const LADO := 128                       # células por lado: 512 m / 4 m
const DECLIVE_MAX := 0.6                # m de altura por m: acima disso a célula é um barranco
const RAIO_CORPO := 0.5                 # m, raio da esfera de teste
const ALTURA_CORPO := 1.0               # m, centro da esfera acima do terreno
const CUSTO_PERTO_DE_PAREDE := 0.6      # custo extra por célula vizinha de uma bloqueada: o bot não raspa a parede
const MAX_EXPANSOES := 9000             # limite do A*: sem caminho dentro disso, o bot desiste da rota

var _livre := PackedByteArray()
var _construindo := 0                   # próxima célula a examinar na construção (0 até LADO*LADO)
var _gerador: ComboioTerrenoGerador
var _espaco: PhysicsDirectSpaceState3D
var _excluir: Array[RID] = []
var _forma := SphereShape3D.new()


## Prepara a construção: guarda o gerador de relevo, o espaço de física e os corpos a ignorar (carros, peças).
func iniciar(gerador: ComboioTerrenoGerador, espaco: PhysicsDirectSpaceState3D, excluir: Array[RID]) -> void:
	_gerador = gerador
	_espaco = espaco
	_excluir = excluir
	_forma.radius = RAIO_CORPO
	_livre = PackedByteArray()
	_livre.resize(LADO * LADO)
	_livre.fill(0)
	_construindo = 0


## Examina até max_celulas células. Retorna true quando a grade está pronta.
func construir_passo(max_celulas: int) -> bool:
	if pronta():
		return true
	var fim := mini(_construindo + max_celulas, LADO * LADO)
	while _construindo < fim:
		var cx := _construindo % LADO
		var cz := _construindo / LADO
		_livre[_construindo] = 1 if _celula_livre(cx, cz) else 0
		_construindo += 1
	return _construindo >= LADO * LADO


func pronta() -> bool:
	return _construindo >= LADO * LADO and _livre.size() == LADO * LADO


## Fração construída, de 0 a 1 (para a interface, se quiser mostrar).
func progresso() -> float:
	return float(_construindo) / float(LADO * LADO)


## Célula de um ponto (XZ), limitada ao mapa.
static func celula_de(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(floor(p.x / CELULA)), 0, LADO - 1), clampi(int(floor(p.y / CELULA)), 0, LADO - 1))


## Centro (XZ) de uma célula.
static func centro_de(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * CELULA, (c.y + 0.5) * CELULA)


func livre_em(p: Vector2) -> bool:
	var c := celula_de(p)
	return _livre[c.y * LADO + c.x] == 1


func _celula_livre(cx: int, cz: int) -> bool:
	var p := centro_de(Vector2i(cx, cz))
	# o rio não bloqueia: é só um vale no terreno (sem água), e a estrada cruza nele. Contam a declividade e os obstáculos.
	var h := _gerador.altura(p.x, p.y)
	var gx := (_gerador.altura(p.x + 2.0, p.y) - _gerador.altura(p.x - 2.0, p.y)) / 4.0
	var gz := (_gerador.altura(p.x, p.y + 2.0) - _gerador.altura(p.x, p.y - 2.0)) / 4.0
	if sqrt(gx * gx + gz * gz) > DECLIVE_MAX:
		return false
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = _forma
	consulta.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, h + ALTURA_CORPO, p.y))
	consulta.collision_mask = 1
	consulta.exclude = _excluir
	return _espaco.intersect_shape(consulta, 1).is_empty()


## Caminho de `de` até `para` (XZ), como lista de pontos XZ. Vazio se não há caminho ou a grade não está pronta.
func caminho(de: Vector2, para: Vector2) -> PackedVector2Array:
	var saida := PackedVector2Array()
	if not pronta():
		return saida
	var inicio := _celula_livre_perto(celula_de(de))
	var fim := _celula_livre_perto(celula_de(para))
	if inicio.x < 0 or fim.x < 0:
		return saida
	var passos := _astar(inicio, fim)
	if passos.is_empty():
		return saida
	var suave := _suavizar(passos)
	for c in suave:
		saida.append(centro_de(c))
	# o primeiro ponto é o de partida (o bot já está nele) e o último é o destino exato
	if saida.size() > 0:
		saida[0] = de
		saida[saida.size() - 1] = para
	return saida


## Célula livre mais perto de c (procura em anéis de até 4 células). (-1, -1) se não achar.
func _celula_livre_perto(c: Vector2i) -> Vector2i:
	for r in range(0, 5):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var n := Vector2i(c.x + dx, c.y + dz)
				if n.x < 0 or n.y < 0 or n.x >= LADO or n.y >= LADO:
					continue
				if _livre[n.y * LADO + n.x] == 1:
					return n
	return Vector2i(-1, -1)


func _astar(inicio: Vector2i, fim: Vector2i) -> Array:
	var n := LADO * LADO
	var g := PackedFloat32Array()
	g.resize(n)
	g.fill(INF)
	var veio := PackedInt32Array()
	veio.resize(n)
	veio.fill(-1)
	var fechado := PackedByteArray()
	fechado.resize(n)
	fechado.fill(0)
	var abertos := _Heap.new()
	var i0 := inicio.y * LADO + inicio.x
	var i1 := fim.y * LADO + fim.x
	g[i0] = 0.0
	abertos.push(_heuristica(inicio, fim), i0)
	var expansoes := 0
	while abertos.tamanho() > 0 and expansoes < MAX_EXPANSOES:
		var atual: int = abertos.pop()
		if fechado[atual] == 1:
			continue
		if atual == i1:
			return _reconstruir(veio, i1)
		fechado[atual] = 1
		expansoes += 1
		var ax := atual % LADO
		var az := atual / LADO
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var bx := ax + dx
				var bz := az + dz
				if bx < 0 or bz < 0 or bx >= LADO or bz >= LADO:
					continue
				var b := bz * LADO + bx
				if _livre[b] != 1 or fechado[b] == 1:
					continue
				# diagonal só se as duas laterais estiverem livres (não passa por quina)
				if dx != 0 and dz != 0 and (_livre[az * LADO + bx] != 1 or _livre[bz * LADO + ax] != 1):
					continue
				var passo := 1.0 if (dx == 0 or dz == 0) else 1.41421
				if _perto_de_parede(bx, bz):
					passo += CUSTO_PERTO_DE_PAREDE
				var novo := g[atual] + passo
				if novo < g[b]:
					g[b] = novo
					veio[b] = atual
					abertos.push(novo + _heuristica(Vector2i(bx, bz), fim), b)
	return []


func _perto_de_parede(x: int, z: int) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = x + d.x
		var nz: int = z + d.y
		if nx < 0 or nz < 0 or nx >= LADO or nz >= LADO:
			return true
		if _livre[nz * LADO + nx] != 1:
			return true
	return false


static func _heuristica(a: Vector2i, b: Vector2i) -> float:
	var dx := absi(a.x - b.x)
	var dz := absi(a.y - b.y)
	return float(maxi(dx, dz)) + 0.41421 * float(mini(dx, dz))


func _reconstruir(veio: PackedInt32Array, fim: int) -> Array:
	var rota: Array = []
	var i := fim
	while i >= 0:
		rota.push_front(Vector2i(i % LADO, i / LADO))
		i = veio[i]
	return rota


## Remove os pontos intermediários que têm uma linha livre até um ponto mais adiante (menos curvas, andar mais natural).
func _suavizar(rota: Array) -> Array:
	if rota.size() <= 2:
		return rota
	var saida: Array = [rota[0]]
	var i := 0
	while i < rota.size() - 1:
		var j := rota.size() - 1
		while j > i + 1 and not _linha_livre(rota[i], rota[j]):
			j -= 1
		saida.append(rota[j])
		i = j
	return saida


## Linha entre duas células percorrendo as células que ela cruza: todas precisam estar livres.
func _linha_livre(a: Vector2i, b: Vector2i) -> bool:
	var passos := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for k in range(1, passos):
		var t := float(k) / float(passos)
		var x := int(roundf(lerpf(float(a.x), float(b.x), t)))
		var z := int(roundf(lerpf(float(a.y), float(b.y), t)))
		if _livre[z * LADO + x] != 1:
			return false
	return true


## Fila de prioridade mínima (heap binário) para o A*.
class _Heap:
	var _chaves := PackedFloat32Array()
	var _valores := PackedInt32Array()

	func tamanho() -> int:
		return _chaves.size()

	func push(chave: float, valor: int) -> void:
		_chaves.append(chave)
		_valores.append(valor)
		var i := _chaves.size() - 1
		while i > 0:
			var pai := (i - 1) / 2
			if _chaves[pai] <= _chaves[i]:
				break
			_trocar(i, pai)
			i = pai

	func pop() -> int:
		var topo := _valores[0]
		var ultimo := _chaves.size() - 1
		_trocar(0, ultimo)
		_chaves.resize(ultimo)
		_valores.resize(ultimo)
		var i := 0
		var n := _chaves.size()
		while true:
			var esq := 2 * i + 1
			var dir := esq + 1
			var menor := i
			if esq < n and _chaves[esq] < _chaves[menor]:
				menor = esq
			if dir < n and _chaves[dir] < _chaves[menor]:
				menor = dir
			if menor == i:
				break
			_trocar(i, menor)
			i = menor
		return topo

	func _trocar(a: int, b: int) -> void:
		var tc := _chaves[a]
		_chaves[a] = _chaves[b]
		_chaves[b] = tc
		var tv := _valores[a]
		_valores[a] = _valores[b]
		_valores[b] = tv
