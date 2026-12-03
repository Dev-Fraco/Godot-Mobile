extends SceneTree
## Teste (headless) das regras 8 x 8 do Comboio Fantasma: entrada com limite por time, início, peças (pegar e instalar),
## ignição, extração com vitória, empate pelo tempo, caminhão destruído sem extração, um drone por jogador e ausência
## de pontuação por abate. Rodar: godot --headless --path . -s res://tests/comboio_partida_test.gd

const G = preload("res://scripts/comboio/terreno_gerador.gd")

var _failed := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _fisica(n: int) -> void:
	for i in n:
		await physics_frame


## Maior inclinação (subida ou descida) ao longo da reta entre dois pontos do chão, amostrada a cada 2 m.
func _inclinacao_max(ter: ComboioTerreno, origem: Vector2, destino: Vector2) -> float:
	var comp := origem.distance_to(destino)
	var passos := int(comp / 2.0)
	var pmax := 0.0
	var h_ant := ter.altura_em(origem.x, origem.y)
	for i in range(1, passos + 1):
		var p := origem.lerp(destino, float(i) / float(passos))
		var h := ter.altura_em(p.x, p.y)
		pmax = maxf(pmax, absf(h - h_ant) / (comp / float(passos)))
		h_ant = h
	return pmax


func _caminhao(cen: ComboioCenario, pos: Vector3) -> ComboioVeiculo:
	var v := ComboioVeiculo.new()
	v.construir()
	v.position = pos
	cen.add_child(v)
	return v


