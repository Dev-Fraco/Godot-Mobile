extends SceneTree
## Teste (headless) dos controles do drone no jogo: um analógico só (voo) sobe, desce e desliza; FRENTE segurado anda;
## arrastar a tela gira a câmera e o corpo do drone segue; MARCAR marca o oponente no centro da câmera (o carro do time B
## é oponente); depois de uma explosão, o drone lançado de novo nasce parado até um comando.
## Rodar: godot --headless --path . -s res://tests/comboio_drone_controle_test.gd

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


func _run() -> void:
	await process_frame
	var jogo := ComboioJogo.new()
	root.add_child(jogo)
	await _quadros(3)

	# ---- layout: um analógico só, e os botões novos
	var tela := jogo.hud_carro.size
	_check("a HUD tem tamanho na tela", tela.x > 0.0 and tela.y > 0.0, str(tela))
	var lay := ComboioHud.layout(ComboioHud.Modo.DRONE, tela)
	_check("drone: um analógico só, chamado voo", (lay["analogicos"] as Dictionary).keys() == ["voo"],
		str((lay["analogicos"] as Dictionary).keys()))
	_check("drone: botões FRENTE e MARCAR", (lay["botoes"] as Dictionary).has("frente") and (lay["botoes"] as Dictionary).has("marcar"))

	# ---- oponentes: o carro do time B conta; o do time A não
	_check("o carro do time B é oponente", jogo.carros[ComboioJogo.TIME_B].is_in_group(&"oponentes"))
	_check("o carro do time A não é oponente", not jogo.carros[ComboioJogo.TIME_A].is_in_group(&"oponentes"))

	# ---- lança o drone: voa logo de início
	jogo._usar_drone()
	await _quadros(3)
	var d: ComboioDrone = jogo.drone
	_check("DRONE lança o drone e abre a visão dele", d != null and jogo.modo == ComboioHud.Modo.DRONE)
	_check("o primeiro drone não nasce parado", d != null and not d.parado)

	# ---- analógico voo: para a direita desliza para a direita da câmera
	var p0 := d.global_position
	jogo.definir_analogico("voo", Vector2(1.0, 0.0))
	await _quadros(60)
	jogo.definir_analogico("voo", Vector2.ZERO)
	var desl := d.global_position - p0
	var direita := d.global_transform.basis.x
	_check("analógico voo para a direita desliza o drone para a direita da câmera",
		desl.dot(direita) > 2.0 and absf(desl.y) < 0.5, "%.2f m à direita" % desl.dot(direita))
	await _quadros(60)

	# ---- analógico voo: para cima sobe
	var y0 := d.global_position.y
	jogo.definir_analogico("voo", Vector2(0.0, 1.0))
	await _quadros(60)
	jogo.definir_analogico("voo", Vector2.ZERO)
	_check("analógico voo para cima sobe o drone", d.global_position.y > y0 + 1.0, "de %.2f para %.2f m" % [y0, d.global_position.y])
	await _quadros(60)

	# ---- FRENTE segurado: anda para a frente; solto, para de empurrar
	var p1 := d.global_position
	jogo.pressionar_acao("frente")
	await _quadros(60)
	jogo.soltar_acao("frente")
	var anda := (d.global_position - p1).dot(-d.global_transform.basis.z)
	_check("FRENTE segurado anda para a frente (mais de 5 m em 1 s)", anda > 5.0, "%.2f m" % anda)
	await _quadros(90)

	# ---- arrastar a tela, fora dos controles, gira a câmera; o corpo segue o rumo dela
	var centro := Vector2(0.5 * tela.x, 0.5 * tela.y)
	var rumo_antes := d.rumo_alvo
	jogo.hud_carro.tocar(9, centro, true)
	jogo.hud_carro.arrastar(9, centro + Vector2(120.0, 0.0))
	jogo.hud_carro.tocar(9, centro + Vector2(120.0, 0.0), false)
	var girou := wrapf(d.rumo_alvo - rumo_antes, -PI, PI)
	_check("arrastar para a direita gira a câmera para a direita (0,72 rad)", absf(girou + 0.72) < 0.02, "%.3f rad" % girou)
	await _quadros(60)
	_check("o corpo do drone segue o rumo da câmera", absf(wrapf(d.rumo_atual() - d.rumo_alvo, -PI, PI)) < 0.05,
		"corpo %.2f, câmera %.2f" % [d.rumo_atual(), d.rumo_alvo])
	var pitch_antes := d.camera.rotation.x
	jogo.hud_carro.tocar(9, centro, true)
	jogo.hud_carro.arrastar(9, centro + Vector2(0.0, -100.0))
	jogo.hud_carro.tocar(9, centro + Vector2(0.0, -100.0), false)
	_check("arrastar para cima olha para cima", d.camera.rotation.x > pitch_antes + 0.5, "%.2f rad" % d.camera.rotation.x)

	# ---- MARCAR: o oponente no centro da câmera, a 100 m, vira marcado e aparece na HUD
	var fr := -d.camera.global_transform.basis.z
	var alvo := Node3D.new()
	alvo.add_to_group(&"oponentes")
	jogo.add_child(alvo)
	alvo.global_position = d.camera.global_position + fr * 100.0
	await _quadros(2)
	jogo.pressionar_acao("marcar")
	_check("MARCAR marca o oponente no centro da câmera", d.marcados().has(alvo), str(d.marcados().size()))
	var marcas: Array = jogo._estado_drone()["marcas"]
	_check("a marca aparece no estado da HUD, com a distância", marcas.size() == 1 and absf(float(marcas[0]["distancia"]) - 100.0) < 1.0,
		str(marcas))
	alvo.remove_from_group(&"oponentes")
	await _quadros(1)

	# ---- explosão: o drone some; o próximo lançado nasce parado até um comando
	d.detonar()
	await _quadros(2)
	_check("a explosão solta o drone e volta para a visão a pé", jogo.drone == null and jogo.modo != ComboioHud.Modo.DRONE)
	# o replay da explosão pausa a partida: o próximo drone só sai depois que ele acaba (como no jogo)
	var espera_replay := 0
	while jogo.replay.rodando() and espera_replay < 1500:
		await physics_frame
		espera_replay += 1
	_check("o replay da explosão acaba antes do próximo lançamento", not jogo.replay.rodando(), "quadros=%d" % espera_replay)
	jogo._usar_drone()
	await _quadros(3)
	var d2: ComboioDrone = jogo.drone
	_check("depois de uma explosão, o drone lançado de novo nasce parado",
		d2 != null and d2.parado and bool(jogo._estado_drone()["parado"]))
	var parado_em := d2.global_position
	await _quadros(60)
	_check("parado: sem comando, o drone fica no lugar", d2.global_position.distance_to(parado_em) < 0.01,
		"%.3f m" % d2.global_position.distance_to(parado_em))
	jogo.pressionar_acao("frente")
	await _quadros(3)
	_check("o botão FRENTE tira o drone de parado", not d2.parado)
	jogo.soltar_acao("frente")

	jogo.queue_free()
	await _quadros(1)
	print("")
	if _failed == 0:
		print("TODOS OS TESTES PASSARAM")
	else:
		print("FALHAS: %d" % _failed)
	quit(1 if _failed > 0 else 0)
