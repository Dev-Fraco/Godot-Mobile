extends SceneTree
## Teste de fumaça (headless): câmera de ombro, tiro com travamento na mira e parede de gel.
## Rodar: godot --headless --path . -s res://tests/smoke_test.gd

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
	await process_frame
	await process_frame

	var player: Player = null
	for c in main.get_children():
		if c is Player:
			player = c
	_check("jogador criado", player != null)
	if player == null:
		quit(1)
		return

	# 1) câmera de ombro: atrás do jogador (o jogador olha para -Z) e deslocada para a direita
	for i in 30:
		await process_frame
	var cam := player.cam_rig.camera
	var local := player.global_transform.affine_inverse() * cam.global_position
	_check("câmera atrás do jogador", local.z > 1.5, "z=%.2f" % local.z)
	_check("câmera no ombro direito", local.x > 0.2, "x=%.2f" % local.x)

	# 2) tiro com travamento: o alvo parado à frente (z = -24) deve levar dano com o botão de atirar segurado
	var target: Target = null
	for node in get_nodes_in_group("targets"):
		var t := node as Target
		if t != null and absf(t.position.x) < 0.5 and t.position.z < -20.0:
			target = t
	_check("alvo à frente encontrado", target != null)
	if target != null:
		var hp0 := target.hp
		var mag0 := player.mag
		player.on_button("fire", true)
		for i in 90:
			await process_frame
		player.on_button("fire", false)
		_check("tiro atinge o alvo", target.hp < hp0, "hp %.0f -> %.0f" % [hp0, target.hp])
		_check("munição gasta ao atirar", player.mag < mag0, "pente %d -> %d" % [mag0, player.mag])

	# 3) parede de gel: colocada à frente, com limite de 3 ativas
	for i in 4:
		player.place_gel()
		await process_frame
	_check("parede de gel limitada a 3", player.gel_walls.size() <= 3, "n=%d" % player.gel_walls.size())

	# 4) postura agachada reduz a cápsula em cerca de 35%
	player.set_posture(1)
	_check("agachado reduz a altura ~35%", absf(player._shape.height - 1.8 * 0.65) < 0.01, "h=%.2f" % player._shape.height)
	player.set_posture(0)

	# 5) proteção: capacete nível 3 reduz 57% do dano na cabeça; sem capacete, dano cheio
	player.hp = 200.0
	player.equip_armor("helmet", 3)
	var got: float = player.take_damage(100.0, "head")
	_check("capacete nível 3 reduz 57% na cabeça", absf(got - 43.0) < 0.01, "dano=%.1f" % got)
	player.equip_armor("helmet", 0)
	got = player.take_damage(100.0, "head")
	_check("sem capacete, dano cheio na cabeça", absf(got - 100.0) < 0.01, "dano=%.1f" % got)

	# 6) troca rápida: cada arma tem o próprio pente; a pistola começa com 12 balas
	var rifle_mag := player.mag
	player.swap_weapon()
	_check("troca para a pistola", player.weapon.weapon_name == "Pistola de treino", player.weapon.weapon_name)
	_check("pistola com pente próprio (12)", player.mag == 12, "pente=%d" % player.mag)
	player.swap_weapon()
	_check("troca de volta ao rifle, com o pente guardado", player.mag == rifle_mag, "pente=%d" % player.mag)

	print("")
	print("RESULTADO: %s" % ("OK" if _failed == 0 else "%d falha(s)" % _failed))
	main.queue_free()
	await process_frame
	quit(0 if _failed == 0 else 1)

