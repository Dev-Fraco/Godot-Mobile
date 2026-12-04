extends SceneTree
## Teste (headless) dos bots do Comboio Fantasma. Parte pura: o cérebro escolhe a ação certa, a memória do time reserva peças
## e escolhe o motorista, e a partida nega drone a bot e larga a peça do bot morto. Parte de mundo: a partida monta quatro bots
## no time B; eles não lançam drone; um bot com peça na mão leva a peça até o carro B e instala; a explosão de drone mata o
## bot (e a cobertura não conta a própria hitbox); o bot morto reaparece; a grade a pé liga as duas bases; e o time B atira
## no jogador que chega perto.
## Rodar: godot --headless --path . -s res://tests/comboio_bots_test.gd

var _failed := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


## Dicionário de percepção do cérebro, com valores neutros (sem ninguém à vista, peça longe, carro sem peças).
func _p(extra: Dictionary) -> Dictionary:
	var p := {
		"vida": 1.0, "coragem": 0.7, "carregando": false, "dist_peca": INF, "carro_nosso": true,
		"pecas_no_carro": 0, "carro_ligado": false, "motorista": false, "inimigo_visivel": false,
		"dist_inimigo": INF, "inimigo_perto_do_carro": false, "ouviu": false, "lembrado": false,
	}
	p.merge(extra, true)
	return p


