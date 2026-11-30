extends SceneTree
## Teste (headless): aliado com IA básica. Rodar: godot --headless --path . -s res://tests/ally_test.gd

var _failed := 0


func _initialize() -> void:
	_run()


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _target(pos: Vector3) -> Target:
	var t := Target.new()
	t.position = pos
	root.add_child(t)
	return t


func _run() -> void:
	# 1. ponto de seguir: atrás e à esquerda do jogador
	_check("ponto de seguir fica atrás e à esquerda do jogador",
		Ally.follow_point(Vector3(0, 0, 12)).is_equal_approx(Vector3(-2.5, 0, 14.5)))

	# 2. escolha de alvo: nunca o morto, nunca o fora de alcance, o mais próximo entre os vivos
	var dead := _target(Vector3(0, 0, -6))
	dead.hp = 0.0
	var far := _target(Vector3(0, 0, -120))
	var mid := _target(Vector3(0, 0, -20))
	var near := _target(Vector3(0, 0, -8))
	await process_frame
	var pick := Ally.nearest_alive(Vector3(0, 1.5, 0), [dead, far, mid, near])
	_check("escolhe o alvo vivo mais próximo dentro do alcance", pick == near)
	_check("sem alvos válidos devolve null", Ally.nearest_alive(Vector3(0, 1.5, 0), [dead, far]) == null)

	# 3. tiro: com alvo à vista (raio sem obstáculo), tira dano e respeita o intervalo entre tiros
	for t in [dead, far, mid, near]:
		(t as Node).queue_free()
	await process_frame
	var player := Node3D.new()
	root.add_child(player)
	var ally := Ally.new()
	root.add_child(ally)
	ally.bind(player)
	var tgt := _target(Vector3(0, 0, -10))
	await physics_frame
	await physics_frame
	ally._physics_process(0.1)
	_check("aliado acerta o torso do alvo à vista", is_equal_approx(tgt.hp, Target.MAX_HP - Ally.DAMAGE), "hp=%s" % tgt.hp)
	ally._physics_process(0.1)
	_check("não atira de novo antes do intervalo", is_equal_approx(tgt.hp, Target.MAX_HP - Ally.DAMAGE), "hp=%s" % tgt.hp)
	ally._physics_process(0.5)
	_check("atira de novo depois do intervalo", is_equal_approx(tgt.hp, Target.MAX_HP - 2.0 * Ally.DAMAGE), "hp=%s" % tgt.hp)

	# 4. parede na frente: o raio para no obstáculo, então não há alvo à vista e o tiro não acontece
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 4, 0.5)
	cs.shape = box
	wall.add_child(cs)
	wall.position = Vector3(0, 1, -5)
	root.add_child(wall)
	await physics_frame
	await physics_frame
	var hp_before := tgt.hp
	ally._physics_process(1.0)
	_check("parede bloqueia a visão: sem alvo, sem dano", ally.aim_target == null and is_equal_approx(tgt.hp, hp_before))

	# 5. seguir: anda até o ponto de seguir quando o jogador se afasta
	player.global_position = Vector3(0, 0, 30)
	wall.queue_free()
	ally.global_position = Vector3(0, 0, 0)
	for i in 120:   # 12 s a 4 m/s cobre os ~33 m até o jogador
		ally._physics_process(0.1)
	var gap := ally.global_position.distance_to(Ally.follow_point(player.global_position))
	_check("aliado anda até perto do ponto de seguir", gap <= Ally.STOP_DIST + 0.05, "distância=%.2f" % gap)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
