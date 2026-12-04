extends SceneTree
## Teste (headless) das regras do Comboio Fantasma (ComboioPartida): dois carros, um por base; cinco peças soltas; o
## primeiro time a instalar fica com as peças; ignição com as cinco; vitória só ao chegar à base inimiga com o carro
## ligado; empate pelo tempo. Sorteio das peças: determinístico, fora da pista, das bases, da cidade, do rio e de encostas.
## Rodar: godot --headless --path . -s res://tests/comboio_partida_test.gd

const G = preload("res://scripts/comboio/terreno_gerador.gd")

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


## Carro de teste na árvore, sem física rodando: o estado e a posição são ajustados direto.
func _carro(pos: Vector3) -> ComboioVeiculo:
	var c := ComboioVeiculo.new()
	c.construir()
	root.add_child(c)
	c.global_position = pos
	return c


func _peca(nome: String, pos: Vector3) -> ComboioPeca:
	var p := ComboioPeca.new()
	p.construir(nome)
	root.add_child(p)
	p.global_position = pos
	return p


func _run() -> void:
	await process_frame
	var g := G.new(1234)

	# 1. sorteio das peças
	var a := ComboioPartida.sortear_pecas(1234, g)
	var b := ComboioPartida.sortear_pecas(1234, g)
	_check("sorteia cinco peças", a.size() == ComboioPartida.NUM_PECAS, "%d peças" % a.size())
	_check("sorteio é determinístico pela semente", str(a) == str(b))
	var nomes_ok := true
	for par in a:
		if not ComboioVeiculo.PECAS_OBRIGATORIAS.has(par[0]):
			nomes_ok = false
	_check("nomes das peças são as cinco obrigatórias", nomes_ok)
	var longe_da_pista := true
	var longe_das_bases := true
	var sem_encosta := true
	for par in a:
		var ponto: Vector2 = par[1]
		if ComboioEstrada.perto(ponto, ComboioEstrada.METADE_LARGURA + 8.0):
			longe_da_pista = false
		if ponto.distance_to(G.BASE_A) < 60.0 or ponto.distance_to(G.BASE_B) < 60.0:
			longe_das_bases = false
		var h: float = g.altura(ponto.x, ponto.y)
		var gx: float = g.altura(ponto.x + 1.0, ponto.y) - h
		var gz: float = g.altura(ponto.x, ponto.y + 1.0) - h
		if sqrt(gx * gx + gz * gz) > 0.35:
			sem_encosta = false
	_check("peças fora da pista (com margem de 8 m)", longe_da_pista)
	_check("peças a pelo menos 60 m das bases", longe_das_bases)
	_check("peças em chão plano (declive < 0,35)", sem_encosta)
	var espacadas := true
	for i in a.size():
		for j in range(i + 1, a.size()):
			if (a[i][1] as Vector2).distance_to(a[j][1]) < ComboioPartida.DISTANCIA_ENTRE_PECAS:
				espacadas = false
	_check("peças espaçadas (pelo menos 60 m entre elas)", espacadas)

	# 2. partida: as peças entram antes de começar; só começa com jogador nos dois times
	var c_a := _carro(Vector3(G.BASE_A.x, 14.6, G.BASE_A.y))
	var c_b := _carro(Vector3(G.BASE_B.x, 14.6, G.BASE_B.y))
	var p := ComboioPartida.new()
	p.entrar(1, 0)
	_check("não começa só com um time", not p.iniciar(c_a, c_b))
	p.entrar(2, 1)
	var perto_a := c_a.global_position + Vector3(2.0, 0.0, 0.0)
	var peca := _peca("bateria", perto_a)
	var peca_longe := _peca("bobina", c_a.global_position + Vector3(30.0, 0.0, 0.0))
	var peca_b := _peca("alternador", c_b.global_position + Vector3(2.0, 0.0, 0.0))
	p.adicionar_peca(peca)
	p.adicionar_peca(peca_longe)
	p.adicionar_peca(peca_b)
	var restantes := [["bobina", c_a.global_position + Vector3(2.0, 0.0, 1.0)],
		["combustivel", c_a.global_position + Vector3(2.0, 0.0, -1.0)],
		["alternador", c_a.global_position + Vector3(-2.0, 0.0, 0.0)],
		["radiador", c_a.global_position + Vector3(-2.0, 0.0, 1.0)]]
	var pecas_restantes: Array = []
	for r in restantes:
		var pr := _peca(r[0], r[1])
		p.adicionar_peca(pr)
		pecas_restantes.append(pr)
	_check("começa quando os dois times têm jogador", p.iniciar(c_a, c_b))
	_check("o carro de cada time é o da sua base", p.carro_do(0) == c_a and p.carro_do(1) == c_b)
	p.atualizar_posicao(1, c_a.global_position)
	p.atualizar_posicao(2, c_b.global_position)

	# 3. pegar: só do chão e só a 2,5 m
	p.atualizar_posicao(1, c_a.global_position)
	_check("pegar recusa peça fora do alcance (30 m)", not p.pegar_peca(1, peca_longe))
	p.atualizar_posicao(1, perto_a)
	_check("pegar aceita peça no alcance (2 m)", p.pegar_peca(1, peca))
	_check("jogador carrega a peça", p.peca_carregada(1) == "bateria")
	_check("não pega a segunda enquanto carrega a primeira", not p.pegar_peca(1, peca_longe))

	# 4. instalar: a primeira peça define o carro das peças
	_check("instala no próprio carro", p.instalar(1))
	_check("primeiro time a instalar vira dono das peças", p.time_do_carro == 0)
	p.atualizar_posicao(2, c_b.global_position + Vector3(2.0, 0.0, 0.0))
	_check("time B pega peça no chão", p.pegar_peca(2, peca_b))
	p.atualizar_posicao(2, c_b.global_position)
	_check("time B não instala no carro do time A", not p.instalar(2))
	_check("carro do time B fica sem peças", c_b.pecas.is_empty())

	# 5. ligar: só com as cinco peças
	p.atualizar_posicao(1, c_a.global_position)
	_check("não liga com uma peça só", not p.ligar(1))
	var todas_instaladas := true
	for i in restantes.size():
		var pr: ComboioPeca = pecas_restantes[i]
		var r: Array = restantes[i]
		p.atualizar_posicao(1, r[1])
		if not p.pegar_peca(1, pr) or not p.instalar(1):
			todas_instaladas = false
		p.atualizar_posicao(1, c_a.global_position)
	_check("pegou e instalou as quatro restantes", todas_instaladas)
	_check("carro do time A tem as cinco peças", c_a.pecas.size() == ComboioPartida.NUM_PECAS, "%d peças" % c_a.pecas.size())
	_check("liga com as cinco peças e motor desligado", p.ligar(1))
	_check("ligar guarda o time que ligou", p.time_de(1) == 0)

	# 6. chegada: carro ligado na base inimiga (B) vence o time A
	c_a.estado = ComboioVeiculo.Estado.LIGADO
	c_a.global_position = Vector3(G.BASE_A.x, 14.6, G.BASE_A.y)
	p.avancar(0.1)
	_check("carro ligado na própria base não vence", p.fase == ComboioPartida.Fase.EM_JOGO)
	c_a.global_position = Vector3(G.BASE_B.x + 20.0, 14.6, G.BASE_B.y)
	p.avancar(0.1)
	_check("carro fora do raio da base inimiga não vence", p.fase == ComboioPartida.Fase.EM_JOGO)
	c_a.global_position = Vector3(G.BASE_B.x, 14.6, G.BASE_B.y)
	c_a.estado = ComboioVeiculo.Estado.LIGANDO
	p.avancar(0.1)
	_check("carro ainda ligando (não LIGADO) não vence", p.fase == ComboioPartida.Fase.EM_JOGO)
	c_a.estado = ComboioVeiculo.Estado.LIGADO
	p.avancar(0.1)
	_check("carro LIGADO na base B: time A vence", p.fase == ComboioPartida.Fase.ENCERRADA and p.vencedor == 0)
	_check("placar registra a vitória do time A", p.placar[0] == 1)

	# 7. empate pelo tempo
	var q := ComboioPartida.new()
	q.entrar(1, 0)
	q.entrar(2, 1)
	q.iniciar(c_a, c_b)
	q.avancar(ComboioPartida.TEMPO_PARTIDA + 1.0)
	_check("sem chegada, o tempo acaba em empate", q.fase == ComboioPartida.Fase.ENCERRADA and q.vencedor == -1)

	# 8. limites de entrada
	var r := ComboioPartida.new()
	for i in ComboioPartida.MAX_POR_TIME:
		r.entrar(100 + i, 0)
	_check("time cheio recusa o nono jogador", not r.entrar(999, 0))
	_check("time inválido é recusado", not r.entrar(998, 5))

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES DAS REGRAS PASSARAM")
	quit(1 if _failed > 0 else 0)
