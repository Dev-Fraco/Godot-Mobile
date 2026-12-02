extends SceneTree
## Teste (headless): a parede de proteção (muralha) tem 700 de vida, continua selecionada depois de cada colocação,
## mostra dano azul quando o tiro a acerta e quebra quando a vida acaba (sai da lista do jogador).
## Rodar: godot --headless --path . -s res://tests/parede_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _quadros(n: int) -> void:
	for i in n:
		await process_frame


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

	_check("parede de proteção tem 700 de vida", Muralha.HP_MAX == 700.0, "%.0f" % Muralha.HP_MAX)

	# campo aberto, de frente para -Z: a parede nasce 6 m à frente, no centro da mira
	jogador.global_position = Vector3(0.0, 0.0, 0.0)
	jogador.cam_rig.yaw = 0.0
	jogador.cam_rig.pitch = 0.0
	await _quadros(4)

	# 1) MURO liga a prévia e ATIRAR coloca; a prévia continua ligada para colocar outra
	jogador._toggle_muralha_preview()
	await _quadros(4)
	_check("MURO mostra a prévia", jogador.muralha_ghost != null)
	jogador._muralha_ok = true
	jogador._confirm_muralha()
	await _quadros(2)
	_check("primeira colocação cria a parede", jogador.muralhas.size() == 1, "%d" % jogador.muralhas.size())
	_check("depois de colocar, a prévia continua selecionada", jogador.muralha_ghost != null)
	jogador._muralha_ok = true
	jogador._confirm_muralha()
	jogador._confirm_muralha()
	await _quadros(2)
	_check("colocações consecutivas sem tocar em MURO de novo", jogador.muralhas.size() == 3, "%d" % jogador.muralhas.size())
	jogador._toggle_muralha_preview()
	_check("MURO de novo desliga a prévia", jogador.muralha_ghost == null)

	# 2) tiro acerta a parede: dano azul e vida descontada (com MURO desligado, uma arma volta para a mão)
	for i in jogador.weapons.size():
		if jogador.weapons[i] != null and not (jogador.weapons[i] as WeaponConfig).punho:
			jogador.pegar_do_slot(i)
			break
	var parede: Muralha = jogador.muralhas[0]
	var textos: Array = []
	jogador.parede_atingida.connect(func(pos: Vector2, texto: String) -> void: textos.append(texto))
	var vida_antes := 0.0
	for m in jogador.muralhas:
		vida_antes += (m as Muralha).hp
	jogador.fire_cd = 0.0
	jogador.reloading = false
	jogador._try_fire()
	await _quadros(2)
	var vida_depois := 0.0
	for m in jogador.muralhas:
		vida_depois += (m as Muralha).hp
	_check("tiro na parede tira vida", vida_depois < vida_antes, "vida %.1f -> %.1f" % [vida_antes, vida_depois])
	_check("tiro na parede mostra o dano em azul", textos.size() == 1 and str(textos[0]) == str(int(jogador.weapon.damage)), "textos=%s" % str(textos))

	# 3) a parede quebra quando a vida acaba e sai da lista do jogador
	parede.take_damage(parede.hp)      # tira toda a vida de uma vez
	await _quadros(2)
	_check("parede sem vida sai da lista", not jogador.muralhas.has(parede), "lista=%d" % jogador.muralhas.size())
	_check("parede sem vida perde a colisão", parede.find_children("*", "StaticBody3D", true, false).all(func(b: Node) -> bool: return (b as StaticBody3D).collision_layer == 0))

	# 4) rampa de 80° encostada na parede, ao lado da janela (corpo sólido com a forma da cunha)
	var parede2: Muralha = jogador.muralhas[1]
	var rampa_ok := false
	for n in parede2.find_children("*", "CollisionShape3D", true, false):
		if (n as CollisionShape3D).shape is ConvexPolygonShape3D:
			rampa_ok = true
	_check("rampa ao lado da janela tem colisão", rampa_ok)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
