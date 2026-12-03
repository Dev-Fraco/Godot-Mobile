extends SceneTree
## Teste (headless): o travamento magnético tem cone de 10 graus (antes 2,5) e puxa a mira com o dobro da força
## (a 60 FPS, 20% do erro por quadro; antes 10%).
## Rodar: godot --headless --path . -s res://tests/travamento_test.gd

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


## Aponta o eixo da câmera para o alvo, em poucas iterações.
func _mira(jog: Player, alvo: Vector3) -> void:
	for k in 8:
		jog.cam_rig._process(0.016)
		var cam := jog.cam_rig.camera
		var dir := (alvo - cam.global_position).normalized()
		var fwd := -cam.global_transform.basis.z
		jog.cam_rig.yaw += angle_difference(atan2(-fwd.x, -fwd.z), atan2(-dir.x, -dir.z))
		jog.cam_rig.pitch = -asin(dir.y)
		await process_frame


## Ângulo, em graus, entre o eixo da câmera e o torso do alvo (depois de atualizar a câmera).
func _erro_graus(jog: Player, alvo: Vector3) -> float:
	jog.cam_rig._process(0.016)
	var cam := jog.cam_rig.camera
	var dir := (alvo - cam.global_position).normalized()
	var fwd := -cam.global_transform.basis.z
	return rad_to_deg(fwd.angle_to(dir))


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var jog: Player = null
	var bot: Dummy = null
	for c in main.find_children("*", "", true, false):
		if c is Player:
			jog = c
		if c is Dummy:
			bot = c
	if jog == null or bot == null:
		print("FALHA cena sem jogador ou bot")
		quit(1)
		return
	await _quadros(20)
	jog.global_position = Vector3(bot.global_position.x, 0.0, bot.global_position.z + 12.0)
	jog.cam_rig.yaw = 0.0          # câmera reta: a frente é -Z
	jog.cam_rig.pitch = 0.0
	await _quadros(10)

	_check("cone do travamento de 10 graus", absf(rad_to_deg(Player.ASSIST_CONE) - 10.0) < 0.01,
		"%.3f graus" % rad_to_deg(Player.ASSIST_CONE))

	# posiciona o bot de lado, a um ângulo conhecido da frente da câmera (a câmera fica no ombro, então mede-se a câmera)
	jog.cam_rig._process(0.016)
	var cam := jog.cam_rig.camera
	var distancia := cam.global_position.z - bot.global_position.z

	# 1) ~7 graus fora do centro: dentro do cone novo (o antigo, de 2,5, não pegava)
	bot.global_position.x = cam.global_position.x + distancia * tan(deg_to_rad(7.0))
	var alvo := bot.torso_position()
	var erro := _erro_graus(jog, alvo)
	_check("alvo a ~7 graus do centro", erro > 6.0 and erro < 8.5, "%.2f graus" % erro)
	jog.fire_held = true
	jog.fire_main_held = true     # o ímã só liga com o botão ATIRAR (o TIRO não puxa a mira)
	jog._aim_assist(0.0)
	_check("trava a 7 graus do centro", jog.locked)

	# 1b) entrada: logo ao apertar atirar, o ímã quase não puxa (ele entra em 0,3 s, sem o salto de antes)
	cam = jog.cam_rig.camera
	var dir0 := (alvo - cam.global_position).normalized()
	var want0 := atan2(-dir0.x, -dir0.z)
	var erro0 := absf(angle_difference(jog.cam_rig.yaw, want0))
	jog._ima_t = 0.0
	jog._aim_assist(1.0 / 60.0)
	var erro1 := absf(angle_difference(jog.cam_rig.yaw, want0))
	var puxou0 := 1.0 - erro1 / erro0
	_check("no primeiro quadro o ímã puxa menos de 2%", puxou0 < 0.02, "puxou %.2f%%" % (puxou0 * 100.0))

	# 2) força do ímã: uma parte do erro é puxada por quadro (a 60 FPS deve ser 20%)
	cam = jog.cam_rig.camera
	var dir2 := (alvo - cam.global_position).normalized()
	var want_yaw := atan2(-dir2.x, -dir2.z)
	jog._ima_t = 1.0      # depois de 0,3 s com o gatilho apertado, o ímã está com força total
	var antes := absf(angle_difference(jog.cam_rig.yaw, want_yaw))
	jog._aim_assist(1.0 / 60.0)
	var depois := absf(angle_difference(jog.cam_rig.yaw, want_yaw))
	var fracao := 1.0 - depois / antes
	_check("ímã puxa 20% do erro por quadro a 60 FPS", absf(fracao - 0.2) < 0.02, "puxou %.1f%%" % (fracao * 100.0))

	# 3) ~12 graus fora do centro: fora do cone novo, não trava
	jog.cam_rig.yaw = 0.0
	jog.cam_rig.pitch = 0.0
	jog.cam_rig._process(0.016)
	cam = jog.cam_rig.camera
	distancia = cam.global_position.z - bot.global_position.z
	bot.global_position.x = cam.global_position.x + distancia * tan(deg_to_rad(12.0))
	alvo = bot.torso_position()
	jog.locked = false
	jog._aim_assist(0.0)
	_check("não trava a ~12 graus (fora do cone de 10)", not jog.locked, "erro=%.2f" % _erro_graus(jog, alvo))

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
