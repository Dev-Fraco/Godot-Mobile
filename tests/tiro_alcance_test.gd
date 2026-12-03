extends SceneTree
## Teste (headless): (1) o botão TIRO atira sem mexer na câmera: arrasto não gira a câmera e o TIRO não trava a mira;
## o ATIRAR continua com arrasto e ímã; os dois juntos seguram o tiro até soltar o último.
## (2) O ímã não gruda em alvo atrás de parede: com parede entre a câmera e o alvo, o ATIRAR não trava; sem ela, trava.
## (3) Armas sem alcance efetivo acertam a distância do mapa (raio de ALCANCE_TIRO): alvo a 200 m e a 500 m acertam;
## a espingarda continua sem acertar longe. (4) O pontinho do tiro não fica no ar por mais de TEMPO_MAX.
## Rodar: godot --headless --path . -s res://tests/tiro_alcance_test.gd

var _failed := 0
const PHONE := Vector2(1560, 720)   # celular em paisagem: o mesmo tamanho dos testes de toque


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


func _run() -> void:
	DirAccess.remove_absolute(Hud.LAYOUT_FILE)   # posições padrão (sem layout salvo de outro teste)
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var jog: Player = null
	var bot: Dummy = null
	var hud: Hud = null
	for c in main.find_children("*", "", true, false):
		if c is Player:
			jog = c
		if c is Dummy:
			bot = c
		if c is Hud:
			hud = c
	if jog == null or bot == null or hud == null:
		print("FALHA cena sem jogador, bot ou HUD")
		quit(1)
		return
	await _quadros(20)
	bot.hits_taken = 0

	# ---------- 1) botão TIRO ----------
	var tiro_pos := hud._center("tiro", PHONE)
	var fire_pos := hud._center("fire", PHONE)
	_check("TIRO existe e aparece na mira", hud._button_visible("tiro") and Hud.BUTTONS.any(func(b): return b[0] == "tiro"))

	hud._press(3, tiro_pos, PHONE)
	_check("TIRO segurado liga o tiro", jog.fire_held and jog.tiro_held)
	_check("TIRO não liga o ímã (ATIRAR não está apertado)", not jog.fire_main_held)
	hud._release(3)
	_check("TIRO solto para o tiro", not jog.fire_held and not jog.tiro_held)

	# arrasto com o dedo no TIRO não gira a câmera
	jog.cam_rig.yaw = 0.3
	jog.cam_rig.pitch = 0.1
	var yaw0: float = jog.cam_rig.yaw
	var pitch0: float = jog.cam_rig.pitch
	hud._press(4, tiro_pos, PHONE)
	for k in 6:
		hud._drag(4, tiro_pos + Vector2(20, -10), Vector2(60, -30), PHONE)
	hud._release(4)
	_check("arrasto no TIRO não mexe na câmera",
		absf(jog.cam_rig.yaw - yaw0) < 0.000001 and absf(jog.cam_rig.pitch - pitch0) < 0.000001,
		"yaw %.4f->%.4f pitch %.4f->%.4f" % [yaw0, jog.cam_rig.yaw, pitch0, jog.cam_rig.pitch])

	# controle: o mesmo arrasto no ATIRAR gira a câmera (senão o teste acima não provaria nada)
	hud._press(5, fire_pos, PHONE)
	for k in 6:
		hud._drag(5, fire_pos + Vector2(20, -10), Vector2(60, -30), PHONE)
	hud._release(5)
	_check("controle: arrasto no ATIRAR gira a câmera", absf(jog.cam_rig.yaw - yaw0) > 0.001 or absf(jog.cam_rig.pitch - pitch0) > 0.001)

	# ---------- 2) ímã: só o ATIRAR trava, e não gruda em alvo atrás de parede ----------
	# alvo ~7° fora do centro, dentro do cone (a distância é medida a partir da câmera, que fica no ombro)
	jog.global_position = Vector3(bot.global_position.x, 0.0, bot.global_position.z + 12.0)
	jog.cam_rig.yaw = 0.0
	jog.cam_rig.pitch = 0.0
	await _quadros(10)
	jog.cam_rig._process(0.016)
	var cam := jog.cam_rig.camera
	var distancia := cam.global_position.z - bot.global_position.z
	bot.global_position.x = cam.global_position.x + distancia * tan(deg_to_rad(7.0))
	await _quadros(3)

	hud._press(6, tiro_pos, PHONE)
	await _quadros(4)
	_check("TIRO não trava a mira no alvo", not jog.locked, "locked=%s" % str(jog.locked))
	hud._release(6)
	await _quadros(2)

	hud._press(7, fire_pos, PHONE)
	await _quadros(4)
	_check("controle: ATIRAR trava a mira no alvo a 7° (sem parede)", jog.locked)
	# travado, um arrasto pequeno para cima mexe a câmera inteira (antes o atrito comia 75% dele)
	var pitch_antes: float = jog.cam_rig.pitch
	var escala: float = jog._settings().deg_per_axis("sens_y", jog.current_sens_key())
	jog.on_fire_drag(Vector2(0.0, -4.0), 1.0 / 60.0)
	var andou: float = jog.cam_rig.pitch - pitch_antes
	_check("travado, arrasto de 4 px para cima mexe a câmera inteira",
		absf(andou - deg_to_rad(-4.0 * escala)) < 0.00001,
		"andou %.5f, esperado %.5f" % [andou, deg_to_rad(-4.0 * escala)])
	hud._release(7)
	await _quadros(2)

	# parede de concreto entre a câmera e o alvo: o ATIRAR não pode travar atrás dela
	var parede := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(10.0, 4.0, 0.5)
	forma.shape = caixa
	parede.add_child(forma)
	parede.position = Vector3(jog.global_position.x, 2.0, jog.global_position.z - 6.0)
	main.add_child(parede)
	await _quadros(3)
	hud._press(8, fire_pos, PHONE)
	await _quadros(4)
	_check("ATIRAR com alvo atrás de parede não trava", not jog.locked, "locked=%s" % str(jog.locked))
	hud._release(8)
	parede.queue_free()
	await _quadros(3)
	hud._press(9, fire_pos, PHONE)
	await _quadros(4)
	_check("parede removida: ATIRAR volta a travar", jog.locked)
	hud._release(9)
	await _quadros(2)

	# os dois juntos: solta um, o outro continua atirando
	hud._press(10, fire_pos, PHONE)
	hud._press(11, tiro_pos, PHONE)
	hud._release(10)
	_check("ATIRAR solto com TIRO ainda apertado: continua atirando", jog.fire_held and not jog.fire_main_held and jog.tiro_held)
	hud._release(11)
	_check("os dois soltos: para", not jog.fire_held and not jog.tiro_held and not jog.fire_main_held)

	# ---------- 3) alcance ----------
	_check("alcance do tiro: pelo menos 500 m", Player.ALCANCE_TIRO >= 500.0, str(Player.ALCANCE_TIRO))
	var rifle := load("res://resources/armas/rifle_assalto.tres") as WeaponConfig
	var pump := load("res://resources/armas/espingarda_bomba.tres") as WeaponConfig
	cam = jog.cam_rig.camera
	var alto := bot.torso_position() + Vector3(0, 200.0, 0)    # 200 m acima do bot, raio para baixo
	var alto500 := bot.torso_position() + Vector3(0, 500.0, 0)

	jog.equipar(rifle)
	bot.hits_taken = 0
	jog._projetil(alto, alto + Vector3.DOWN * 150.0, cam)
	_check("controle: raio de 150 m (o antigo limite) não acerta a 200 m", bot.hits_taken == 0, str(bot.hits_taken))
	jog._projetil(alto, alto + Vector3.DOWN * Player.ALCANCE_TIRO, cam)
	_check("rifle acerta alvo a 200 m", bot.hits_taken == 1, str(bot.hits_taken))
	jog._projetil(alto500, alto500 + Vector3.DOWN * Player.ALCANCE_TIRO, cam)
	_check("rifle acerta alvo a 500 m", bot.hits_taken == 2, str(bot.hits_taken))

	jog.equipar(pump)
	bot.hits_taken = 0
	for i in 20:
		jog._projetil(alto, alto + Vector3.DOWN * Player.ALCANCE_TIRO, cam)
	_check("espingarda: nenhum projétil a 200 m (chance zero além de 11 m)", bot.hits_taken == 0, str(bot.hits_taken))

	# ---------- 4) pontinho do tiro ----------
	_check("pontinho: tiro de 1 km dura no máximo TEMPO_MAX", Tracer.duracao(1000.0) <= Tracer.TEMPO_MAX + 0.0001,
		str(Tracer.duracao(1000.0)))
	_check("pontinho: tiro curto mantém a velocidade de sempre", absf(Tracer.duracao(100.0) - 100.0 / Tracer.VELOCIDADE) < 0.001)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
