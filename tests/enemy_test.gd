extends SceneTree
## Teste (headless): inimigo que revida. Rodar: godot --headless --path . -s res://tests/enemy_test.gd

var _failed := 0


func _initialize() -> void:
	_run()


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _run() -> void:
	var player: Player = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0, 0)
	var enemy := Enemy.new()
	enemy.position = Vector3(0, 0, -10)
	root.add_child(enemy)
	enemy.player = player
	await physics_frame
	await physics_frame

	# 1. primeiro tiro depois do atraso inicial; jogador à vista, sem obstáculo
	_check("enxerga o jogador à vista", enemy.sees_player())
	enemy._physics_process(0.5)
	_check("não atira antes do atraso inicial", is_equal_approx(player.hp, Player.MAX_HP), "hp=%s" % player.hp)
	enemy._physics_process(0.6)
	_check("atira no torso após o atraso inicial", is_equal_approx(player.hp, Player.MAX_HP - Enemy.DAMAGE), "hp=%s" % player.hp)

	# 2. intervalo entre tiros
	enemy._physics_process(0.5)
	_check("respeita o intervalo entre tiros", is_equal_approx(player.hp, Player.MAX_HP - Enemy.DAMAGE))
	enemy._physics_process(1.0)
	_check("atira de novo depois do intervalo", is_equal_approx(player.hp, Player.MAX_HP - 2.0 * Enemy.DAMAGE), "hp=%s" % player.hp)

	# 3. parede no meio: sem visão, sem tiro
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
	var hp_before := player.hp
	_check("parede bloqueia a visão do inimigo", not enemy.sees_player())
	enemy._physics_process(5.0)
	_check("sem visão, não atira", is_equal_approx(player.hp, hp_before))
	wall.queue_free()
	await physics_frame
	await physics_frame

	# 4. alcance: fora de 50 m não atira
	player.global_position = Vector3(0, 0, 60)
	_check("fora do alcance não enxerga", not enemy.sees_player())
	player.global_position = Vector3(0, 0, 0)

	# 5. inimigo abatido não atira
	enemy.hp = 0.0
	var hp_dead := player.hp
	enemy._physics_process(5.0)
	_check("inimigo abatido não atira", is_equal_approx(player.hp, hp_dead))
	enemy.hp = Target.MAX_HP

	# 6. armadura reduz o dano do torso (colete nível 2 = 25%)
	player.equip_armor("vest", 2)
	player.hp = Player.MAX_HP
	enemy.fire_cd = 0.0
	enemy._physics_process(0.01)
	var expected := Player.MAX_HP - Enemy.DAMAGE * (1.0 - Player.VEST_BODY_REDUCTION[2])
	_check("colete reduz o dano do tiro no torso", is_equal_approx(player.hp, expected), "hp=%s" % player.hp)

	# 7. aliado mais perto que o jogador, com linha livre: o inimigo atira no aliado
	var ally := Ally.new()
	ally.position = Vector3(8, 0, -10)
	root.add_child(ally)
	await physics_frame
	player.hp = Player.MAX_HP
	enemy.fire_cd = 0.0
	enemy._physics_process(0.01)
	_check("atira no aliado quando ele está mais perto", is_equal_approx(ally.hp, Ally.MAX_HP - Enemy.DAMAGE), "hp=%s" % ally.hp)
	_check("o jogador não leva o tiro nesse caso", is_equal_approx(player.hp, Player.MAX_HP))

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
