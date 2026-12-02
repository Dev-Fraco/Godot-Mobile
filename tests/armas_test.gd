extends SceneTree
## Teste (headless): as dez armas do pacote funcionam: carregam, têm modelo e ícone, equipam no slot certo,
## atiram e acertam o bot, aparecem como amostras na estante e o painel do arsenal lista e equipa todas.
## Rodar: godot --headless --path . -s res://tests/armas_test.gd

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
	var armas := WeaponConfig.catalogo()
	_check("catálogo com as 10 armas", armas.size() == 10, str(armas.size()))
	var nomes := {}
	var dados_ok := true
	var modelos_ok := true
	for n in armas:
		var cfg := n as WeaponConfig
		if cfg == null or cfg.model == null or cfg.icon == null or cfg.damage <= 0.0 or cfg.fire_interval <= 0.0 or cfg.magazine <= 0:
			dados_ok = false
			continue
		nomes[cfg.weapon_name] = true
		var inst := cfg.model.instantiate()
		if inst.find_children("*", "MeshInstance3D", true, false).is_empty():
			modelos_ok = false
		inst.free()
	_check("cada arma tem modelo, ícone e atributos válidos", dados_ok)
	_check("cada modelo tem malha visível", modelos_ok)
	_check("nomes diferentes entre as armas", nomes.size() == 10, str(nomes.size()))

	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var jogador: Player = null
	var estante: Prateleira = null
	var bot: Dummy = null
	for c in main.get_children():
		if c is Player:
			jogador = c
		if c is Prateleira:
			estante = c
		if c is Dummy:
			bot = c
	_check("cena com jogador, estante e bot", jogador != null and estante != null and bot != null)
	if jogador == null or estante == null or bot == null:
		quit(1)
		return
	await process_frame
	await process_frame

	# amostras: uma por arma, em cima das chapas da estante
	var amostras := estante.get_node_or_null("Amostras")
	_check("estante mostra as 10 armas e as 3 miras como amostras", amostras != null and amostras.get_child_count() == 13,
		"%d" % (amostras.get_child_count() if amostras != null else -1))

	# proximidade da estante
	jogador.global_position = Vector3(0.0, 0.0, 12.0)
	_check("longe da estante: nenhuma por perto", jogador.estante_proxima() == null)
	jogador.global_position = Vector3(-37.2, 0.0, 0.0)
	_check("encostado na estante: ela é a próxima", jogador.estante_proxima() == estante)

	# equipar: a arma vai para a mão; a pistola vai para o slot da direita; o rifle da mão vai para o slot da sua categoria
	var batalha := armas[6] as WeaponConfig      # Scar
	var completa := armas[1] as WeaponConfig     # Desert Eagle
	jogador.equipar(batalha)
	_check("rifle equipado na mão", jogador.weapon.weapon_name == "Scar")
	_check("rifle entra com pente e reserva cheios", jogador.mag == 32 and jogador.reserve == 100, "%d/%d" % [jogador.mag, jogador.reserve])
	jogador.equipar(completa)
	_check("pistola equipada na mão", jogador.weapon.weapon_name == "Desert Eagle")
	var indice_rifle := -1
	for i in jogador.weapons.size():
		if jogador.weapons[i] != null and (jogador.weapons[i] as WeaponConfig).weapon_name == "Scar":
			indice_rifle = i
	_check("rifle guardado num slot ao trocar", indice_rifle >= 0)
	jogador.pegar_do_slot(indice_rifle)
	_check("munição do rifle guardada ao trocar", jogador.ammo_da_mao() == [32, 100], str(jogador.ammo_da_mao()))

	# mira no peito do bot, 6 m à frente: a câmera (no ombro) precisa ficar alinhada com o bot
	var bot_pos := bot.global_position
	jogador.global_position = Vector3(bot_pos.x, 0.0, bot_pos.z + 6.0)
	var d := bot_pos - jogador.global_position
	jogador.cam_rig.yaw = atan2(-d.x, -d.z)
	jogador.cam_rig.pitch = 0.0
	await _quadros(2)
	jogador.global_position.x -= jogador.cam_rig.camera.global_position.x - bot_pos.x
	await _quadros(2)
	# ajusta o pitch até a direção da câmera apontar para o peito (1,2 m), medindo a inclinação real
	var y0 := -jogador.cam_rig.camera.global_transform.basis.z.y
	jogador.cam_rig.pitch = 0.1
	await _quadros(2)
	var y1 := -jogador.cam_rig.camera.global_transform.basis.z.y
	var alvo_y := (1.2 - jogador.cam_rig.camera.global_position.y) / 6.0
	jogador.cam_rig.pitch = 0.1 * (alvo_y - y0) / (y1 - y0)
	await _quadros(2)
	for n in armas:
		var cfg := n as WeaponConfig
		jogador.equipar(cfg)
		await process_frame
		var suporte := jogador._anim._gun_holder as Node3D
		var na_mao := suporte != null and suporte.get_child_count() > 0
		var cano: Vector3 = jogador._anim.muzzle_position()
		var a_frente := cano.distance_to(suporte.global_position) > 0.1
		_check("%s: modelo preso na mão e cano na frente" % cfg.weapon_name, na_mao and a_frente)
		var antes_tiros := jogador.shots_fired
		var acertos_antes := bot.hits_taken
		jogador.fire_cd = 0.0
		jogador.reloading = false
		jogador._gatilho_t = 10.0      # gatilho apertado há tempo (passa o atraso inicial da Magnum)
		jogador.aim_on = cfg.exige_mira     # sniper só atira com a mira aberta
		jogador._try_fire()
		_check("%s: atira" % cfg.weapon_name, jogador.shots_fired == antes_tiros + 1)
		# espingarda solta vários projéteis, espalhados: em cinco tiros basta acertar pelo menos um
		for k in 5:
			jogador.fire_cd = 0.0
			jogador.reloading = false
			jogador.mag = 99
			jogador._gatilho_t = 10.0
			jogador._try_fire()
		_check("%s: acerta o bot" % cfg.weapon_name, bot.hits_taken >= acertos_antes + 1, "acertos=%d" % bot.hits_taken)

	# painel do arsenal: lista as dez armas e equipa a escolhida
	var painel := ArsenalPainel.new()
	root.add_child(painel)
	painel.montar(armas + ScopeConfig.catalogo())
	var botoes := painel.find_children("*", "Button", true, false)
	_check("painel lista as 10 armas e as 3 miras (mais EQUIPAR e FECHAR)", botoes.size() == 15, "botões=%d" % botoes.size())
	var escolhida := [null]
	painel.arma_escolhida.connect(func(a: WeaponConfig) -> void: escolhida[0] = a)
	var fechado := [false]
	painel.fechado.connect(func() -> void: fechado[0] = true)
	painel._mostrar(armas[8] as WeaponConfig)      # G3-Sniper
	painel._escolher()
	_check("EQUIPAR devolve a arma escolhida e fecha", escolhida[0] != null and (escolhida[0] as WeaponConfig).weapon_name == "G3-Sniper" and fechado[0])
	jogador.equipar(escolhida[0] as WeaponConfig)
	_check("arma escolhida no arsenal vai para a mão", jogador.weapon.weapon_name == "G3-Sniper")
	_check("sniper vem com a mira 8x montada", jogador.weapon.mira_atual == 4 and jogador.sight_index == 4, "mira=%d" % jogador.weapon.mira_atual)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