## Peça solta no mundo e na lista de peças soltas do caminhão (preparo do teste; no jogo a peça sai por dano).
func _peca_solta(cen: ComboioCenario, v: ComboioVeiculo, nome: String, pos: Vector3) -> ComboioPeca:
	var p := ComboioPeca.new()
	p.construir(nome)
	cen.add_child(p)
	p.global_position = pos
	v.ejetadas.append(p)
	return p


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var cen := ComboioCenario.new()
	cen.construir(1234, true)
	root.add_child(cen)
	await process_frame
	await physics_frame
	var ter := cen.terreno
	var zona := ComboioPartida.ZONA_EXTRACAO
	var y_zona := ter.altura_em(zona.x, zona.z)

	# 1) a zona de extração é plana: o caminhão precisa de chão razoável para chegar até ela
	var alturas: Array[float] = [y_zona]
	for k in 8:
		var a := float(k) * TAU / 8.0
		alturas.append(ter.altura_em(zona.x + cos(a) * ComboioPartida.RAIO_EXTRACAO,
			zona.z + sin(a) * ComboioPartida.RAIO_EXTRACAO))
	var desvio: float = alturas.max() - alturas.min()
	_check("zona de extração: chão plano (desvio abaixo de 1 m no raio de extração)", desvio < 1.0,
		"%.2f m" % desvio)
	# subida pela reta da base A até a zona: inclinação máxima (só a reta, não um caminho pelo mapa)
	var inclinacao := _inclinacao_max(ter, Vector2(G.BASE_A.x, G.BASE_A.y), Vector2(zona.x, zona.z))
	_check("zona de extração: a reta da base A até a zona tem inclinação abaixo de 0,6", inclinacao < 0.6,
		"%.2f" % inclinacao)

	# 2) entrada: até 8 por time, só nos times 0 e 1, sem entrar duas vezes
	var p := ComboioPartida.new()
	var entraram := 0
	for j in 8:
		if p.entrar(100 + j, 0):
			entraram += 1
	var nono := p.entrar(108, 0)
	var outro_time := p.entrar(200, 1)
	var repetido := p.entrar(100, 1)
	var time_invalido := p.entrar(300, 2)
	_check("entrada: até 8 por time; o nono do mesmo time é recusado", entraram == 8 and not nono)
	_check("entrada: o outro time aceita; quem já entrou não entra de novo; time inexistente é recusado",
		outro_time and not repetido and not time_invalido)

	# 3) início exige um jogador em cada time
	var solo := ComboioPartida.new()
	solo.entrar(1, 0)
	var v_solo := ComboioVeiculo.new()
	v_solo.construir()
	_check("início: sem jogador no outro time a partida não começa", not solo.iniciar(v_solo))

	# 4) partida com caminhão: peças, ignição
	var v := _caminhao(cen, Vector3(G.BASE_A.x, y_zona + 0.6, G.BASE_A.y))
	await _fisica(200)
	var partida := ComboioPartida.new()
	partida.entrar(1, 0)
	partida.entrar(2, 1)
	_check("início: com um jogador em cada time, a partida começa", partida.iniciar(v)
		and partida.fase == ComboioPartida.Fase.EM_JOGO)
	var base_v := v.global_position
	partida.atualizar_posicao(1, base_v + Vector3(2.0, 0.0, 0.0))
	partida.atualizar_posicao(2, base_v + Vector3(-50.0, 0.0, 0.0))
	var peca_longe := _peca_solta(cen, v, "bobina", base_v + Vector3(20.0, 0.5, 0.0))
	_check("peça: fora do alcance do jogador não pode ser pega", not partida.pegar_peca(1, peca_longe))
	_check("ligar: sem as peças obrigatórias o caminhão não liga", not partida.ligar(1))

	var instalou_tudo := true
	for nome in ["bateria", "bobina", "combustivel"]:
		var pe := _peca_solta(cen, v, nome, base_v + Vector3(2.4, 0.4, 0.0))
		await _fisica(1)
		instalou_tudo = instalou_tudo and partida.pegar_peca(1, pe) and partida.instalar(1)
	_check("peças: o jogador pega e instala as três obrigatórias", instalou_tudo and v.tem_pecas_obrigatorias())

	var lancou := partida.ligar(1)
	_check("ligar: com as três peças, o jogador liga o caminhão", lancou and v.estado == ComboioVeiculo.Estado.LIGANDO)
	await _fisica(100)
	_check("ligar: o caminhão fica LIGADO depois de 1,5 s", v.estado == ComboioVeiculo.Estado.LIGADO)
	partida.avancar(0.0)
	_check("extração: caminhão ligado longe da zona não vence", partida.fase == ComboioPartida.Fase.EM_JOGO)

	# 5) extração: o caminhão ligado entra na zona e o time de quem ligou vence
	v.global_position = Vector3(zona.x, y_zona + 0.6, zona.z)
	await _fisica(30)
	partida.avancar(0.0)
	_check("extração: o caminhão ligado na zona dá vitória ao time de quem ligou",
		partida.fase == ComboioPartida.Fase.ENCERRADA and partida.vencedor == 0 and partida.placar[0] == 1,
		"vencedor=%d" % partida.vencedor)
	_check("fim: depois da vitória nada mais é aceito",
		not partida.entrar(400, 0) and not partida.lancar_drone(1) and not partida.ligar(2))
	_check("abates: a partida não tem pontuação por abate (o placar só conta extrações)",
		not partida.has_method("registrar_abate") and partida.placar == {0: 1, 1: 0})

	# 6) um drone por jogador por partida
	var partida_drones := ComboioPartida.new()
	partida_drones.entrar(1, 0)
	partida_drones.entrar(2, 1)
	partida_drones.iniciar(v_solo)
	var drone_1 := partida_drones.lancar_drone(1)
	var drone_1_de_novo := partida_drones.lancar_drone(1)
	var drone_2 := partida_drones.lancar_drone(2)
	_check("drones: um por jogador por partida", drone_1 and not drone_1_de_novo and drone_2)

	# 7) tempo acaba sem extração: empate
	var partida_tempo := ComboioPartida.new()
	partida_tempo.entrar(1, 0)
	partida_tempo.entrar(2, 1)
	partida_tempo.iniciar(v_solo)
	partida_tempo.avancar(ComboioPartida.TEMPO_PARTIDA)
	_check("tempo: sem extração, a partida acaba em empate",
		partida_tempo.fase == ComboioPartida.Fase.ENCERRADA and partida_tempo.vencedor == -1
		and partida_tempo.placar == {0: 0, 1: 0})

	# 8) caminhão destruído: passar na zona não dá vitória
	var v_destruido := _caminhao(cen, Vector3(G.BASE_A.x + 8.0, y_zona + 0.6, G.BASE_A.y))
	await _fisica(30)
	var partida_destruida := ComboioPartida.new()
	partida_destruida.entrar(1, 0)
	partida_destruida.entrar(2, 1)
	partida_destruida.iniciar(v_destruido)
	v_destruido.explodir()
	v_destruido.global_position = Vector3(zona.x, y_zona + 0.6, zona.z)
	await _fisica(5)
	partida_destruida.avancar(0.0)
	_check("caminhão destruído: a zona de extração não dá vitória",
		partida_destruida.fase == ComboioPartida.Fase.EM_JOGO and partida_destruida.vencedor == -1)

	var t_total := Time.get_ticks_msec() - t0
	print("tempo total do teste: %d ms (headless; não é medida de celular)" % t_total)
	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES DAS REGRAS 8 x 8 PASSARAM")
	# libera a cena e o caminhão que nunca entrou na árvore, para o Godot não reclamar de RID vazado ao sair
	v_solo.free()
	root.remove_child(cen)
	cen.free()
	quit(1 if _failed > 0 else 0)
