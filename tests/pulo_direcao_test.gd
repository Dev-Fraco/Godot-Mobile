extends SceneTree
## Teste (headless): correndo, pulo, gira a câmera 180° no ar, pousa e clica em pular logo depois. O segundo pulo sai
## para onde a câmera aponta, sem deslizar (velocidade e corpo na mesma direção, e a câmera segue essa direção), e a
## câmera sobe e desce com o boneco.
## Rodar: godot --headless --path . -s res://tests/pulo_direcao_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


## Ângulo, em graus, entre dois vetores horizontais (x, z).
func _angulo(a: Vector2, b: Vector2) -> float:
	if a.length() < 0.01 or b.length() < 0.01:
		return 0.0
	return absf(rad_to_deg(a.normalized().angle_to(b.normalized())))


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var jog: Player = null
	for c in main.get_children():
		if c is Player:
			jog = c
	if jog == null:
		print("FALHA sem jogador")
		quit(1)
		return
	var cam := jog.cam_rig.camera
	jog.global_position = Vector3(0.0, 0.0, 12.0)
	jog.cam_rig.yaw = 0.0
	jog.cam_rig.pitch = 0.0
	for i in 40:
		await physics_frame
	jog.on_button("sprint", true)
	jog.on_button("sprint", false)     # CORRER liga
	for i in 60:
		await physics_frame
	var chao := jog.global_position.y

	# 1) primeiro pulo, correndo; gira a câmera 180° no ar
	jog.on_button("jump", true)
	jog.on_button("jump", false)
	var no_ar := 0
	var virou := false
	while no_ar < 200:
		await physics_frame
		if not jog.is_on_floor():
			no_ar += 1
			if no_ar == 10 and not virou:
				jog.cam_rig.yaw += PI
				virou = true
		elif no_ar > 0:
			break
	_check("girou a câmera no ar e o pulo durou", virou and no_ar > 10, "quadros no ar=%d" % no_ar)

	# 2) pousou: clica em pular logo, sem esperar o giro acabar
	var fwd_cam := Vector2(-sin(jog.cam_rig.yaw), -cos(jog.cam_rig.yaw))
	jog.on_button("jump", true)
	jog.on_button("jump", false)
	var desliza_max := 0.0
	var contra_camera_max := 0.0
	var altura_max := 0.0
	var velocidade_min := 99.0
	for i in 30:
		await physics_frame
		var v := Vector2(jog.velocity.x, jog.velocity.z)
		var corpo := Vector2(-sin(jog.body_yaw), -cos(jog.body_yaw))
		if v.length() > 0.5:
			desliza_max = maxf(desliza_max, _angulo(v, corpo))
			contra_camera_max = maxf(contra_camera_max, _angulo(v, fwd_cam))
		velocidade_min = minf(velocidade_min, v.length())
		if not jog.is_on_floor():
			altura_max = maxf(altura_max, absf(cam.global_position.y - (jog.global_position.y + 1.5)))
	_check("o pulo sai para onde a câmera aponta", contra_camera_max < 3.0, "maior desvio da câmera=%.1f graus" % contra_camera_max)
	_check("sem deslizar: velocidade e corpo na mesma direção", desliza_max < 3.0, "maior desvio do corpo=%.1f graus" % desliza_max)
	_check("o pulo mantém a velocidade de corrida", velocidade_min > 5.0, "menor velocidade=%.2f" % velocidade_min)
	_check("a câmera sobe com o boneco no segundo pulo", altura_max < 0.2, "desvio=%.3f m" % altura_max)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
