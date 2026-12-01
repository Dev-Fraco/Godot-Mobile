extends SceneTree
## Teste (headless): pickups de capacete e colete. Rodar: godot --headless --path . -s res://tests/pickup_test.gd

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
	var pickup := ArmorPickup.new()
	pickup.kind = "helmet"
	pickup.level = 2
	pickup.position = Vector3(40, 0, 40)   # longe do jogador: senão a área pega sozinha no 1º quadro
	root.add_child(pickup)
	await process_frame

	_check("sem capacete, o pickup é pego", pickup.try_take(player))
	_check("capacete equipado com o nível do pickup", player.helmet == 2 and player.helmet_dur == Player.ARMOR_DURABILITY[2])
	_check("não pega de novo logo em seguida (espera de respawn)", not pickup.try_take(player))

	player.equip_armor("helmet", 3)
	pickup.level = 2
	_check("não troca capacete nível 3 inteiro por nível 2", not pickup.wants(player))
	player.helmet_dur = 0.0
	_check("troca capacete quebrado por nível 2", pickup.wants(player))
	player.helmet_dur = 100.0
	pickup.level = 4
	_check("troca capacete nível 3 por nível 4", pickup.wants(player))

	var vest := ArmorPickup.new()
	vest.kind = "vest"
	vest.level = 1
	vest.position = Vector3(40, 0, -40)
	root.add_child(vest)
	await process_frame
	_check("colete vazio aceita nível 1", vest.wants(player))

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
