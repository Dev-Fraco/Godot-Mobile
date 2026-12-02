extends SceneTree
## Teste (headless): paredes empilháveis (0,40 m), rampa de 60° por dentro da curva, parede na mão sem arma,
## pedaços que caem da parede, pulo pela janela (e a janela abre), no ar o pulo segue em linha reta e o corpo não
## segue a câmera, andar a 2,6 m/s, borda da foto da mira 8x transparente, slots de arma clicáveis mirando.
## Rodar: godot --headless --path . -s res://tests/parede_janela_test.gd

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


func _muralha(main: Node, jog: Player, pos: Vector3, yaw := 0.0) -> Muralha:
	var m := Muralha.new()
	m.setup(false)
	main.add_child(m)
	m.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	jog.muralhas.append(m)
	return m


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var jog: Player = null
	var hud: Hud = null
	for c in main.find_children("*", "", true, false):
		if c is Player:
			jog = c
		if c is Hud:
			hud = c
	if jog == null or hud == null:
		print("FALHA sem jogador ou HUD")
		quit(1)
		return
	jog.set_physics_process(false)
	jog.global_position = Vector3(-20.0, 0.0, 20.0)
	jog.cam_rig.yaw = 0.0
	await _quadros(3)

	# 1) paredes empilháveis: três no mesmo lugar, cada uma a 0,40 m da anterior
	var ponto := Vector3(-20.0, 0.0, 10.0)
	var m1 := _muralha(main, jog, ponto)
	var m2 := _muralha(main, jog, ponto + Vector3(0.0, 0.0, 0.0))
	var m3 := _muralha(main, jog, ponto)
	_check("três muralhas no mesmo lugar ficam de pé", jog.muralhas.size() >= 3)
	var ao_lado := jog._afastar_das_muralhas(Transform3D(Basis(), m1.global_position))
	_check("uma nova em cima da primeira nasce a 0,40 m dela", Vector2(ao_lado.origin.x - m1.global_position.x, ao_lado.origin.z - m1.global_position.z).length() >= 0.39)
	# a prévia nova também se afasta 0,40 m das já colocadas
	jog.muralha_ghost = null
	jog.global_position = Vector3(-20.0, 0.0, 22.0)
	jog.cam_rig.yaw = 0.0
	jog.on_button("gel", true)
	await _quadros(3)
	var afastada := jog._afastar_das_muralhas(Transform3D(Basis(), ponto))
	var dist_ok := true
	for mm in jog.muralhas:
		dist_ok = dist_ok and Vector2(afastada.origin.x - (mm as Muralha).global_position.x, afastada.origin.z - (mm as Muralha).global_position.z).length() >= 0.39
	_check("prévia nova nasce a 0,40 m de todas", dist_ok)
	jog.on_button("gel", true)     # desliga a prévia

	# 2) rampa de 60°, do lado de dentro da curva (+Z da muralha)
	var interna := false
	for cs in m1.find_children("*", "CollisionShape3D", true, false):
		var shape := (cs as CollisionShape3D).shape
		if shape is ConvexPolygonShape3D:
			var todas_z := 0.0
			for pt in (shape as ConvexPolygonShape3D).points:
				var mundo := (cs as Node3D).global_transform * pt
				var local := m1.global_transform.affine_inverse() * mundo
				todas_z = maxf(todas_z, local.z)
			interna = todas_z > 0.5
	_check("rampa fica do lado de dentro da curva (+Z)", interna)
	_check("rampa de 60 graus", is_equal_approx(Muralha.RAMPA_INCLINACAO, 60.0), str(Muralha.RAMPA_INCLINACAO))

	# 3) parede na mão: sem arma; clicar numa arma tira a prévia
	jog.set_physics_process(true)
	for i in jog.weapons.size():
		if jog.weapons[i] != null and not (jog.weapons[i] as WeaponConfig).punho:
			jog.pegar_do_slot(i)
			break
	jog.global_position = Vector3(0.0, 0.0, 10.0)
	jog.cam_rig.yaw = 0.0
	await _quadros(2)
	var arma_antes := jog.weapon     # uma arma de verdade na mão
	jog.on_button("gel", true)
	_check("parede na mão: sem arma", jog.sem_arma() and jog.muralha_ghost != null)
	var achou := false
	for w in jog.weapons:
		if w != null and (w as WeaponConfig) == arma_antes:
			achou = true
	_check("a arma que estava na mão foi guardada num slot", achou)
	for i in jog.weapons.size():
		if jog.weapons[i] != null and not (jog.weapons[i] as WeaponConfig).punho:
			jog.on_button("arma%d" % (i + 1), true)
			break
	_check("clicar numa arma tira a prévia da parede", jog.muralha_ghost == null and not jog.sem_arma())
	jog.on_button("gel", true)
	_check("parede na mão, equipar arma tira a prévia", jog.muralha_ghost != null)
	jog.equipar(load("res://resources/armas/rifle_assalto.tres"))
	_check("equipar arma tira a prévia da parede", jog.muralha_ghost == null)

	# 4) pedaços da parede caem conforme a vida diminui
	var alvo := _muralha(main, jog, Vector3(20.0, 0.0, 10.0))
	var antes_blocos: int = alvo._blocos.size()
	alvo.take_damage(Muralha.HP_MAX * 0.6)
	_check("parede perde pedaços ao ser atingida", alvo._blocos.size() < antes_blocos, "%d -> %d" % [antes_blocos, alvo._blocos.size()])
	_check("pedaços que saíram ficam contados", alvo._pedacos_saidos > 0)

	# 5) pular janela: perto da janela, o pulo passa por ela e a janela abre
	var janela := _muralha(main, jog, Vector3(20.0, 0.0, 25.0), PI)
	janela.window_open()
	var frente := janela.global_transform * Vector3(0.0, 0.0, 1.0)
	jog.global_position = Vector3(frente.x, 0.0, frente.z)
	await _quadros(3)
	var antes_z := (janela.global_transform.affine_inverse() * jog.global_position).z
	jog.on_button("jump", true)
	_check("perto da janela, o pulo vira pulo pela janela", jog._vault_t > 0.0)
	_check("a janela abre no pulo", janela.window_open())
	await _quadros(60)
	var depois_z := (janela.global_transform.affine_inverse() * jog.global_position).z
	_check("o pulo atravessa a janela (fica do outro lado)", signf(antes_z) != signf(depois_z), "antes=%.2f depois=%.2f" % [antes_z, depois_z])
	_check("depois do pulo volta a andar", jog._vault_t == 0.0)

	# 6) no ar: o pulo segue em linha reta, e o corpo não gira com a câmera
	jog.global_position = Vector3(-30.0, 0.0, -30.0)
	jog.cam_rig.yaw = 0.0
	await _quadros(10)
	jog.velocity = Vector3(4.0, 0.0, 0.0)
	jog.move_vec = Vector2.ZERO
	jog.on_button("jump", true)
	await _quadros(12)
	_check("no ar sem analógico: velocidade mantida", jog.velocity.x > 3.0, "vx=%.2f" % jog.velocity.x)
	var corpo_antes := jog.body_yaw
	jog.cam_rig.yaw += 1.0
	await _quadros(6)
	_check("no ar, girar a câmera não gira o boneco", absf(angle_difference(corpo_antes, jog.body_yaw)) < 0.05,
		"%.2f -> %.2f" % [corpo_antes, jog.body_yaw])
	await _quadros(60)

	# 7) andar: 2,6 m/s
	_check("velocidade de andar é 2,6 m/s", absf(jog.posture.walk_speed - 2.6) < 0.001, str(jog.posture.walk_speed))

	# 8) foto da mira 8x: a borda não tem pontos (transparente)
	var tex := load("res://assets/hud/mira_8x.png") as Texture2D
	var img := tex.get_image()
	var bordas := [img.get_pixel(0, 500).a, img.get_pixel(1535, 500).a, img.get_pixel(700, 0).a, img.get_pixel(700, 1023).a]
	var max_a := 0.0
	for a in bordas:
		max_a = maxf(max_a, a)
	_check("mira 8x: sem pontos na borda", max_a < 0.01, "maior alfa=%.3f" % max_a)

	# 9) mirando: os slots de arma continuam clicáveis
	jog.cam_rig.first_person = true
	_check("mirando: slots de arma visíveis no HUD", hud._button_visible("arma1") and hud._button_visible("arma3"))
	jog.cam_rig.first_person = false

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
