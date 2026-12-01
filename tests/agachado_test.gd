extends SceneTree
## Teste (headless): agachado + CORRER levanta e corre; agachado + PULAR levanta e pula; o pulo ficou 50% mais alto.
## Rodar: godot --headless --path . -s res://tests/agachado_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var jogador: Player = null
	for c in main.get_children():
		if c is Player:
			jogador = c
	if jogador == null:
		print("FALHA jogador não encontrado")
		quit(1)
		return

	# altura do pulo: v = 5,88 m/s -> h = v^2/(2g) = 1,235 m (antes 0,823 m: +50%)
	var altura := jogador.posture.jump_velocity * jogador.posture.jump_velocity / (2.0 * Player.GRAVITY)
	_check("altura do pulo ficou 50% maior (0,823 m -> 1,235 m)", absf(altura - 0.823 * 1.5) < 0.01, "h=%.3f" % altura)

	jogador.global_position = Vector3(-20.0, 0.0, 20.0)
	jogador.cam_rig.yaw = 0.0
	await _quadros(30)

	# 1) agachado + CORRER: levanta e corre
	jogador.set_posture(1)
	await _quadros(5)
	jogador.on_button("sprint", true)
	jogador.on_button("sprint", false)
	await _quadros(5)
	_check("agachado + CORRER levanta", jogador.posture_state == 0, "postura=%d" % jogador.posture_state)
	_check("agachado + CORRER começa a correr", jogador.sprint_held, "sprint=%s" % str(jogador.sprint_held))
	jogador.sprint_held = false
	jogador.sprint_toggle = false
	jogador.set_posture(0)
	await _quadros(30)

	# 2) agachado + PULAR: levanta e pula (sobe no próximo quadro)
	jogador.set_posture(1)
	await _quadros(5)
	jogador.on_button("jump", true)
	jogador.on_button("jump", false)
	_check("agachado + PULAR levanta", jogador.posture_state == 0, "postura=%d" % jogador.posture_state)
	var subiu := false
	var y_max := 0.0
	for i in 40:
		await physics_frame
		y_max = maxf(y_max, jogador.global_position.y)
		if jogador.global_position.y > 0.05:
			subiu = true
	_check("agachado + PULAR dá um pulo", subiu and y_max > 0.6, "y_max=%.2f" % y_max)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
