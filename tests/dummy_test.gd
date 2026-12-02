extends SceneTree
## Teste (headless): cena com só o jogador e um bot parado que recebe tiro; rastro da bala sai do cano.
## Rodar: godot --headless --path . -s res://tests/dummy_test.gd

var _failed := 0


func _initialize() -> void:
	_run()


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame

	var players := []
	var dummies := []
	var others := []
	var allies := 0
	var enemies := 0
	for c in main.get_children():
		if c is Player:
			players.append(c)
		elif c is Dummy:
			dummies.append(c)
		elif c is Ally:
			allies += 1
		elif c is Enemy:
			enemies += 1
		elif c is Target:
			others.append(c)
	_check("um jogador", players.size() == 1, "n=%d" % players.size())
	_check("um bot parado", dummies.size() == 1, "n=%d" % dummies.size())
	_check("nenhum colega", allies == 0, "n=%d" % allies)
	_check("nenhum bot que atira", enemies == 0, "n=%d" % enemies)
	_check("nenhum alvo extra", others.is_empty(), "n=%d" % others.size())
	if players.is_empty() or dummies.is_empty():
		quit(1)
		return
	var player: Player = players[0]
	var dummy: Dummy = dummies[0]

	_check("bot não tem lógica de tiro", not dummy.has_method("_pick_victim") and not dummy.has_method("sees_player"))
	_check("bot é um alvo que recebe tiro", dummy.is_in_group("targets"))

	var hp0 := dummy.hp
	dummy.take_damage(25.0)
	_check("bot registra o tiro", dummy.hits_taken == 1, "acertos=%d" % dummy.hits_taken)
	for i in 20:
		dummy.take_damage(40.0)
	_check("bot nunca morre (continua visível e com vida)", dummy.visible and dummy.hp > 0.0, "hp=%.0f visível=%s" % [dummy.hp, str(dummy.visible)])

	# rastro: sai da ponta do cano, na direção da frente do jogador
	var anim: AnimCharacter = player._anim
	var muzzle := anim.muzzle_position()
	var hand := anim._gun_holder.global_position
	var dir := (muzzle - hand).normalized()
	var fwd := -player.global_basis.z
	_check("ponta do cano à frente da mão", dir.dot(fwd) > 0.7, "dot=%.2f" % dir.dot(fwd))
	_check("ponta do cano perto da mão", muzzle.distance_to(hand) > 0.2 and muzzle.distance_to(hand) < 1.2,
		"d=%.2f" % muzzle.distance_to(hand))

	var before := main.get_child_count()
	Tracer.spawn(main, muzzle, muzzle + fwd * 10.0)
	_check("rastro criado na cena", main.get_child_count() == before + 1)
	var trail: Node3D = main.get_child(main.get_child_count() - 1)
	_check("pontinho nasce na ponta do cano", trail.global_position.distance_to(muzzle) < 0.01)
	# espera até o pontinho sair do cano (um quadro pode demorar mais que a animação na cena pesada)
	for i in 30:
		if not is_instance_valid(trail) or trail.global_position.distance_to(muzzle) > 0.5:
			break
		await process_frame
	if is_instance_valid(trail):
		var andou := trail.global_position - muzzle
		_check("pontinho anda na direção da frente", andou.length() > 0.5 and andou.normalized().dot(fwd) > 0.99,
			"andou=%.2f m" % andou.length())
	for i in 30:
		await process_frame
	_check("pontinho some depois que chega ao impacto", not is_instance_valid(trail) or trail.is_queued_for_deletion())

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
