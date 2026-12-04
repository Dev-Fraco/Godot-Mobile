extends SceneTree
## Teste (headless) do drone FPV do Comboio Fantasma sobre o relevo da base A: pairar, subir e descer, deslizar para os
## lados e para frente, girar a câmera (o corpo segue), bateria de 60 s, bateria zerada, um drone por jogador, raio e dano
## da carga, cobertura por parede, vínculo de controle, detonação ao bater, câmera embaixo do corpo, alcance de 3 km,
## marcação de oponentes e drone parado até um comando. Rodar: godot --headless --path . -s res://tests/comboio_drone_test.gd

const G = preload("res://scripts/comboio/terreno_gerador.gd")

var _failed := 0
var _contagem := {}   # drone -> quantas vezes detonou


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _fisica(n: int) -> void:
	for i in n:
		await physics_frame


func _explosoes_de(d: ComboioDrone) -> int:
	return _contagem.get(d, 0)


func _drone(cen: ComboioCenario, pos: Vector3) -> ComboioDrone:
	var d := ComboioDrone.new()
	d.construir()
	d.position = pos
	cen.add_child(d)
	d.explodiu.connect(func(_c: Vector3) -> void: _contagem[d] = _contagem.get(d, 0) + 1)
	return d


func _alvo(cen: ComboioCenario, pos: Vector3) -> ComboioPeca:
	var p := ComboioPeca.new()
	p.construir("alvo")
	cen.add_child(p)
	p.global_position = pos
	return p


