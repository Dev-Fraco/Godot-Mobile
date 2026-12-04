extends SceneTree
## Teste (headless) do abate com o drone, do aviso ABATE, da animação de explosão e do replay da detonação.
## Abate: só conta a morte causada pela explosão do drone do jogador (não o tiro, nem a explosão do carro).
## Replay: grava o voo, pausa a partida, mostra o voo e a explosão, e volta tudo ao normal no fim.
## Rodar: godot --headless --path . -s res://tests/comboio_abate_replay_test.gd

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
	await process_frame
	await _quadros(2)

	# ---- o que não é abate de drone
	var b0: ComboioBot = jogo.bots[0]
	b0.take_damage(999.0)
	_check("morte por tiro não conta como abate de drone", jogo.abates_drone == 0, "abates=%d" % jogo.abates_drone)
	_check("morte por tiro não mostra o aviso ABATE", not jogo._abate_label.visible)

	var b1: ComboioBot = jogo.bots[1]
	ComboioExplosao.aplicar(self, jogo.carros[ComboioJogo.TIME_A], b1.global_position + Vector3.UP * 0.5, 3.0, 60.0, 100.0)
	_check("morte pela explosão do carro não conta como abate de drone", not b1.vivo and jogo.abates_drone == 0,
		"vivo=%s abates=%d" % [str(b1.vivo), jogo.abates_drone])

	# ---- animação de explosão: aparece e se apaga sozinha
	var fx := ComboioFxExplosao.criar(root, Vector3(3.0, 1.0, 3.0), 3.0)
	await _quadros(5)
	_check("a animação de explosão está na cena", fx.is_inside_tree())
	await _quadros(int(ComboioFxExplosao.DURACAO * 60.0) + 30)
	_check("a animação de explosão se apaga sozinha", not is_instance_valid(fx) or fx.is_queued_for_deletion())

	# ---- replay sem voo gravado não começa
	var vazio := ComboioReplay.new()
	root.add_child(vazio)
	_check("replay sem voo gravado não começa", not vazio.tocar(Vector3.ZERO, 3.0, []) and not vazio.rodando())
	vazio.queue_free()

	# ---- drone do jogador: voa acima de um bot, explode, e o bot morto é abate
	var drone := ComboioDrone.new()
	drone.construir()
	root.add_child(drone)
	jogo.drone = drone
	drone.explodiu.connect(jogo._drone_explodiu)
	var b2: ComboioBot = jogo.bots[2]
	await _quadros(90)
	_check("o voo do drone fica gravado para o replay", jogo.replay.quadros() >= 10, "quadros=%d" % jogo.replay.quadros())

	drone.global_position = b2.global_position + Vector3.UP * 0.5
	drone.call_deferred("detonar")
	await _quadros(3)
	_check("morte pela explosão do drone do jogador conta como abate", jogo.abates_drone == 1, "abates=%d" % jogo.abates_drone)
	_check("o bot abatido está morto", not b2.vivo)
	_check("o aviso ABATE aparece com o nome do bot", jogo._abate_label.visible and jogo._abate_label.text.contains("ABATE")
		and jogo._abate_label.text.contains("Bot 3"), jogo._abate_label.text.replace("\n", " | "))
	_check("o replay pausa a partida", paused and jogo.replay.rodando())
	_check("o replay tem marcadores de drone, jogador e bots", jogo.replay.marcadores() > 0, "marcadores=%d" % jogo.replay.marcadores())

	var n := 0
	while jogo.replay.rodando() and n < 1500:
		await physics_frame
		n += 1
	_check("o replay termina e a partida volta (não pausada)", not jogo.replay.rodando() and not paused,
		"quadros de espera=%d" % n)
	_check("depois do replay a câmera volta a quem está jogando (a pé)",
		root.get_viewport().get_camera_3d() == jogo.player.cam_rig.camera)
	_check("depois do replay o jogador e os bots vivos aparecem de novo",
		jogo.player.visible and b0.visible == b0.vivo and jogo.bots[3].visible)
	_check("o replay apaga os próprios nós ao terminar", jogo.replay.marcadores() == 0)
	_check("o aviso ABATE continua aparecendo depois do replay", jogo._abate_label.visible)

	print("")
	if _failed == 0:
		print("TODOS OS TESTES DE ABATE E REPLAY PASSARAM")
	else:
		print("FALHAS: %d" % _failed)
	quit(1 if _failed > 0 else 0)
