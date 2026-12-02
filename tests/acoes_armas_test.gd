extends SceneTree
## Teste (headless): atraso de 0,3 s da Desert Eagle; snipers só atiram com a mira aberta e recarregam depois de
## cada tiro; PUNHO = sem arma (não atira, corre 20% mais rápido); clicar num slot troca a arma da mão e fecha a
## prévia da muralha; espingardas acertam o bot de perto; distância escrita em cima do bot.
## Rodar: godot --headless --path . -s res://tests/acoes_armas_test.gd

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
		await process_frame


## Aponta o eixo da câmera (não o do corpo) para o alvo, em poucas iterações.
func _mira(jog: Player, alvo: Vector3) -> void:
	for k in 8:
		jog.cam_rig._process(0.016)
		var cam := jog.cam_rig.camera
		var dir := (alvo - cam.global_position).normalized()
		var fwd := -cam.global_transform.basis.z
		jog.cam_rig.yaw += angle_difference(atan2(-fwd.x, -fwd.z), atan2(-dir.x, -dir.z))
		jog.cam_rig.pitch = -asin(dir.y)
		await process_frame


## Índice do slot (0 a 2) que tem uma arma de verdade (ou o PUNHO, se punho=true); -1 se não há.
func _slot_com(jog: Player, punho: bool) -> int:
	for i in jog.weapons.size():
		var w := jog.weapons[i] as WeaponConfig
		if w != null and w.punho == punho:
			return i
	return -1


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var jog: Player = null
	var bot: Dummy = null
	for c in main.get_children():
		if c is Player:
			jog = c
		if c is Dummy:
			bot = c
	if jog == null or bot == null:
		print("FALHA sem jogador ou bot")
		quit(1)
		return
	jog.set_physics_process(false)
	jog.global_position = Vector3(0.0, 0.0, 6.0)
	await _quadros(3)

	# 1) Desert Eagle: o primeiro tiro só sai depois de 0,3 s com o gatilho apertado
	jog.equipar(load("res://resources/armas/pistola_completa.tres"))
	jog.fire_cd = 0.0
	jog.reloading = false
	jog._gatilho_t = 0.2
	var antes := jog.shots_fired
	jog._try_fire()
	_check("Desert Eagle: 0,2 s apertada, ainda não atira", jog.shots_fired == antes)
	jog._gatilho_t = 0.31
	jog._try_fire()
	_check("Desert Eagle: 0,31 s apertada, atira", jog.shots_fired == antes + 1)

	# 2) snipers: só atiram com a mira aberta; depois do tiro a mira fecha e a arma recarrega
	for arquivo in ["res://resources/armas/sniper.tres", "res://resources/armas/sniper_material.tres"]:
		var arma := load(arquivo) as WeaponConfig
		jog.equipar(arma)
		jog.aim_on = false
		jog.fire_cd = 0.0
		jog.reloading = false
		jog._gatilho_t = 10.0
		antes = jog.shots_fired
		jog._try_fire()
		_check("%s: sem mira não atira" % arma.weapon_name, jog.shots_fired == antes)
		jog.aim_on = true
		jog._try_fire()
		_check("%s: com a mira aberta atira" % arma.weapon_name, jog.shots_fired == antes + 1)
		_check("%s: depois do tiro a mira fecha e recarrega" % arma.weapon_name, not jog.aim_on and jog.reloading)
		jog.fire_cd = 0.0
		jog._gatilho_t = 10.0
		jog.aim_on = true
		jog._try_fire()        # ainda recarregando: não pode atirar
		_check("%s: sem recarregar não atira de novo" % arma.weapon_name, jog.shots_fired == antes + 1 and jog.reloading)

	# 3) PUNHO (sem arma): não atira nem recarrega, e corre 20% mais rápido
	var slot_punho := _slot_com(jog, true)
	_check("o punho existe num slot da HUD", slot_punho >= 0)
	jog.pegar_do_slot(slot_punho)
	_check("PUNHO: sem arma na mão", jog.sem_arma())
	jog.fire_cd = 0.0
	jog.reloading = false
	jog._gatilho_t = 10.0
	jog.aim_on = false
	antes = jog.shots_fired
	jog._try_fire()
	_check("PUNHO: não atira", jog.shots_fired == antes)
	jog.mag = 0
	jog.start_reload()
	_check("PUNHO: não recarrega", not jog.reloading)
	var normal := jog.posture.sprint_speed
	_check("PUNHO: corrida 20% mais rápida", absf(jog.velocidade_corrida() - normal * 1.2) < 0.001,
		"%.2f x %.2f" % [jog.velocidade_corrida(), normal])
	jog.swap_weapon()
	_check("trocar sai do punho para uma arma", not jog.sem_arma())
	_check("com arma: velocidade normal", absf(jog.velocidade_corrida() - normal) < 0.001)

	# 4) clicar num slot com a prévia da muralha aberta: fecha a prévia e troca a arma da mão
	var slot_arma := _slot_com(jog, false)
	_check("há um slot com arma", slot_arma >= 0)
	jog.on_button("gel", true)
	_check("prévia da muralha ligada", jog.muralha_ghost != null)
	var destino: WeaponConfig = jog.weapons[slot_arma]
	var antes_da_mao: WeaponConfig = jog.weapon
	jog.on_button("arma%d" % (slot_arma + 1), true)
	_check("clicar num slot fecha a prévia da muralha", jog.muralha_ghost == null)
	_check("clicar no slot põe a arma dele na mão", jog.weapon == destino)
	_check("a arma que estava na mão vai para o slot", jog.weapons[slot_arma] == antes_da_mao)
	jog.on_button("arma%d" % (_slot_com(jog, true) + 1), true)
	_check("clicar no slot do punho fica sem arma", jog.sem_arma())

	# 5) espingardas acertam o bot a 5 m (pelo menos um pellet em média por tiro); alcance e mira: espingarda_alcance_test
	for arquivo in ["res://resources/armas/espingarda_automatica.tres", "res://resources/armas/espingarda_bomba.tres"]:
		var arma := load(arquivo) as WeaponConfig
		jog.equipar(arma)
		jog.aim_on = false
		jog.global_position = Vector3(bot.global_position.x, 0.0, bot.global_position.z + 5.0)
		await _mira(jog, bot.global_position + Vector3(0, 1.2, 0))
		var pellets := 0
		for k in 10:
			jog.fire_cd = 0.0
			jog.reloading = false
			jog.mag = 99
			jog._gatilho_t = 10.0
			var acertos: int = bot.hits_taken
			jog._try_fire()
			pellets += bot.hits_taken - acertos
		var media := float(pellets) / 10.0
		_check("%s: acerta o bot a 5 m" % arma.weapon_name, media >= 1.0, "média=%.1f pellets/tiro" % media)

	# 6) distância escrita em cima do bot
	jog.global_position = Vector3(bot.global_position.x, 0.0, bot.global_position.z + 12.3)
	await _quadros(3)
	var esperado := "%d m" % roundi(bot.global_position.distance_to(jog.global_position))
	_check("bot mostra a distância do jogador", bot._rotulo.text == esperado, "texto='%s' esperado='%s'" % [bot._rotulo.text, esperado])

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