func _run() -> void:
	await process_frame
	var A := ComboioBotCerebro.Acao

	# ---- cérebro: a ação certa em cada situação
	_check("ferido e com o inimigo à vista: se abriga",
		ComboioBotCerebro.decidir(_p({"vida": 0.1, "inimigo_visivel": true, "dist_inimigo": 20.0})) == A.COBERTURA)
	_check("ferido sem inimigo à vista: não se abriga à toa (segue o plano)",
		ComboioBotCerebro.decidir(_p({"vida": 0.1, "dist_peca": 30.0})) == A.PEGAR_PECA)
	_check("carro com as cinco peças e o bot é o motorista: liga o carro",
		ComboioBotCerebro.decidir(_p({"pecas_no_carro": 5, "motorista": true})) == A.LIGAR_CARRO)
	_check("carro com as cinco peças e o bot não é o motorista: protege o carro",
		ComboioBotCerebro.decidir(_p({"pecas_no_carro": 5})) == A.PROTEGER_CARRO)
	_check("motorista com o carro ligado: dirige",
		ComboioBotCerebro.decidir(_p({"carro_ligado": true, "motorista": true, "pecas_no_carro": 5})) == A.DIRIGIR)
	_check("inimigo à vista e coragem alta: ataca",
		ComboioBotCerebro.decidir(_p({"inimigo_visivel": true, "dist_inimigo": 35.0, "coragem": 0.8})) == A.ATACAR)
	_check("carregando peça com o inimigo longe: leva ao carro, não vai atrás do inimigo",
		ComboioBotCerebro.decidir(_p({"carregando": true, "inimigo_visivel": true, "dist_inimigo": 60.0, "coragem": 0.8})) == A.LEVAR_PECA)
	_check("carregando peça: leva ao carro", ComboioBotCerebro.decidir(_p({"carregando": true})) == A.LEVAR_PECA)
	_check("inimigo perto do carro: defende o carro",
		ComboioBotCerebro.decidir(_p({"inimigo_perto_do_carro": true, "pecas_no_carro": 2})) == A.PROTEGER_CARRO)
	_check("peça livre no chão e carro do time: pega a peça",
		ComboioBotCerebro.decidir(_p({"dist_peca": 40.0})) == A.PEGAR_PECA)
	_check("carro já é do outro time: não corre para pegar peça",
		ComboioBotCerebro.decidir(_p({"dist_peca": 40.0, "carro_nosso": false})) == A.PATRULHAR)
	_check("lembra o inimigo (time viu) e é corajoso: procura",
		ComboioBotCerebro.decidir(_p({"lembrado": true, "coragem": 0.8})) == A.PROCURAR)
	_check("ouviu tiro e nada mais: procura",
		ComboioBotCerebro.decidir(_p({"ouviu": true})) == A.PROCURAR)
	_check("sem nada a fazer: patrulha perto da base", ComboioBotCerebro.decidir(_p({})) == A.PATRULHAR)
	_check("cada ação tem nome legível", ComboioBotCerebro.nome(A.COBERTURA) == "Cobertura" and ComboioBotCerebro.nome(A.DIRIGIR) == "Dirigir")

	# ---- personalidade: sorteada com a semente, sempre dentro da faixa
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var pers := ComboioBotCerebro.personalidade(rng)
	var dentro: bool = pers.coragem >= 0.2 and pers.coragem <= 0.9 and pers.reacao >= 0.3 and pers.reacao <= 0.75 \
		and pers.precisao >= 0.5 and pers.precisao <= 0.9
	_check("personalidade do bot dentro das faixas (coragem, reação, precisão)", dentro, str(pers))
	rng.seed = 42
	var outra := ComboioBotCerebro.personalidade(rng)
	_check("a mesma semente dá a mesma personalidade (partida repetível)", outra == pers)

	# ---- memória do time: reserva de peça, avistamento e som
	var equipe := ComboioEquipeBots.new()
	var peca_a := ComboioPeca.new()
	peca_a.construir("bateria")
	_check("um bot reserva a peça", equipe.reservar(10, peca_a))
	_check("outro bot não reserva a mesma peça", not equipe.reservar(11, peca_a))
	_check("o dono pode reservar de novo (sem duplicar)", equipe.reservar(10, peca_a))
	_check("quem reservou é o dono", equipe.reservada_por(peca_a) == 10)
	equipe.liberar(10)
	_check("liberar solta a reserva do bot", equipe.reservada_por(peca_a) == -1 and equipe.reservar(11, peca_a))
	equipe.avistar(Vector3(5, 0, 5), 10.0)
	_check("avistamento vale para o time dentro da janela", equipe.tem_aviso(12.0, 12.0) and not equipe.tem_aviso(30.0, 12.0))
	equipe.ouvir(Vector3(1, 0, 1), 20.0)
	_check("som vale dentro da janela", equipe.tem_som(25.0, 12.0) and not equipe.tem_som(40.0, 12.0))
	peca_a.free()

	# ---- partida: bot não tem drone; bot morto larga a peça (peças entram antes de a partida começar)
	var partida := ComboioPartida.new()
	partida.entrar(0, 0)
	partida.entrar(10, 1, true)
	_check("jogador é humano, bot é bot", not partida.eh_bot(0) and partida.eh_bot(10))
	var c0 := ComboioVeiculo.new()
	var c1 := ComboioVeiculo.new()
	c0.construir()
	c1.construir()
	root.add_child(c0)
	root.add_child(c1)
	var solta := ComboioPeca.new()
	solta.construir("bateria")
	root.add_child(solta)
	solta.global_position = Vector3(416.0, 14.5, 416.0)
	partida.adicionar_peca(solta)
	partida.atualizar_posicao(0, Vector3(96, 14, 96))
	partida.atualizar_posicao(10, Vector3(416.0, 14.0, 416.0))
	_check("a peça entra na partida antes de começar", partida.pecas_soltas.has(solta))
	_check("a partida começa com um carro por time", partida.iniciar(c0, c1))
	_check("jogador lança o drone", partida.lancar_drone(0))
	_check("bot não lança drone (só o jogador tem drone)", not partida.lancar_drone(10))
	_check("bot pega a peça no alcance", partida.pegar_peca(10, solta))
	_check("a peça some do chão enquanto é carregada", not partida.pecas_soltas.has(solta))
	_check("bot morto larga a peça no chão", partida.largar_peca(10, Vector3(400.0, 14.0, 400.0)))
	_check("a peça largada volta ao chão e pode ser pega de novo", partida.pecas_soltas.has(solta) and solta.visible)
	_check("largar sem carregar não faz nada", not partida.largar_peca(10, Vector3.ZERO))
	c0.queue_free()
	c1.queue_free()
	solta.queue_free()

	# ---- mundo: quatro bots no time B, montados pelo jogo
	var jogo := ComboioJogo.new()
	root.add_child(jogo)
	await process_frame
	await _quadros(2)
	_check("o time B tem quatro bots", jogo.bots.size() == ComboioJogo.N_BOTS_B, "%d bots" % jogo.bots.size())
	var todos_bots := true
	var sem_drone := true
	var no_grupo := true
	for b in jogo.bots:
		todos_bots = todos_bots and jogo.partida.eh_bot(b.id) and jogo.partida.time_de(b.id) == ComboioJogo.TIME_B
		sem_drone = sem_drone and not jogo.partida.lancar_drone(b.id)
		no_grupo = no_grupo and b.is_in_group(&"alvo_explosao") and b.is_in_group(&"oponentes") and b.is_in_group(&"targets")
	_check("bots são do time B e são controlados pelo jogo", todos_bots)
	_check("nenhum bot tem drone (lançar drone é negado a todos)", sem_drone)
	_check("bots são alvo de explosão, de tiro e de marcação do drone", no_grupo)
	_check("o jogador tem o drone (a partida aceita o lançamento)", jogo.partida.lancar_drone(ComboioJogo.JOGADOR))

	# ---- a grade a pé fica pronta (é construída em partes, quadro a quadro)
	var n := 0
	while not jogo.navegacao.pronta() and n < 2400:
		await process_frame
		n += 1
	_check("grade a pé pronta", jogo.navegacao.pronta(), "%.0f%%" % (jogo.navegacao.progresso() * 100.0))
	var caminho := jogo.navegacao.caminho(ComboioTerrenoGerador.BASE_B, ComboioTerrenoGerador.BASE_A)
	_check("há caminho a pé da base B até a base A", not caminho.is_empty(), "%d pontos" % caminho.size())
	var em_obstaculo := 0
	for i in range(1, maxi(caminho.size() - 1, 1)):
		if not jogo.navegacao.livre_em(caminho[i]):
			em_obstaculo += 1
	_check("o caminho a pé não passa por obstáculo", em_obstaculo == 0, "%d pontos em obstáculo" % em_obstaculo)

	# ---- integração: bot com peça na mão leva a peça até o carro B e instala (a distância é medida em 3D)
	var carregador: ComboioBot = jogo.bots[0]
	var peca_livre: ComboioPeca = jogo.partida.pecas_soltas[0]
	peca_livre.global_position = carregador.global_position + Vector3.UP * 0.5
	jogo.partida.atualizar_posicao(carregador.id, carregador.global_position)
	var pegou := jogo.partida.pegar_peca(carregador.id, peca_livre)
	_check("bot de teste pega uma peça solta", pegou)
	carregador._trocar_acao(ComboioBotCerebro.Acao.LEVAR_PECA)
	var carro_b := jogo.partida.carro_do(ComboioJogo.TIME_B)
	var instalou := false
	n = 0
	while n < 1200:
		await physics_frame
		n += 1
		if carro_b.pecas.size() >= 1:
			instalou = true
			break
	_check("bot leva a peça até o carro B e instala (em até 20 s)", instalou,
		"pecas=%d, bot a %.1f m do carro" % [carro_b.pecas.size(), Vector2(carregador.global_position.x - carro_b.global_position.x, carregador.global_position.z - carro_b.global_position.z).length()])
	_check("depois de instalar, o time B fica com as peças", jogo.partida.time_do_carro == ComboioJogo.TIME_B)

	# ---- explosão de drone: não é bloqueada pela própria hitbox do bot
	var bot_cobertura: ComboioBot = jogo.bots[2]
	var vida_antes := bot_cobertura.hp
	ComboioExplosao.aplicar(self,jogo, bot_cobertura.global_position + Vector3.UP * 2.2, 3.0, 60.0, 100.0)
	var sofrido := vida_antes - bot_cobertura.hp
	_check("explosão 2,2 m acima do bot tira o dano da distância (sem desconto da própria hitbox)",
		sofrido > 23.0 and sofrido < 30.0, "sofreu %.1f" % sofrido)

	# ---- explosão de drone perto do bot: mata
	var bot: ComboioBot = jogo.bots[1]
	var atingidos := ComboioExplosao.aplicar(self,jogo, bot.global_position + Vector3.UP * 0.5, 3.0, 60.0, 100.0)
	_check("explosão de drone atinge o bot", atingidos >= 1, "%d atingidos" % atingidos)
	_check("explosão de drone a 0,5 m dos pés mata o bot (vida %.0f)" % ComboioBot.VIDA_BOT,
		not bot.vivo and not bot.visible, "vivo=%s hp=%.1f" % [str(bot.vivo), bot.hp])
	await _quadros(2)

	# ---- o bot reaparece na base depois de RESPAWN_BOT_S segundos
	await _quadros(int(ComboioBot.RESPAWN_BOT_S * 60.0) + 30)
	_check("bot reaparece na base depois de morto", bot.vivo and bot.visible and bot.hp == ComboioBot.VIDA_BOT,
		"vivo=%s hp=%.1f" % [str(bot.vivo), bot.hp])

	# ---- bot vê o jogador a 9 m, na frente, e atira nele
	var atirador: ComboioBot = jogo.bots[3]
	var xz_bot := Vector2(atirador.global_position.x, atirador.global_position.z)
	var alvo_xz := xz_bot + Vector2(0.0, -9.0)
	jogo.player.global_position = Vector3(alvo_xz.x, jogo.cenario.terreno.altura_em(alvo_xz.x, alvo_xz.y) + 1.0, alvo_xz.y)
	atirador.rotation.y = 0.0
	var vida_jogador: float = jogo.player.hp
	n = 0
	while n < 600 and jogo.player.hp >= vida_jogador:
		await physics_frame
		n += 1
	_check("o time B vê o jogador a 9 m e atira nele (até 10 s)", jogo.player.hp < vida_jogador,
		"vida %.0f -> %.0f" % [vida_jogador, jogo.player.hp])

	# ---- tiro que zera a vida também mata
	var outro: ComboioBot = jogo.bots[3]
	outro.take_damage(outro.hp + 1.0)
	_check("tiro que zera a vida mata o bot", not outro.vivo)
	await _quadros(2)

	print("")
	if _failed == 0:
		print("TODOS OS TESTES DE BOTS PASSARAM")
	else:
		print("FALHAS: %d" % _failed)
	quit(1 if _failed > 0 else 0)
