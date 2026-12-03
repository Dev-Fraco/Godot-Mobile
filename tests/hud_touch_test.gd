extends SceneTree
## Teste (headless): cada botão do HUD recebe toque no centro, emite press/release e muda o estado do jogador.
## Rodar: godot --headless --path . -s res://tests/hud_touch_test.gd

var _failed := 0
var _events: Array = []
var _config_hits := 0


func _initialize() -> void:
	_run()


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


const PHONE := Vector2(1560, 720)   # celular em paisagem (2340x1080): a lógica de toque recebe esse tamanho


func _touch(hud: Hud, pos: Vector2, pressed: bool, idx: int = 0) -> void:
	if pressed:
		hud._press(idx, pos, PHONE)
	else:
		hud._release(idx)


func _run() -> void:
	DirAccess.remove_absolute(Hud.LAYOUT_FILE)   # posições padrão (sem layout salvo de outro teste)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	var player: Player = null
	var hud: Hud = null
	for c in main.get_children():
		if c is Player:
			player = c
		if c is CanvasLayer:
			hud = c.get_child(0) as Hud
	_check("jogador e HUD criados", player != null and hud != null)
	if player == null or hud == null:
		quit(1)
		return
	hud.button_changed.connect(func(id: String, down: bool) -> void: _events.append([id, down]))
	for c in hud.config_requested.get_connections():
		hud.config_requested.disconnect(c["callable"])   # sem trocar de cena no teste
	hud.config_requested.connect(func() -> void: _config_hits += 1)
	var size := PHONE

	# 1. todo botão recebe o toque no centro e solta
	var missing := []
	for b in Hud.BUTTONS:
		var id: String = b[0]
		if id == "estante":
			continue            # ARSENAL só aparece perto da estante (testado abaixo)
		if id == "aim" and not hud._button_visible("aim"):
			continue            # MIRAR some com espingarda e pistola na mão: é testado mais abaixo, com o rifle
		_events.clear()
		var pos := hud._center(id, size)
		if id == "ping":
			# PING abre o menu de marcação (não emite toque de botão); um toque fora do painel fecha o menu
			_touch(hud, pos, true)
			_touch(hud, pos, false)
			if not hud._ping_aberto:
				missing.append(id)
			_touch(hud, Vector2(4.0, 4.0), true)
			_touch(hud, Vector2(4.0, 4.0), false)
			if hud._ping_aberto:
				missing.append("ping (não fecha)")
			continue
		_touch(hud, pos, true)
		_touch(hud, pos, false)
		var got_down := _events.has([id, true])
		var got_up := _events.has([id, false])
		if id == "config":
			# AJUSTES não é botão de jogo: abre a configuração
			if _config_hits == 0:
				missing.append(id)
		elif not (got_down and got_up):
			missing.append(id)
	_check("todos os botões do HUD recebem toque (AJUSTES abre a configuração)", missing.is_empty(), "sem resposta: %s" % str(missing))

	# PING: o menu escolhe o tipo com um toque no chip (DEFENDER) e fecha com um toque fora do painel.
	# (A marca em si precisa do mapa e do jogador: ela é testada no mapa real e nas capturas.)
	var r: Dictionary = hud._ping_rects(size)
	hud._press(77, hud._center("ping", size), size)
	hud._release(77)
	hud._press(78, (r["tipos"][1] as Rect2).get_center(), size)
	hud._release(78)
	_check("PING: toque no tipo escolhe o tipo e mantém o menu aberto", hud._ping_tipo == "DEFENDER" and hud._ping_aberto,
		"tipo=%s aberto=%s" % [hud._ping_tipo, str(hud._ping_aberto)])
	hud._press(79, Vector2(4.0, 4.0), size)
	hud._release(79)
	_check("PING: toque fora do painel fecha o menu", not hud._ping_aberto)

	# 1b. ARSENAL: só aparece perto da estante de amostras, e tocar nele pede o arsenal
	var origem := player.global_position
	player.global_position = Vector3(-20.0, 0.0, 0.0)
	_check("ARSENAL some longe da estante", not hud._button_visible("estante"))
	player.global_position = Vector3(-37.2, 0.0, 0.0)
	_check("ARSENAL aparece encostado na estante", hud._button_visible("estante"))
	var pediu := [false]
	var ligacao := func() -> void: pediu[0] = true
	player.arsenal_pedido.connect(ligacao)
	var p_estante := hud._center("estante", size)
	_touch(hud, p_estante, true)
	_touch(hud, p_estante, false)
	_check("ARSENAL pede o arsenal ao tocar", pediu[0])
	player.arsenal_pedido.disconnect(ligacao)
	player.global_position = origem

	# 2. efeito de cada botão no jogador (o passo 1 já apertou tudo: zera o estado antes)
	_events.clear()
	player.aim_on = false
	player.set_posture(0)
	player._inhale_t = 0.0
	player.inhalers = 2
	player.reloading = false
	player.cam_rig.freelook = false
	player.fire_held = false
	player.sprint_held = false
	player.sprint_toggle = false
	var c := hud._center("crouch", size)
	_touch(hud, c, true); _touch(hud, c, false)
	_check("AGACHAR agacha", player.posture_state == 1)
	_touch(hud, c, true); _touch(hud, c, false)
	_check("AGACHAR de novo levanta", player.posture_state == 0)

	var p := hud._center("prone", size)
	_touch(hud, p, true); _touch(hud, p, false)
	_check("DEITAR deita", player.posture_state == 2)
	_touch(hud, p, true); _touch(hud, p, false)
	_check("DEITAR de novo levanta", player.posture_state == 0)

	# MIRAR só existe com uma arma que tem mira (o rifle): espingardas e pistolas não têm, e o botão some
	player.equipar(load("res://resources/armas/rifle_assalto.tres"))
	player.aim_on = false
	var a := hud._center("aim", size)
	_touch(hud, a, true); _touch(hud, a, false)
	_check("MIRAR liga a mira", player.aim_on)
	_touch(hud, a, true); _touch(hud, a, false)
	_check("MIRAR de novo desliga a mira", not player.aim_on)

	# slots: o clique troca a arma do slot com a da mão (a da mão vai para o slot)
	var antes_da_mao: WeaponConfig = player.weapon
	var na_direita: WeaponConfig = player.weapons[Player.SLOT_DIREITA]
	var sl := hud._center("arma3", size)
	_touch(hud, sl, true); _touch(hud, sl, false)
	_check("slot da direita troca a arma da mão pela do slot", player.weapon == na_direita)
	_check("a arma da mão vai para o slot da direita", player.weapons[Player.SLOT_DIREITA] == antes_da_mao)
	var antes_da_mao2: WeaponConfig = player.weapon
	var na_esquerda: WeaponConfig = player.weapons[Player.SLOT_ESQUERDA]
	var sl1 := hud._center("arma1", size)
	_touch(hud, sl1, true); _touch(hud, sl1, false)
	_check("slot da esquerda troca a arma da mão pela do slot", player.weapon == na_esquerda or (na_esquerda == null and player.weapon == antes_da_mao2))
	_check("a arma da mão vai para o slot da esquerda", na_esquerda == null or player.weapons[Player.SLOT_ESQUERDA] == antes_da_mao2)

	player.equipar(load("res://resources/armas/rifle_assalto.tres"))   # a arma da mão mudou nos toques acima
	player.mag = 5
	var rl := hud._center("reload", size)
	_touch(hud, rl, true); _touch(hud, rl, false)
	_check("RECARGA começa a recarregar", player.reloading)

	var inh := hud._center("inhaler", size)
	var inh0 := player.inhalers
	_touch(hud, inh, true); _touch(hud, inh, false)
	_check("INAL gasta um inalador", player.inhalers == inh0 - 1)

	var kit := hud._center("medkit", size)
	_touch(hud, kit, true)
	_check("KIT segurado marca o uso do kit", player.medkit_held)
	_touch(hud, kit, false)
	_check("KIT solto para o uso", not player.medkit_held)

	var fl := hud._center("freelook", size)
	_touch(hud, fl, true)
	_check("OLHO segurado ativa a olhadinha", player.cam_rig.freelook)
	_touch(hud, fl, false)
	_check("OLHO solto volta", not player.cam_rig.freelook)

	# a varredura acima deixa a prévia da muralha ligada (ATIRAR confirma a prévia): zera antes
	if player.muralha_ghost != null:
		player.muralha_ghost.queue_free()
		player.muralha_ghost = null
	var g := hud._center("gel", size)
	_touch(hud, g, true); _touch(hud, g, false)
	_check("MURO liga a prévia da muralha", player.muralha_ghost != null)
	_touch(hud, g, true); _touch(hud, g, false)
	_check("MURO de novo cancela a prévia", player.muralha_ghost == null)
	if player.muralha_ghost != null:
		player.muralha_ghost.queue_free()
		player.muralha_ghost = null

	var sp := hud._center("sprint", size)
	_touch(hud, sp, true); _touch(hud, sp, false)
	_check("CORRER liga (toque solto não desliga)", player.sprint_held)
	_touch(hud, sp, true); _touch(hud, sp, false)
	_check("CORRER de novo desliga", not player.sprint_held)

	var fi := hud._center("fire", size)
	_touch(hud, fi, true)
	_check("ATIRAR segurado mantém o tiro", player.fire_held)
	_touch(hud, fi, false)
	_check("ATIRAR solto para", not player.fire_held)

	var j := hud._center("jump", size)
	_touch(hud, j, true); _touch(hud, j, false)
	_check("PULAR pede o pulo", player.jump_pending or player.velocity.y > 0.0)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)


func _count_gel(main: Node) -> int:
	var n := 0
	for c in main.get_children():
		if c.has_meta("gel"):
			n += 1
	return n