## Um oponente de mentira (só posição e grupo): a marcação só precisa de um nó no grupo "oponentes".
func _oponente(cen: ComboioCenario, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.add_to_group(&"oponentes")
	cen.add_child(n)
	n.global_position = pos
	return n


## Rumo do drone (ângulo em torno de Y), a partir da direção para a frente (-Z).
func _rumo(d: ComboioDrone) -> float:
	var f: Vector3 = -d.global_transform.basis.z
	return atan2(f.x, f.z)


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var cen := ComboioCenario.new()
	cen.construir(1234, true)
	root.add_child(cen)
	await process_frame
	await physics_frame
	var ax: float = G.BASE_A.x
	var az: float = G.BASE_A.y
	var y0: float = cen.terreno.altura_em(ax, az)

	# 1) pairar: sem comando, o drone fica no ar e na horizontal
	var d1 := _drone(cen, Vector3(ax, y0 + 6.0, az))
	await _fisica(30)
	var h_min := d1.global_position.y
	var h_max := h_min
	for i in 240:
		await physics_frame
		h_min = minf(h_min, d1.global_position.y)
		h_max = maxf(h_max, d1.global_position.y)
	# sem comando, o empuxo iguala o peso e a velocidade vertical vai a zero: o drone paira na altura em que está
	_check("pairar: sem comando, o drone paira (não sobe nem cai em 4 s)", h_max - h_min < 0.3,
		"variação %.2f m" % (h_max - h_min))
	_check("pairar: sem comando, o drone fica na horizontal", d1.global_transform.basis.y.y > 0.998,
		"cosseno da inclinação %.4f" % d1.global_transform.basis.y.y)

	# 2) subir e bateria
	var y_antes := d1.global_position.y
	d1.bateria_infinita = false     # a regra de 60 s é testada aqui; o padrão de teste é infinito (ver 5b)
	var bateria_antes := d1.bateria
	d1.dirigir(0.5, 0.0, 0.0)
	await _fisica(60)
	var subiu := d1.global_position.y - y_antes
	_check("subida: analógico a 50% sobe mais de 1 m em 1 s", subiu > 1.0, "%.2f m" % subiu)
	_check("bateria: gasta 1 s em 1 s de jogo", absf((bateria_antes - d1.bateria) - 1.0) < 0.05,
		"gastou %.2f s" % (bateria_antes - d1.bateria))
	_check("bateria: total de 60 s", ComboioDrone.BATERIA_TOTAL == 60.0)
	d1.dirigir(0.0, 0.0, 0.0)
	await _fisica(60)

	# 3) a câmera gira e o corpo segue: girar a câmera muda o rumo do drone, e o corpo gira até o rumo da câmera
	var rumo_antes := _rumo(d1)
	d1.girar_camera(1.5, 0.0)
	await _fisica(30)
	var giro := absf(wrapf(_rumo(d1) - rumo_antes, -PI, PI))
	_check("câmera: girar a câmera gira o drone mais de 1,3 rad em 0,5 s", giro > 1.3, "%.2f rad" % giro)
	await _fisica(60)
	_check("câmera: o corpo do drone fica no rumo da câmera", absf(wrapf(_rumo(d1) - d1.rumo_alvo, -PI, PI)) < 0.05,
		"corpo %.2f, câmera %.2f" % [_rumo(d1), d1.rumo_alvo])

	# 3b) deslizar: o analógico para a direita leva o drone para a direita da câmera; FRENTE anda para a frente
	var dl := _drone(cen, Vector3(ax + 60.0, y0 + 20.0, az - 60.0))
	await _fisica(30)
	var p0 := dl.global_position
	dl.dirigir(0.0, 1.0, 0.0)
	await _fisica(60)
	var desl := dl.global_position - p0
	var direita := dl.global_transform.basis.x
	_check("deslizar: analógico para a direita leva o drone para a direita da câmera",
		desl.dot(direita) > 2.0 and absf(desl.y) < 0.5, "%.2f m à direita" % desl.dot(direita))
	dl.dirigir(0.0, 0.0, 0.0)
	await _fisica(90)
	var p1 := dl.global_position
	dl.dirigir(0.0, 0.0, 1.0)
	await _fisica(60)
	var anda := dl.global_position - p1
	var frente_dl := -dl.global_transform.basis.z
	_check("FRENTE segurado: o drone anda para a frente (mais de 5 m em 1 s)", anda.dot(frente_dl) > 5.0,
		"%.2f m à frente" % anda.dot(frente_dl))
	dl.dirigir(0.0, 0.0, 0.0)

	# 4) bateria zerada: perde o controle e cai, mesmo com o comando de subida no máximo
	var d2 := _drone(cen, Vector3(ax + 30.0, y0 + 10.0, az))
	d2.bateria_infinita = false
	d2.bateria = 0.3
	d2.dirigir(1.0, 0.0, 0.0)
	await _fisica(60)
	_check("bateria zerada: o drone perde o controle", not d2.tem_controle() and d2.bateria == 0.0,
		"bateria %.2f" % d2.bateria)
	var y_zerada := d2.global_position.y
	await _fisica(30)
	_check("bateria zerada: não sobe e cai", d2.global_position.y < y_zerada,
		"de %.2f para %.2f m" % [y_zerada, d2.global_position.y])

	# 5) um drone por jogador por partida (regra de jogo: uso_infinito = false)
	var lanc := ComboioLancadorDrone.new()
	lanc.uso_infinito = false
	var usou_1 := lanc.registrar_uso(1)
	var usou_2_de_novo := lanc.registrar_uso(1)
	var usou_outro := lanc.registrar_uso(2)
	_check("um drone por jogador: a segunda vez do mesmo jogador é recusada",
		usou_1 and not usou_2_de_novo and not lanc.pode_lancar(1))
	_check("um drone por jogador: outro jogador ainda tem o seu", usou_outro and lanc.pode_lancar(3))
	lanc.reiniciar()
	_check("um drone por jogador: uma nova partida libera de novo", lanc.pode_lancar(1))

	# 5b) padrão de teste: bateria que não descarrega e uso sem limite de drones
	var dinf := _drone(cen, Vector3(ax - 30.0, y0 + 10.0, az))
	_check("padrão de teste: a bateria é infinita e o drone tem controle", dinf.bateria_infinita and dinf.tem_controle())
	var bateria_cheia := dinf.bateria
	await _fisica(60)
	_check("padrão de teste: após 1 s no ar a bateria segue cheia", dinf.bateria == bateria_cheia, "%.2f" % dinf.bateria)
	var lanc_inf := ComboioLancadorDrone.new()
	var ok_inf := true
	for i in 5:
		ok_inf = ok_inf and lanc_inf.registrar_uso(1)
	_check("padrão de teste: o mesmo jogador lança o drone cinco vezes", ok_inf and lanc_inf.uso_infinito)

	# 5c) enlace de vídeo 5.8 GHz: sinal cheio perto e sem obstáculo; zero a 3 km; parede corta o sinal; sem sinal por
	# 3 s, o controle se perde. (Os drones de x = ax - 60 e ax + 10 ficam longe dos outros, para o raio não bater neles.)
	_check("alcance: sinal cheio até 2 km e nenhum a partir de 3 km",
		ComboioDrone.SINAL_BOM_M == 2000.0 and ComboioDrone.SINAL_LIMITE_M == 3000.0)
	var dradio := _drone(cen, Vector3(ax - 60.0, y0 + 8.0, az))
	dradio.atualizar_radio(Vector3(ax - 60.0, y0 + 1.5, az), 1.0 / 60.0)
	_check("sinal: perto do controle e sem obstáculo, sinal cheio", dradio.sinal > 0.99 and not dradio.obstruido, "sinal %.2f" % dradio.sinal)
	var longe := Vector3(ax - 60.0 + 3100.0, y0 + 1.5, az)
	var perdeu := [false]
	dradio.vinculo_perdido.connect(func() -> void: perdeu[0] = true)
	for i in 120:
		dradio.atualizar_radio(longe, 1.0 / 60.0)
		await physics_frame
	_check("sinal: a 3,1 km não há sinal, mas o controle aguenta 2 s", dradio.sinal < 0.05 and not perdeu[0] and dradio.tem_controle(),
		"sinal %.2f" % dradio.sinal)
	for i in 80:
		dradio.atualizar_radio(longe, 1.0 / 60.0)
		await physics_frame
	_check("sinal: depois de 3 s sem sinal o drone perde o controle", perdeu[0] and not dradio.tem_controle())

	var dparede := _drone(cen, Vector3(ax + 10.0, y0 + 8.0, az))
	var parede_radio := StaticBody3D.new()
	var forma_p := CollisionShape3D.new()
	var caixa_p := BoxShape3D.new()
	caixa_p.size = Vector3(0.6, 20.0, 20.0)
	forma_p.shape = caixa_p
	parede_radio.add_child(forma_p)
	parede_radio.position = Vector3(ax + 4.0, y0 + 6.0, az)
	parede_radio.collision_layer = 1
	cen.add_child(parede_radio)
	await physics_frame
	dparede.atualizar_radio(Vector3(ax - 4.0, y0 + 1.5, az), 1.0 / 60.0)
	_check("sinal: parede entre o controle e o drone corta o sinal",
		dparede.obstruido and dparede.sinal <= ComboioDrone.FATOR_OBSTRUIDO + 0.01, "sinal %.2f, obstruído %s" % [dparede.sinal, str(dparede.obstruido)])

	# 6) carga: dano linear dentro do raio
	var d3 := _drone(cen, Vector3(ax, y0 + 1.5, az))
	d3.dirigir(0.0, 0.0, 0.0)
	await _fisica(20)
	var alvo_perto := _alvo(cen, d3.global_position + Vector3(2.0, 0.0, 0.0))
	await _fisica(2)
	d3.detonar()
	await _fisica(2)
	var esperado := 100.0 * (1.0 - 2.0 / 3.0)
	_check("carga: alvo a 2 m de um raio de 3 m leva dano linear (cerca de 33)",
		absf(alvo_perto.dano_recebido - esperado) < 2.0, "dano=%.1f" % alvo_perto.dano_recebido)
	_check("carga: detonação emite o sinal uma vez, e o drone some", _explosoes_de(d3) == 1 and not d3.visible and not d3.tem_controle())

	# 7) raio configurável: com raio de 1,5 m, o mesmo alvo a 2 m não é atingido
	var d4 := _drone(cen, Vector3(ax, y0 + 1.5, az + 8.0))
	d4.raio_explosao = 1.5
	d4.dirigir(0.0, 0.0, 0.0)
	await _fisica(20)
	var alvo_longe := _alvo(cen, d4.global_position + Vector3(2.0, 0.0, 0.0))
	await _fisica(2)
	d4.detonar()
	await _fisica(2)
	_check("raio: com raio de 1,5 m, alvo a 2 m não leva dano", alvo_longe.dano_recebido == 0.0,
		"dano=%.1f" % alvo_longe.dano_recebido)

	# 8) cobertura: parede entre a carga e o alvo reduz o dano para 30%
	var d5 := _drone(cen, Vector3(ax + 14.0, y0 + 1.5, az - 16.0))
	d5.dirigir(0.0, 0.0, 0.0)
	await _fisica(20)
	var alvo_coberto := _alvo(cen, d5.global_position + Vector3(2.0, 0.0, 0.0))
	var parede := StaticBody3D.new()
	var forma_parede := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(0.3, 2.0, 2.0)
	forma_parede.shape = caixa
	parede.add_child(forma_parede)
	cen.add_child(parede)
	parede.global_position = d5.global_position + Vector3(1.0, 0.2, 0.0)
	await _fisica(3)
	d5.detonar()
	await _fisica(2)
	_check("cobertura: parede entre a carga e o alvo reduz o dano para cerca de 30%",
		absf(alvo_coberto.dano_recebido - esperado * 0.3) < 1.0,
		"dano=%.1f (sem parede seria %.1f)" % [alvo_coberto.dano_recebido, esperado])

	# 9) vínculo de controle: dano reduz a vida do vínculo; zerado, o drone para de responder e cai
	var perdidos := [0]
	var d6 := _drone(cen, Vector3(ax - 14.0, y0 + 6.0, az + 6.0))
	d6.vinculo_perdido.connect(func() -> void: perdidos[0] += 1)
	d6.dirigir(0.0, 0.0, 0.0)
	await _fisica(20)
	d6.receber_dano(10.0)
	_check("vínculo: dano parcial reduz a vida do vínculo e o drone segue respondendo",
		d6.vinculo == 20.0 and d6.tem_controle() and perdidos[0] == 0, "vínculo %.1f" % d6.vinculo)
	d6.receber_dano(40.0)
	_check("vínculo: zerado, o drone perde o controle e o sinal sai uma vez",
		d6.vinculo == 0.0 and not d6.tem_controle() and perdidos[0] == 1)
	var y_perdido := d6.global_position.y
	d6.dirigir(1.0, 0.0, 0.0)
	await _fisica(30)
	_check("vínculo: sem controle, o comando de subida não sobe o drone", d6.global_position.y < y_perdido,
		"de %.2f para %.2f m" % [y_perdido, d6.global_position.y])

	# 10) detonação ao bater: descendo a 6 m/s, o drone bate no chão e detona uma vez
	var d7 := _drone(cen, Vector3(ax - 25.0, y0 + 4.0, az - 25.0))
	d7.dirigir(-1.0, 0.0, 0.0)
	await _fisica(120)
	_check("impacto: o drone que desce bate no chão e detona uma vez",
		_explosoes_de(d7) == 1 and not d7.visible, "explosões=%d" % _explosoes_de(d7))

	# 11) câmera em primeira pessoa: filha do drone, apontando para a frente dele e embaixo do corpo
	var frente_cam: Vector3 = -d1.camera.global_transform.basis.z
	var frente_drone: Vector3 = -d1.global_transform.basis.z
	_check("câmera em primeira pessoa: é filha do drone e aponta para a frente dele",
		d1.camera != null and d1.camera.get_parent() == d1 and frente_cam.dot(frente_drone) > 0.99)
	_check("câmera fica embaixo do corpo (as hélices da frente sobem no quadro)", d1.camera.position.y < 0.0,
		"y=%.2f" % d1.camera.position.y)

	# 12) marcação: o oponente no centro da câmera, no alcance e sem parede no meio, vira marcado
	var dm := _drone(cen, Vector3(ax + 60.0, y0 + 30.0, az - 60.0))
	dm.parar_ate_comando()
	await _fisica(3)
	var fr := -dm.camera.global_transform.basis.z
	var base_m := dm.camera.global_position
	var t_frente := _oponente(cen, base_m + fr * 100.0)
	var t_tras := _oponente(cen, base_m - fr * 100.0)
	var t_longe := _oponente(cen, base_m + fr * 3200.0)
	await _fisica(2)
	var escolhido := dm.alvo_centralizado(get_nodes_in_group(&"oponentes"))
	_check("marcação: escolhe o oponente à frente, no alcance e com a vista livre", escolhido == t_frente,
		"escolhido %s" % str(escolhido))
	_check("marcação: oponente atrás da câmera não é marcado", dm.alvo_centralizado([t_tras]) == null)
	_check("marcação: oponente além de 3 km não é marcado", dm.alvo_centralizado([t_longe]) == null)
	var muro := StaticBody3D.new()
	var forma_muro := CollisionShape3D.new()
	var caixa_muro := BoxShape3D.new()
	caixa_muro.size = Vector3(40.0, 40.0, 1.0)
	forma_muro.shape = caixa_muro
	muro.add_child(forma_muro)
	cen.add_child(muro)
	muro.global_position = base_m + fr * 50.0
	await _fisica(3)
	_check("marcação: parede entre a câmera e o oponente impede a marcação", dm.alvo_centralizado([t_frente]) == null)
	muro.queue_free()
	await _fisica(3)
	dm.marcar(t_frente)
	dm.marcar(t_frente)
	_check("marcação: o oponente marcado entra na lista, uma vez só",
		dm.marcados().size() == 1 and dm.marcados()[0] == t_frente, str(dm.marcados().size()))

	# 13) parado: o drone lançado depois de uma explosão fica no lugar até um comando
	var dpk := _drone(cen, Vector3(ax - 60.0, y0 + 20.0, az + 60.0))
	dpk.parar_ate_comando()
	var p_parado := dpk.global_position
	dpk.dirigir(0.0, 0.0, 0.0)
	await _fisica(60)
	_check("parado: sem comando, o drone fica no lugar e continua parado",
		dpk.parado and dpk.global_position.distance_to(p_parado) < 0.01, "%.3f m" % dpk.global_position.distance_to(p_parado))
	dpk.dirigir(1.0, 0.0, 0.0)
	await _fisica(60)
	_check("parado: o primeiro comando tira o drone de parado e ele sobe",
		not dpk.parado and dpk.global_position.y > p_parado.y + 1.0, "de %.2f para %.2f m" % [p_parado.y, dpk.global_position.y])
	dpk.parar_ate_comando()
	dpk.girar_camera(0.3, 0.0)
	_check("parado: girar a câmera também tira o drone de parado", not dpk.parado)

	var t_total := Time.get_ticks_msec() - t0
	print("tempo total do teste: %d ms (headless; não é medida de celular)" % t_total)
	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES DO DRONE PASSARAM")
	quit(1 if _failed > 0 else 0)
