extends SceneTree
## Teste (headless) da tela do Comboio Fantasma: monta a partida com dois carros e cinco peças, anda a pé (o personagem do
## treinamento), pega e instala uma peça, entra no carro e sai. Confere também os controles de cada modo e o minimapa.
## Rodar: godot --headless --path . -s res://tests/comboio_jogo_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


## Espera até `cond` ser verdadeira (quadros de tela), no máximo `limite` quadros.
func _esperar(cond: Callable, limite: int) -> bool:
	for i in limite:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _run() -> void:
	await process_frame
	var jogo := ComboioJogo.new()
	root.add_child(jogo)
	await process_frame

	# 1. montagem: dois carros, cinco peças, jogador a pé na base A
	var xz_a := Vector2(jogo.carros[0].global_position.x, jogo.carros[0].global_position.z)
	var xz_b := Vector2(jogo.carros[1].global_position.x, jogo.carros[1].global_position.z)
	_check("dois carros, um em cada base (até 8 m horizontais)", jogo.carros.size() == 2
		and xz_a.distance_to(ComboioTerrenoGerador.BASE_A) < 8.0
		and xz_b.distance_to(ComboioTerrenoGerador.BASE_B) < 8.0,
		"A %.1f m, B %.1f m" % [xz_a.distance_to(ComboioTerrenoGerador.BASE_A), xz_b.distance_to(ComboioTerrenoGerador.BASE_B)])
	_check("cinco peças no mapa", jogo.pecas.size() == ComboioPartida.NUM_PECAS, "%d peças" % jogo.pecas.size())
	_check("a partida tem as cinco peças soltas", jogo.partida.pecas_soltas.size() == ComboioPartida.NUM_PECAS)
	_check("partida em jogo", jogo.partida.fase == ComboioPartida.Fase.EM_JOGO)
	var carro: ComboioVeiculo = jogo.meu_carro()
	var d_jogador := jogo.player.global_position.distance_to(carro.global_position)
	_check("personagem começa a pé perto do carro da base A", d_jogador < 6.0 and not jogo.em_carro, "%.1f m" % d_jogador)

	# 2. controles a pé: os do treinamento + PEGAR, INSTALAR, ENTRAR; sem os botões do treinamento que não se aplicam
	_check("a pé: aparecem PEGAR, INSTALAR, ENTRAR e o combate",
		jogo.hud_pe._button_visible("pegar") and jogo.hud_pe._button_visible("instalar")
		and jogo.hud_pe._button_visible("entrar") and jogo.hud_pe._button_visible("fire"))
	_check("a pé: não aparecem CHAT, PING nem MOCHILA", not jogo.hud_pe._button_visible("chat")
		and not jogo.hud_pe._button_visible("ping") and not jogo.hud_pe._button_visible("mochila"))
	_check("a pé: o painel do carro está escondido", not jogo.hud_carro.visible)

	# 3. pegar: longe não pega; perto pega
	var peca: ComboioPeca = jogo.pecas[0]
	jogo.player.global_position = peca.global_position + Vector3(20.0, 0.0, 0.0)
	await process_frame
	jogo.acao_a_pe("pegar")
	_check("pegar longe não pega nada", jogo.partida.peca_carregada(0) == "")
	jogo.player.global_position = peca.global_position + Vector3(1.0, 0.0, 0.0)
	await process_frame
	jogo.acao_a_pe("pegar")
	_check("pegar perto pega a peça", jogo.partida.peca_carregada(0) == peca.nome, jogo.partida.peca_carregada(0))

	# 4. instalar no carro da base A
	jogo.player.global_position = carro.global_position + Vector3(2.5, 0.0, 0.0)
	await process_frame
	jogo.acao_a_pe("instalar")
	_check("instalar perto do carro põe a peça nele", carro.pecas.size() == 1 and jogo.partida.time_do_carro == 0,
		"peças no carro: %d" % carro.pecas.size())

	# 5. entrar: o personagem anda até a porta, some, e os controles trocam para o carro
	jogo.player.global_position = carro.global_position + Vector3(3.0, 0.0, 0.0)
	await process_frame
	jogo.acao_a_pe("entrar")
	_check("entrar começa a animação", jogo.entrando)
	var entrou: bool = await _esperar(func() -> bool: return jogo.em_carro, 150)
	_check("personagem entra no carro", entrou)
	_check("personagem some dentro do carro", not jogo.player.visible)
	_check("controles trocam para o carro (painel do carro aparece, botões a pé somem)",
		jogo.hud_carro.visible and not jogo.hud_pe.visible)

	# 6. sair: só com o carro parado
	await _esperar(func() -> bool: return carro.velocidade() < 1.0, 120)
	jogo.pressionar_acao("sair")
	_check("sair do carro parado devolve o personagem a pé", not jogo.em_carro and jogo.player.visible)
	_check("depois de sair, os controles a pé voltam", jogo.hud_pe.visible and not jogo.hud_carro.visible)
	_check("personagem fica do lado de fora do carro", jogo.player.global_position.distance_to(carro.global_position) > 1.0)

	# 7. minimapa: duas bases, dois carros e o jogador local
	await process_frame
	_check("minimapa mostra as duas bases", jogo.minimapa.bases.size() == 2)
	_check("minimapa mostra os dois carros", jogo.minimapa.carros.size() == 2)
	_check("minimapa mostra o jogador local com anel", jogo.minimapa.jogadores.size() == 1
		and bool(jogo.minimapa.jogadores[0]["local"]))
	var m := ComboioMinimapa.new()
	m.size = Vector2(220.0, 220.0)
	var canto := m.ponto_na_tela(Vector2(0.0, 0.0))
	var meio := m.ponto_na_tela(Vector2(256.0, 256.0))
	_check("minimapa: canto (0, 0) do mundo fica embaixo à esquerda", absf(canto.x) < 0.5 and absf(canto.y - 220.0) < 0.5,
		"%s" % str(canto))
	_check("minimapa: centro do mundo fica no centro da tela", absf(meio.x - 110.0) < 0.5 and absf(meio.y - 110.0) < 0.5,
		"%s" % str(meio))
	m.free()

	# 8. a base B não tem jogador nesta tela; o carro dela fica parado
	_check("carro do time B fica parado", jogo.carros[1].velocidade() < 1.0)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES DA TELA DO COMBOIO PASSARAM")
	quit(1 if _failed > 0 else 0)
